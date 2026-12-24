# Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Platform configuration for android/app/proguard-rules.pro.

-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**






-dontwarn com.google.firebase.iid.**




-keep class io.flutter.plugins.sharedpreferences.** { *; }

# WorkManager / Room generated implementations (release minify crash fix)
-keep class androidx.work.** { *; }
-keep class * extends androidx.work.WorkDatabase { *; }
-keep class * extends androidx.work.ListenableWorker { <init>(...); }
-keep class * extends androidx.work.CoroutineWorker { <init>(...); }
-keep class * extends androidx.room.RoomDatabase { <init>(); *; }
-keep class * extends androidx.room.RoomDatabase_Impl { *; }
-keep class androidx.room.RoomDatabase_Impl { *; }
