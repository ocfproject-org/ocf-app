// SPDX-License-Identifier: Apache-2.0
#include "ocf_reminder_route.h"
#include <cstring>
#include <string>

namespace {
constexpr char name[] = "org.ocfproject.ocf.preview.Reminders";
constexpr char path[] = "/org/ocfproject/ocf/preview/Reminders";
constexpr char xml[] = "<node><interface name='org.ocfproject.ocf.preview.Reminders'>"
  "<method name='Open'><arg type='s' direction='in'/><arg type='b' direction='out'/>"
  "</method></interface></node>";
GtkApplication* application = nullptr;
FlMethodChannel* channel = nullptr;
GDBusConnection* bus = nullptr;
GDBusNodeInfo* info = nullptr;
guint owner = 0, object = 0;
std::string pending;
guint64 generation = 0;

bool valid(const gchar* action) {
  if (!action) return false;
  const char* const allowed[] = {"affirmations", "morning", "reality", "dream", "bedtime"};
  for (auto value : allowed) if (!strcmp(action, value)) return true;
  return false;
}
void invoke_done(GObject* source, GAsyncResult* result, gpointer user_data) {
  g_autofree guint64* gen = static_cast<guint64*>(user_data);
  g_autoptr(FlMethodResponse) reply = fl_method_channel_invoke_method_finish(
      FL_METHOD_CHANNEL(source), result, nullptr);
  if (reply && FL_IS_METHOD_SUCCESS_RESPONSE(reply) && generation == *gen)
    pending.clear();
}
void open_action(const gchar* action, bool emit) {
  if (!valid(action)) return;
  pending = action;
  ++generation;
  if (!emit || !channel) return;
  g_autoptr(FlValue) argument = fl_value_new_string(action);
  auto* gen = g_new(guint64, 1);
  *gen = generation;
  fl_method_channel_invoke_method(channel, "openAction", argument,
      nullptr, invoke_done, gen);
}
void method(GDBusConnection*, const gchar*, const gchar*, const gchar*,
            const gchar* method_name, GVariant* params,
            GDBusMethodInvocation* invocation, gpointer) {
  const gchar* action = nullptr;
  g_variant_get(params, "(&s)", &action);
  const bool accepted = application && !strcmp(method_name, "Open") && valid(action);
  if (accepted) {
    // A notification tap is navigation only. Never starts playback.
    open_action(action, true);
    GtkWindow* window = gtk_application_get_active_window(application);
    if (window) gtk_window_present(window);
  }
  g_dbus_method_invocation_return_value(invocation, g_variant_new("(b)", accepted));
}
const GDBusInterfaceVTable table = {method, nullptr, nullptr, {0}};
void acquired(GDBusConnection* connection, const gchar*, gpointer) {
  if (!application) return;
  g_clear_object(&bus);
  bus = G_DBUS_CONNECTION(g_object_ref(connection));
  object = g_dbus_connection_register_object(bus, path, info->interfaces[0],
      &table, nullptr, nullptr, nullptr);
}
void call(FlMethodChannel*, FlMethodCall* request, gpointer) {
  if (!strcmp(fl_method_call_get_name(request), "takeLaunchAction")) {
    g_autoptr(FlValue) action = pending.empty() ? fl_value_new_null()
        : fl_value_new_string(pending.c_str());
    pending.clear();
    ++generation;
    fl_method_call_respond_success(request, action, nullptr);
  } else {
    fl_method_call_respond_not_implemented(request, nullptr);
  }
}
}  // namespace

void ocf_reminder_route_start(GtkApplication* app) {
  application = app;
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", nullptr);
  if (!exe || strcmp(exe, "/usr/lib/ocf-preview/ocf_preview")) return;
  info = g_dbus_node_info_new_for_xml(xml, nullptr);
  if (!info) return;
  owner = g_bus_own_name(G_BUS_TYPE_SESSION, name, G_BUS_NAME_OWNER_FLAGS_NONE,
      acquired, nullptr, nullptr, nullptr, nullptr);
}
void ocf_reminder_route_arguments(gchar** arguments) {
  if (!arguments) return;
  constexpr char prefix[] = "--ocf-reminder=";
  for (gchar** arg = arguments; *arg; ++arg) {
    if (g_str_has_prefix(*arg, prefix))
      open_action(*arg + strlen(prefix), false);
  }
}
void ocf_reminder_route_attach(FlEngine* engine) {
  g_clear_object(&channel);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  channel = fl_method_channel_new(fl_engine_get_binary_messenger(engine),
      "org.ocfproject.ocf/reminders", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, call, nullptr, nullptr);
}
void ocf_reminder_route_stop() {
  application = nullptr;
  if (owner) g_bus_unown_name(owner);
  owner = 0;
  if (bus && object) g_dbus_connection_unregister_object(bus, object);
  object = 0;
  g_clear_object(&bus);
  if (info) g_dbus_node_info_unref(info);
  info = nullptr;
  g_clear_object(&channel);
}
