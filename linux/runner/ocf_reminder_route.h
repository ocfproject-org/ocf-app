// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <gtk/gtk.h>
#include <flutter_linux/flutter_linux.h>

// Own only this installed app's private action route; development and portable
// copies do not take the bus name from the actual installed app.
void ocf_reminder_route_start(GtkApplication* app);
void ocf_reminder_route_attach(FlEngine* engine);
void ocf_reminder_route_arguments(gchar** arguments);
void ocf_reminder_route_stop();
