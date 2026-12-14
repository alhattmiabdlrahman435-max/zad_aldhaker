# Keep notification receivers, Flutter embedding, and Tilawa/ONNX Runtime JNI classes under R8 minification
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.zadaldhaker.app.** { *; }
-keep class dev.tilawa.** { *; }
-keep class ai.onnxruntime.** { *; }
-dontwarn org.slf4j.**
