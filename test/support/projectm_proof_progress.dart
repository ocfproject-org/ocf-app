// SPDX-License-Identifier: Apache-2.0
// Test-only disposable iOS progress witness. No product data or native proof
// verdict is written here; existing integration assertions/receipts decide it.
import 'dart:convert';
import 'dart:io';

const projectmProgressName = 'ocf-ios-projectm-proof-progress-v1.json';
const projectmProgressStages = {
  'dart-entry','binding-ready','test-entry','capability-probe','capability-ready',
  'library-open','library-ready','cache-reopen','cache-ready','first-fixture',
  'app-main','app-main-returned','startup-ready','playback-start','playback-ready',
  'consent-decline','consent-accept','pack-wait','pack-ready','texture-pcm','pixel-ready',
  'gallery','gallery-ready','source-modes','visual-pause-resume','fullscreen',
  'fullscreen-ready','audio-pause-resume','native-ui-complete','catalog-open','catalog',
  'catalog-complete','second-playback','cache-remove','redownload','first-receipt',
  'cold-check','cold-corrupt-write','cold-receipt','corrupt-check','corrupt-receipt',
};
const _modes = {'unknown','first','cold','corrupt'};
const _catalogPhases = {'before','select','pcm','frame','complete'};
// Fixed microsecond bucket upper bounds (last bucket is >= 5 seconds).
const projectmTimingBoundsUs = [10000,100000,500000,1000000,2000000,5000000];
const projectmTimingCallCaps = {'selection':552,'pcm':4416,'frame':1656,'selectionState':552};

class ProjectMProofProgress {
  ProjectMProofProgress(Directory directory, this.source, {List<int>? catalogOrdinals})
      : _ordinals=List<int>.unmodifiable(catalogOrdinals??List<int>.generate(552,(i)=>i)),
        _file = File('${directory.path}/$projectmProgressName'),
        _next = File('${directory.path}/$projectmProgressName.next') {
    if (!{21,552}.contains(_ordinals.length) || _ordinals.first!=0 || _ordinals.last!=551 ||
        !List.generate(_ordinals.length-1,(i)=>_ordinals[i]<_ordinals[i+1]).every((v)=>v) ||
        !RegExp(r'^[0-9a-f]{40}$').hasMatch(source) ||
        !directory.existsSync() ||
        FileSystemEntity.typeSync(_file.path,followLinks:false) != FileSystemEntityType.notFound ||
        FileSystemEntity.typeSync(_next.path,followLinks:false) != FileSystemEntityType.notFound) {
      throw StateError('Invalid or existing disposable proof progress witness');
    }
  }
  final String source;
  final List<int> _ordinals;
  final File _file, _next;
  final Stopwatch _clock = Stopwatch()..start();
  String _mode = 'unknown';
  int _step = 0;
  // count, total microseconds, seven fixed latency bins. No individual samples,
  // names, native results or extra writes. In-flight calls are not counted.
  final _timing = {for (final phase in projectmTimingCallCaps.keys) phase: List<int>.filled(9,0)};
  Future<T> timeCatalogCall<T>(String phase, Future<T> Function() call) async {
    final row = _timing[phase];
    if (row == null || row[0] >= projectmTimingCallCaps[phase]!) {
      throw StateError('Invalid catalog timing phase/count');
    }
    final start = _clock.elapsedMicroseconds;
    final result = await call();
    addCatalogMicros(phase, _clock.elapsedMicroseconds - start);
    return result;
  }
  // Fixed native series measures each actual completed frame on its worker.
  // Counts remain frame counts, not Flutter method invocation counts.
  void addCatalogMicros(String phase, int duration) {
    final row = _timing[phase];
    if (row == null || duration < 0 || row[0] >= projectmTimingCallCaps[phase]!) {
      throw StateError('Invalid catalog timing phase/count');
    }
    var bucket = projectmTimingBoundsUs.indexWhere((limit) => duration < limit);
    if (bucket < 0) bucket = projectmTimingBoundsUs.length;
    row[0]++; row[1] += duration; row[2+bucket]++;
  }
  void mark(String stage, {String? mode, int? ordinal, int? accepted, String? catalogPhase}) {
    if (!projectmProgressStages.contains(stage) ||
        (mode != null && !_modes.contains(mode)) ||
        (mode != null && _mode != 'unknown' && _mode != mode)) {
      throw StateError('Invalid proof progress stage');
    }
    if (stage == 'catalog') {
      if (ordinal == null || accepted == null || catalogPhase == null ||
          ordinal < -1 || ordinal > 551 || accepted < 0 || accepted > 552 ||
          !_catalogPhases.contains(catalogPhase) ||
          !(catalogPhase == 'complete' && accepted == _ordinals.length && ordinal == _ordinals.last ||
            catalogPhase != 'complete' && (accepted < _ordinals.length && ordinal == _ordinals[accepted] ||
             catalogPhase == 'before' && ordinal == -1 && accepted == 0))) {
        throw StateError('Invalid catalog checkpoint');
      }
    } else if (ordinal != null || accepted != null || catalogPhase != null) {
      throw StateError('Unexpected catalog fields');
    }
    _mode = mode ?? _mode;
    if (FileSystemEntity.typeSync(_next.path,followLinks:false) != FileSystemEntityType.notFound ||
        (_step > 0 && FileSystemEntity.typeSync(_file.path,followLinks:false) != FileSystemEntityType.file)) {
      throw StateError('Unsafe proof progress path');
    }
    final row = {'schema':2,'source':source,'mode':_mode,'stage':stage,
      'step':++_step,'elapsedMs':_clock.elapsedMilliseconds,
      'ordinal':ordinal,'accepted':accepted,'catalogPhase':catalogPhase,
      'runtimeQualified':false,'catalogTiming':_timing,
      if (_ordinals.length!=552) 'catalogScope':'representative'};
    // Atomic replacement makes the last complete bounded record available to
    // the host even if the driver times out. No fsync per frame: this is an
    // in-run diagnostic, not an approval or durable user setting.
    _next.writeAsStringSync(jsonEncode(row));
    _next.renameSync(_file.path);
  }
}
