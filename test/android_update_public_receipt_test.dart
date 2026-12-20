// SPDX-License-Identifier: Apache-2.0

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/android_update_inventory.dart';
import 'package:ocf_preview/direct_release_selection.dart';

import 'android_update_inventory_test.dart' show asset;

void main() {
  final fixture = Platform.environment['OCF_ANDROID_PUBLIC_RECEIPT_FIXTURE'];
  test('real public inventory and a locally verified post-signing receipt', () {
    const tag = 'v0.1.0-alpha.232';
    const InstalledDirectChannel installed = (
      directDistribution: true,
      includePrereleases: true,
      platform: 'android',
      architecture: 'arm64-v8a',
      identity: 'org.ocfproject.ocf.preview',
      signerSha256:
          '768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c',
      build: 2228,
      system: 35,
    );
    final actual = File('$fixture/inventory.json').readAsBytesSync();
    final older = parseAndroidUpdateReleases(actual, installed);
    expect(older.map((candidate) => candidate.tag), [
      'v0.1.0-alpha.224',
      'v0.1.0-alpha.223',
    ]);
    for (final candidate in older) {
      final alpha = candidate.tag.split('.').last;
      final olderReceipt = File('$fixture/receipt-$alpha.json')
          .readAsBytesSync();
      expect(
        verifyAndroidUpdateReceipt(candidate, olderReceipt, installed),
        isNull,
      );
    }
    final body = File('$fixture/receipt.json').readAsBytesSync();
    final receipt = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    final entry = (receipt['assets'] as List).single as Map<String, dynamic>;
    final apk = File('$fixture/${entry['file']}');
    expect(entry['sha256'], sha256.convert(apk.readAsBytesSync()).toString());
    expect(entry['bytes'], apk.lengthSync());
    expect(entry['minimumSdk'], 24);

    AndroidUpdateRelease withReceipt(List<int> bytes) {
      final inventory = jsonDecode(utf8.decode(actual)) as List;
      final release = inventory.singleWhere((r) => r['tag_name'] == tag);
      (release['assets'] as List).add(
        asset(
          tag,
          androidUpdateReceiptName,
          sha256.convert(bytes).toString(),
          bytes.length,
        ),
      );
      return parseAndroidUpdateReleases(
        utf8.encode(jsonEncode(inventory)),
        installed,
      ).singleWhere((candidate) => candidate.tag == tag);
    }

    final candidate = withReceipt(body);
    expect(candidate.tag, tag);
    expect(verifyAndroidUpdateReceipt(candidate, body, installed)?.build, 2232);
    expect(
      verifyAndroidUpdateReceipt(candidate, [...body, 10], installed),
      isNull,
    );
    for (final key in ['sha256', 'signerSha256']) {
      final original = entry[key];
      entry[key] = 'f' * 64;
      final wrong = utf8.encode(jsonEncode(receipt));
      expect(
        verifyAndroidUpdateReceipt(withReceipt(wrong), wrong, installed),
        isNull,
        reason: key,
      );
      entry[key] = original;
    }
  }, skip: fixture == null ? 'No local public-release receipt fixture' : false);
}
