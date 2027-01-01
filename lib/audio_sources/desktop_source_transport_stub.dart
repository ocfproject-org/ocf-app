// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';

bool get desktopSourceTransportEnabled => false;
MethodChannel get desktopSourceMethods =>
    const MethodChannel('ocf/private-audio-sources');
EventChannel get desktopSourceEvents =>
    const EventChannel('ocf/private-audio-sources/progress');
MethodChannel get desktopBookmarkMethods =>
    const MethodChannel('ocf/private-audio-source-bookmarks');
