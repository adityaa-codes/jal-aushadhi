import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val sideBySideDebug =
    project.findProperty("sideBySideDebug")?.toString()?.toBoolean() == true

// Apply Google Services only when google-services.json is present so offline forks still build.
if (file("google-services.json").exists() && !sideBySideDebug) {
    apply(plugin = "com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.jalaushadhi.jal_aushadhi"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.jalaushadhi.jal_aushadhi"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "jal aushadhi"
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        debug {
            if (sideBySideDebug) {
                applicationIdSuffix = ".debug"
                versionNameSuffix = "-debug"
                manifestPlaceholders["appLabel"] = "jal aushadhi debug"
            }
        }
        release {
            if (sideBySideDebug) {
                applicationIdSuffix = ".debug"
                versionNameSuffix = "-debug"
                manifestPlaceholders["appLabel"] = "jal aushadhi debug"
            }
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                val isReleaseTask = gradle.startParameter.taskNames.any {
                    it.contains("Release", ignoreCase = true)
                }
                val allowDebugFallback = project.findProperty("allowDebugReleaseSigning")?.toString()?.toBoolean() == true
                val allowUnsigned = project.findProperty("allowUnsignedRelease")?.toString()?.toBoolean() == true
                if (isReleaseTask && !allowDebugFallback && !allowUnsigned) {
                    throw GradleException(
                        "Release signing requires android/key.properties. Pass -PallowDebugReleaseSigning=true for local verification or -PallowUnsignedRelease=true for F-Droid."
                    )
                }
                if (isReleaseTask && allowDebugFallback) {
                    logger.warn("WARNING: Signing release build with debug keystore because -PallowDebugReleaseSigning=true was set.")
                    signingConfig = signingConfigs.getByName("debug")
                }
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
