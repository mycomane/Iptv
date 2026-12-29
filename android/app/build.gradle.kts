import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.mycomane.iptv"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.mycomane.iptv"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // mpv arrive pour tous les processeurs : on ne garde que ceux demandés par
    // `--target-platform`.
    (project.findProperty("target-platform") as String?)?.split(",")?.let { wanted ->
        packaging.jniLibs.excludes += mapOf(
            "android-arm" to "armeabi-v7a",
            "android-arm64" to "arm64-v8a",
            "android-x64" to "x86_64",
            "android-x86" to "x86",
        ).filterKeys { it !in wanted }.values.map { "lib/$it/**" }
    }

    // La version des magasins n'installe rien elle-même : Google l'interdit.
    val dartDefines = (project.findProperty("dart-defines") as String? ?: "")
        .split(",").filter { it.isNotEmpty() }
        .map { String(Base64.getDecoder().decode(it)) }
    if ("BOUTIQUE=true" in dartDefines) {
        for (type in listOf("debug", "release")) {
            sourceSets.getByName(type).manifest.srcFile("src/boutique/AndroidManifest.xml")
        }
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

dependencies {
    // Déjà tirée par purchases_flutter : garder la même version.
    implementation("com.android.billingclient:billing:9.2.1")
}

flutter {
    source = "../.."
}
