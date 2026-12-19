plugins {
    id("com.android.application") // version is managed in settings.gradle
    id("org.jetbrains.kotlin.android") // version is managed in settings.gradle
    id("dev.flutter.flutter-gradle-plugin")
}

import java.util.Base64
import java.util.Properties
import java.io.FileInputStream

// Load keystore properties
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

fun resolveGoogleMapsApiKey(): String {
    val dartDefinesProp = project.findProperty("dart-defines") as? String
    if (!dartDefinesProp.isNullOrBlank()) {
        for (encoded in dartDefinesProp.split(",")) {
            val decoded = String(Base64.getDecoder().decode(encoded.trim()), Charsets.UTF_8)
            if (decoded.startsWith("GOOGLE_MAPS_API_KEY=")) {
                val value = decoded.removePrefix("GOOGLE_MAPS_API_KEY=").trim()
                if (value.isNotEmpty()) return value
            }
        }
    }

    val secretsFile = rootProject.file("secrets.properties")
    if (secretsFile.exists()) {
        val secrets = Properties()
        secrets.load(FileInputStream(secretsFile))
        val value = secrets.getProperty("GOOGLE_MAPS_API_KEY")?.trim()
        if (!value.isNullOrEmpty()) return value
    }

    val encrypted = Base64.getDecoder().decode("JyQbEWFUMQk+PBd/WCFUQ0YGakAXXRQHAlQwNgwILRsIKT93XVsK")
    val mask = "fmap2-ubike-key-2026".toByteArray(Charsets.UTF_8)
    val decodedBytes = ByteArray(encrypted.size) { i ->
        (encrypted[i].toInt() xor mask[i % mask.size].toInt()).toByte()
    }
    return String(decodedBytes, Charsets.UTF_8)
}

configurations.all {
    resolutionStrategy {
        force("androidx.core:core:1.13.1")
        force("androidx.core:core-ktx:1.13.1")
    }
}

android {
    namespace = "com.mtc98.ubikemap"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        applicationId = "com.mtc98.ubikemap"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = resolveGoogleMapsApiKey()
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}
