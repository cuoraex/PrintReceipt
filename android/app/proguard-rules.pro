# google_mlkit_text_recognition references optional non-Latin scripts
# that PrintReceipt does not use (we only use TextRecognitionScript.latin).
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
