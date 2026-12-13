import java.util.Properties
import java.io.FileInputStream

// ─────────────────────────────────────────────────────────────────────────────
// Plugin versions are declared in android/settings.gradle.kts (pluginManagement).
// Apply them here without version numbers — Gradle resolves versions from there.
// Order matters: AGP and Kotlin must come before the Flutter plugin.
// ─────────────────────────────────────────────────────────────────────────────
plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    id("org.jetbrains.kotlin.android")   // full ID matches settings.gradle.kts
    id("dev.flutter.flutter-gradle-plugin")
}

// ── Release signing ───────────────────────────────────────────────────────────
// android/key.properties is excluded from VCS (.gitignore).
// CI/CD pipelines write it before `flutter build apk --release` or
// `flutter build appbundle`.
//
// When the file is ABSENT  → release signingConfig fields stay null → Gradle
//   fails at the signing step with a clear "keystore not found" message.
//   Debug builds are completely unaffected.
// When the file is PRESENT → all four fields are populated via getProperty()
//   (null-safe, no ClassCastException risk).
// ─────────────────────────────────────────────────────────────────────────────
val keyProperties = Properties()
val keyPropertiesFile = rootProject.file("key.properties")
if (keyPropertiesFile.exists()) {
    FileInputStream(keyPropertiesFile).use { keyProperties.load(it) }
}

android {
    namespace = "com.muhammedelshreay.resala"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // Modern Kotlin compiler options DSL (replaces deprecated `kotlinOptions`
    // block which was removed in Kotlin Gradle Plugin 2.x).
    kotlin {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }

    defaultConfig {
        applicationId = "com.muhammedelshreay.resala"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }



    signingConfigs {
        create("release") {
            // getProperty() returns null when the key is absent — no
            // NullPointerException and no unsafe `as String` cast needed.
            keyAlias      = keyProperties.getProperty("keyAlias")
            keyPassword   = keyProperties.getProperty("keyPassword")
            storeFile     = keyProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keyProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            // 👈 ينظر إذا كان ملف key.properties موجوداً يستخدمه، وإلا يستخدم توقيع debug المسجل في Firebase
            signingConfig = if (keyPropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }

            // إيقاف الضغط مؤقتاً للتأكد من عدم حجب مكتبات Firebase Auth
            isMinifyEnabled = false
            isShrinkResources = false
            
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        debug {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}


