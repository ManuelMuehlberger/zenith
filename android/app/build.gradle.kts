import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

// The permanent release key. CI passes both variables, a local build neither.
val releaseKeystorePath = System.getenv("ANDROID_KEYSTORE_PATH").orEmpty()
val releaseKeystorePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD").orEmpty()
val hasReleaseKey = releaseKeystorePath.isNotEmpty() || releaseKeystorePassword.isNotEmpty()

// What --dart-define gives to the Dart side, as Flutter hands it on.
fun dartDefine(name: String): String =
    (project.findProperty("dart-defines") as String?).orEmpty().split(",").filter { it.isNotEmpty() }
        .map { String(Base64.getDecoder().decode(it)) }
        .firstOrNull { it.startsWith("$name=") }?.substringAfter("=").orEmpty()

val oneDriveClient = dartDefine("ONEDRIVE_CLIENT")

android {
    namespace = "com.example.workout_tracker"
    compileSdk = 37
    // libsodium is built with it, for minSdk. NDK 28 knows nothing above 35.
    ndkVersion = "30.0.16248370"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.workout_tracker"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Live Updates came with Android 16.
        minSdk = 36
        // The page of Microsoft leads back to it, see SignInActivity and oneDriveRedirect in Dart.
        manifestPlaceholders["hasOneDrive"] = "${oneDriveClient.isNotEmpty()}"
        manifestPlaceholders["oneDriveScheme"] = "msal$oneDriveClient"
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                // Never fall back to the debug key when a key was meant to be used.
                require(releaseKeystorePath.isNotEmpty() && releaseKeystorePassword.isNotEmpty()) {
                    "Set both ANDROID_KEYSTORE_PATH and ANDROID_KEYSTORE_PASSWORD, or neither."
                }
                val keystore = file(releaseKeystorePath)
                require(keystore.isFile) { "ANDROID_KEYSTORE_PATH names no file: $keystore" }
                storeFile = keystore
                storeType = "pkcs12"
                storePassword = releaseKeystorePassword
                keyAlias = "zenith"
                keyPassword = releaseKeystorePassword
            }
        }
    }

    buildTypes {
        release {
            // Without the key, the debug key, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Signs in to Google for the automatic backup, see GoogleBridge.
    // https://developer.android.com/identity/authorization
    implementation("com.google.android.gms:play-services-auth:22.0.0")
    // The browser above the app, see SignInBridge.
    implementation("androidx.browser:browser:1.8.0")
    testImplementation("junit:junit:4.13.2")
    // Android's own classes only throw in tests outside a device.
    testImplementation("org.json:json:20250517")
}
