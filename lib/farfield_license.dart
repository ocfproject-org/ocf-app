// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

void registerFarfieldLicense() {
  LicenseRegistry.addLicense(() async* {
    const directory = 'native/third_party/farfield';
    final notice = await rootBundle.loadString('$directory/NOTICE');
    final license = await rootBundle.loadString('$directory/LICENSE');
    yield LicenseEntryWithLineBreaks(const ['Farfield'], '$notice\n$license');
  });
}
