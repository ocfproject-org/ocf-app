// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Structural regressions only, not proof of native compilation, secrecy,
// provider interoperability or installed behavior.
void main() {
  test('SDK source is admitted only to exact supported ABI and channel routes', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('getByName("main").java.srcDirs("../audio-sources/bridge"'));
    expect(gradle, contains('check(privateAudioSources == audioSourcesDartDefines.contains("OCF_PRIVATE_AUDIO_SOURCES=true"))'));
    expect(gradle, contains('check(publicAudioSources || publicSourcesNativeDir == null)'));
    expect(gradle, contains('githubPreviewInstaller && previewUnsigned && !storeUnsigned'));
    expect(gradle, contains('f7d19443145cde0e9de2d70ae66543451b76f5d0e17bd4d542ab95466a4e2aad'));
    expect(gradle, isNot(contains('sdk-reference')));
    expect(gradle, contains('check(!(privateAudioSources && publicAudioSources))'));
    expect(gradle, contains('val playSources = storeUnsigned && !githubPreviewInstaller && !previewUnsigned'));
    expect(gradle, contains('check(nativeDir.list()?.toSet() == expectedAbis)'));
    expect(gradle, contains('receipt["abi"] == abi'));
    expect(gradle, contains('if (audioSourcesEnabled) {\n            getByName("main").java.srcDirs("src/audioSources/kotlin", "src/audioSources/java")'));
    expect(gradle, isNot(contains('src/githubPreview/java')));
    expect(gradle, contains('check(publicAudioSources == audioSourcesDartDefines.contains("OCF_PUBLIC_AUDIO_SOURCES=true"))'));
    expect(gradle, contains('if (audioSourcesEnabled) packaging.jniLibs.keepDebugSymbols.add("**/libmega.so")'));
    expect(File("android/audio-sources/sdk-artifacts/wrapper/nz/mega/sdk/MegaApiSwing.java").existsSync(), isFalse);
    expect(File("android/audio-sources/sdk-artifacts/desktop-reference/nz/mega/sdk/MegaApiSwing.java").existsSync(), isFalse);
    expect(gradle, isNot(contains('java.exclude(')));
    expect(gradle, contains('minSdk = 24'));
  });

  test('dedicated SDK minimizes supported logging without modifying guest account settings', () {
    final dedicated = File('android/audio-sources/bridge/nz/mega/sdk/OcfDedicatedPublicFolderApi.java').readAsStringSync();
    expect(dedicated,contains('MegaApi.setLogJSON(MegaApi.JSON_LOG_NONE)'));
    expect(dedicated,contains('MegaApi.getLogJSON() != MegaApi.JSON_LOG_NONE'));
    expect(dedicated,contains('megaApi.setLogExtraForModules(false, false)'));
    expect(dedicated,isNot(contains('setCookie')));
  });

  test('held bridge uses SDK folder and selected transfer entry points', () {
    final bridge = File('android/audio-sources/bridge/org/ocfproject/ocf/'
        'preview/sources/MegaFolderBridge.java').readAsStringSync();
    for (final call in ['api.loginToFolder(', 'api.fetchNodes(',
      'api.getRootNode()', 'api.getChildren(', 'api.startDownload(',
      'api.decryptPasswordProtectedLink(', 'token.cancel()',
      'MegaTransfer.COLLISION_CHECK_ALWAYSERROR']) {
      expect(bridge, contains(call), reason: call);
    }
    for (final forbidden in ['request.getLink(', 'request.getPassword(',
      'System.out.', 'printStackTrace(', 'android.util.Log',
      'api.login(', 'api.startUpload(', 'api.createAccount(']) {
      expect(bridge, isNot(contains(forbidden)), reason: forbidden);
    }
  });

  test('native callbacks retain closed errors and completed-file ownership', () {
    final bridge = File('android/audio-sources/bridge/org/ocfproject/ocf/'
        'preview/sources/MegaFolderBridge.java').readAsStringSync();
    expect(bridge, contains('terminalFailure(stopped, error.getErrorCode(), temporaryFailure)'));
    expect(bridge, contains('temporaryFailure = transferFailure(error.getErrorCode())'));
    expect(bridge, contains('unclaimed.put(complete, directory)'));
    expect(bridge, contains('public synchronized void disposeUnclaimed(File file)'));
    expect(bridge, contains('public synchronized void claim(File file)'));
    expect(bridge, isNot(contains('error.getErrorString(')));
  });

  test('private channel admission remains closed and carries no SDK defaults', () {
    final channel = File('android/app/src/audioSources/kotlin/org/ocfproject/'
        'ocf/preview/sources/SourceChannel.java').readAsStringSync();
    expect(channel, contains('return new SourceChannel(engine, null);'));
    expect(channel, contains('BuildConfig.OCF_PRIVATE_AUDIO_SOURCES'));
    expect(channel, contains('PrivateMegaSourceFactory'));
    expect(channel, contains('Build.VERSION.SDK_INT >= 28'));
    expect(channel, contains('result.error(safeCode(error), null, null)'));
    expect(channel, isNot(contains('nz.mega.sdk')));
    final activity = File('android/app/src/main/kotlin/org/ocfproject/ocf/'
        'preview/MainActivity.kt').readAsStringSync();
    expect(activity, contains('if (BuildConfig.OCF_PRIVATE_AUDIO_SOURCES)'));
    expect(activity, contains('privateSourceChannel?.close()'));
  });

  test('SDK channel adapter only disposes opaque session-owned receipts', () {
    final backend = File('android/audio-sources/bridge/org/ocfproject/ocf/'
        'preview/sources/MegaSourceBackend.java').readAsStringSync();
    expect(backend, contains('File file = session.files.get(token)'));
    expect(backend, contains('session.bridge.disposeUnclaimed(file)'));
    expect(backend, contains('session.bridge.download(item, revision, decodeReserveBytes'));
    for (final forbidden in ['new File(', 'getErrorString(', 'System.out.',
      'printStackTrace(', 'android.util.Log', 'Thread.sleep(', 'scheduleAtFixedRate(']) {
      expect(backend, isNot(contains(forbidden)), reason: forbidden);
    }
  });
}
