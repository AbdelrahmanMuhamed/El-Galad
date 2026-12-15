# الحزم اللي بتستخدم الانعكاس (reflection) أو JNI لازم تفضل بأسمائها.
-keep class io.flutter.** { *; }
-keep class net.zetetic.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# بنسيب أسماء الاستثناءات عشان أي تقرير كراش يفضل مقروء.
-keepattributes Exceptions,InnerClasses,Signature,*Annotation*
