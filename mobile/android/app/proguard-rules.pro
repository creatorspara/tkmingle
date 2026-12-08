# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication

# flutter_local_notifications & scheduled alarm receivers
-keep class com.dexterous.** { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep <methods>;
}

# Firebase Messaging & Google Play Services
-keepattributes *Annotation*
-keepclassmembers class com.google.firebase.** { *; }
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# OkHttp / Supabase networking
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
