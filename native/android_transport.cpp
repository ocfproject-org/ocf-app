// SPDX-License-Identifier: Apache-2.0
#include "engine.h"
#include <jni.h>

extern "C" OCF_API ocf_engine* ocf_android_shared_engine() {
  // Exactly one process-lifetime engine for the Flutter activity and the
  // Android foreground service. Killing the process clears the session.
  static ocf_engine* const engine = ocf_engine_new();
  return engine;
}

extern "C" JNIEXPORT jint JNICALL
Java_org_ocfproject_ocf_preview_OcfPlaybackService_nativeState(JNIEnv*, jobject) {
  return ocf_state(ocf_android_shared_engine());
}
extern "C" JNIEXPORT jint JNICALL
Java_org_ocfproject_ocf_preview_OcfPlaybackService_nativePause(JNIEnv*, jobject) {
  return ocf_pause(ocf_android_shared_engine());
}
extern "C" JNIEXPORT jint JNICALL
Java_org_ocfproject_ocf_preview_OcfPlaybackService_nativeResume(JNIEnv*, jobject) {
  return ocf_resume(ocf_android_shared_engine());
}
extern "C" JNIEXPORT jint JNICALL
Java_org_ocfproject_ocf_preview_OcfPlaybackService_nativePauseForFocus(JNIEnv*, jobject) {
  return ocf_pause_for_audio_focus(ocf_android_shared_engine());
}
extern "C" JNIEXPORT jint JNICALL
Java_org_ocfproject_ocf_preview_OcfPlaybackService_nativeResumeFromFocus(JNIEnv*, jobject) {
  return ocf_resume_from_audio_focus(ocf_android_shared_engine());
}
extern "C" JNIEXPORT void JNICALL
Java_org_ocfproject_ocf_preview_OcfPlaybackService_nativeSetTemporaryDucking(
    JNIEnv*, jobject, jboolean ducked) {
  ocf_temporary_duck(ocf_android_shared_engine(), ducked == JNI_TRUE);
}
extern "C" JNIEXPORT jint JNICALL
Java_org_ocfproject_ocf_preview_OcfPlaybackService_nativeStop(JNIEnv*, jobject) {
  return ocf_stop(ocf_android_shared_engine());
}
