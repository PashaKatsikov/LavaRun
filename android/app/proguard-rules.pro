# Flutter engine + generated registrant
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.plugins.webviewflutter.** { *; }

# Play Core (deferred components / split installs)
-dontwarn com.google.android.play.core.**

# Firebase messaging + app check
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**

# AppsFlyer SDK
-keep class com.appsflyer.** { *; }
-dontwarn com.appsflyer.**

# Keep native entry points
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep Parcelable creators
-keep class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}

# Drop verbose logging in release
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
