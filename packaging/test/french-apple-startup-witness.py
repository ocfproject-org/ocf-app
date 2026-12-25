#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# Instrument only a scratch source archive, observe production admission result.
import pathlib
import sys
p = pathlib.Path(sys.argv[1]) / "lib/main.dart"
raw = p.read_text()
anchor = "    ).then((admitted) {\n      runApp(admitted == null"
assert raw.count(anchor) == 1
raw = raw.replace(anchor, """    ).then((admitted) {
      final choices = admitted?.languageChoices.map((choice) => choice.name).join(',') ?? 'device,english';
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final value = 'first-frame:$choices';
        debugPrint('OCF_APPLE_LOCALE_QA $value');
        final root = await const MethodChannel(
          'org.ocfproject.ocf.preview/files',
        ).invokeMethod<String>('appData');
        if (root != null) {
          File('$root/.ocf-apple-locale-qa').writeAsStringSync(value);
        }
      });
      runApp(admitted == null""")
p.write_text(raw)
