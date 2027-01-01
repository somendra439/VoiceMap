import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Flutter supplies each dart-define as base64. Never print or store its value.
val liveMaps = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(',').any { encoded ->
        String(Base64.getDecoder().decode(encoded), Charsets.UTF_8)
            .matches(Regex("""MAPBOX_ACCESS_TOKEN=pk\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+"""))
    }

android {
    buildFeatures { buildConfig = true }
    if (!liveMaps) {
        // INTERNET for Flutter debugging is already declared in main.
        sourceSets.matching { it.name in setOf("debug", "profile", "release") }.all {
            manifest.srcFile("src/standalone/AndroidManifest.xml")
        }
    }
    namespace = "dev.voicemap.voicemap"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        buildConfigField("boolean", "LIVE_MAPS", liveMaps.toString())
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.voicemap.voicemap"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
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
