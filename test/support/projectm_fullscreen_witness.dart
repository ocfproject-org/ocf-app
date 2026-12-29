// SPDX-License-Identifier: Apache-2.0
// Test-only widget ownership witness shared by the actual native integration
// route and its host-level transition regression. Not part of app code.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/labs_projectm_session.dart';
import 'package:ocf_preview/labs_projectm_viewer.dart';

class ProjectMFullscreenWitness {
  const ProjectMFullscreenWitness({required this.allIds, required this.visibleIds,
    required this.inlineIds, required this.fullIds, required this.keyedIds,
    required this.inlineCount, required this.viewerCount, required this.audioPlaying});
  final List<int> allIds, visibleIds, inlineIds, fullIds, keyedIds;
  final int inlineCount, viewerCount;
  final bool audioPlaying;

  static ProjectMFullscreenWitness inspect(WidgetTester tester) {
    final all = find.byType(Texture, skipOffstage: false);
    final visible = find.byType(Texture);
    final inline = find.byType(LabsProjectMInline, skipOffstage: false);
    final viewer = find.byType(LabsProjectMViewer, skipOffstage: false);
    final keyed = find.byKey(const ValueKey('labs-projectm-texture'), skipOffstage: false);
    List<int> ids(Finder finder) => tester.widgetList<Texture>(finder).map((w) => w.textureId).toList();
    final inlineCount = inline.evaluate().length;
    return ProjectMFullscreenWitness(
      allIds: ids(all), visibleIds: ids(visible),
      inlineIds: ids(find.descendant(of: inline, matching: all, skipOffstage: false)),
      fullIds: ids(find.descendant(of: viewer, matching: all, skipOffstage: false)),
      keyedIds: ids(keyed), inlineCount: inlineCount, viewerCount: viewer.evaluate().length,
      audioPlaying: inlineCount == 1 && tester.widget<LabsProjectMInline>(inline).audioPlaying,
    );
  }

  // During the Cupertino reverse transition two presentation widgets may
  // temporarily display the exact same native texture. Neither a new ID nor
  // a missing playback owner may be accepted, even transiently.
  bool preservesIdentity(int expected) => inlineCount == 1 && audioPlaying &&
      allIds.every((id) => id == expected) && keyedIds.every((id) => id == expected);

  bool settled(int expected, {required bool fullscreen}) => preservesIdentity(expected) &&
      allIds.length == 1 && visibleIds.length == 1 && keyedIds.length == 1 &&
      viewerCount == (fullscreen ? 1 : 0) &&
      fullIds.length == (fullscreen ? 1 : 0) && inlineIds.length == (fullscreen ? 0 : 1);

  Map<String, Object> diagnostics() => {
    'allTextureCount': allIds.length,
    'allTextureIds': allIds.take(8).toList(),
    'visibleTextureCount': visibleIds.length,
    'keyedTextureCount': keyedIds.length,
    'inlineTextureCount': inlineIds.length,
    'fullTextureCount': fullIds.length,
    'inlineCount': inlineCount,
    'viewerCount': viewerCount,
    'audioPlaying': audioPlaying,
  };
}
