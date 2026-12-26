#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Synthetic Notification/route witnesses, only on the disposable user's bus."""
import os
from pathlib import Path
import sys
from gi.repository import Gio, GLib

home = Path(sys.argv[1])
assert os.environ.get("OCF_SYNTHETIC_REMINDER_USER") == "1"
assert os.environ["HOME"] == str(home) and "ocf-linux-reminder-user." in str(home)
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
daemon = "org.freedesktop.Notifications"
receiver = "org.ocfproject.ocf.preview.Reminders"
desktop_path = "/org/freedesktop/Notifications"
receiver_path = "/org/ocfproject/ocf/preview/Reminders"
for name in (daemon, receiver):
    reply = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus",
                          "org.freedesktop.DBus", "RequestName",
                          GLib.Variant("(su)", (name, 4)),
                          GLib.VariantType.new("(u)"), Gio.DBusCallFlags.NONE, 5000, None)
    assert reply.unpack() == (1,), "synthetic user bus already owns name"

desktop_xml = """<node><interface name='org.freedesktop.Notifications'>
<method name='GetCapabilities'><arg type='as' direction='out'/></method>
<method name='Notify'><arg type='s' direction='in'/><arg type='u' direction='in'/>
<arg type='s' direction='in'/><arg type='s' direction='in'/><arg type='s' direction='in'/>
<arg type='as' direction='in'/><arg type='a{sv}' direction='in'/><arg type='i' direction='in'/>
<arg type='u' direction='out'/></method>
<method name='CloseNotification'><arg type='u' direction='in'/></method>
<signal name='ActionInvoked'><arg type='u'/><arg type='s'/></signal>
<signal name='NotificationClosed'><arg type='u'/><arg type='u'/></signal>
</interface></node>"""
route_xml = """<node><interface name='org.ocfproject.ocf.preview.Reminders'>
<method name='Open'><arg type='s' direction='in'/><arg type='b' direction='out'/></method>
</interface></node>"""
desktop_info = Gio.DBusNodeInfo.new_for_xml(desktop_xml)
route_info = Gio.DBusNodeInfo.new_for_xml(route_xml)

def mark(name):
    (home / name).write_text("PASS\n", encoding="utf-8")
    print("OCF_LINUX_SYNTHETIC_WITNESS", name, flush=True)

def desktop(_connection, _sender, _path, _interface, method, params, invocation):
    try:
        if method == "GetCapabilities":
            invocation.return_value(GLib.Variant("(as)", (["actions"],)))
        elif method == "Notify":
            app, replaced, icon, title, body, buttons, hints, expiry = params.unpack()
            assert (app, replaced, icon, expiry) == ("OCF Preview", 0, "org.ocfproject.ocf.preview", 90000)
            assert title and body == "Ouvrez OCF pour pratiquer."
            assert buttons == ["default", body]
            assert hints["desktop-entry"] == "org.ocfproject.ocf.preview"
            assert hints["sound-file"] == "/usr/lib/ocf-preview/ocf-reminder-tones/ocf_soft_bell.wav"
            mark("notification-received")
            invocation.return_value(GLib.Variant("(u)", (41,)))
            def emit():
                bus.emit_signal(None, desktop_path, daemon, "ActionInvoked", GLib.Variant("(us)", (99, "default")))
                bus.emit_signal(None, desktop_path, daemon, "ActionInvoked", GLib.Variant("(us)", (41, "default")))
                return GLib.SOURCE_REMOVE
            GLib.timeout_add(250, emit)
        elif method == "CloseNotification":
            assert params.unpack() == (41,)
            mark("notification-closed")
            invocation.return_value(None)
        else:
            raise AssertionError(method)
    except BaseException:
        mark("daemon-error")
        invocation.return_dbus_error("org.ocfproject.test.Invalid", "Synthetic receipt mismatch")

def route(_connection, _sender, _path, _interface, method, params, invocation):
    try:
        assert method == "Open" and params.unpack() == ("reality",)
        mark("route-received")
        invocation.return_value(GLib.Variant("(b)", (True,)))
    except BaseException:
        mark("daemon-error")
        invocation.return_dbus_error("org.ocfproject.test.Invalid", "Wrong synthetic route")

bus.register_object(desktop_path, desktop_info.interfaces[0], desktop, None, None)
bus.register_object(receiver_path, route_info.interfaces[0], route, None, None)
mark("daemon-ready")
GLib.MainLoop().run()
