// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:file_selector_linux/file_selector_linux.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:file_selector_windows/file_selector_windows.dart';

FileSelectorPlatform desktopFileSelector() {
  if (Platform.isWindows) return FileSelectorWindows();
  if (Platform.isLinux) return FileSelectorLinux();
  throw UnsupportedError('The desktop file picker is not available here.');
}
