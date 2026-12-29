# Release builds shrink the code (R8). flutter_local_notifications reads its saved data with Gson, which needs these kept
# (without them cancelling a notification fails in a release build).
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.dexterous.** { *; }
-keep class com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.reflect.TypeToken
