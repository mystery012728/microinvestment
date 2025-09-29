# Keep all WebRTC classes to prevent method/field stripping in release builds
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**

# (Optional) Common networking libs used by dependencies
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
