#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Mark only a disposable Simulator source archive. Never production."""
import pathlib
import sys

root, source = map(lambda p: pathlib.Path(p).resolve(), sys.argv[1:3])
path = root / "ios/Flutter/Debug.xcconfig"
text = path.read_text()
if "OCF_IOS_PROJECTM_PROOF" in text or not text.startswith('#include "Generated.xcconfig"'):
    raise SystemExit("Expected exact unmarked Debug.xcconfig")
if "\n" in str(source) or "$" in str(source) or '"' in str(source):
    raise SystemExit("Unsupported source path")
path.write_text(text + """
// Disposable Simulator-only ProjectM proof. Not committed in normal builds.
OCF_IOS_PROJECTM_PROOF = 1
OCF_IOS_PROJECTM_SOURCE = """ + str(source) + """
GCC_PREPROCESSOR_DEFINITIONS = $(inherited) OCF_IOS_PROJECTM_PROOF=1
HEADER_SEARCH_PATHS = $(inherited) "$(DERIVED_FILE_DIR)/ocf-projectm-proof/include"
OCF_IOS_PROJECTM_PROOF_LDFLAGS = -F "$(DERIVED_FILE_DIR)/ocf-projectm-proof/frameworks" -framework projectM -framework OpenGLES -framework CoreVideo -lz
""")
