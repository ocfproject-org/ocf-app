// SPDX-License-Identifier: Apache-2.0
// Small native notification sender. Invoked by an explicitly enabled user
// timer, not a resident OCF UI or an external service.
#include <gio/gio.h>
#include <glib-unix.h>
#include <csignal>
#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <string>

namespace {
constexpr const char* kServer = "org.freedesktop.Notifications";
constexpr const char* kPath = "/org/freedesktop/Notifications";
constexpr const char* kReceiver = "org.ocfproject.ocf.preview.Reminders";
constexpr const char* kReceiverPath = "/org/ocfproject/ocf/preview/Reminders";
constexpr const char* kLauncher = "/usr/bin/ocf-preview";
struct NoticeCopy {
  const char* locale;
  const char* titles[5];
  const char* body;
};
constexpr const char* actions[] = {"affirmations", "morning", "reality", "dream", "bedtime"};
constexpr NoticeCopy messages[] = {
  {"en", {"Daily affirmation reminder", "Daily My Morning reminder", "Reality checks", "Dream reminder", "Bedtime cues"}, "Open OCF to practice."},
  {"es", {"Recordatorio diario de afirmaciones", "Recordatorio diario de Mi mañana", "Pruebas de realidad", "Recordatorio de sueños", "Señales nocturnas"}, "Abre OCF para practicar."},
  {"pt-BR", {"Lembrete diário de afirmações", "Lembrete diário de Minha manhã", "Testes de realidade", "Lembrete de sonhos", "Sinais noturnos"}, "Abra o OCF para praticar."},
  {"fr", {"Rappel quotidien d’affirmations", "Rappel quotidien de Ma routine du matin", "Tests de réalité", "Rappel de rêve", "Signaux du coucher"}, "Ouvrez OCF pour pratiquer."},
  {"zh-Hans", {"每日肯定语提醒", "每日“我的早晨”提醒", "现实检验", "梦境提醒", "睡前提示音"}, "打开 OCF 进行练习。"},
};
int action_index(const char* action) {
  for (int i = 0; i < 5; ++i) if (!strcmp(action, actions[i])) return i;
  return -1;
}
const NoticeCopy* locale_copy(const char* locale) {
  for (auto& row : messages) if (!strcmp(locale, row.locale)) return &row;
  return nullptr;
}

GVariant* call(GDBusConnection* bus, const char* method, GVariant* params,
               const GVariantType* type) {
  return g_dbus_connection_call_sync(bus, kServer, kPath, kServer, method,
      params, type, G_DBUS_CALL_FLAGS_NONE, 5000, nullptr, nullptr);
}
void open_practice(GDBusConnection* bus, const char* action) {
  // Only fixed whitelisted actions cross the process boundary, never shell
  // syntax or paths. If an OCF process already owns the private route name,
  // send the open request to that process. Otherwise launch the installed app.
  g_autoptr(GVariant) response = g_dbus_connection_call_sync(bus, kReceiver,
      kReceiverPath, kReceiver, "Open", g_variant_new("(s)", action),
      G_VARIANT_TYPE("(b)"), G_DBUS_CALL_FLAGS_NO_AUTO_START, 3000, nullptr, nullptr);
  gboolean ok = FALSE;
  if (response) g_variant_get(response, "(b)", &ok);
  if (ok) return;
  std::string arg = std::string("--ocf-reminder=") + action;
  gchar* argv[] = {const_cast<gchar*>(kLauncher),
                  const_cast<gchar*>(arg.c_str()), nullptr};
  // A user click is the only cold launch condition.
  g_spawn_async(nullptr, argv, nullptr, G_SPAWN_DEFAULT,
                nullptr, nullptr, nullptr, nullptr);
}
struct WaitState {
  GDBusConnection* bus;
  GMainLoop* loop;
  guint32 id = 0;
  const char* action;
  bool clicked = false;
};
void signal(GDBusConnection*, const gchar*, const gchar*, const gchar*,
            const gchar* member, GVariant* params, gpointer data) {
  auto* state = static_cast<WaitState*>(data);
  guint32 id = 0;
  if (!strcmp(member, "ActionInvoked")) {
    const gchar* key = nullptr;
    g_variant_get(params, "(u&s)", &id, &key);
    if (id == state->id && !strcmp(key, "default")) {
      state->clicked = true;
      g_main_loop_quit(state->loop);
    }
  } else if (!strcmp(member, "NotificationClosed")) {
    guint32 reason = 0;
    g_variant_get(params, "(uu)", &id, &reason);
    if (id == state->id) g_main_loop_quit(state->loop);
  }
}
gboolean timeout(gpointer data) {
  g_main_loop_quit(static_cast<WaitState*>(data)->loop);
  return G_SOURCE_REMOVE;
}
}  // namespace

int main(int argc, char** argv) {
  const bool check = argc == 2 && !strcmp(argv[1], "--check");
  const int index = argc == 6 ? action_index(argv[1]) : -1;
  const NoticeCopy* copy = argc == 6 ? locale_copy(argv[3]) : nullptr;
  const char* tone = argc == 6 ? argv[2] : "";
  const char* sound = nullptr;
  if (!strcmp(tone, "soft-chime")) sound = "/usr/lib/ocf-preview/ocf-reminder-tones/ocf_soft_chime.wav";
  else if (!strcmp(tone, "soft-bell")) sound = "/usr/lib/ocf-preview/ocf-reminder-tones/ocf_soft_bell.wav";
  else if (!check && strcmp(tone, "device")) return 2;
  if (!check && (index < 0 || !copy)) return 2;
  if (!check) {
    // Calendar timers can catch up on resume. Never emit an overdue bedtime
    // cue outside its planned minute, or a long-past dated reminder.
    char* end = nullptr;
    errno = 0;
    for (const char* p = argv[5]; *p; ++p) if (*p < '0' || *p > '9') return 2;
    if (!argv[5][0]) return 2;
    const long long value = std::strtoll(argv[5], &end, 10);
    if (errno || *end) return 2;
    if (!strcmp(argv[4], "wall")) {
      if (value < 0 || value >= 1440 || index == 3) return 2;
      g_autoptr(GDateTime) local = g_date_time_new_now_local();
      if (!local) return 1;
      if (g_date_time_get_hour(local) * 60 + g_date_time_get_minute(local) != value) return 0;
    } else if (!strcmp(argv[4], "once")) {
      if ((index != 2 && index != 3) || value <= 0) return 2;
      const long long now = g_get_real_time() / 1000;
      if (value > now || now - value >= 60000) return 0;
    } else return 2;
  }
  g_autoptr(GDBusConnection) bus = g_bus_get_sync(G_BUS_TYPE_SESSION, nullptr, nullptr);
  if (!bus) return 1;
  g_autoptr(GVariant) caps = call(bus, "GetCapabilities", nullptr, G_VARIANT_TYPE("(as)"));
  if (!caps) return 1;
  g_autoptr(GVariant) list = g_variant_get_child_value(caps, 0);
  bool supports_actions = false;
  for (gsize i = 0; i < g_variant_n_children(list); ++i) {
    g_autoptr(GVariant) item = g_variant_get_child_value(list, i);
    if (!strcmp(g_variant_get_string(item, nullptr), "actions")) supports_actions = true;
  }
  if (check) return 0;
  GVariantBuilder hints;
  g_variant_builder_init(&hints, G_VARIANT_TYPE_VARDICT);
  g_variant_builder_add(&hints, "{sv}", "desktop-entry", g_variant_new_string("org.ocfproject.ocf.preview"));
  if (sound && g_file_test(sound, G_FILE_TEST_IS_REGULAR))
    g_variant_builder_add(&hints, "{sv}", "sound-file", g_variant_new_string(sound));
  const char* buttons[] = {"default", copy->body, nullptr};
  g_autoptr(GMainLoop) loop = g_main_loop_new(nullptr, FALSE);
  WaitState state{bus, loop, 0, argv[1], false};
  guint subscription = 0;
  if (supports_actions) {
    subscription = g_dbus_connection_signal_subscribe(bus, kServer, kServer,
        nullptr, kPath, nullptr, G_DBUS_SIGNAL_FLAGS_NONE, signal, &state, nullptr);
  }
  guint sigterm = g_unix_signal_add(SIGTERM, timeout, &state);
  guint sigint = g_unix_signal_add(SIGINT, timeout, &state);
  g_autoptr(GVariant) result = call(bus, "Notify",
      g_variant_new("(susss@as@a{sv}i)", "OCF Preview", 0u,
          "org.ocfproject.ocf.preview", copy->titles[index], copy->body,
          g_variant_new_strv(buttons, supports_actions ? 2 : 0),
          g_variant_builder_end(&hints), 90000),
      G_VARIANT_TYPE("(u)"));
  if (result) g_variant_get(result, "(u)", &state.id);
  if (result && supports_actions) {
    // Bound every sender lifetime without creating a background service.
    guint timer = g_timeout_add_seconds(95, timeout, &state);
    g_main_loop_run(loop);
    if (g_main_context_find_source_by_id(nullptr, timer)) g_source_remove(timer);
    if (state.clicked) open_practice(bus, state.action);
    g_autoptr(GVariant) closed = call(bus, "CloseNotification",
         g_variant_new("(u)", state.id), nullptr);
  }
  if (g_main_context_find_source_by_id(nullptr, sigterm)) g_source_remove(sigterm);
  if (g_main_context_find_source_by_id(nullptr, sigint)) g_source_remove(sigint);
  if (subscription) g_dbus_connection_signal_unsubscribe(bus, subscription);
  return result ? 0 : 1;
}
