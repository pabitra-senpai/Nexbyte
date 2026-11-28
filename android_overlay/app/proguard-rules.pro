# R8 / ProGuard rules for Nexbyte release builds.
# Copied to android/app/ by tools/setup_android.sh (together with the rest of android_overlay/).
# If a release build ever breaks, set isMinifyEnabled / isShrinkResources to false in build.gradle.kts.

# Annotations and generic signatures are read by Jackson at run time.
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod

# yt-dlp / FFmpeg engine (youtubedl-android). It unpacks Python and FFmpeg, runs yt-dlp
# and parses JSON with Jackson. Kept whole: this library is small, the native
# binaries inside it are not touched by R8 anyway.
-keep class com.yausername.** { *; }
-keep class com.fasterxml.jackson.** { *; }
-dontwarn com.fasterxml.jackson.**

# Archive and file helpers used while the engine is unpacked / updated.
-keep class org.apache.commons.compress.** { *; }
-keep class org.apache.commons.io.** { *; }
-dontwarn org.apache.commons.compress.**
-dontwarn org.apache.commons.io.**
-dontwarn org.tukaani.xz.**
-dontwarn com.github.luben.zstd.**
-dontwarn org.brotli.dec.**
-dontwarn javax.annotation.**
-dontwarn java.lang.invoke.StringConcatFactory
