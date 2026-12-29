// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview
import io.flutter.embedding.engine.FlutterEngine

// Ordinary Preview/Play and other non-Stillwater builds get no WebView class,
// asset, factory, or executable viewer.
@Suppress("UNUSED_PARAMETER")
fun registerStillwaterView(engine: FlutterEngine) {}
