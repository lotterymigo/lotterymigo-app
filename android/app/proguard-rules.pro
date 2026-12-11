# ProGuard / R8 keep rules for the release build.
# Codemagic build #4 failed in :app:minifyReleaseWithR8: R8 strips the
# Google ML Kit text-recognizer option classes (Chinese, Devanagari,
# Japanese, Korean TextRecognizerOptions) that google_mlkit_text_recognition
# references. Keep the whole ML Kit surface so the release AAB builds.
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**
