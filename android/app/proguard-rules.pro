# Platform media controls use JNI to operate the shared native engine.
-keep class org.ocfproject.ocf.preview.OcfPlaybackService {
    native <methods>;
}
