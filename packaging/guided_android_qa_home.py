# SPDX-License-Identifier: Apache-2.0
"""Closed, testable recognition of the owned API35 emulator's launcher ANR."""
TITLE = "Pixel Launcher isn't responding"
PACKAGE = 'org.ocfproject.ocf.preview'

def close_launcher_anr(rows):
    # The observed Pixel Launcher interruption belongs to Android's system
    # ANR dialog, not the OCF activity. Never close an arbitrary app/dialog.
    alerts = [n for n in rows if n.get('package') == 'android'
              and n.get('resource-id') == 'android:id/alertTitle'
              and "isn't responding" in (n.get('text') or '')]
    if not alerts:
        return None
    if (len(alerts) != 1 or alerts[0].get('text') != TITLE
            or alerts[0].get('class') != 'android.widget.TextView'):
        raise AssertionError('Unexpected application ANR during ordinary guided home')
    buttons = [n for n in rows if n.get('package') == 'android'
               and n.get('resource-id') == 'android:id/aerr_close'
               and n.get('class') == 'android.widget.Button'
               and n.get('text') == 'Close app'
               and n.get('enabled') == 'true' and n.get('clickable') == 'true']
    if len(buttons) != 1:
        raise AssertionError('Exact system Pixel Launcher ANR Close app control missing or ambiguous')
    return buttons[0]

def actual_home(rows, *, package=PACKAGE):
    return any(n.get('package') == package and n.get('enabled') == 'true'
               and 'Visual practice' in '\n'.join(filter(None, (
                   n.get('text'),n.get('content-desc')))).splitlines()
               for n in rows)
