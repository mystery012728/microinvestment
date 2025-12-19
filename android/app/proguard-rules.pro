# Keep all WebRTC classes to prevent method/field stripping in release builds
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**

# (Optional) Common networking libs used by dependencies
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**

# Razorpay ProGuard rules
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
