import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------------------------------------------------------- 发布签名
// 密钥不入库：凭据来自 `android/key.properties`（已在 .gitignore）或环境变量。
// 两者都缺时回落到 debug 签名，保证别人 clone 后能直接 `flutter run --release`。
// 详见 BUILD.md「Android 签名」。
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

/** 环境变量优先，其次 key.properties；空白值视作“未提供”。 */
fun signingValue(propertyKey: String, envKey: String): String? {
    val fromEnv = System.getenv(envKey)?.takeIf { it.isNotBlank() }
    if (fromEnv != null) return fromEnv
    return keystoreProperties.getProperty(propertyKey)?.takeIf { it.isNotBlank() }
}

val gooddayStoreFile = signingValue("storeFile", "GOODDAY_KEYSTORE_PATH")
val gooddayStorePassword = signingValue("storePassword", "GOODDAY_STORE_PASSWORD")
val gooddayKeyAlias = signingValue("keyAlias", "GOODDAY_KEY_ALIAS")
val gooddayKeyPassword = signingValue("keyPassword", "GOODDAY_KEY_PASSWORD")
val hasReleaseSigning =
    gooddayStoreFile != null &&
        gooddayStorePassword != null &&
        gooddayKeyAlias != null &&
        gooddayKeyPassword != null

android {
    namespace = "com.goodday.goodday"
    // flutter_local_notifications 23.x 要求 compileSdk 37；Flutter 3.50 模板默认是 36，
    // 这里显式抬高（只影响编译期 API 级别，targetSdk 仍是 35）。
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications 用 java.time 做调度时间换算，必须开脱糖。
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.goodday.goodday"
        // 用 Flutter 的默认 minSdk（Flutter 3.50 + compileSdk 37 下是 24，
        // 已用 bundletool 从 AAB 清单复验 minSdkVersion=24）。通知、精确闹钟、
        // WorkManager 需要的 API 都在这之下，不必再抬。
        minSdk = flutter.minSdkVersion
        targetSdk = 35
        // versionCode / versionName 来自 pubspec.yaml 的 version（见 BUILD.md）。
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                // key.properties 里的相对路径以 android/app 为基准。
                storeFile = file(gooddayStoreFile!!)
                storePassword = gooddayStorePassword
                keyAlias = gooddayKeyAlias
                keyPassword = gooddayKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                if (hasReleaseSigning) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
