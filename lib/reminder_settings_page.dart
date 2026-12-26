// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'navigation_path.dart';
import 'audio_source_chooser.dart';
import 'media.dart';
import 'custom_reality_check.dart';
import 'custom_reality_editor.dart';
import 'reminder_backup_restore.dart';
import 'reminder_backup_review_copy.dart';
import 'reminder_platform.dart';
import 'reminder_schedule.dart';
import 'listening_help.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'l10n/reality_check_strings.dart';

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
  PendingReminderRestore? _pendingRestore;

  static const _toneIds = ['device', 'soft-chime', 'soft-bell'];
  String _toneLabel(AppLocalizations strings, String id) => switch (id) {
    'soft-chime' => strings.reminderChime,
    'soft-bell' => strings.reminderBell,
    _ when isCustomBedtimeSound(id) => strings.reminderCustomSound,
    _ => strings.reminderDeviceTone,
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
  String? _customSound;
  String? _savedSound;
  final _pendingRemovals = <String>{};
  bool _choosingSound = false;
  bool _fileSourceBusy = false;
  List<LocalAudio> _bedtimeLibrarySounds = const [];
  AudioSourceKind _customToneSource = AudioSourceKind.file;
  BedtimeLibrarySoundPlatform? get _libraryTonePlatform {
    final bridge = widget.platform;
    return _delivery == NativeReminderDelivery.android &&
            bridge is BedtimeLibrarySoundPlatform
        ? bridge as BedtimeLibrarySoundPlatform
        : null;
  }

  bool get _sharedToneChooser =>
      _libraryTonePlatform != null || _apple || _linux;

  BedtimeSoundPlatform? get _soundPlatform {
    final bridge = widget.platform;
    return !_nativeDesktop && bridge is BedtimeSoundPlatform
        ? bridge as BedtimeSoundPlatform
        : null;
  }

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
  String Function(AppLocalizations)? _tonePreviewStatus;
  String Function(AppLocalizations)? _status;
  ReminderCapabilities? _capabilities;
  bool? _linuxDeliveryReady;

  @override
  void initState() {
    super.initState();
    _load();
  }

  TimeOfDay _clock(int minute) =>
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  int _minute(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _load() async {
    final store = widget.store;
    if (!widget.realityOnly &&
        widget.platform is NativeReminderPlatform &&
        store is LocalReminderRules) {
      try {
        _pendingRestore = await PendingReminderRestore.load(store.root);
      } catch (_) {
        _pendingRestore = null;
      }
    }
    try {
      final rules = await widget.store.load();
      String? saved;
      for (final rule in rules) {
        if (rule.action == ReminderAction.bedtime &&
            isCustomBedtimeSound(rule.toneId)) {
          saved = rule.toneId;
        }
      }
      final available =
          saved != null &&
          (await _soundPlatform?.bedtimeSoundAvailable(saved) ?? false);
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
              _savedSound = saved;
              _customSound = available ? saved : null;
              _bedtimeTone = saved == null
                  ? rule.toneId!
                  : available
                  ? saved
                  : 'soft-chime';
              if (saved != null && !available) {
                _bedtime = false;
                _tonePreviewStatus = (l10n) => l10n.reminderCustomMissing;
              }
              _bedtimeCheck = rule.realityType;
            case ReminderAction.dream:
              _dreamAt = rule.onceAt;
              _dream = rule.enabled && rule.onceAt!.isAfter(widget.now());
              _tone = rule.toneId ?? _tone;
          }
        }
      });
      final capabilities = await widget.platform.status();
      final linuxReady = _linux
          ? await (widget.platform as NativeReminderPlatform)
                .linuxDeliveryAvailable()
          : null;
      List<LocalAudio> librarySounds = const [];
      try {
        librarySounds =
            await _libraryTonePlatform?.bedtimeLibrarySounds() ?? const [];
      } catch (_) {
        // Library discovery failure cannot block preset or direct-file choices.
      }
      if (mounted)
        setState(() {
          _capabilities = capabilities;
          _linuxDeliveryReady = linuxReady;
          _bedtimeLibrarySounds = librarySounds;
        });
    } catch (_) {
      if (mounted) {
        setState(() {
          _blocked = true;
          _status = (l10n) => l10n.reminderOpenFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  NativeReminderDelivery? get _delivery => switch (widget.platform) {
    final NativeReminderPlatform platform => platform.delivery,
    _ => null,
  };
  bool get _apple => _delivery == NativeReminderDelivery.apple;
  bool get _linux => _delivery == NativeReminderDelivery.linux;
  bool get _windows => _delivery == NativeReminderDelivery.windows;
  bool get _nativeDesktop => _apple || _linux || _windows;

  bool get _editable => !_busy && !_blocked && !_choosingSound;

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
      throw const ReminderValidationFailure(
        ReminderValidationCode.dreamFuture,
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
    if (!_bedtime && !isCustomBedtimeSound(_bedtimeTone)) return null;
    late BedtimeWindow window;
    try {
      window = BedtimeWindow(
        start: _minute(_bedtimeStart),
        end: _minute(_bedtimeEnd),
        interval: _bedtimeInterval,
        maxCues: _bedtimeCap,
      );
    } on ReminderValidationFailure {
      if (_bedtime) rethrow;
      window = BedtimeWindow(
        start: 23 * 60,
        end: 7 * 60,
        interval: 60,
        maxCues: 2,
      );
    }
    return ReminderRule.bedtime(
      window: window,
      toneId: _bedtimeTone,
      realityType: _bedtimeCheck,
      enabled: _bedtime,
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
      if (_linux) {
        final ready = await (widget.platform as NativeReminderPlatform)
            .linuxDeliveryAvailable();
        if (mounted) setState(() => _linuxDeliveryReady = ready);
      }
      if (!initial.supported) {
        throw const ReminderValidationFailure(
          ReminderValidationCode.unsupported,
          'Notifications aren’t supported on this build.',
        );
      }
      if (!initial.notificationsEnabled &&
          (!_linux || hasAlerts) &&
          hasBedtimeSchedule(old) &&
          !_bedtime &&
          widget.platform is NativeReminderPlatform) {
        // Opt-out must not ask for permission or change other saved rules.
        await (widget.platform as NativeReminderPlatform).cancelBedtime();
        await widget.store.save([
          ...old.where((rule) => rule.action != ReminderAction.bedtime),
          if (_buildBedtime() case final disabled?) disabled,
        ]);
        await _cleanupSavedClip(_buildBedtime()?.toneId);
        if (mounted) {
          setState(() => _status = (l10n) => l10n.reminderBedtimeOff);
        }
        return;
      }
      if (hasAlerts &&
          !initial.notificationsEnabled &&
          !await widget.platform.requestNotifications()) {
        throw const ReminderValidationFailure(
          ReminderValidationCode.denied,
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
      await _cleanupSavedClip(
        rules
            .where((rule) => rule.action == ReminderAction.bedtime)
            .firstOrNull
            ?.toneId,
      );
      final capabilities = await widget.platform.status();
      if (mounted) {
        setState(() {
          _capabilities = capabilities;
          _status = (l10n) => !hasAlerts
              ? (widget.realityOnly
                    ? l10n.reminderRealityOff
                    : l10n.reminderOff)
              : (receipt?.inexactFallback ?? 0) > 0
              ? l10n.reminderInexact
              : l10n.reminderSaved;
        });
      }
    } on ReminderValidationFailure catch (error) {
      if (mounted)
        setState(
          () => _status = (l10n) => switch (error.code) {
            ReminderValidationCode.unsupported => l10n.reminderUnsupported,
            ReminderValidationCode.denied => l10n.reminderDenied,
            ReminderValidationCode.dreamFuture => l10n.reminderDreamFuture,
            ReminderValidationCode.shortWindow => l10n.reminderShortWindow,
            ReminderValidationCode.randomFit => l10n.reminderRandomFit,
            ReminderValidationCode.windowAndCap => l10n.reminderWindowAndCap,
          },
        );
    } on FormatException {
      if (mounted)
        setState(() => _status = (l10n) => l10n.reminderInvalidDraft);
    } catch (_) {
      if (mounted) setState(() => _status = (l10n) => l10n.reminderSaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewImportedReminders({bool discard = false}) async {
    final pending = _pendingRestore;
    final platform = widget.platform;
    final store = widget.store;
    if (!_editable ||
        pending == null ||
        platform is! NativeReminderPlatform ||
        store is! LocalReminderRules) {
      return;
    }
    final l10n = ocfStrings(context);
    String label(ReminderAction action) => switch (action) {
      ReminderAction.affirmations => l10n.reminderAffirmation,
      ReminderAction.morning => l10n.reminderMorning,
      ReminderAction.reality => l10n.reminderReality,
      ReminderAction.dream => l10n.reminderDream,
      ReminderAction.bedtime => l10n.reminderBedtime,
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        scrollable: true,
        title: Text(
          discard ? l10n.reminderBackupDiscard : l10n.reminderBackupReview,
        ),
        content: discard
            ? Text(l10n.reminderBackupDiscardHelp)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.reminderBackupReviewHelp),
                  if (_linux) ...[
                    Text(l10n.reminderLinuxOptIn),
                    if (_linuxDeliveryReady == false)
                      Semantics(
                        liveRegion: true,
                        child: Text(l10n.reminderLinuxSessionUnavailable),
                      ),
                  ],
                  for (final rule in pending.payload.rules)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(label(rule.action)),
                      subtitle: Text(
                        reminderRestoreReviewStatus(
                          l10n,
                          rule,
                          now: widget.now(),
                          formatDateTime: (local) {
                            final material = MaterialLocalizations.of(context);
                            final time = material.formatTimeOfDay(
                              TimeOfDay.fromDateTime(local),
                              alwaysUse24HourFormat:
                                  MediaQuery.alwaysUse24HourFormatOf(context),
                            );
                            return '${material.formatFullDate(local)}, $time';
                          },
                        ),
                      ),
                    ),
                  if (pending.payload.customToneId != null)
                    Text(
                      _windows
                          ? l10n.reminderWindowsCustomUnsupported
                          : _linux
                          ? l10n.reminderLinuxCustomUnsupported
                          : _apple
                          ? l10n.reminderAppleCustomUnsupported
                          : l10n.reminderBackupSoundIncluded,
                    ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.reminderCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              discard ? l10n.reminderBackupDiscard : l10n.reminderBackupApply,
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || !_editable) return;
    if (_nativeDesktop && !discard && pending.payload.customToneId != null) {
      setState(
        () => _status = (copy) => _windows
            ? copy.reminderWindowsCustomUnsupported
            : _linux
            ? copy.reminderLinuxCustomUnsupported
            : copy.reminderAppleCustomUnsupported,
      );
      return;
    }
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      ReminderReceipt? receipt;
      if (discard) {
        await pending.discard(store.root);
      } else {
        receipt = await pending.apply(
          store: store,
          platform: platform,
          now: widget.now,
          soundAvailable: platform.bedtimeSoundAvailable,
          stageSound: platform.stageBedtimeSoundFromBackup,
          discardSound: platform.discardBedtimeSound,
        );
      }
      if (!mounted) return;
      await _load();
      if (mounted && !discard) {
        setState(() {
          _status = (copy) => (receipt?.inexactFallback ?? 0) > 0
              ? copy.reminderInexact
              : copy.reminderBackupApplied;
        });
      }
    } on ReminderValidationFailure catch (error) {
      if (mounted)
        setState(() {
          _status = error.code == ReminderValidationCode.denied
              ? (copy) => copy.reminderDenied
              : (copy) => copy.reminderBackupFailed;
        });
    } catch (_) {
      if (mounted) {
        setState(() => _status = (copy) => copy.reminderBackupFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseRealityChecks() async {
    final l10n = ocfStrings(context);
    final selected = _realityChecks.toSet();
    final custom = [..._customChecks];
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(l10n.reminderCheckDialog),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.reminderCheckDialogHelp),
              for (final type in RealityCheckType.values)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(realityCheckCopy(l10n, type).label),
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
                      tooltip: l10n.reminderManageCheck(check.title),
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
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text(l10n.reminderEditCheck),
                        ),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text(l10n.reminderRemoveCheck),
                        ),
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
                label: Text(l10n.reminderAddCheck),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.reminderCancel),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(selected.toList()),
              child: Text(l10n.reminderUseChecks),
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

  Future<void> _cleanupSavedClip(String? saved) async {
    final candidates = {
      ..._pendingRemovals,
      if (isCustomBedtimeSound(saved) && _savedSound != saved)
        if (_savedSound case final previous?) previous,
    };
    for (final id in candidates) {
      if (id == saved || id == _customSound) continue;
      try {
        await _soundPlatform?.discardBedtimeSound(id);
        _pendingRemovals.remove(id);
      } catch (_) {
        // The settings are committed. Retry cleanup on a later Save.
        _pendingRemovals.add(id);
      }
    }
    if (saved != null) _pendingRemovals.remove(saved);
    _savedSound = isCustomBedtimeSound(saved) ? saved : null;
  }

  Future<void> _acceptBedtimeDraft(String chosen, AudioSourceKind kind) async {
    if (!mounted) return;
    setState(() {
      if (_customSound case final previous?) {
        if (previous != chosen) _pendingRemovals.add(previous);
      }
      _customSound = chosen;
      _customToneSource = kind;
      _pendingRemovals.remove(chosen);
    });
    await _previewBedtimeTone(chosen);
  }

  Future<AudioSourceChoice<String>?> _chooseBedtimeFile(
    AppLocalizations copy,
  ) async {
    final bridge = _soundPlatform;
    if (!_editable || bridge == null) return null;
    setState(() {
      _choosingSound = true;
      _fileSourceBusy = true;
    });
    try {
      final chosen = await bridge.pickBedtimeSound(_savedSound);
      return chosen == null
          ? null
          : AudioSourceChoice(
              chosen,
              copy.reminderCustomSound,
              AudioSourceKind.file,
            );
    } finally {
      if (mounted)
        setState(() {
          _choosingSound = false;
          _fileSourceBusy = false;
        });
    }
  }

  Future<void> _selectBedtimeSource(AudioSourceChoice<String>? choice) async {
    if (choice == null || !_editable) return;
    if (choice.kind == AudioSourceKind.preset) {
      if (_customSound != null) _removeBedtimeSound();
      await _previewBedtimeTone(choice.value);
      return;
    }
    final bridge = _soundPlatform;
    final saved = _savedSound;
    setState(() => _choosingSound = true);
    try {
      final chosen = choice.kind == AudioSourceKind.library
          ? await _libraryTonePlatform!.stageBedtimeLibrarySound(
              choice.value,
              _savedSound,
            )
          : choice.value;
      if (!mounted) {
        if (chosen != saved) await bridge?.discardBedtimeSound(chosen);
        return;
      }
      await _acceptBedtimeDraft(chosen, choice.kind);
    } catch (_) {
      if (mounted)
        setState(
          () => _tonePreviewStatus = (copy) => copy.reminderCustomFailed,
        );
    } finally {
      if (mounted) setState(() => _choosingSound = false);
    }
  }

  Future<void> _pickBedtimeSound() async {
    final bridge = _soundPlatform;
    if (!_editable || bridge == null) return;
    final saved = _savedSound;
    setState(() => _choosingSound = true);
    try {
      final chosen = await bridge.pickBedtimeSound(saved);
      if (chosen == null) return;
      if (!mounted) {
        if (chosen != saved) await bridge.discardBedtimeSound(chosen);
        return;
      }
      await _acceptBedtimeDraft(chosen, AudioSourceKind.file);
    } catch (_) {
      if (mounted)
        setState(() {
          _tonePreviewStatus = (l10n) => l10n.reminderCustomFailed;
        });
    } finally {
      if (mounted) setState(() => _choosingSound = false);
    }
  }

  void _removeBedtimeSound() {
    setState(() {
      if (_customSound case final id?) _pendingRemovals.add(id);
      _customSound = null;
      if (isCustomBedtimeSound(_bedtimeTone)) _bedtimeTone = 'soft-chime';
      _tonePreviewStatus = (l10n) => l10n.reminderCustomRemovePending;
    });
    _previewRequest++;
  }

  Future<void> _previewBedtimeTone(String tone) async {
    final request = ++_previewRequest;
    setState(() {
      _bedtimeTone = tone;
      _tonePreviewStatus = (l10n) =>
          l10n.reminderPreviewing(_toneLabel(l10n, tone));
    });
    String Function(AppLocalizations)? status;
    try {
      final outcome = await widget.platform.previewGentleTone(tone);
      status = switch (outcome) {
        TonePreviewResult.played => null,
        TonePreviewResult.mediaMuted => (l10n) => l10n.reminderMuted,
        TonePreviewResult.interrupted => null,
      };
    } catch (_) {
      status = (l10n) => l10n.reminderPreviewFailed;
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
    return ocfStrings(context).reminderDateTime(
      l10n.formatMediumDate(value),
      TimeOfDay.fromDateTime(value).format(context),
    );
  }

  Future<void> _exactAlarmSettings() async {
    try {
      await widget.platform.requestExactAlarms();
    } catch (_) {
      if (mounted) {
        setState(() => _status = (l10n) => l10n.reminderAlarmSettingsFailed);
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
        _status = (l10n) => l10n.reminderClockSkipped;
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
    child: Text(
      ocfStrings(context).reminderClockLabel(label, value.format(context)),
    ),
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
    final l10n = ocfStrings(context);
    final style = Theme.of(context).textTheme.titleMedium;
    final available = _capabilities?.supported == true;
    final soundBridge = _soundPlatform;
    final savedTone = _savedSound;
    return Scaffold(
      appBar: AppBar(
        leading: NamedPageBack(l10n.reminderBack),
        title: Text(
          widget.realityOnly ? l10n.reminderRealityPage : l10n.reminderTitle,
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
                  ? [l10n.reminderRealityPath, l10n.reminderPath]
                  : [l10n.tabSettings, l10n.reminderTitle],
            ),
            Text(l10n.reminderPrivacy),
            if (_linux) ...[
              Text(l10n.reminderLinuxOptIn),
              if (_linuxDeliveryReady == false)
                Semantics(
                  liveRegion: true,
                  child: Text(l10n.reminderLinuxSessionUnavailable),
                ),
            ],
            if (!widget.realityOnly && _pendingRestore != null) ...[
              Text(l10n.reminderBackupPending),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _editable ? _reviewImportedReminders : null,
                    child: Text(l10n.reminderBackupReview),
                  ),
                  TextButton(
                    onPressed: _editable
                        ? () => _reviewImportedReminders(discard: true)
                        : null,
                    child: Text(l10n.reminderBackupDiscard),
                  ),
                ],
              ),
            ],
            if (_busy) ...[
              LinearProgressIndicator(semanticsLabel: l10n.reminderChecking),
              if (_windows && available)
                Semantics(
                  liveRegion: true,
                  child: Text(l10n.reminderWindowsSaving),
                ),
            ],
            if (!_busy && !available && !_blocked)
              Text(
                _windows
                    ? l10n.reminderWindowsUnavailable
                    : _nativeDesktop
                    ? l10n.reminderUnsupported
                    : l10n.reminderAndroidOnly,
              ),
            if (available) ...[
              const SizedBox(height: 12),
              if (!widget.realityOnly) ...[
                _toggle(
                  l10n.reminderAffirmation,
                  _affirmations,
                  (v) => _affirmations = v,
                ),
                if (_affirmations)
                  _localTime(
                    l10n.reminderAffirmationTime,
                    _affirmationTime,
                    (v) => _affirmationTime = v,
                  ),
                _toggle(l10n.reminderMorning, _morning, (v) => _morning = v),
                if (_morning)
                  _localTime(
                    l10n.reminderMorningTime,
                    _morningTime,
                    (v) => _morningTime = v,
                  ),
                const SizedBox(height: 20),
              ],
              Text(l10n.reminderReality, style: style),
              if (widget.realityOnly)
                Text(
                  _windows
                      ? l10n.reminderWindowsInstruction
                      : _linux
                      ? l10n.reminderLinuxInstruction
                      : _apple
                      ? l10n.reminderAppleInstruction
                      : l10n.reminderSafeCheck,
                ),
              OutlinedButton(
                onPressed: _editable ? _chooseRealityChecks : null,
                child: Text(l10n.reminderChooseChecks),
              ),
              Text(
                _realityChecks
                    .map(
                      (id) => selectedRealityCheckLabel(l10n, _selection, id),
                    )
                    .join(' • '),
              ),
              if (_realityChecks.length > 1)
                DropdownButtonFormField<RealityDelivery>(
                  key: ValueKey(_realityChecks.length),
                  initialValue: _realityDelivery,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _nativeDesktop
                        ? l10n.reminderChecksOnOpen
                        : l10n.reminderChecksPer,
                  ),
                  items: [
                    for (final (delivery, label) in [
                      (RealityDelivery.together, l10n.reminderAllChecks),
                      (RealityDelivery.shuffleTwo, l10n.reminderShuffle(2)),
                      if (_realityChecks.length >= 3)
                        (RealityDelivery.shuffleThree, l10n.reminderShuffle(3)),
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
                        ? l10n.reminderNotificationPreview
                        : l10n.reminderNotificationExample,
                  ),
                  subtitle: Text(
                    _windows
                        ? l10n.reminderWindowsInstruction
                        : _linux
                        ? l10n.reminderLinuxInstruction
                        : _apple
                        ? l10n.reminderAppleInstruction
                        : selectedRealityCheckPreview(
                            l10n,
                            _selection,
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
              _toggle(l10n.reminderRealityPage, _reality, (v) => _reality = v),
              if (_reality) ...[
                DropdownButtonFormField<bool>(
                  isExpanded: true,
                  initialValue: _random,
                  decoration: InputDecoration(labelText: l10n.reminderCadence),
                  items: [
                    DropdownMenuItem(
                      value: false,
                      child: Text(l10n.reminderHourly),
                    ),
                    DropdownMenuItem(
                      value: true,
                      child: Text(l10n.reminderRandom),
                    ),
                  ],
                  onChanged: _editable
                      ? (value) => setState(() => _random = value ?? false)
                      : null,
                ),
                _localTime(
                  l10n.reminderDayStart,
                  _windowStart,
                  (v) => _windowStart = v,
                ),
                _localTime(
                  l10n.reminderDayEnd,
                  _windowEnd,
                  (v) => _windowEnd = v,
                ),
                if (_random)
                  DropdownButtonFormField<int>(
                    initialValue: _checks,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.reminderRandomCount,
                    ),
                    items: [
                      for (var i = 1; i <= 12; i++)
                        DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: _editable
                        ? (value) => setState(() => _checks = value ?? _checks)
                        : null,
                  ),
                Text(l10n.reminderQuietDay),
              ],
              const SizedBox(height: 20),
              Text(l10n.reminderBedtime, style: style),
              _toggle(
                l10n.reminderEnableBedtime,
                _bedtime,
                (v) => _bedtime = v,
              ),
              Text(
                _windows
                    ? l10n.reminderWindowsBedtimeHelp
                    : _linux
                    ? l10n.reminderLinuxBedtimeHelp
                    : _apple
                    ? l10n.reminderAppleBedtimeHelp
                    : l10n.reminderBedtimeHelp,
              ),
              if (_windows) Text(l10n.reminderWindowsTone),
              if (_sharedToneChooser) ...[
                AudioSourceChooser<String>(
                  key: const ValueKey('bedtime-tone-source'),
                  label: l10n.reminderBedtimeTone,
                  selection: AudioSourceChoice(
                    _bedtimeTone,
                    _toneLabel(l10n, _bedtimeTone),
                    isCustomBedtimeSound(_bedtimeTone)
                        ? _customToneSource
                        : AudioSourceKind.preset,
                  ),
                  presetChoices: [
                    for (final tone in ['soft-chime', 'soft-bell'])
                      AudioSourceChoice(
                        tone,
                        _toneLabel(l10n, tone),
                        AudioSourceKind.preset,
                      ),
                  ],
                  libraryChoices: [
                    for (final audio in _bedtimeLibrarySounds)
                      AudioSourceChoice(
                        audio.key,
                        audio.title,
                        AudioSourceKind.library,
                      ),
                  ],
                  chooseFile: _libraryTonePlatform == null
                      ? null
                      : () => _chooseBedtimeFile(l10n),
                  discardChoice: (choice) async {
                    if (choice.kind == AudioSourceKind.file &&
                        isCustomBedtimeSound(choice.value) &&
                        choice.value != savedTone) {
                      await soundBridge?.discardBedtimeSound(choice.value);
                    }
                  },
                  onChanged: (choice) => _selectBedtimeSource(choice),
                  enabled:
                      available &&
                      !_busy &&
                      !_blocked &&
                      (!_choosingSound || _fileSourceBusy),
                ),
                Text(
                  _libraryTonePlatform == null
                      ? l10n.reminderBedtimePresetOnly
                      : l10n.reminderLibraryToneHelp,
                ),
                if (_libraryTonePlatform != null &&
                    _bedtimeLibrarySounds.isEmpty)
                  Text(l10n.reminderLibraryToneEmpty),
                if (_choosingSound)
                  LinearProgressIndicator(
                    semanticsLabel: l10n.audioSourceLoading,
                  ),
                if (_customSound != null)
                  TextButton(
                    onPressed: _editable ? _removeBedtimeSound : null,
                    child: Text(l10n.reminderCustomRemove),
                  ),
              ],
              if (!_windows && !_sharedToneChooser)
                KeyedSubtree(
                  key: const ValueKey('bedtime-tone'),
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: ValueKey(_bedtimeTone),
                    initialValue: _bedtimeTone,
                    decoration: InputDecoration(
                      labelText: l10n.reminderBedtimeTone,
                    ),
                    items: [
                      for (final id in [
                        'soft-chime',
                        'soft-bell',
                        if (_customSound case final id?) id,
                      ])
                        DropdownMenuItem(
                          value: id,
                          child: Text(_toneLabel(l10n, id)),
                        ),
                    ],
                    onChanged: _editable && available
                        ? (value) {
                            if (value != null) _previewBedtimeTone(value);
                          }
                        : null,
                  ),
                ),
              if (available &&
                  _soundPlatform != null &&
                  !_sharedToneChooser) ...[
                OutlinedButton(
                  onPressed: _editable ? _pickBedtimeSound : null,
                  child: Text(
                    _customSound == null
                        ? l10n.reminderCustomChoose
                        : l10n.reminderCustomReplace,
                  ),
                ),
                if (_customSound != null)
                  TextButton(
                    onPressed: _editable ? _removeBedtimeSound : null,
                    child: Text(l10n.reminderCustomRemove),
                  ),
              ],
              if (available && !_windows)
                OutlinedButton(
                  onPressed: _editable
                      ? () => _previewBedtimeTone(_bedtimeTone)
                      : null,
                  child: Text(l10n.reminderPreviewTone),
                ),
              if (!_windows)
                Text(
                  _linux
                      ? l10n.reminderLinuxPreviewPolicy
                      : _apple
                      ? l10n.reminderApplePreviewPolicy
                      : l10n.reminderPreviewPolicy,
                ),
              if (_tonePreviewStatus case final notice?)
                Semantics(liveRegion: true, child: Text(notice(l10n))),
              if (_bedtime) ...[
                _localTime(
                  l10n.reminderBedtimeStart,
                  _bedtimeStart,
                  (v) => _bedtimeStart = v,
                ),
                _localTime(
                  l10n.reminderBedtimeEnd,
                  _bedtimeEnd,
                  (v) => _bedtimeEnd = v,
                ),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _bedtimeInterval,
                  decoration: InputDecoration(labelText: l10n.reminderInterval),
                  items: [
                    for (final minutes in [30, 45, 60, 90, 120, 180])
                      DropdownMenuItem(
                        value: minutes,
                        child: Text(l10n.reminderMinutes(minutes)),
                      ),
                  ],
                  onChanged: _editable
                      ? (v) => setState(
                          () => _bedtimeInterval = v ?? _bedtimeInterval,
                        )
                      : null,
                ),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _bedtimeCap,
                  decoration: InputDecoration(labelText: l10n.reminderCap),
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
                  decoration: InputDecoration(labelText: l10n.reminderPair),
                  items: [
                    for (final check in RealityCheckType.values)
                      DropdownMenuItem(
                        value: check,
                        child: Text(
                          check == RealityCheckType.standard
                              ? l10n.reminderNoPreference
                              : realityCheckCopy(l10n, check).label,
                        ),
                      ),
                  ],
                  onChanged: _editable
                      ? (v) =>
                            setState(() => _bedtimeCheck = v ?? _bedtimeCheck)
                      : null,
                ),
                if (_bedtimeCheck != RealityCheckType.standard)
                  Text(realityCheckCopy(l10n, _bedtimeCheck).prompt),
                Text(l10n.reminderBedtimeQuiet),
              ],
              if (!widget.realityOnly) ...[
                const SizedBox(height: 20),
                Text(l10n.reminderDream, style: style),
                _toggle(l10n.reminderDreamOnce, _dream, (v) => _dream = v),
                if (_dream) ...[
                  Text(
                    _windows
                        ? l10n.reminderWindowsDreamHelp
                        : _linux
                        ? l10n.reminderLinuxDreamHelp
                        : _apple
                        ? l10n.reminderAppleDreamHelp
                        : l10n.reminderDreamHelp,
                  ),
                  OutlinedButton(
                    onPressed: _editable ? _dreamDate : null,
                    child: Text(
                      _dreamAt == null
                          ? l10n.reminderChooseDate
                          : _formatDate(_dreamAt!),
                    ),
                  ),
                  if (!_windows)
                    DropdownButtonFormField<String>(
                      initialValue: _tone,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.reminderDreamTone,
                      ),
                      items: [
                        for (final tone in _toneIds)
                          DropdownMenuItem(
                            value: tone,
                            child: Text(_toneLabel(l10n, tone)),
                          ),
                      ],
                      onChanged: _editable
                          ? (value) => setState(() => _tone = value ?? _tone)
                          : null,
                    ),
                  if (!_nativeDesktop &&
                      _capabilities?.exactAlarmAllowed == false)
                    TextButton(
                      onPressed: _editable ? _exactAlarmSettings : null,
                      child: Text(l10n.reminderPrecise),
                    ),
                ],
              ],
              const SizedBox(height: 24),
              Text(
                _windows
                    ? l10n.reminderWindowsSchedule
                    : _linux
                    ? l10n.reminderLinuxSchedule
                    : _apple
                    ? l10n.reminderAppleSchedule
                    : _capabilities?.recurrenceSupported == true
                    ? l10n.reminderDeliveryLate
                    : l10n.reminderRefill,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _editable ? _save : null,
                child: Text(l10n.reminderSave),
              ),
            ],
            if (_status case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(liveRegion: true, child: Text(message(l10n))),
              ),
          ],
        ),
      ),
    );
  }
}
