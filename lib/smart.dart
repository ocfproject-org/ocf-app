// SPDX-License-Identifier: Apache-2.0
// Packet rebasing adapted from the OCF public Smart Play composer and
// virtual-flac.mjs, open-consciousness-functions-audio @ 3327ff45.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'official.dart';

part 'smart_original_proofs.dart';

const _dir = '/assets/data/smart-play/';
const _edition = '0.3.0';
final _digest = RegExp(r'^[a-f0-9]{64}$');
final _revision = RegExp(r'^[a-f0-9]{16}$');
final _control = RegExp(r'^[a-z][a-z0-9-]{0,60}$');
const _limit = 256 * 1024 * 1024;
const _chunkSize = 1024 * 1024;
const _chunksPerRequest = 16;
final _functionId = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
const _voices = {'Mike — Original Voice'};

// Individual packet indexes are pinned to sealed release smart-play-release-0.3.0
// (archive SHA-256 067b305f2635ae7cde89b1c3c610517955fe5a43908db4f25c0b4fa350280617).
const _publishedSeal = SmartOfflineSeal(
  edition: '0.3.0',
  revision: 'aa0ac3fd2dc2359f',
  registry: (
    bytes: 365494,
    sha: '50d392cf66cac35145ce4647ad9bc83ceb4274fad33217e509f7942f876cd42d',
  ),
  originalProofs: _publishedOriginalProofs,
  assetCount: 67,
  mediaBytes: 4878010997,
  indexes: {
    'OCF-AUT-001': (
      bytes: 1470920,
      sha: 'b82dc1a07b0fa76ace361dd05795afd6efa5ebc96d03a0b462c3167016583bda',
    ),
    'OCF-BOD-001': (
      bytes: 1452850,
      sha: '9aec0f0d0671797b441eb37c65e9e73a35acc7383de3feffb4fd8b977d439599',
    ),
    'OCF-BOD-002': (
      bytes: 1418233,
      sha: '01f465a55e62c509a1a40465877395d3882657a21e6259008bd0af1fce49c0cb',
    ),
    'OCF-BOD-003': (
      bytes: 1382498,
      sha: '4e3c2378a7038c9a5673145bba80c4edae2b31ba89ed9b2bc1a0b4b239a66ab7',
    ),
    'OCF-BOD-004': (
      bytes: 1384777,
      sha: '0fcc23adfc63417d0f8979f061bb84b0f749cb6d6914161923ad6855124cd613',
    ),
    'OCF-BOD-005': (
      bytes: 1438880,
      sha: '183b10452f04b740217077ce6565d11df53acf4d556745cd59a3d5d0a7e892dd',
    ),
    'OCF-BOD-006': (
      bytes: 1407131,
      sha: 'b43685489bca9dc426b653f17bf65565bc57b647ff10db3116a7c467bf6acecc',
    ),
    'OCF-BOD-007': (
      bytes: 1444887,
      sha: 'afb9a53a57d69110b3eecbc02cc34fa99b669759a7fea9629a6eb0e0dcd9d966',
    ),
    'OCF-BOD-008': (
      bytes: 1446341,
      sha: '7eb85bb979a2d67d065ef70a49a7dffebd7051087b22d5124224c09a79bb381d',
    ),
    'OCF-BOD-009': (
      bytes: 1493449,
      sha: 'ccc0d810bcf099ddaaee8820b1f4f80b5ca942ba5ef0b8a41771c11440751ce0',
    ),
    'OCF-BOD-010': (
      bytes: 1469268,
      sha: '63c7b09f220dc0f3203d09665b2c3512c25c1a11f8c789a1beb0e81c909d0d70',
    ),
    'OCF-BOD-011': (
      bytes: 1439295,
      sha: '1adb21b4b5c6bf3c1aa6b598ea5c5a6a6979a14ec433989af709ae436f48ef3a',
    ),
    'OCF-BOD-012': (
      bytes: 1493100,
      sha: '266ee2267a41a6233f5e3acdf32d3330c66fd82c414a14e05631b8df6210392b',
    ),
    'OCF-BOD-013': (
      bytes: 1488175,
      sha: 'e35cad3c94c009b1de727cb06cfa74c1ead5147b1b8c733b1cab1bfefeef74b1',
    ),
    'OCF-BOD-014': (
      bytes: 1544004,
      sha: 'ed162026a5972ac0fa12786067967f75aad74da3f5668eed5b0193962354894d',
    ),
    'OCF-BOD-015': (
      bytes: 1481032,
      sha: 'a5cee412d2e1b1899dc7090ab7d414db26bf84e1fb15fc7b097223289a5757c1',
    ),
    'OCF-COG-001': (
      bytes: 1484530,
      sha: 'dcd712f547df2d80a93a30d4fccc968f32d5619309e3bc939f559ddd39d4c663',
    ),
    'OCF-COG-002': (
      bytes: 1492415,
      sha: 'd564f5cd746253b17ab7d138c860fdc9ccfaa890688702a889d14f046ffd8302',
    ),
    'OCF-COG-003': (
      bytes: 1444587,
      sha: '0e68e4ea4ebd84023b34e9505432289a16121fa32dfce46b45b1b6995fc3709f',
    ),
    'OCF-COG-004': (
      bytes: 1429610,
      sha: '803b66abfec1081366aa71dee986f8fcae387143c9129e0a7df1625a41222b23',
    ),
    'OCF-COG-005': (
      bytes: 1460807,
      sha: 'a54dbd558ec2b672d5912a6eff5f10c6cb3273c1d1feaf007147a5c3949fbdf8',
    ),
    'OCF-COG-006': (
      bytes: 1422652,
      sha: '84df4157ae806c8cbb19e7bcccf0eb0cf8bbcf4ec008e1ca20bdff6522b4bda7',
    ),
    'OCF-COG-007': (
      bytes: 1443384,
      sha: '751cf89b956e7c1654100cd76aae2f98997ae3139339a7a1942be4958192fa0a',
    ),
    'OCF-COM-001': (
      bytes: 1457605,
      sha: '4cdf3fa6c5290fbe95fb09f36deb60a510563a5ee5cf6c10657fb431d1f061fd',
    ),
    'OCF-EMG-001': (
      bytes: 1531523,
      sha: '21713b5c9badb1f4ea217cb64318dec1bbc1cad8fb8c8229c7cf2c228d839596',
    ),
    'OCF-EMG-002': (
      bytes: 1517609,
      sha: 'a096fa1eb4ac811de4b943681681324bf71d0cbe854c169121686207cda53b12',
    ),
    'OCF-EMO-001': (
      bytes: 1385007,
      sha: '5f12bda0b89959fa43133cb06ede0ca1ad36f5c3a243c9689ad2afff6f9df441',
    ),
    'OCF-EMO-002': (
      bytes: 1485458,
      sha: '54c89b171eab7ed26b5aac5e39cb2aa276f101aa9421223ea7dc68c13abec4e8',
    ),
    'OCF-EMO-003': (
      bytes: 1492204,
      sha: '365efd974027d98bc1bcc6115e8f31ba6ef92f56357a6b6202352c6cde7d26ce',
    ),
    'OCF-EXP-001': (
      bytes: 1519970,
      sha: '71f16cb393377787c5b640d91253b1482ce37fc101a151b84f266cbfe6a2c7a9',
    ),
    'OCF-EXP-002': (
      bytes: 1580222,
      sha: 'bcd348f0f15c1f6c6f7c4a4a728e6e6ddeda442f0ee5aed55857af35005eef0c',
    ),
    'OCF-EXP-003': (
      bytes: 1458986,
      sha: '34bd373aa772c73d8726ede1b433ca071ee1f086dee05406a4993716f0a2c136',
    ),
    'OCF-EXP-005': (
      bytes: 1482041,
      sha: '45820eed52aa021c7ed7383a0857a1a7bc537581715276867b4dab8d650411ce',
    ),
    'OCF-EXP-006': (
      bytes: 1519925,
      sha: 'b8c1d752762622cdf7a65b3fb3fb4458a28a18766c4e1019b66edf2fab29a358',
    ),
    'OCF-EXP-007': (
      bytes: 1530352,
      sha: 'd9a797c93b0ac273150ffe0fac0752f4eb6baff48f17bb6d52bfc52bab66fae1',
    ),
    'OCF-FND-001': (
      bytes: 1505590,
      sha: '002b7ef76b32b7916d30a2683f328d749e746d18421936b78727af205002915b',
    ),
    'OCF-FND-002': (
      bytes: 1393240,
      sha: '7ceebe028e1c4bf61f220acb491ccbfd36043554fb202e50a742cea6dd1b3877',
    ),
    'OCF-FND-003': (
      bytes: 1439344,
      sha: 'fdf928b338f2e473ec458768dfb54fd9dbb17824d36dd975680e58592cdfbd02',
    ),
    'OCF-FND-004': (
      bytes: 1356640,
      sha: '0f56b086eee271db073b18d778c33cec5bee9ef45cee562d72a2210a9483e106',
    ),
    'OCF-FND-005': (
      bytes: 1438866,
      sha: '8bf6641b5941ff153e37012981ddca332b6d8b702dfd99faead51d96c6555057',
    ),
    'OCF-FND-006': (
      bytes: 1402416,
      sha: 'a833f349fd321015da077b82c8678807d6574fd319bb2b9cdabc14997eadd603',
    ),
    'OCF-LIF-001': (
      bytes: 1410373,
      sha: '609f9492c7536a029c8ec0c676ced299e28aeaa60477c50994f39e776a9c5531',
    ),
    'OCF-PRF-001': (
      bytes: 1458450,
      sha: '62e79c78942e379f01d57b5e517be6f00bc1fff1c2abe073d2499cd3fc6ffbfb',
    ),
    'OCF-PRF-002': (
      bytes: 1411799,
      sha: '4ed9985d48f2901c1e5cec7b80bcf663ca8c95150cef6da45d1597c24d460c9c',
    ),
    'OCF-PRF-003': (
      bytes: 1411818,
      sha: '072fa973ecb887ca78f2422c1e43bfc8765f265a5634f5d8c0c338c6aaf5d12f',
    ),
    'OCF-PRF-004': (
      bytes: 1422575,
      sha: 'b0698be830e23b95a0c15ee10271b539d236738de8e20f3835f1f411af74ba43',
    ),
    'OCF-PRF-005': (
      bytes: 1431607,
      sha: 'b860ace7e30cde89efc2c3f80688cc34d588fb766d6318055b4f41a8155ed6be',
    ),
    'OCF-PRF-006': (
      bytes: 1451644,
      sha: '4a4b56ffd0078f5e51a5624d6e75893c2509e9d39556728d3cd9961ada53e07d',
    ),
    'OCF-SEN-001': (
      bytes: 1490226,
      sha: 'a7bfa945a8b685d3f83b69b6edecd6dd16c892518c121d047c00836a0670fc94',
    ),
    'OCF-SEN-002': (
      bytes: 1440157,
      sha: 'fbee7d4d3dc84c07d2aecd87cbea5b717d13548c127251e199b228929bef84cd',
    ),
    'OCF-SEN-003': (
      bytes: 1468829,
      sha: 'ad931e372f8ef6f6f1b769d804f7b5820bf8c22c7a26bdea0915bbb7add89037',
    ),
    'OCF-SEN-004': (
      bytes: 1451200,
      sha: 'c4902ebc86707ef14bf4d2f6c0859e561875aa30b8c8987ac763c9172e0f20b3',
    ),
    'OCF-SEN-005': (
      bytes: 1486940,
      sha: '07e9b4b4ec5350ae9c5d9466b49e767db147feb11834aa03d571820090848847',
    ),
    'OCF-SLP-001': (
      bytes: 1424701,
      sha: 'fd78f38e16d938ff27b54b64ac971e3ff6a521db7229e4a40e348b69d13c1552',
    ),
    'OCF-SLP-002': (
      bytes: 1413734,
      sha: '4401a0d414322cc8db5a1fcceee70af0c51110d0aa689ee3c46e8d6f9c9d7e81',
    ),
    'OCF-SLP-003': (
      bytes: 1438423,
      sha: '76a2ddeebe233b1d2ff78e5f06d92eb0faed90eed81a660add009143047fb149',
    ),
    'OCF-SLP-004': (
      bytes: 1450387,
      sha: '8e2386237b18a867bdebacc5e854a972bcbf22b34dd63aade0b2b8003e7b576d',
    ),
    'OCF-SLP-005': (
      bytes: 1451400,
      sha: '725b5e7ad30637aded79fbff1871905546d57c7a7e4cc752235c14058c72027c',
    ),
    'OCF-SLP-006': (
      bytes: 1420153,
      sha: 'ba6925f3d794fe2720368fdfb79e8928c113eace1f02b6db564a4b51f37061c5',
    ),
  },
);

bool smartEdition(OfficialAudio offer) =>
    !offer.isPreparation &&
    offer.tag == 'audio-$_edition' &&
    offer.locale == 'en-US' &&
    _voices.contains(offer.voice);

Never _invalid() => throw const FormatException(
  'Smart Play data does not match the published recording.',
);

class SmartControl {
  const SmartControl(this.id, this.label, this.original, this.options);
  final String id, label, original;
  final List<String> options;
}

class SmartCatalog {
  SmartCatalog(this.revision, this.inventory, this.sessions);

  factory SmartCatalog.parse(List<int> body) {
    final data = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    final revision = data['revision'] as String;
    if (!_revision.hasMatch(revision)) _invalid();
    return SmartCatalog(
      revision,
      data['inventory'] as Map<String, dynamic>,
      data['sessions'] as Map<String, dynamic>,
    );
  }

  final String revision;
  final Map<String, dynamic> inventory, sessions;

  List<SmartControl> controls(String id) {
    final session = sessions[id];
    if (session == null) return [];
    return (session['controls'] as List)
        .map((row) {
          final id = row['control'] as String;
          final options = (row['options'] as Map<String, dynamic>).keys
              .toList();
          if (!_control.hasMatch(id) ||
              options.any((option) => !_control.hasMatch(option)))
            _invalid();
          return SmartControl(
            id,
            row['name'] as String,
            row['original'] as String,
            options,
          );
        })
        .toList(growable: false);
  }
}

typedef _FileProof = ({int bytes, String sha});

/// App-trusted hash pins; in shipped code the constructor is used only above.
class SmartOfflineSeal {
  @visibleForTesting
  const SmartOfflineSeal({
    required this.edition,
    required this.revision,
    required this.registry,
    required this.assetCount,
    required this.mediaBytes,
    required this.indexes,
    this.originalProofs = const {},
  });

  final String edition, revision;
  final _FileProof registry;
  final int assetCount, mediaBytes;
  final Map<String, _FileProof> indexes, originalProofs;

  int get fileCount => 1 + indexes.length + assetCount;
  int get totalBytes =>
      registry.bytes +
      indexes.values.fold<int>(0, (total, item) => total + item.bytes) +
      mediaBytes;
}

bool smartOfflineSupported(String edition) => edition == _publishedSeal.edition;

String? smartOfflineRevision(String edition) =>
    smartOfflineSupported(edition) ? _publishedSeal.revision : null;

/// Pinned payload size, without opening the network. Does not reserve space.
({int totalBytes, int fileCount})? smartOfflineEstimate(String edition) =>
    smartOfflineSupported(edition)
    ? (
        totalBytes: _publishedSeal.totalBytes,
        fileCount: _publishedSeal.fileCount,
      )
    : null;

/// Exact same-edition original bindings. Paths are derived, never read from
/// a receipt or remote registry. Only screened FLACs can serve both readers.
class SmartOfflineOriginals {
  SmartOfflineOriginals(
    Iterable<OfficialAudio> recordings, {
    @visibleForTesting SmartOfflineSeal seal = _publishedSeal,
  }) : _offers = {
         for (final row in recordings)
           if (row.edition == seal.edition &&
               smartEdition(row) &&
               _sameOriginal(row, seal.originalProofs[row.functionId]))
             'original-${row.functionId}': row,
       };

  final Map<String, OfficialAudio> _offers;

  int get bytes => _offers.values.fold(
    0,
    (size, offer) => size + offer.encoding(OfficialRecordingFormat.flac)!.bytes,
  );

  File? _path(Directory folder, String key, _SmartAsset asset) {
    final offer = _offers[key];
    if (offer == null) return null;
    if (!_sameOriginal(offer, asset.proof) ||
        folder.uri.pathSegments.where((part) => part.isNotEmpty).last !=
            offer.tag) {
      _invalid();
    }
    return OfficialTransfer.editionAudioPath(
      folder,
      offer,
      format: OfficialRecordingFormat.flac,
    );
  }
}

bool _sameOriginal(OfficialAudio offer, _FileProof? proof) {
  final encoding = offer.encoding(OfficialRecordingFormat.flac);
  return encoding != null &&
      proof != null &&
      encoding.sha == proof.sha &&
      encoding.bytes == proof.bytes;
}

class SmartOfflineInventory {
  SmartOfflineInventory._(this._seal, this._registry, this._assets);

  final SmartOfflineSeal _seal;
  final List<int> _registry;
  final Map<String, _SmartAsset> _assets;

  String get edition => _seal.edition;
  String get revision => _seal.revision;
  int get fileCount => _seal.fileCount;
  int get totalBytes => _seal.totalBytes;
}

class _SmartAsset {
  _SmartAsset(this.uri, this.proof, this.chunks);
  final Uri uri;
  final _FileProof proof;
  final List<String> chunks;

  static _SmartAsset parse(Object? item, {bool sealed = false}) {
    if (item is! Map<String, dynamic>) _invalid();
    final sha = item['sha256'] as String;
    final length = item['bytes'] as int;
    final uri = Uri.parse(item['url'] as String);
    if (!_digest.hasMatch(sha) ||
        length <= 0 ||
        length > _limit ||
        uri.scheme != 'https' ||
        uri.host != 'ocfproject-org.github.io' ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        uri.hasQuery ||
        uri.hasFragment ||
        !RegExp(
          r'^/ocf-smart-play-media-0[1-6]/v0\.3\.0/[a-zA-Z0-9_.-]+\.flac$',
        ).hasMatch(uri.path)) {
      _invalid();
    }
    final chunks = sealed
        ? (item['chunks'] as List).cast<String>()
        : <String>[];
    if (sealed &&
        (chunks.length != (length + _chunkSize - 1) ~/ _chunkSize ||
            chunks.any((hash) => !_digest.hasMatch(hash)))) {
      _invalid();
    }
    return _SmartAsset(uri, (
      bytes: length,
      sha: sha,
    ), List.unmodifiable(chunks));
  }
}

bool _exactSet(Iterable<String> actual, Iterable<String> expected) =>
    actual.length == expected.length && actual.toSet().containsAll(expected);

Map<String, dynamic> _json(List<int> bytes) =>
    jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

void _checkBytes(List<int> bytes, _FileProof proof) {
  if (bytes.length != proof.bytes ||
      sha256.convert(bytes).toString() != proof.sha) {
    _invalid();
  }
}

Future<Uint8List> _localMetadata(File file, _FileProof proof) async {
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await file.length() != proof.bytes) {
    _invalid();
  }
  final bytes = await file.readAsBytes();
  _checkBytes(bytes, proof);
  return bytes;
}

Future<bool> _hasLength(File file, int bytes) async =>
    await FileSystemEntity.type(file.path, followLinks: false) ==
        FileSystemEntityType.file &&
    await file.length() == bytes;

Future<bool> _matches(
  File file,
  _FileProof proof,
  void Function() check,
) async {
  if (!await _hasLength(file, proof.bytes)) return false;
  final hash = await sha256
      .bind(
        file.openRead().map((part) {
          check();
          return part;
        }),
      )
      .first;
  return hash.toString() == proof.sha;
}

SmartOfflineInventory _inventory(SmartOfflineSeal seal, List<int> bytes) {
  _checkBytes(bytes, seal.registry);
  final catalog = SmartCatalog.parse(bytes);
  if (catalog.revision != seal.revision ||
      !_exactSet(catalog.sessions.keys, seal.indexes.keys) ||
      catalog.inventory.length != seal.assetCount) {
    _invalid();
  }
  final assets = <String, _SmartAsset>{
    for (final entry in catalog.inventory.entries)
      entry.key: _SmartAsset.parse(entry.value, sealed: true),
  };
  if (assets.values.fold<int>(0, (total, item) => total + item.proof.bytes) !=
          seal.mediaBytes ||
      assets.values.map((item) => item.proof.sha).toSet().length !=
          seal.assetCount) {
    _invalid();
  }
  for (final session in seal.indexes.keys) {
    if (!assets.containsKey('original-$session') ||
        catalog.controls(session).isEmpty) {
      _invalid();
    }
  }
  for (final entry in seal.originalProofs.entries) {
    if (assets['original-${entry.key}']?.proof != entry.value) _invalid();
  }
  return SmartOfflineInventory._(
    seal,
    List.unmodifiable(bytes),
    Map.unmodifiable(assets),
  );
}

Directory _smartDirectory(Directory edition) =>
    Directory('${edition.path}/smart-play');
File _registryFile(Directory folder) => File('${folder.path}/registry.json');
File _indexFile(Directory folder, String id) => File('${folder.path}/$id.json');
File _assetFile(Directory folder, _SmartAsset asset) =>
    File('${folder.path}/assets/${asset.proof.sha}.flac');

Future<void> _plainDirectory(Directory folder, {bool create = false}) async {
  final kind = await FileSystemEntity.type(folder.path, followLinks: false);
  if (kind == FileSystemEntityType.directory) return;
  if (kind != FileSystemEntityType.notFound || !create) _invalid();
  await folder.create(recursive: true);
}

/// Opens a committed pack only. An existing but damaged marker or missing
/// local data throws, so an advertised offline session never silently streams.
class SmartOfflineResolver {
  const SmartOfflineResolver._(
    this._folder,
    this._seal, [
    this._offer,
    this._originals,
  ]);
  final Directory _folder;
  final SmartOfflineSeal _seal;
  final OfficialAudio? _offer;
  final SmartOfflineOriginals? _originals;

  bool _isFor(OfficialAudio target) =>
      _offer?.tag == target.tag &&
      _offer?.edition == target.edition &&
      _offer?.manifestSha == target.manifestSha &&
      _offer?.assetId == target.assetId &&
      _offer?.functionId == target.functionId &&
      _offer?.sha == target.sha;

  static Future<SmartOfflineResolver?> forOffer(
    Directory root,
    OfficialAudio offer, {
    @visibleForTesting SmartOfflineSeal seal = _publishedSeal,
  }) async {
    if (!smartEdition(offer) ||
        offer.edition != seal.edition ||
        !seal.indexes.containsKey(offer.functionId)) {
      return null;
    }
    final editions = Directory('${root.path}/official-editions');
    final edition = Directory('${editions.path}/${offer.tag}');
    for (final format in [
      OfficialRecordingFormat.flac,
      OfficialRecordingFormat.mp3,
    ]) {
      final marker = OfficialTransfer.editionReadyPath(edition, format);
      final kind = await FileSystemEntity.type(marker.path, followLinks: false);
      if (kind == FileSystemEntityType.notFound) continue;
      await _plainDirectory(editions);
      await _plainDirectory(edition);
      if (kind != FileSystemEntityType.file ||
          await marker.length() > 1024 * 1024) {
        _invalid();
      }
      final data = _json(await marker.readAsBytes());
      final assets = data['assets'];
      if (data['schema'] != 1 ||
          data['tag'] != offer.tag ||
          data['edition'] != offer.edition ||
          data['manifestSha256'] != offer.manifestSha ||
          assets is! List ||
          !assets.contains(offer.assetId) ||
          assets.any(
            (v) => v is! String || !RegExp(r'^asset-[a-f0-9]{64}$').hasMatch(v),
          ) ||
          assets.toSet().length != assets.length) {
        _invalid();
      }
      final revision = data['smartRevision'];
      // An originals-only FLAC pack must not hide legacy Smart Play.
      if (revision == null) continue;
      if (revision != seal.revision) _invalid();
      return SmartOfflineResolver._(
        _smartDirectory(edition),
        seal,
        offer,
        SmartOfflineOriginals([offer], seal: seal),
      );
    }
    return null;
  }

  Future<SmartOfflineInventory> _load() async {
    await _plainDirectory(_folder);
    return _inventory(
      _seal,
      await _localMetadata(_registryFile(_folder), _seal.registry),
    );
  }

  Future<SmartCatalog> catalog() async =>
      SmartCatalog.parse((await _load())._registry);

  Future<Map<String, dynamic>> _index(String id) async {
    final proof = _seal.indexes[id];
    if (proof == null) _invalid();
    return _json(await _localMetadata(_indexFile(_folder, id), proof));
  }

  Future<File> _media(
    String key,
    _SmartAsset asset,
    void Function() check,
  ) async {
    final shared = _originals?._path(_folder.parent, key, asset);
    if (shared != null &&
        await FileSystemEntity.type(shared.parent.path, followLinks: false) ==
            FileSystemEntityType.directory &&
        await _matches(shared, asset.proof, check)) {
      return shared;
    }
    // Legacy packs stored a separate sealed copy. Its bytes must still match.

    await _plainDirectory(Directory('${_folder.path}/assets'));
    final file = _assetFile(_folder, asset);
    if (!await _matches(file, asset.proof, check)) _invalid();
    return file;
  }
}

Set<String> _validateIndex(
  Map<String, dynamic> index,
  String id,
  SmartCatalog catalog,
  Map<String, _SmartAsset> assets,
) {
  if (index['revision'] != catalog.revision ||
      index['rate'] != 44100 ||
      !_functionId.hasMatch(id)) {
    _invalid();
  }
  final used = <String>{};
  final originalKey = 'original-$id';
  int verifyRow(List<dynamic> row, {required bool original}) {
    if (row.length != 5 || row[2] is! int || row[3] is! int || row[4] is! int) {
      _invalid();
    }
    final key = row[0], start = row[1];
    final bytes = row[2] as int,
        frames = row[3] as int,
        channels = row[4] as int;
    if (bytes <= 0 ||
        bytes > 65536 ||
        frames <= 0 ||
        frames > 65535 ||
        channels < 1 ||
        channels > 7 ||
        (original && key != originalKey)) {
      _invalid();
    }
    if (key == -1) {
      if (start is! String ||
          start.length > 90000 ||
          base64Decode(start).length != bytes) {
        _invalid();
      }
    } else {
      if (key is! String ||
          (key.startsWith('original-') && key != originalKey) ||
          start is! int ||
          start < 0 ||
          assets[key] == null ||
          start + bytes > assets[key]!.proof.bytes) {
        _invalid();
      }
      used.add(key);
    }
    return frames;
  }

  final master = (index['master'] as List).cast<List<dynamic>>();
  if (master.isEmpty || master.length > 100000) _invalid();
  final cumulative = <int>[0];
  for (final row in master) {
    cumulative.add(cumulative.last + verifyRow(row, original: true));
  }
  final checks = (index['checks'] as List).cast<Map<String, dynamic>>();
  final controls = catalog.controls(id);
  if (checks.length != controls.length) _invalid();
  var lastEnd = 0;
  for (var i = 0; i < checks.length; i++) {
    final checkpoint = checks[i];
    final control = controls[i];
    final options = checkpoint['options'] as Map<String, dynamic>;
    if (checkpoint['control'] != control.id ||
        checkpoint['name'] != control.label ||
        checkpoint['original'] != control.original ||
        options.isEmpty ||
        !_exactSet(options.keys, control.options)) {
      _invalid();
    }
    var end = lastEnd;
    for (final value in options.values) {
      final edit = value as Map<String, dynamic>;
      final from = edit['from'] as int, to = edit['to'] as int;
      if (from < lastEnd || from > to || to > master.length) _invalid();
      if (to > end) end = to;
      final packets = (edit['packets'] as List).cast<List<dynamic>>();
      if (packets.length > 100000) _invalid();
      final frames = packets.fold<int>(
        0,
        (sum, packet) => sum + verifyRow(packet, original: false),
      );
      if (frames - (cumulative[to] - cumulative[from]) != edit['frames']) {
        _invalid();
      }
    }
    lastEnd = end;
  }
  return used;
}

typedef SmartSourceDownload = ({String key, int received, int total});

class SmartTransfer {
  SmartTransfer() : this._(HttpClient(), _publishedSeal);

  @visibleForTesting
  SmartTransfer.withOfflineSealForTesting(
    HttpClient client, [
    SmartOfflineSeal seal = _publishedSeal,
  ]) : this._(client, seal);

  SmartTransfer._(this._client, this._seal) {
    _client.connectionTimeout = const Duration(seconds: 20);
    _client.autoUncompress = false;
  }

  final HttpClient _client;
  final SmartOfflineSeal _seal;
  bool cancelled = false;
  void close() => _client.close(force: true);
  void cancel() {
    cancelled = true;
    close();
  }

  void _check() {
    if (cancelled) throw const TransferCancelled();
  }

  Future<HttpClientResponse> _response(Uri uri, {int? start, int? end}) async {
    _check();
    final request = await _client.getUrl(uri);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    if (start != null)
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');
    final response = await request.close().timeout(const Duration(seconds: 30));
    final encoding = response.headers.value(HttpHeaders.contentEncodingHeader);
    if (encoding != null && encoding.toLowerCase() != 'identity') {
      await _discard(response);
      _invalid();
    }
    return response;
  }

  Future<void> _discard(HttpClientResponse response) =>
      response.listen((_) {}).cancel();

  Future<HttpClientResponse> _get(Uri uri) async {
    final response = await _response(uri);
    if (response.statusCode != 200) {
      await _discard(response);
      throw HttpException(
        'Smart Play server returned HTTP ${response.statusCode}.',
      );
    }
    return response;
  }

  Future<List<int>> _metadata(String file, int limit) async {
    final bytes = BytesBuilder(copy: false);
    final r = await _get(Uri.https('ocfproject.org', '$_dir$file'));
    await for (final chunk in r.timeout(const Duration(seconds: 30))) {
      _check();
      if (bytes.length + chunk.length > limit) _invalid();
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<SmartCatalog> catalog({SmartOfflineResolver? offline}) async =>
      offline == null
      ? SmartCatalog.parse(await _metadata('registry.json', 2 * 1024 * 1024))
      : offline.catalog();

  static final _activeSources = <String>{};

  Future<File> _asset(
    Directory folder,
    SmartCatalog catalog,
    String key, {
    Future<void> Function(SmartSourceDownload)? downloadStarted,
    void Function(SmartSourceDownload)? downloadProgress,
  }) async {
    final item = _SmartAsset.parse(catalog.inventory[key]);
    final sha = item.proof.sha, length = item.proof.bytes, uri = item.uri;
    await _plainDirectory(folder);
    final target = File('${folder.path}/$sha.flac');
    final partial = File('${folder.path}/$sha-$length.part');
    final lock = partial.absolute.path;
    if (!_activeSources.add(lock)) {
      throw const FileSystemException('This Smart Play source is already downloading.');
    }
    try {
      if (await _matches(target, item.proof, _check)) return target;
      final kind = await FileSystemEntity.type(partial.path, followLinks: false);
      if (kind != FileSystemEntityType.file && kind != FileSystemEntityType.notFound) {
        _invalid();
      }
      var offset = kind == FileSystemEntityType.file ? await partial.length() : 0;
      if (offset >= length) {
        if (offset == length && await _matches(partial, item.proof, _check)) {
          _check();
          return await partial.rename(target.path);
        }
        await partial.delete();
        offset = 0;
      }
      await downloadStarted?.call((key: key, received: offset, total: length));
      _check();
      final r = offset == 0
          ? await _get(uri)
          : await _response(uri, start: offset, end: length - 1);
      if (offset > 0 && r.statusCode == HttpStatus.partialContent) {
        if (r.headers.value(HttpHeaders.contentRangeHeader) !=
            'bytes $offset-${length - 1}/$length') {
          await _discard(r);
          _invalid();
        }
      } else if (r.statusCode == HttpStatus.ok) {
        // Some hosts ignore Range; this response is a full replacement.
        offset = 0;
      } else {
        await _discard(r);
        _invalid();
      }
      if (r.contentLength >= 0 && r.contentLength != length - offset) {
        await _discard(r);
        _invalid();
      }
      _check();
      final w = await partial.open(mode: offset > 0 ? FileMode.append : FileMode.write);
      var bytes = offset;
      downloadProgress?.call((key: key, received: bytes, total: length));
      try {
        await for (final chunk in r.timeout(const Duration(seconds: 35))) {
          _check();
          if (bytes + chunk.length > length) {
            await w.truncate(offset);
            _invalid();
          }
          await w.writeFrom(chunk);
          bytes += chunk.length;
          downloadProgress?.call((key: key, received: bytes, total: length));
        }
        await w.flush();
      } finally {
        await w.close();
      }
      _check();
      if (bytes != length) _invalid();
      if (!await _matches(partial, item.proof, _check)) {
        await partial.delete();
        _invalid();
      }
      _check();
      return await partial.rename(target.path);
    } finally {
      _activeSources.remove(lock);
    }
  }

  Future<SmartOfflineInventory> offlineInventory(String edition) async {
    if (edition != _seal.edition) {
      throw UnsupportedError(
        'Smart Play is not available offline for audio $edition.',
      );
    }
    return _inventory(
      _seal,
      await _metadata('registry.json', _seal.registry.bytes),
    );
  }

  void _checkPlan(SmartOfflineInventory inventory) {
    if (!identical(inventory._seal, _seal)) _invalid();
  }

  /// Saves resumable data, but never publishes the parent's ready marker.
  Future<void> downloadOffline(
    Directory editionDirectory,
    SmartOfflineInventory inventory, {
    SmartOfflineOriginals? originals,
    Future<void> Function()? beforeFile,
    void Function(int verifiedBytes, int totalBytes)? progress,
  }) async {
    _checkPlan(inventory);
    _check();
    final folder = _smartDirectory(editionDirectory);
    await _plainDirectory(editionDirectory, create: true);
    await _plainDirectory(folder, create: true);
    await _plainDirectory(Directory('${folder.path}/assets'), create: true);
    var completed = 0;
    final total = inventory.totalBytes - (originals?.bytes ?? 0);
    final found = <String>{};
    final c = SmartCatalog.parse(inventory._registry);

    Future<void> gate() async {
      _check();
      await beforeFile?.call();
      _check();
    }

    await gate();
    final registry = _registryFile(folder);
    if (!await _matches(registry, _seal.registry, _check)) {
      await _writeMetadata(folder, registry, inventory._registry);
    }
    completed += _seal.registry.bytes;
    progress?.call(completed, total);

    for (final entry in _seal.indexes.entries) {
      await gate();
      final id = entry.key, proof = entry.value;
      final target = _indexFile(folder, id);
      final existing = await _matches(target, proof, _check);
      final bytes = existing
          ? await _localMetadata(target, proof)
          : await _metadata('$id.json', proof.bytes);
      _checkBytes(bytes, proof);
      found.addAll(_validateIndex(_json(bytes), id, c, inventory._assets));
      _check();
      if (!existing) await _writeMetadata(folder, target, bytes);
      completed += proof.bytes;
      progress?.call(completed, total);
    }
    if (!_exactSet(found, inventory._assets.keys)) _invalid();

    for (final entry in inventory._assets.entries) {
      await gate();
      final asset = entry.value;
      final shared = originals?._path(editionDirectory, entry.key, asset);
      if (shared != null) {
        await _plainDirectory(shared.parent);
        if (!await _matches(shared, asset.proof, _check)) _invalid();
        continue;
      }
      await _downloadSealedAsset(_assetFile(folder, asset), asset, (offset) {
        progress?.call(completed + offset, total);
      });
      completed += asset.proof.bytes;
      progress?.call(completed, total);
    }
    _check();
  }

  /// Reopens the exact staged registry, verifies every index and every complete
  /// file, and fails on any missing or cross-edition input. Never uses HTTP.
  Future<void> verifyOffline(
    Directory editionDirectory,
    SmartOfflineInventory inventory, {
    SmartOfflineOriginals? originals,
  }) async {
    _checkPlan(inventory);
    _check();
    final folder = _smartDirectory(editionDirectory);
    final resolver = SmartOfflineResolver._(folder, _seal, null, originals);
    final loaded = await resolver._load();
    final c = SmartCatalog.parse(loaded._registry);
    final found = <String>{};
    for (final id in _seal.indexes.keys) {
      _check();
      found.addAll(
        _validateIndex(await resolver._index(id), id, c, loaded._assets),
      );
    }
    if (!_exactSet(found, loaded._assets.keys)) _invalid();
    for (final item in loaded._assets.entries) {
      await resolver._media(item.key, item.value, _check);
    }
    _check();
  }

  /// Quick layout check for an already verified pack. Only the small
  /// registry is hashed; index and media lengths are checked without reading
  /// their payload. This does not replace verifyOffline before readiness.
  Future<bool> hasOfflineLayout(
    Directory editionDirectory,
    String edition, {
    SmartOfflineOriginals? originals,
  }) async {
    if (edition != _seal.edition) return false;
    _check();
    try {
      final folder = _smartDirectory(editionDirectory);
      final resolver = SmartOfflineResolver._(folder, _seal, null, originals);
      final inventory = await resolver._load();
      await _plainDirectory(Directory('${folder.path}/assets'));
      for (final entry in _seal.indexes.entries) {
        _check();
        if (!await _hasLength(
          _indexFile(folder, entry.key),
          entry.value.bytes,
        )) {
          return false;
        }
      }
      for (final entry in inventory._assets.entries) {
        _check();
        final asset = entry.value;
        final shared = originals?._path(editionDirectory, entry.key, asset);
        if (shared != null &&
            await FileSystemEntity.type(
                  shared.parent.path,
                  followLinks: false,
                ) ==
                FileSystemEntityType.directory &&
            await _hasLength(shared, asset.proof.bytes))
          continue;
        if (!await _hasLength(_assetFile(folder, asset), asset.proof.bytes)) {
          return false;
        }
      }
      return true;
    } on FormatException {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  Future<int> missingOfflineBytes(
    Directory editionDirectory,
    String edition, {
    SmartOfflineOriginals? originals,
  }) async {
    if (edition != _seal.edition) return 0;
    final total = _seal.totalBytes - (originals?.bytes ?? 0);
    final registry = _registryFile(_smartDirectory(editionDirectory));
    if (!await _matches(registry, _seal.registry, _check)) return total;
    final inventory = _inventory(
      _seal,
      await _localMetadata(registry, _seal.registry),
    );
    return total -
        await verifiedOfflineBytes(
          editionDirectory,
          inventory,
          originals: originals,
        );
  }

  /// Bytes already stored and hash-verified, including durable partial chunks.
  /// This is an estimate from one read-only scan, not a free-space reservation.
  Future<int> verifiedOfflineBytes(
    Directory editionDirectory,
    SmartOfflineInventory inventory, {
    SmartOfflineOriginals? originals,
  }) async {
    _checkPlan(inventory);
    _check();
    final folder = _smartDirectory(editionDirectory);
    final kind = await FileSystemEntity.type(folder.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) return 0;
    await _plainDirectory(folder);
    var bytes = await _matches(_registryFile(folder), _seal.registry, _check)
        ? _seal.registry.bytes
        : 0;
    for (final entry in _seal.indexes.entries) {
      if (await _matches(_indexFile(folder, entry.key), entry.value, _check)) {
        bytes += entry.value.bytes;
      }
    }
    final media = Directory('${folder.path}/assets');
    final mediaKind = await FileSystemEntity.type(
      media.path,
      followLinks: false,
    );
    if (mediaKind == FileSystemEntityType.notFound) return bytes;
    await _plainDirectory(media);
    for (final entry in inventory._assets.entries) {
      final asset = entry.value;
      if (originals?._path(editionDirectory, entry.key, asset) != null)
        continue;
      final target = _assetFile(folder, asset);
      bytes += await _matches(target, asset.proof, _check)
          ? asset.proof.bytes
          : await _verifiedPrefix(File('${target.path}.part'), asset);
    }
    return bytes;
  }

  Future<void> _writeMetadata(
    Directory folder,
    File target,
    List<int> bytes,
  ) async {
    final stage = await folder.createTemp('.metadata-');
    try {
      final file = File('${stage.path}/verified.json');
      await file.writeAsBytes(bytes, flush: true);
      _check();
      await file.rename(target.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  Future<int> _verifiedPrefix(File partial, _SmartAsset asset) async {
    final kind = await FileSystemEntity.type(partial.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) return 0;
    if (kind != FileSystemEntityType.file) _invalid();
    final cursor = await partial.open();
    var offset = 0;
    try {
      for (final expected in asset.chunks) {
        _check();
        final remaining = asset.proof.bytes - offset;
        final needed = remaining < _chunkSize ? remaining : _chunkSize;
        final chunk = await cursor.read(needed);
        if (chunk.length != needed ||
            sha256.convert(chunk).toString() != expected) {
          break;
        }
        offset += needed;
      }
      return offset;
    } finally {
      await cursor.close();
    }
  }

  Future<void> _downloadSealedAsset(
    File target,
    _SmartAsset asset,
    void Function(int) progress,
  ) async {
    if (await _matches(target, asset.proof, _check)) return;
    final partial = File('${target.path}.part');
    var offset = await _verifiedPrefix(partial, asset);
    final sink = await partial.open(mode: FileMode.append);
    try {
      // Any trailing unverified or corrupt bytes from an interrupted write
      // are removed before requesting the next first missing byte.
      await sink.truncate(offset);
      await sink.setPosition(offset);
      progress(offset);
      while (offset < asset.proof.bytes) {
        _check();
        final preferredEnd = offset + _chunksPerRequest * _chunkSize - 1;
        final end = preferredEnd < asset.proof.bytes
            ? preferredEnd
            : asset.proof.bytes - 1;
        final r = await _response(asset.uri, start: offset, end: end);
        if (r.statusCode == 200) {
          // Range unsupported: do not consume or append the unexpected
          // representation. Retry this asset as a fresh full request.
          await _discard(r);
          await sink.truncate(0);
          await sink.setPosition(0);
          progress(0);
          final whole = await _get(asset.uri);
          offset = await _saveVerifiedResponse(
            whole,
            sink,
            asset,
            0,
            asset.proof.bytes - 1,
            progress,
          );
        } else {
          if (r.statusCode != 206 ||
              r.headers.value(HttpHeaders.contentRangeHeader) !=
                  'bytes $offset-$end/${asset.proof.bytes}') {
            await _discard(r);
            _invalid();
          }
          offset = await _saveVerifiedResponse(
            r,
            sink,
            asset,
            offset,
            end,
            progress,
          );
        }
      }
    } finally {
      await sink.close();
    }
    _check();
    if (!await _matches(partial, asset.proof, _check)) {
      // A whole-file checksum disagreement is irrecoverable for this
      // partial; do not leave an apparently resumable corrupt file.
      await partial.delete();
      _invalid();
    }
    await partial.rename(target.path);
  }

  Future<int> _saveVerifiedResponse(
    HttpClientResponse response,
    RandomAccessFile sink,
    _SmartAsset asset,
    int offset,
    int end,
    void Function(int) progress,
  ) async {
    if (response.contentLength >= 0 &&
        response.contentLength != end - offset + 1) {
      await _discard(response);
      _invalid();
    }
    final buffer = BytesBuilder(copy: false);
    await for (final fragment in response.timeout(
      const Duration(seconds: 35),
    )) {
      _check();
      if (offset + buffer.length + fragment.length > end + 1) _invalid();
      var at = 0;
      while (at < fragment.length) {
        final remaining = asset.proof.bytes - offset;
        final needed = remaining < _chunkSize ? remaining : _chunkSize;
        final missing = needed - buffer.length;
        final amount = fragment.length - at < missing
            ? fragment.length - at
            : missing;
        buffer.add(fragment.sublist(at, at + amount));
        at += amount;
        if (buffer.length != needed) continue;
        _check();
        final chunk = buffer.takeBytes();
        if (sha256.convert(chunk).toString() !=
            asset.chunks[offset ~/ _chunkSize]) {
          _invalid();
        }
        await sink.writeFrom(chunk);
        await sink.flush();
        offset += needed;
        progress(offset);
      }
    }
    if (offset != end + 1 || buffer.length != 0) _invalid();
    return offset;
  }

  Future<File> prepare(
    Directory root,
    OfficialAudio offer,
    SmartCatalog catalog,
    Map<String, String> choices, {
    void Function(String)? progress,
    void Function(String? source)? sourceProgress,
    SmartOfflineResolver? offline,
    Future<void> Function(SmartSourceDownload)? downloadStarted,
    void Function(SmartSourceDownload)? downloadProgress,
  }) async {
    final id = offer.functionId;
    if (!smartEdition(offer) || choices.isEmpty || !_functionId.hasMatch(id))
      _invalid();
    if (offline != null && !offline._isFor(offer)) _invalid();
    final local = await offline?._load();
    final trustedCatalog = local == null
        ? catalog
        : SmartCatalog.parse(local._registry);
    final pinnedMaster = local?._assets['original-$id'];
    if (local != null &&
        (offer.edition != local.edition ||
            pinnedMaster == null ||
            (offer.flacSibling != null &&
                offer.flacSibling!.sha != pinnedMaster.proof.sha))) {
      _invalid();
    }
    for (final entry in choices.entries) {
      if (!trustedCatalog
          .controls(id)
          .any((c) => c.id == entry.key && c.options.contains(entry.value)))
        _invalid();
    }
    final rows = planSmartPackets(
      offline == null
          ? _json(await _metadata('$id.json', 16 * 1024 * 1024))
          : await offline._index(id),
      trustedCatalog.revision,
      id,
      choices,
    );
    final cache = Directory('${root.path}/smart-play-sources');
    if (offline == null) await cache.create(recursive: true);
    final sources = <String, String>{};
    for (final key
        in rows.where((r) => r[0] != -1).map((r) => r[0] as String).toSet()) {
      progress?.call(
        key.startsWith('original-')
            ? 'Verifying original audio…'
            : 'Verifying $key…',
      );
      sourceProgress?.call(key);
      _check();
      if (offline != null && local != null) {
        final asset = local._assets[key];
        if (asset == null) _invalid();
        sources[key] = (await offline._media(key, asset, _check)).path;
      } else {
        sources[key] = (await _asset(
          cache, trustedCatalog, key,
          downloadStarted: downloadStarted,
          downloadProgress: downloadProgress,
        )).path;
      }
    }
    _check();
    progress?.call('Putting your selected sections together…');
    sourceProgress?.call(null); // A null source reports assembly after verification.
    // Keep only the active and next assembled session; sources are separately reusable.
    final playback = Directory('${root.path}/smart-play-working');
    await playback.create(recursive: true);
    final file = await playback.createTemp('session-');
    try {
      final output = File('${file.path}/session.flac');
      await writeSmartFlac(output, rows, sources, check: _check);
      _check();
      return output;
    } catch (_) {
      await file.delete(recursive: true);
      rethrow;
    }
  }
}

List<List<dynamic>> planSmartPackets(
  Map<String, dynamic> index,
  String revision,
  String functionId,
  Map<String, String> choices,
) {
  if (index['revision'] != revision ||
      index['rate'] != 44100 ||
      choices.isEmpty)
    _invalid();
  final original = (index['master'] as List).cast<List<dynamic>>();
  if (original.isEmpty ||
      original.any(
        (row) => row.length != 5 || row[0] != 'original-$functionId',
      ))
    _invalid();
  final rows = <List<dynamic>>[];
  final used = <String>{};
  var position = 0;
  for (final checkpoint in index['checks'] as List) {
    final control = checkpoint['control'] as String;
    final choice = choices[control];
    if (choice == null) continue;
    if (!used.add(control)) _invalid();
    final edit = checkpoint['options'][choice];
    if (edit == null) _invalid();
    final from = edit['from'] as int, to = edit['to'] as int;
    if (from < position || from > to || to > original.length) _invalid();
    rows.addAll(original.getRange(position, from));
    final replacement = (edit['packets'] as List).cast<List<dynamic>>();
    if (replacement.any(
      (r) =>
          r.length != 5 ||
          (r[0] != -1 &&
              (r[0] is! String ||
                  ((r[0] as String).startsWith('original-') &&
                      r[0] != 'original-$functionId'))),
    ))
      _invalid();
    final delta =
        replacement.fold<int>(0, (sum, row) => sum + (row[3] as int)) -
        original
            .getRange(from, to)
            .fold<int>(0, (sum, row) => sum + (row[3] as int));
    if (delta != edit['frames']) _invalid();
    rows.addAll(replacement);
    position = to;
  }
  if (used.length != choices.length) _invalid();
  rows.addAll(original.skip(position));
  if (rows.length > 100000) _invalid();
  return rows;
}

List<int> _number(int value) {
  if (value < 128) return [value];
  for (var n = 2; n < 8; n++) {
    if (value < (1 << (5 * n + 1))) {
      return [
        256 - (1 << (8 - n)) + (value >> (6 * (n - 1))),
        for (var i = n - 2; i >= 0; i--) 128 + ((value >> (6 * i)) & 63),
      ];
    }
  }
  _invalid();
}

List<int> _table(int bits, int poly) => List.generate(256, (i) {
  var x = i << (bits - 8);
  for (var j = 0; j < 8; j++) {
    x = ((x << 1) & ((1 << bits) - 1)) ^ ((x >> (bits - 1)) != 0 ? poly : 0);
  }
  return x;
});
final _crc8 = _table(8, 7), _crc16 = _table(16, 0x8005);
int _checksum(Uint8List bytes, int end, {required bool header}) {
  var crc = 0;
  if (header) {
    for (var i = 0; i < end; i++) {
      crc = _crc8[bytes[i] ^ crc];
    }
  } else {
    for (var i = 0; i < end; i++) {
      crc = ((crc << 8) & 65535) ^ _crc16[bytes[i] ^ (crc >> 8)];
    }
  }
  return crc;
}

Uint8List rebaseSmartFrame(
  Uint8List old,
  int position,
  int samples,
  int priorWidth,
) {
  if (old.length < 10 ||
      old[0] != 255 ||
      (old[1] != 248 && old[1] != 249) ||
      (old[3] & 1) != 0)
    _invalid();
  final type = old[2] >> 4, rate = old[2] & 15, first = old[4];
  var width = 1;
  if (first >= 128) {
    width = 0;
    for (var n = 2; n <= 7; n++) {
      if ((first & (128 >> n)) == 0) {
        width = n;
        break;
      }
    }
  }
  final i = 4 + width;
  if (width == 0 || width != priorWidth || type == 0 || i + 2 >= old.length)
    _invalid();
  final extra = type == 6
      ? 1
      : type == 7
      ? 2
      : 0;
  final n = switch (type) {
    1 => 192,
    6 => old[i] + 1,
    7 => old[i] * 256 + old[i + 1] + 1,
    >= 8 => 256 << (type - 8),
    _ => 576 << (type - 2),
  };
  final end =
      i +
      extra +
      (rate == 12
          ? 1
          : (rate == 13 || rate == 14)
          ? 2
          : 0);
  if (end >= old.length - 2 ||
      n != samples ||
      _checksum(old, end, header: true) != old[end] ||
      _checksum(old, old.length - 2, header: false) !=
          old[old.length - 2] * 256 + old.last)
    _invalid();
  final number = _number(position);
  final head = Uint8List.fromList([
    255,
    249,
    old[2],
    old[3],
    ...number,
    ...old.getRange(i, end),
  ]);
  final result = Uint8List(old.length + number.length - width)
    ..setAll(0, head)
    ..[head.length] = _checksum(head, head.length, header: true)
    ..setRange(
      head.length + 1,
      old.length + number.length - width - 2,
      old,
      end + 1,
    );
  final crc = _checksum(result, result.length - 2, header: false);
  result[result.length - 2] = crc >> 8;
  result[result.length - 1] = crc & 255;
  return result;
}

Future<void> writeSmartFlac(
  File output,
  List<List<dynamic>> rows,
  Map<String, String> paths, {
  void Function()? check,
}) async {
  var count = 0, min = 65535, max = 0;
  for (final r in rows) {
    final n = r[3] as int;
    if (n < 1 || n > 65535) _invalid();
    if (n > max) max = n;
    if (n < min) min = n;
    count += n;
  }
  if (count <= 0 || count >= (1 << 36)) _invalid();
  if (min < 16) min = 16;
  if (max < 16) max = 16;
  final header = ByteData(42)
    ..setUint32(0, 0x664c6143)
    ..setUint32(4, 0x80000022)
    ..setUint16(8, min)
    ..setUint16(10, max)
    ..setUint64(18, (44100 << 44) | (1 << 41) | (15 << 36) | count);
  final handles = <String, RandomAccessFile>{};
  final sink = await output.open(mode: FileMode.write);
  try {
    await sink.writeFrom(header.buffer.asUint8List());
    var at = 0, size = 42;
    String? bufferedPath;
    var blockStart = 0;
    var block = Uint8List(0);
    final pending = BytesBuilder(copy: false);
    for (final row in rows) {
      check?.call();
      final int n = row[3] as int, oldSize = row[2] as int;
      if (oldSize <= 0 || oldSize > 65536) _invalid();
      final Uint8List packet;
      if (row[0] == -1) {
        packet = base64Decode(row[1] as String);
      } else {
        final path = paths[row[0]];
        if (path == null) _invalid();
        final offset = row[1] as int;
        if (offset < 0) _invalid();
        if (path != bufferedPath ||
            offset < blockStart ||
            offset + oldSize > blockStart + block.length) {
          final file = handles[path] ??= await File(path).open();
          await file.setPosition(offset);
          block = await file.read(1024 * 1024);
          blockStart = offset;
          bufferedPath = path;
        }
        if (offset + oldSize > blockStart + block.length) _invalid();
        packet = Uint8List.sublistView(
          block,
          offset - blockStart,
          offset - blockStart + oldSize,
        );
      }
      if (packet.length != oldSize) _invalid();
      final frame = rebaseSmartFrame(packet, at, n, row[4] as int);
      size += frame.length;
      if (size > _limit) _invalid();
      pending.add(frame);
      if (pending.length >= 512 * 1024) {
        await sink.writeFrom(pending.takeBytes());
      }
      at += n;
    }
    if (pending.isNotEmpty) await sink.writeFrom(pending.takeBytes());
    await sink.flush();
  } finally {
    await sink.close();
    for (final handle in handles.values) {
      await handle.close();
    }
  }
}
