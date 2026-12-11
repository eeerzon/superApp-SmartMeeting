plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.smart_meeting_controller"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.smart_meeting_controller"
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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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

// Salin APK release jadi "Smart App v<versi>.apk" (versi dari pubspec.yaml),
// mis. build/app/outputs/flutter-apk/Smart App v0.1.0.apk.
// Nama asli app-release.apk tetap ada karena dicari oleh `flutter build apk`.
afterEvaluate {
    val versionName = android.defaultConfig.versionName
    val outputDir = layout.buildDirectory.dir("outputs/flutter-apk")
    tasks.named("assembleRelease") {
        doLast {
            val apk = layout.buildDirectory
                .file("outputs/apk/release/app-release.apk").get().asFile
            if (apk.exists()) {
                val target = outputDir.get().file("Smart App v$versionName.apk").asFile
                target.parentFile.mkdirs()
                apk.copyTo(target, overwrite = true)
                println("APK: ${target.absolutePath}")
            }
        }
    }
}
