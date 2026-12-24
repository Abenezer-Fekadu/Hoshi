plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.hoshi.hoshi"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Never change this: Android would treat the result as another app.
        applicationId = "dev.hoshi.hoshi"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Set by tools/build_apk.sh. Updates only install over a version that was
    // signed with the same key.
    val keystore = System.getenv("HOSHI_KEYSTORE")
    if (keystore != null) {
        signingConfigs.create("hoshi") {
            storeFile = file(keystore)
            storePassword = System.getenv("HOSHI_KEYSTORE_PASSWORD")
            keyAlias = "hoshi"
            keyPassword = System.getenv("HOSHI_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {
        release {
            // Without the key, `flutter run --release` still works.
            signingConfig = signingConfigs.getByName(if (keystore != null) "hoshi" else "debug")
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
    // For FileProvider.
    implementation("androidx.core:core:1.13.1")
    // The theme that the app lock needs on Android 8 and older.
    implementation("androidx.appcompat:appcompat:1.7.0")
}
