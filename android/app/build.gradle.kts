import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Upload key for Google Play (guide 26). CI sets the ANDROID_UPLOAD_* variables; on a PC, android/key.properties
// (chapter 14 B.3, never committed) gives the same four values. With neither, release builds are signed with the
// debug key as before, so `flutter run --release` and the plain release APK keep working (Play rejects those).
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

fun uploadKey(env: String, prop: String): String? =
    System.getenv(env)?.takeIf { it.isNotBlank() } ?: (keyProps[prop] as String?)?.takeIf { it.isNotBlank() }

val uploadStoreFile = uploadKey("ANDROID_UPLOAD_KEYSTORE", "storeFile")
val uploadStorePassword = uploadKey("ANDROID_UPLOAD_KEYSTORE_PASSWORD", "storePassword")
val hasUploadKey = uploadStoreFile != null && uploadStorePassword != null

android {
    namespace = "app.findme.findme"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.findme.mobile"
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

    // Two side-by-side installs: "Find Me Dev" (app.findme.mobile.dev) and "Find Me". Each takes its config from
    // --dart-define-from-file=config/<flavor>.json (see docs/guide/02-running-the-app.md).
    buildFeatures {
        resValues = true // off by default since Android Gradle Plugin 9; the flavors set app_name with it
    }
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Find Me Dev")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Find Me")
        }
    }

    signingConfigs {
        if (hasUploadKey) {
            create("upload") {
                storeFile = file(uploadStoreFile!!)
                storePassword = uploadStorePassword
                // keytool's default PKCS12 store has one password for the store and the key.
                keyAlias = uploadKey("ANDROID_UPLOAD_KEY_ALIAS", "keyAlias") ?: "upload"
                keyPassword = uploadKey("ANDROID_UPLOAD_KEY_PASSWORD", "keyPassword") ?: uploadStorePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasUploadKey) "upload" else "debug")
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
    // Photo uploads that go on without the app (UploadWorker.kt). home_widget brings the same library and version.
    implementation("androidx.work:work-runtime:2.11.2")
    // Still, on foot or riding (MotionSense.kt). geolocator_android brings the same library and version.
    implementation("com.google.android.gms:play-services-location:21.2.0")
}
