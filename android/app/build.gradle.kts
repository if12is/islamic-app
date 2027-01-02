import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Crash reports (Firebase Crashlytics). google-services.json is not in the
// repository: CI writes it from a secret. Without it neither plugin is applied
// and the app leaves crash reporting off.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

// Signing details, from android/key.properties or the matching environment
// variables. Absent on a fresh clone, which is fine for local debugging.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) {
        load(FileInputStream(file))
    }
}

fun signingValue(property: String, environment: String): String? =
    (keystoreProperties.getProperty(property) ?: System.getenv(environment))
        ?.takeIf { it.isNotBlank() }

// The Google Play build. Set FAJR_STORE=play (CI does) and pass
// --dart-define=STORE=play to flutter; the first strips what Play's policies
// forbid from the manifest (src/playStore/AndroidManifest.xml), the second
// switches the app to Play's update flow.
val playStoreBuild = System.getenv("FAJR_STORE") == "play"

val storeFilePath = signingValue("storeFile", "ANDROID_KEYSTORE_PATH")
val hasReleaseKey = storeFilePath != null && rootProject.file(storeFilePath).exists()

android {
    namespace = "com.islamicapp.islamic_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The app's identity to Android, and the one thing here that must
        // never change again.
        //
        // It was `com.islamicapp.islamic_app` until that id turned out to be
        // taken on Uptodown. Android has no notion of a renamed app: a
        // different applicationId is a different app, so everyone holding the
        // old build got a second icon on their home screen and an empty start
        // rather than an update — settings, bookmarks, downloads and wird all
        // still sitting in an app the new one cannot see. There is no upgrade
        // path across the two; the only bridge is the backup file, exported
        // from the old app and imported into this one.
        //
        // Changing it again would do the same thing to everyone a second time.
        // A test pins this string for that reason.
        applicationId = "com.if12is.fajr"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // CI passes a strictly increasing build number. Android compares this,
        // not versionName: reuse it and the installer treats a new APK as the
        // same app and quietly keeps the old one installed.
        versionCode = (System.getenv("ANDROID_VERSION_CODE")?.toIntOrNull())
            ?: flutter.versionCode
        versionName = System.getenv("ANDROID_VERSION_NAME") ?: flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = rootProject.file(storeFilePath!!)
                storePassword =
                    signingValue("storePassword", "ANDROID_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")
            }
        }
    }

    if (playStoreBuild) {
        // The Play edition has its own id. `com.if12is.fajr` was already
        // taken on Google Play by another account when the app was created
        // there, so Play could not accept it. Only this build changes: the
        // GitHub APK keeps `com.if12is.fajr` and keeps updating itself. Play
        // signs with its own key anyway, so the two editions could never
        // update one another; they install side by side.
        defaultConfig.applicationId = "com.if12is.alfajr"
        sourceSets.getByName("release") {
            manifest.srcFile("src/playStore/AndroidManifest.xml")
        }
    }

    buildTypes {
        release {
            // With a real key every build upgrades the last one. Without it the
            // local debug key is used, which is fine on one machine but cannot
            // produce installable updates from CI — see android/key.properties.example.
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // Do not set ndk.abiFilters here. `flutter build apk --split-per-abi`
            // already limits the CPUs; Gradle refuses both at once.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
    // Required by flutter_local_notifications for Java 8+ APIs on older Android.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // NotificationCompat, for the prayer alarm engine's own notifications.
    implementation("androidx.core:core-ktx:1.15.0")
    testImplementation("junit:junit:4.13.2")
}
