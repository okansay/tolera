import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ── Release signing config ─────────────────────────────────────────────
// Loaded from android/key.properties (gitignored). The file ships only on
// the build machine — losing it means the next release can't be signed
// with the same key, which means Play Store will reject the upload.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.turkpediatri.tolera"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications (and other plugins targeting
        // newer Java APIs while we still support older Android versions). Adds
        // a tiny .jar that shims missing JDK 8+ classes on devices < API 26.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.turkpediatri.aitakip"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Production signing config — uses the keystore declared in
        // android/key.properties. When that file is absent (e.g. on a
        // fresh clone), the block is silently skipped and the release
        // build falls back to the debug key (so dev builds still work).
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                // Falls through for developers without the production
                // keystore — `flutter run --release` keeps working with
                // the debug key on a contributor's machine.
                signingConfigs.getByName("debug")
            }
            // Apply our custom keep rules on top of the default Android +
            // Flutter ones. Without proguard-rules.pro, R8 strips generic
            // signatures and flutter_local_notifications' Gson-based
            // schedule persistence crashes silently.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Pairs with `isCoreLibraryDesugaringEnabled = true` above. Version
    // 2.1.4+ is required by flutter_local_notifications 19.x.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
