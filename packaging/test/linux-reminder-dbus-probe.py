#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real GDBus notification sender proof on a private, mock desktop bus.

Run only inside a freshly created dbus-run-session. No systemd user manager,
user desktop, notification daemon, actual app or audio is accessed.
"""
import datetime
import os
import time
import subprocess
import sys

from gi.repository import Gio, GLib


def main():
    if len(sys.argv) != 2 or not os.environ.get("DBUS_SESSION_BUS_ADDRESS"):
        raise SystemExit("Run with dbus-run-session and exact helper executable")
    # The caller starts an isolated bus. Never use a preexisting user session
    # that already has either expected name.
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    daemon = "org.freedesktop.Notifications"
    receiver = "org.ocfproject.ocf.preview.Reminders"
    desktop_path = "/org/freedesktop/Notifications"
    receiver_path = "/org/ocfproject/ocf/preview/Reminders"
    for name in (daemon, receiver):
        response = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus",
            "org.freedesktop.DBus", "RequestName", GLib.Variant("(su)", (name, 4)),
            GLib.VariantType.new("(u)"), Gio.DBusCallFlags.NONE, 5000, None)
        assert response.unpack() == (1,), f"Not an isolated bus: {name}"

    desktop_xml = """<node><interface name='org.freedesktop.Notifications'>
      <method name='GetCapabilities'><arg type='as' direction='out'/></method>
      <method name='Notify'>
      <arg type='s' direction='in'/><arg type='u' direction='in'/>
      <arg type='s' direction='in'/><arg type='s' direction='in'/><arg type='s' direction='in'/>
      <arg type='as' direction='in'/><arg type='a{sv}' direction='in'/><arg type='i' direction='in'/>
      <arg type='u' direction='out'/></method>
      <method name='CloseNotification'><arg type='u' direction='in'/></method>
      <signal name='ActionInvoked'><arg type='u'/><arg type='s'/></signal>
      <signal name='NotificationClosed'><arg type='u'/><arg type='u'/></signal>
      </interface></node>"""
    receiver_xml = """<node><interface name='org.ocfproject.ocf.preview.Reminders'>
      <method name='Open'><arg type='s' direction='in'/><arg type='b' direction='out'/></method>
      </interface></node>"""
    loop = GLib.MainLoop()
    actions = True
    cancel = False
    current_process = None
    notes = []
    route = []
    closes = []
    errors = []

    def desktop(connection, sender, object_path, interface, method, params, invocation):
        try:
            if method == "GetCapabilities":
                invocation.return_value(GLib.Variant("(as)", (["actions"] if actions else [],)))
            elif method == "Notify":
                app, replaced, icon, title, body, buttons, hints, expiry = params.unpack()
                assert (app, replaced, icon, expiry) == ("OCF Preview", 0, "org.ocfproject.ocf.preview", 90000)
                assert title and body == "Ouvrez OCF pour pratiquer."
                assert hints["desktop-entry"] == "org.ocfproject.ocf.preview"
                assert buttons == (["default", body] if actions else [])
                notes.append((title, body))
                invocation.return_value(GLib.Variant("(u)", (41,)))
                if actions:
                    def emit():
                        if cancel:
                            current_process.terminate()
                            return GLib.SOURCE_REMOVE
                        # A foreign notification ID must never open a route.
                        bus.emit_signal(None, desktop_path, daemon, "ActionInvoked", GLib.Variant("(us)", (99, "default")))
                        bus.emit_signal(None, desktop_path, daemon, "ActionInvoked", GLib.Variant("(us)", (41, "default")))
                        return GLib.SOURCE_REMOVE
                    GLib.timeout_add(100, emit)
            elif method == "CloseNotification":
                closes.append(params.unpack())
                invocation.return_value(None)
            else:
                raise AssertionError(method)
        except BaseException as error:
            errors.append(str(error))
            invocation.return_dbus_error("org.ocfproject.test.Invalid", "Mock desktop validation failed")

    def open_route(connection, sender, object_path, interface, method, params, invocation):
        try:
            assert method == "Open" and params.unpack() == ("reality",)
            route.append("reality")
            invocation.return_value(GLib.Variant("(b)", (True,)))
        except BaseException as error:
            errors.append(str(error))
            invocation.return_dbus_error("org.ocfproject.test.Invalid", "Invalid action")

    # Keep parsed introspection references alive throughout the probe.
    desktop_info = Gio.DBusNodeInfo.new_for_xml(desktop_xml)
    receiver_info = Gio.DBusNodeInfo.new_for_xml(receiver_xml)
    bus.register_object(desktop_path, desktop_info.interfaces[0], desktop, None, None)
    bus.register_object(receiver_path, receiver_info.interfaces[0], open_route, None, None)

    def child(*args, expected=0):
        nonlocal current_process
        process = subprocess.Popen([sys.argv[1], *args],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        current_process = process
        timed_out = False
        def poll():
            if process.poll() is None:
                return GLib.SOURCE_CONTINUE
            loop.quit()
            return GLib.SOURCE_REMOVE
        def deadline():
            nonlocal timed_out
            timed_out = True
            process.kill()
            loop.quit()
            return GLib.SOURCE_REMOVE
        poll_source = GLib.timeout_add(20, poll)
        deadline_source = GLib.timeout_add_seconds(8, deadline)
        loop.run()
        if GLib.MainContext.default().find_source_by_id(poll_source):
            GLib.source_remove(poll_source)
        if GLib.MainContext.default().find_source_by_id(deadline_source):
            GLib.source_remove(deadline_source)
        assert not timed_out and process.wait() == expected, (args, process.returncode)
        assert not errors, errors

    child("--check")
    assert not notes and not route
    local = datetime.datetime.now()
    minute = str(local.hour * 60 + local.minute)
    child("reality", "device", "fr", "once", str(int(time.time()*1000)-100))
    assert len(notes) == 1 and route == ["reality"] and closes == [(41,)]
    actions = False
    child("reality", "device", "fr", "once", str(int(time.time()*1000)-100))
    assert len(notes) == 2 and route == ["reality"]
    child("restore-review", "device", "fr", "wall", minute, expected=2)
    child("reality", "../../custom", "fr", "wall", minute, expected=2)
    child("reality", "device", "unknown", "wall", minute, expected=2)
    child("bedtime", "soft-bell", "fr", "wall", str((int(minute)+10)%1440))
    child("dream", "device", "fr", "once", str(int(time.time()*1000)-120000))
    assert len(notes) == 2
    actions = True
    cancel = True
    child("reality", "device", "fr", "once", str(int(time.time()*1000)-100))
    assert len(notes) == 3 and route == ["reality"] and closes == [(41,), (41,)]
    print("OCF_LINUX_PRIVATE_DBUS_REMINDER_PASS")


if __name__ == "__main__":
    main()
