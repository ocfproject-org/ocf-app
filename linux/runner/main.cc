#include "my_application.h"
#include "stall_monitor.h"

namespace {
gboolean gtk_pulse(gpointer) {
  ocf_stall_pulse(OcfPulse::kGtk);
  return G_SOURCE_CONTINUE;
}
}  // namespace

int main(int argc, char** argv) {
  ocf_stall_start();
  const guint timer = g_timeout_add(500, gtk_pulse, nullptr);
  g_autoptr(MyApplication) app = my_application_new();
  const int status = g_application_run(G_APPLICATION(app), argc, argv);
  g_source_remove(timer);
  ocf_stall_stop();
  return status;
}
