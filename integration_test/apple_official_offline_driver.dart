// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(responseDataCallback: (data) async {
  final destination = Platform.environment['OCF_PARITY_RECEIPT'];
  if (destination == null || data == null) {
    throw StateError('Missing Simulator parity receipt.');
  }
  await File(destination).writeAsString(jsonEncode(data), flush: true);
});
