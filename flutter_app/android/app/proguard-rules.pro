# ─── ProGuard / R8 keep rules for NefesAl release builds ────────────────
#
# Without these, R8 strips generic signatures and a handful of plugin
# internals, which crashes flutter_local_notifications' zonedSchedule
# with "TypeToken must be created with a type argument". The crash is
# silent in the release APK (caught by the plugin and surfaced as a
# PlatformException) so notifications simply don't fire.

# Gson uses TypeToken<T> at runtime — generic signatures must survive R8.
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# Gson runtime
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.TypeAdapter

# flutter_local_notifications: keeps the entire plugin including its
# data classes that Gson serializes. The plugin recommends this
# wholesale-keep approach in its README.
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**

# Firebase / Google Play Services — silence release-time warnings
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Kotlin coroutines (used by various plugins)
-dontwarn kotlinx.coroutines.**
