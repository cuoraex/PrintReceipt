# Keep Google ML Kit & Text Recognition classes from R8 stripping/obfuscation
# (prevents NullPointerException during OCR in release builds).
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
-keep class com.google.android.gms.vision.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google.android.odml.** { *; }
-keep class com.google.firebase.components.** { *; }
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod

# google_mlkit_text_recognition references optional non-Latin scripts
# that PrintReceipt does not use (we only use TextRecognitionScript.latin).
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
