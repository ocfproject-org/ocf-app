// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'navigation_path.dart';
import 'reminder_platform.dart';
import 'reminder_schedule.dart';

class ReminderSettingsPage extends StatefulWidget {
  const ReminderSettingsPage({
    super.key,
    required this.store,
    this.platform = const NativeReminderPlatform(),
    this.now = DateTime.now,
  });
  final ReminderRulesStore store;
  final ReminderPlatform platform;
  final DateTime Function() now;
  @override
  State<ReminderSettingsPage> createState() => _ReminderSettingsPageState();
}

class _ReminderSettingsPageState extends State<ReminderSettingsPage> {
  static const _tones = {
    'device': 'Device notification tone',
    'soft-chime': 'Soft chime',
    'soft-bell': 'Soft bell',
  };
  bool _busy = true;
  bool _blocked = false;
  bool _affirmations = false,
      _morning = false,
      _reality = false,
      _dream = false;
  bool _random = false;
  int _checks = 4;
  TimeOfDay _affirmationTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _morningTime = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay _windowStart = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _windowEnd = const TimeOfDay(hour: 21, minute: 0);
  DateTime? _dreamAt;
  String _tone = 'soft-chime';
  String? _status;
  ReminderCapabilities? _capabilities;

  @override
  void initState() {
    super.initState();
    _load();
  }

  TimeOfDay _clock(int minute) =>
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  int _minute(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _load() async {
    try {
      final rules = await widget.store.load();
      if (!mounted) return;
      setState(() {
        for (final rule in rules) {
          switch (rule.action) {
            case ReminderAction.affirmations:
              _affirmations = rule.enabled;
              _affirmationTime = _clock(rule.clock!.minuteOfDay);
            case ReminderAction.morning:
              _morning = rule.enabled;
              _morningTime = _clock(rule.clock!.minuteOfDay);
            case ReminderAction.reality:
              _reality = rule.enabled;
              _random = rule.cadence == ReminderCadence.random;
              _checks = rule.checksPerDay ?? _checks;
              _windowStart = _clock(rule.window!.startMinute);
              _windowEnd = _clock(rule.window!.endMinute % 1440);
            case ReminderAction.dream:
              _dreamAt = rule.onceAt;
              _dream = rule.enabled && rule.onceAt!.isAfter(widget.now());
              _tone = rule.toneId ?? _tone;
          }
        }
      });
      final capabilities = await widget.platform.status();
      if (mounted) setState(() => _capabilities = capabilities);
    } catch (_) {
      if (mounted) {
        setState(() {
          _blocked = true;
          _status = 'Could not open reminder settings. Nothing was changed.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _editable => !_busy && !_blocked;

  ReminderRule _daily(ReminderAction action, bool enabled, TimeOfDay time) =>
      ReminderRule.daily(
        id: action.name,
        action: action,
        clock: ReminderClock(time.hour, time.minute),
        enabled: enabled,
      );

  List<ReminderRule> _rules(DateTime now) {
    final end = _minute(_windowEnd) == 0 ? 1440 : _minute(_windowEnd);
    final start = _minute(_windowStart);
    // Disabling reminders must still work after an invalid draft window.
    final window = !_reality && end - start < ReminderWindow.minimumGapMinutes
        ? ReminderWindow.fromMinutes(9 * 60, 21 * 60)
        : ReminderWindow.fromMinutes(start, end);
    if (_dream &&
        (_dreamAt == null ||
            !_dreamAt!.isAfter(now) ||
            _dreamAt!.isAfter(
              now.add(const Duration(days: dreamScheduleDays)),
            ))) {
      throw const FormatException(
        'Choose a future dream reminder within 30 days.',
      );
    }
    return [
      _daily(ReminderAction.affirmations, _affirmations, _affirmationTime),
      _daily(ReminderAction.morning, _morning, _morningTime),
      if (_random)
        ReminderRule.random(
          id: 'reality',
          window: window,
          enabled: _reality,
          checksPerDay: !_reality && _checks > window.length ~/ 15
              ? window.length ~/ 15
              : _checks,
        )
      else
        ReminderRule.hourly(id: 'reality', window: window, enabled: _reality),
      if (_dreamAt != null)
        ReminderRule.once(
          id: 'dream',
          at: _dreamAt!,
          toneId: _tone,
          enabled: _dream,
        ),
    ];
  }

  Future<void> _save() async {
    if (!_editable) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final now = widget.now();
      final rules = _rules(now);
      final events = buildReminderQueue(rules, now);
      final old = await widget.store.load();
      final initial = await widget.platform.status();
      if (!initial.supported) {
        throw const FormatException(
          'Notifications aren’t supported on this build.',
        );
      }
      if (events.isNotEmpty &&
          !initial.notificationsEnabled &&
          !await widget.platform.requestNotifications()) {
        throw const FormatException(
          'Notifications weren’t enabled. Your previous settings are unchanged.',
        );
      }
      await widget.store.save(rules);
      ReminderReceipt? receipt;
      try {
        if (events.isEmpty) {
          await widget.platform.cancelAll();
        } else {
          receipt = await widget.platform.replaceSchedule(events, rules: rules);
        }
      } catch (_) {
        await widget.store.save(old);
        rethrow;
      }
      final capabilities = await widget.platform.status();
      if (mounted) {
        setState(() {
          _capabilities = capabilities;
          _status = events.isEmpty
              ? 'Reminders are off.'
              : (receipt?.inexactFallback ?? 0) > 0
              ? 'Saved. The dream tone may be delayed unless you allow precise alarms in Android settings.'
              : 'Reminders saved.';
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'Could not schedule reminders. Check notification settings and try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _time(TimeOfDay initial, ValueChanged<TimeOfDay> setter) async {
    final value = await showTimePicker(context: context, initialTime: initial);
    if (mounted && value != null) setState(() => setter(value));
  }

  String _formatDate(DateTime value) {
    final l10n = MaterialLocalizations.of(context);
    return '${l10n.formatMediumDate(value)}, ${TimeOfDay.fromDateTime(value).format(context)}';
  }

  Future<void> _exactAlarmSettings() async {
    try {
      await widget.platform.requestExactAlarms();
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Could not open Android alarm settings.');
      }
    }
  }

  Future<void> _dreamDate() async {
    final now = widget.now();
    final latest = now.add(const Duration(days: dreamScheduleDays));
    final existing = _dreamAt;
    final suggested =
        existing != null && existing.isAfter(now) && existing.isBefore(latest)
        ? existing
        : now.add(const Duration(hours: 4));
    final day = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: latest,
      initialDate: suggested,
    );
    if (!mounted || day == null) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(suggested),
    );
    if (!mounted || picked == null) return;
    final instant = DateTime(
      day.year,
      day.month,
      day.day,
      picked.hour,
      picked.minute,
    );
    setState(() {
      if (instant.hour != picked.hour || instant.minute != picked.minute) {
        _status = 'That local time is skipped by a clock change. Choose another time.';
      } else {
        _dreamAt = instant;
        _status = null;
      }
    });
  }

  Widget _localTime(
    String label,
    TimeOfDay value,
    ValueChanged<TimeOfDay> callback,
  ) => OutlinedButton(
    onPressed: _editable ? () => _time(value, callback) : null,
    child: Text('$label: ${value.format(context)}'),
  );

  Widget _toggle(String title, bool value, ValueChanged<bool> setter) =>
      SwitchListTile(
        title: Text(title),
        value: value,
        contentPadding: EdgeInsets.zero,
        onChanged: _editable
            ? (checked) => setState(() => setter(checked))
            : null,
      );

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    final available = _capabilities?.supported == true;
    return Scaffold(
      appBar: AppBar(
        leading: const NamedPageBack('Back to previous page'),
        title: const Text('Practice reminders'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const NavigationPath(['Settings', 'Practice reminders']),
            const Text(
              'All reminders are optional. They stay on this device and don’t show your personal text on the lock screen.',
            ),
            if (_busy)
              const LinearProgressIndicator(
                semanticsLabel: 'Checking reminders',
              ),
            if (!_busy && !available && !_blocked)
              const Text(
                'Reminder delivery is currently available on Android.',
              ),
            if (available) ...[
              const SizedBox(height: 12),
              _toggle(
                'Daily affirmation reminder',
                _affirmations,
                (v) => _affirmations = v,
              ),
              if (_affirmations)
                _localTime(
                  'Affirmations time',
                  _affirmationTime,
                  (v) => _affirmationTime = v,
                ),
              _toggle(
                'Daily My Morning reminder',
                _morning,
                (v) => _morning = v,
              ),
              if (_morning)
                _localTime(
                  'My Morning time',
                  _morningTime,
                  (v) => _morningTime = v,
                ),
              const SizedBox(height: 20),
              Text('Reality checks', style: style),
              _toggle('Reality check reminders', _reality, (v) => _reality = v),
              if (_reality) ...[
                DropdownButtonFormField<bool>(
                  initialValue: _random,
                  decoration: const InputDecoration(labelText: 'How often'),
                  items: const [
                    DropdownMenuItem(value: false, child: Text('Hourly')),
                    DropdownMenuItem(value: true, child: Text('Random times')),
                  ],
                  onChanged: _editable
                      ? (value) => setState(() => _random = value ?? false)
                      : null,
                ),
                _localTime(
                  'Start of check window',
                  _windowStart,
                  (v) => _windowStart = v,
                ),
                _localTime(
                  'End of check window',
                  _windowEnd,
                  (v) => _windowEnd = v,
                ),
                if (_random)
                  DropdownButtonFormField<int>(
                    initialValue: _checks,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Random checks per day',
                    ),
                    items: [
                      for (var i = 1; i <= 12; i++)
                        DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: _editable
                        ? (value) => setState(() => _checks = value ?? _checks)
                        : null,
                  ),
                const Text(
                  'No reality checks outside the selected daytime window.',
                ),
              ],
              const SizedBox(height: 20),
              Text('Dream reminder', style: style),
              _toggle('One-time dream tone', _dream, (v) => _dream = v),
              if (_dream) ...[
                const Text(
                  'Plays one short tone, with no looping or dismissal needed. Your phone’s volume, notification, and Do Not Disturb settings still apply.',
                ),
                OutlinedButton(
                  onPressed: _editable ? _dreamDate : null,
                  child: Text(
                    _dreamAt == null
                        ? 'Choose date and time'
                        : _formatDate(_dreamAt!),
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _tone,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Dream tone'),
                  items: [
                    for (final tone in _tones.entries)
                      DropdownMenuItem(
                        value: tone.key,
                        child: Text(tone.value),
                      ),
                  ],
                  onChanged: _editable
                      ? (value) => setState(() => _tone = value ?? _tone)
                      : null,
                ),
                if (_capabilities?.exactAlarmAllowed == false)
                  TextButton(
                    onPressed: _editable ? _exactAlarmSettings : null,
                    child: const Text('Android precise alarm settings'),
                  ),
              ],
              const SizedBox(height: 24),
              Text(
                _capabilities?.recurrenceSupported == true
                    ? 'Android may deliver ordinary reminders late.'
                    : 'Daily reminders and reality checks are scheduled up to 18 days ahead. Opening OCF refreshes them. Android may deliver ordinary reminders late.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _editable ? _save : null,
                child: const Text('Save reminders'),
              ),
            ],
            if (_status case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(liveRegion: true, child: Text(message)),
              ),
          ],
        ),
      ),
    );
  }
}
