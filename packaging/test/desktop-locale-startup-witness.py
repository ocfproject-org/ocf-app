#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
# Disposable witness after the same production admission call; no admission override.
import pathlib
import sys
p = pathlib.Path(sys.argv[1]) / "lib/main.dart"
raw = p.read_text()
anchor = "    ).then((admitted) {\n      runApp(admitted == null"
assert raw.count(anchor) == 1
raw = raw.replace(anchor, """    ).then((admitted) {
      final witness = Platform.environment['OCF_LOCALE_QA_WITNESS'];
      if (witness != null) {
        final admittedCount = admitted?.languageChoices.length ?? 2;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          File(witness).writeAsStringSync('first-frame:$admittedCount');
        });
      }
      runApp(admitted == null""")
p.write_text(raw)
