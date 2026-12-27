import java.security.KeyStore
import java.security.MessageDigest

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.fortyfivelb.forty_five_lb"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.fortyfivelb.forty_five_lb"
        testInstrumentationRunner = "review.RestDeliveryTest"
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

    signingConfigs {
        create("production") {
            val directory = file(System.getProperty("user.home") + "/.config/my-gym-release")
            storeFile = directory.resolve("gym.p12")
            keyAlias = "gym"
            storePassword = directory.resolve("password").takeIf { it.isFile }?.readText()?.trim()
            keyPassword = storePassword
            storeType = "PKCS12"
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("production")
        }
    }
}

// AGP can emit unsigned artifacts for an incomplete config. Fail closed.
tasks.configureEach {
    if (name == "preReleaseBuild") {
        doFirst {
            val config = android.signingConfigs.getByName("production")
            check(config.storeFile?.isFile == true && !config.storePassword.isNullOrBlank()) {
                "Restore the My Gym release signing files before building release."
            }
            val store = KeyStore.getInstance("PKCS12")
            config.storeFile!!.inputStream().use { store.load(it, config.storePassword!!.toCharArray()) }
            val cert = store.getCertificate("gym").encoded
            val fingerprint = MessageDigest.getInstance("SHA-256").digest(cert)
                .joinToString("") { "%02x".format(it) }
            check(fingerprint == "d9e0ebd88bf04688f94e3a15b9d731dc70fccef9e2523313a14838f3d60dd704") {
                "Unexpected My Gym signing certificate"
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
