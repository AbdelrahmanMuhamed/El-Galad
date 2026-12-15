# الحزم اللي بتستخدم الانعكاس (reflection) أو JNI لازم تفضل بأسمائها.
-keep class io.flutter.** { *; }
-keep class net.zetetic.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# بنسيب أسماء الاستثناءات عشان أي تقرير كراش يفضل مقروء.
-keepattributes Exceptions,InnerClasses,Signature,*Annotation*

# محرك Flutter بيشاور على Play Core بتاعة الـdeferred components.
# التطبيق ده ما بيستخدمش الخاصية دي، والمكتبة مش موجودة،
# فبنسكّت R8 بدل ما يوقف البناء.
-dontwarn com.google.android.play.core.**
-keep class io.flutter.embedding.engine.deferredcomponents.** { *; }
-keep class io.flutter.embedding.android.FlutterPlayStoreSplitApplication { *; }
