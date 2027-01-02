#include "my_application.h"
#include "stall_monitor.h"
#include "ocf_reminder_route.h"
#include "../../native/guided_desktop/display_awake_claims.h"
#ifdef OCF_DESKTOP_GUIDED_HOST
#include "ocf_linux_guided_host.h"
#endif
#ifdef OCF_EYES_OPEN_LINUX
#include "ocf_linux_visualizer.h"
#include "ocf_linux_pack_channel.h"
#endif

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  FlMethodChannel* stall_channel;
  FlMethodChannel* locale_channel;
  FlMethodChannel* awake_channel;
  ocf::guided::DisplayAwakeClaims* awake_claims;
  GtkWindow* awake_window;
  guint awake_cookie;
#ifdef OCF_DESKTOP_GUIDED_HOST
  FlMethodChannel* guided_channel;
#endif
#ifdef OCF_EYES_OPEN_LINUX
  FlMethodChannel* visualizer_channel;
  FlMethodChannel* original_channel;
  FlMethodChannel* motion_channel;
#endif
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void observe_input(GdkEvent* event, gpointer) {
  if (event->type == GDK_BUTTON_PRESS || event->type == GDK_TOUCH_BEGIN)
    ocf_stall_pulse(OcfPulse::kInput);
  // The Flutter view's internal widget may consume clicks before they bubble.
  // Observe GDK dispatch for this process, then deliver the event to GTK once.
  gtk_main_do_event(event);
}

static void observe_dart(FlMethodChannel*, FlMethodCall* call, gpointer) {
  if (g_strcmp0(fl_method_call_get_name(call), "beat") == 0) {
    ocf_stall_pulse(OcfPulse::kDart);
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else if (g_strcmp0(fl_method_call_get_name(call), "consentOn") == 0) {
    ocf_stall_consent(true);
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else if (g_strcmp0(fl_method_call_get_name(call), "consentOff") == 0) {
    ocf_stall_consent(false);
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
  }
}

static void locale_evidence(FlMethodChannel*, FlMethodCall* call, gpointer) {
  if (g_strcmp0(fl_method_call_get_name(call), "regularLocaleEvidence") != 0) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
#ifdef OCF_DESKTOP_LOCALE_EVIDENCE
  if (g_strcmp0(APPLICATION_ID, "org.ocfproject.ocf.preview") != 0) {
    fl_method_call_respond_success(call, nullptr, nullptr);
    return;
  }
  g_autoptr(FlValue) evidence = fl_value_new_map();
  fl_value_set_string_take(evidence, "channel", fl_value_new_string(OCF_DESKTOP_LOCALE_CHANNEL));
  fl_value_set_string_take(evidence, "package", fl_value_new_string(OCF_DESKTOP_LOCALE_PACKAGE));
  fl_value_set_string_take(evidence, "appRevision", fl_value_new_string(OCF_DESKTOP_LOCALE_REVISION));
  fl_value_set_string_take(evidence, "versionName", fl_value_new_string(OCF_DESKTOP_LOCALE_VERSION));
  fl_value_set_string_take(evidence, "versionCode", fl_value_new_string(OCF_DESKTOP_LOCALE_BUILD));
  fl_value_set_string_take(evidence, "receiptSha256", fl_value_new_string(OCF_DESKTOP_LOCALE_DIGEST));
  fl_method_call_respond_success(call, evidence, nullptr);
#else
  fl_method_call_respond_success(call, nullptr, nullptr);
#endif
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  ocf_stall_pulse(OcfPulse::kFrame);
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Session-scoped idle inhibition; never change system settings or suspend policy.
static void sync_guided_display(MyApplication* self) {
  if (!self->awake_claims) return;
  auto* window = self->awake_window;
  self->awake_claims->SetForeground(window && gtk_window_is_active(window) &&
                                     gtk_widget_get_mapped(GTK_WIDGET(window)));
  if (self->awake_claims->Desired()) {
    if (!self->awake_cookie) self->awake_cookie = gtk_application_inhibit(
        GTK_APPLICATION(self), window, GTK_APPLICATION_INHIBIT_IDLE,
        "OCF guided visualization playback");
  } else if (self->awake_cookie) {
    gtk_application_uninhibit(GTK_APPLICATION(self), self->awake_cookie);
    self->awake_cookie = 0;
  }
}
static void clear_guided_display(MyApplication* self) {
  if (self->awake_claims) self->awake_claims->Clear();
  self->awake_window = nullptr;
  sync_guided_display(self);
}
static void guided_display_claim(FlMethodChannel*, FlMethodCall* call, gpointer data) {
  auto* self = MY_APPLICATION(data);
  if (g_strcmp0(fl_method_call_get_name(call), "set") != 0) {
    fl_method_call_respond_not_implemented(call, nullptr);return;
  }
  auto* args = fl_method_call_get_args(call);
  auto* owner = args && fl_value_get_type(args)==FL_VALUE_TYPE_MAP ? fl_value_lookup_string(args,"owner") : nullptr;
  auto* enabled = args && fl_value_get_type(args)==FL_VALUE_TYPE_MAP ? fl_value_lookup_string(args,"enabled") : nullptr;
  if (!owner || !enabled || fl_value_get_type(owner)!=FL_VALUE_TYPE_INT ||
      fl_value_get_type(enabled)!=FL_VALUE_TYPE_BOOL || !self->awake_claims ||
      !self->awake_claims->Set(fl_value_get_int(owner),fl_value_get_bool(enabled))) {
    fl_method_call_respond_error(call,"invalid_claim","Invalid guided screen-awake claim.",nullptr,nullptr);return;
  }
  sync_guided_display(self);fl_method_call_respond_success(call,nullptr,nullptr);
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  clear_guided_display(self);
  self->awake_window=window;
  g_signal_connect(window,"notify::is-active",G_CALLBACK(+[](GObject*,GParamSpec*,gpointer p){sync_guided_display(MY_APPLICATION(p));}),self);
  g_signal_connect(window,"map",G_CALLBACK(+[](GtkWidget*,gpointer p){sync_guided_display(MY_APPLICATION(p));}),self);
  g_signal_connect(window,"unmap",G_CALLBACK(+[](GtkWidget*,gpointer p){sync_guided_display(MY_APPLICATION(p));}),self);
  g_signal_connect(window,"destroy",G_CALLBACK(+[](GtkWidget* w,gpointer p){auto* a=MY_APPLICATION(p);if(a->awake_window && GTK_WIDGET(a->awake_window)==w)clear_guided_display(a);}),self);
  gtk_window_set_default_size(window, 1280, 720);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "OCF Preview");
  gtk_window_set_icon_name(window, APPLICATION_ID);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  // Keep the Linux preview on the established Skia/GL renderer. The
  // Impeller desktop raster thread can stall on some driver combinations.
  // Scope this to this app; leave the system graphics configuration alone.
  fl_dart_project_set_enable_impeller(project, FALSE);
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  g_clear_object(&self->stall_channel);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->stall_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "org.ocfproject.ocf/linux-stall", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->stall_channel, observe_dart, nullptr, nullptr);
  g_clear_object(&self->locale_channel);
  self->locale_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "org.ocfproject.ocf/desktop-locale", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->locale_channel, locale_evidence, nullptr, nullptr);
  g_clear_object(&self->awake_channel);
  self->awake_channel = fl_method_channel_new(fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "org.ocfproject.ocf/guided-screen-awake",FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->awake_channel,guided_display_claim,self,nullptr);

#ifdef OCF_EYES_OPEN_LINUX
  g_clear_object(&self->visualizer_channel);
  g_clear_object(&self->motion_channel);
  g_clear_object(&self->original_channel);
  self->original_channel = ocf_linux_attach_pack(fl_view_get_engine(view));
  self->motion_channel = ocf_linux_attach_motion_choice(fl_view_get_engine(view));
  self->visualizer_channel = ocf_linux_attach_visualizer(fl_view_get_engine(view));
#endif

#ifdef OCF_DESKTOP_GUIDED_HOST
  g_clear_object(&self->guided_channel);
  self->guided_channel=ocf_linux_attach_guided_host(fl_view_get_engine(view));
#endif

  ocf_reminder_route_attach(fl_view_get_engine(view));
  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);
  ocf_reminder_route_arguments(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
  gdk_event_handler_set(observe_input, nullptr, nullptr);
  ocf_reminder_route_start(GTK_APPLICATION(application));
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  clear_guided_display(MY_APPLICATION(application));
  ocf_reminder_route_stop();
  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  clear_guided_display(self);
  g_clear_object(&self->awake_channel);
  delete self->awake_claims;self->awake_claims=nullptr;
#ifdef OCF_EYES_OPEN_LINUX
  g_clear_object(&self->visualizer_channel);
  g_clear_object(&self->motion_channel);
  g_clear_object(&self->original_channel);
#endif
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->stall_channel);
  g_clear_object(&self->locale_channel);
#ifdef OCF_DESKTOP_GUIDED_HOST
  g_clear_object(&self->guided_channel);
#endif
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) { self->awake_claims=new ocf::guided::DisplayAwakeClaims(); }

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
