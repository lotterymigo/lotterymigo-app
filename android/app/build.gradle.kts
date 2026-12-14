plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.lotterymigo.lotterymigo"
    // androidx.core 1.19.0 (pulled in by the Flutter 3.50 toolchain) requires
    // compiling against Android API 37+. Flutter's default is still 36, so
    // pin it here; Codemagic build #2 failed on this (Dec 11, 2026).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications needs core library desugaring;
        // Codemagic build #3 failed checkReleaseAarMetadata without it (Dec 11, 2026).
        isCoreLibraryDesugaringEnabled = true
    }

    lint {
        // Release lint (lintVital) crashes on camera_android_camerax with newer
        // AGP: NoSuchMethodError List.removeLast() in lint's JavaDocParser.
        // The release build does not need the lint gate; Codemagic build #5
        // failed on this (Dec 11, 2026).
        checkReleaseBuilds = false
    }

    // (desugar library added in the dependencies block after the android block)

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.lotterymigo.lotterymigo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            // Codemagic injects these env vars when android_signing is set
            // in codemagic.yaml. Locally they are unset, so fall back to
            // debug keys below.
            val keystorePath = System.getenv("CM_KEYSTORE_PATH")
            if (keystorePath != null) {
                storeFile = file(keystorePath)
                storePassword = System.getenv("CM_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("CM_KEY_ALIAS")
                keyPassword = System.getenv("CM_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Release-signed on Codemagic (Play Store); debug keys locally
            // so `flutter run --release` still works.
            signingConfig = if (System.getenv("CM_KEYSTORE_PATH") != null) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8 runs on release builds; point it at our keep rules so it does
            // not strip ML Kit classes (build #4 failed minifyReleaseWithR8).
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
