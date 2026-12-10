// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'navigation_path.dart';
import 'custom_reality_check.dart';
import 'custom_reality_editor.dart';
import 'reminder_platform.dart';
import 'reminder_schedule.dart';
import 'listening_help.dart';

class ReminderSettingsPage extends StatefulWidget {
  const ReminderSettingsPage({
    super.key,
    required this.store,
    this.platform = const NativeReminderPlatform(),
    this.now = DateTime.now,
    this.realityOnly = false,
  });
  final ReminderRulesStore store;
  final ReminderPlatform platform;
  final DateTime Function() now;
  final bool realityOnly;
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
  bool _bedtime = false;
  TimeOfDay _bedtimeStart = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay _bedtimeEnd = const TimeOfDay(hour: 7, minute: 0);
  int _bedtimeInterval = 60, _bedtimeCap = 2;
  String _bedtimeTone = 'soft-chime';
  RealityCheckType _bedtimeCheck = RealityCheckType.standard;
  bool _random = false;
  List<String> _realityChecks = [RealityCheckType.standard.name];
  List<CustomRealityCheck> _customChecks = [];
  RealityDelivery _realityDelivery = RealityDelivery.together;
  RealitySelection get _selection => RealitySelection.withCustom(
    _realityChecks,
    _realityDelivery,
    catalog: _customChecks,
  );
  String? _realityTone;
  int _checks = 4;
  TimeOfDay _affirmationTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _morningTime = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay _windowStart = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _windowEnd = const TimeOfDay(hour: 21, minute: 0);
  DateTime? _dreamAt;
  String _tone = 'soft-chime';
  int _previewRequest = 0;
  String? _tonePreviewStatus;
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
              _realityChecks = [...?rule.realitySelection?.ids];
              _customChecks = [...?rule.realitySelection?.custom.values];
              if (_realityChecks.isEmpty)
                _realityChecks.add(rule.realityType.name);
              _realityDelivery =
                  rule.realitySelection?.delivery ?? RealityDelivery.together;
              _realityTone = rule.toneId;
              _random = rule.cadence == ReminderCadence.random;
              _checks = rule.checksPerDay ?? _checks;
              _windowStart = _clock(rule.window!.startMinute);
              _windowEnd = _clock(rule.window!.endMinute % 1440);
            case ReminderAction.bedtime:
              final window = rule.bedtimeWindow!;
              _bedtime = rule.enabled;
              _bedtimeStart = _clock(window.start);
              _bedtimeEnd = _clock(window.end);
              _bedtimeInterval = window.interval;
              _bedtimeCap = window.maxCues;
              _bedtimeTone = rule.toneId!;
              _bedtimeCheck = rule.realityType;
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

  List<ReminderRule> _rules(DateTime now, List<ReminderRule> previous) {
    final end = _minute(_windowEnd) == 0 ? 1440 : _minute(_windowEnd);
    final start = _minute(_windowStart);
    // Disabling reminders must still work after an invalid draft window.
    final window = !_reality && end - start < ReminderWindow.minimumGapMinutes
        ? ReminderWindow.fromMinutes(9 * 60, 21 * 60)
        : ReminderWindow.fromMinutes(start, end);
    final reality = _random
        ? ReminderRule.random(
            id: 'reality',
            window: window,
            enabled: _reality,
            checksPerDay: !_reality && _checks > window.length ~/ 15
                ? window.length ~/ 15
                : _checks,
            realitySelection: _selection,
            toneId: _realityTone,
          )
        : ReminderRule.hourly(
            id: 'reality',
            window: window,
            enabled: _reality,
            realitySelection: _selection,
            toneId: _realityTone,
          );
    final bedtime = _buildBedtime();
    if (widget.realityOnly) {
      return [
        ...previous.where(
          (rule) =>
              rule.action != ReminderAction.reality &&
              rule.action != ReminderAction.bedtime,
        ),
        if (bedtime != null) bedtime,
        reality,
      ];
    }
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
      reality,
      if (bedtime != null) bedtime,
      if (_dreamAt != null)
        ReminderRule.once(
          id: 'dream',
          at: _dreamAt!,
          toneId: _tone,
          enabled: _dream,
        ),
    ];
  }

  ReminderRule? _buildBedtime() {
    if (!_bedtime) return null;
    return ReminderRule.bedtime(
      window: BedtimeWindow(
        start: _minute(_bedtimeStart),
        end: _minute(_bedtimeEnd),
        interval: _bedtimeInterval,
        maxCues: _bedtimeCap,
      ),
      toneId: _bedtimeTone,
      realityType: _bedtimeCheck,
      enabled: true,
    );
  }

  Future<void> _save() async {
    if (!_editable) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final now = widget.now();
      final old = await widget.store.load();
      final rules = _rules(now, old);
      final events = buildReminderQueue(rules, now);
      final hasAlerts = events.isNotEmpty || hasBedtimeSchedule(rules);
      final initial = await widget.platform.status();
      if (!initial.supported) {
        throw const FormatException(
          'Notifications aren’t supported on this build.',
        );
      }
      if (!initial.notificationsEnabled &&
          hasBedtimeSchedule(old) &&
          !_bedtime &&
          widget.platform is NativeReminderPlatform) {
        // Opt-out must not ask for permission or change other saved rules.
        await (widget.platform as NativeReminderPlatform).cancelBedtime();
        await widget.store.save(
          old.where((rule) => rule.action != ReminderAction.bedtime).toList(),
        );
        if (mounted) {
          setState(
            () => _status = 'Bedtime cues are off. Other changes need notification permission to save.',
          );
        }
        return;
      }
      if (hasAlerts &&
          !initial.notificationsEnabled &&
          !await widget.platform.requestNotifications()) {
        throw const FormatException(
          'Notifications weren’t enabled. Your previous settings are unchanged.',
        );
      }
      await widget.store.save(rules);
      ReminderReceipt? receipt;
      try {
        if (!hasAlerts) {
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
          _status = !hasAlerts
              ? (widget.realityOnly
                    ? 'Reality check saved. Reminders are off.'
                    : 'Reminders are off.')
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

  Future<void> _chooseRealityChecks() async {
    final selected = _realityChecks.toSet();
    final custom = [..._customChecks];
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Reality checks in reminders'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choose at least one. A notification can show all selected checks or shuffle a smaller mix.',
              ),
              for (final type in RealityCheckType.values)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(type.label),
                  value: selected.contains(type.name),
                  onChanged: (value) => update(() {
                    if (value == true) {
                      selected.add(type.name);
                    } else {
                      selected.remove(type.name);
                    }
                  }),
                ),
              for (final check in custom)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(check.title),
                        subtitle: Text(check.prompt),
                        controlAffinity: ListTileControlAffinity.leading,
                        value: selected.contains(check.id),
                        onChanged: (value) => update(() {
                          if (value == true) {
                            selected.add(check.id);
                          } else {
                            selected.remove(check.id);
                          }
                        }),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Manage ${check.title}',
                      onSelected: (choice) async {
                        if (choice == 'edit') {
                          final edited = await editCustomRealityCheck(
                            context,
                            existing: check,
                          );
                          if (edited == null || !context.mounted) return;
                          update(() => custom[custom.indexOf(check)] = edited);
                        } else {
                          update(() {
                            custom.remove(check);
                            selected.remove(check.id);
                            if (selected.isEmpty)
                              selected.add(RealityCheckType.standard.name);
                          });
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'remove', child: Text('Remove')),
                      ],
                    ),
                  ],
                ),
              TextButton.icon(
                onPressed: custom.length >= CustomRealityCheck.maxCount
                    ? null
                    : () async {
                        final check = await editCustomRealityCheck(context);
                        if (check == null || !context.mounted) return;
                        update(() {
                          custom.add(check);
                          selected.add(check.id);
                        });
                      },
                icon: const Icon(Icons.add),
                label: const Text('Add custom check'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(selected.toList()),
              child: const Text('Use selected checks'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _realityChecks = result;
      _customChecks = custom;
      if (result.length < (_realityDelivery.shuffledCount ?? 1)) {
        _realityDelivery = RealityDelivery.together;
      }
    });
  }

  Future<void> _previewBedtimeTone(String tone) async {
    final request = ++_previewRequest;
    setState(() {
      _bedtimeTone = tone;
      _tonePreviewStatus = 'Previewing ${_tones[tone]}…';
    });
    String? status;
    try {
      final outcome = await widget.platform.previewGentleTone(tone);
      status = switch (outcome) {
        TonePreviewResult.played => null,
        TonePreviewResult.mediaMuted =>
          'Media volume is muted. Turn it up and try Preview tone again.',
        TonePreviewResult.interrupted => null,
      };
    } catch (_) {
      status =
          'Could not play that sample. Check your audio output and try again.';
    }
    if (mounted && request == _previewRequest) {
      setState(() => _tonePreviewStatus = status);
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
        title: Text(
          widget.realityOnly ? 'Reality check reminders' : 'Practice reminders',
        ),
        actions: [
          AppHelpButton(
            widget.realityOnly ? AppHelpTopic.reality : AppHelpTopic.reminders,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            NavigationPath(
              widget.realityOnly
                  ? const ['Reality check', 'Reminders']
                  : const ['Settings', 'Practice reminders'],
            ),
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
              if (!widget.realityOnly) ...[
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
              ],
              Text('Reality checks', style: style),
              if (widget.realityOnly)
                const Text(
                  'Choose a check you can do safely where you are. Your reminders use its instruction.',
                ),
              OutlinedButton(
                onPressed: _editable ? _chooseRealityChecks : null,
                child: const Text('Choose reality checks'),
              ),
              Text(_realityChecks.map(_selection.label).join(' • ')),
              if (_realityChecks.length > 1)
                DropdownButtonFormField<RealityDelivery>(
                  key: ValueKey(_realityChecks.length),
                  initialValue: _realityDelivery,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Checks per notification',
                  ),
                  items: [
                    for (final (delivery, label) in [
                      (RealityDelivery.together, 'All selected checks'),
                      (RealityDelivery.shuffleTwo, 'Shuffle 2 checks'),
                      if (_realityChecks.length >= 3)
                        (RealityDelivery.shuffleThree, 'Shuffle 3 checks'),
                    ])
                      DropdownMenuItem(value: delivery, child: Text(label)),
                  ],
                  onChanged: _editable
                      ? (value) => setState(
                          () => _realityDelivery =
                              value ?? RealityDelivery.together,
                        )
                      : null,
                ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.notifications_none),
                  title: Text(
                    _realityDelivery == RealityDelivery.together
                        ? 'Notification preview'
                        : 'Notification preview (example mix)',
                  ),
                  subtitle: Text(
                    _selection.expandedPreview(
                      _realityChecks
                          .take(
                            _realityDelivery.shuffledCount ??
                                _realityChecks.length,
                          )
                          .toList(),
                    ),
                  ),
                ),
              ),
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
              Text('Bedtime cues', style: style),
              _toggle('Enable bedtime cues', _bedtime, (v) => _bedtime = v),
              const Text(
                'Optional short tones in a clock window you choose. OCF does not detect sleep. Android may delay or skip a cue; notification volume and Do Not Disturb still apply.',
              ),
              DropdownButtonFormField<String>(
                key: const ValueKey('bedtime-tone'),
                initialValue: _bedtimeTone,
                decoration: const InputDecoration(labelText: 'Bedtime tone'),
                items: [
                  for (final id in ['soft-chime', 'soft-bell'])
                    DropdownMenuItem(value: id, child: Text(_tones[id]!)),
                ],
                onChanged: _editable && available
                    ? (value) {
                        if (value != null) _previewBedtimeTone(value);
                      }
                    : null,
              ),
              if (available)
                OutlinedButton(
                  onPressed: _editable
                      ? () => _previewBedtimeTone(_bedtimeTone)
                      : null,
                  child: const Text('Preview tone'),
                ),
              const Text(
                'Samples use your media volume and current audio output. Scheduled cues use Android notification settings.',
              ),
              if (_tonePreviewStatus case final notice?)
                Semantics(liveRegion: true, child: Text(notice)),
              if (_bedtime) ...[
                _localTime(
                  'Bedtime window start',
                  _bedtimeStart,
                  (v) => _bedtimeStart = v,
                ),
                _localTime(
                  'Bedtime window end',
                  _bedtimeEnd,
                  (v) => _bedtimeEnd = v,
                ),
                DropdownButtonFormField<int>(
                  initialValue: _bedtimeInterval,
                  decoration: const InputDecoration(labelText: 'Interval'),
                  items: [
                    for (final minutes in [30, 45, 60, 90, 120, 180])
                      DropdownMenuItem(
                        value: minutes,
                        child: Text('$minutes minutes'),
                      ),
                  ],
                  onChanged: _editable
                      ? (v) => setState(
                          () => _bedtimeInterval = v ?? _bedtimeInterval,
                        )
                      : null,
                ),
                DropdownButtonFormField<int>(
                  initialValue: _bedtimeCap,
                  decoration: const InputDecoration(
                    labelText: 'Maximum cues per night',
                  ),
                  items: [
                    for (var count = 1; count <= 4; count++)
                      DropdownMenuItem(value: count, child: Text('$count')),
                  ],
                  onChanged: _editable
                      ? (v) => setState(() => _bedtimeCap = v ?? _bedtimeCap)
                      : null,
                ),
                DropdownButtonFormField<RealityCheckType>(
                  initialValue: _bedtimeCheck,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Pair with a check (optional)',
                  ),
                  items: [
                    for (final check in RealityCheckType.values)
                      DropdownMenuItem(
                        value: check,
                        child: Text(
                          check == RealityCheckType.standard
                              ? 'No preference'
                              : check.label,
                        ),
                      ),
                  ],
                  onChanged: _editable
                      ? (v) =>
                            setState(() => _bedtimeCheck = v ?? _bedtimeCheck)
                      : null,
                ),
                if (_bedtimeCheck != RealityCheckType.standard)
                  Text(_bedtimeCheck.instruction),
                const Text(
                  'The first cue is planned one interval after the window opens. The end time is quiet.',
                ),
              ],
              if (!widget.realityOnly) ...[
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
