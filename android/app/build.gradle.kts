plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.matchsystems.match_education"
    // Pinned rather than following flutter.compileSdkVersion: the SDK here
    // installs API 37 into an "android-37.0" directory that Gradle cannot
    // resolve by its "android-37" hash string.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // مطلوب لـ flutter_local_notifications: تستعمل واجهات التاريخ والوقت
        // الحديثة، والتشغيل على أندرويد الأقدم يحتاج ترجمتها إلى ما يفهمه.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.matchsystems.match_education"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO للنشر: استبدل مفتاح التصحيح بمفتاح إصدار حقيقي
            // (keystore) قبل الرفع إلى Google Play.
            signingConfig = signingConfigs.getByName("debug")

            // تصغير الحزمة وتشويش الأسماء: يقلّل الحجم ويصعّب الهندسة
            // العكسية على من يفكّ الـ APK.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
        debug {
            // لا تشويش في التصحيح حتى تبقى آثار الأعطال مقروءة.
            isMinifyEnabled = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // يرافق isCoreLibraryDesugaringEnabled أعلاه.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
