plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ✅ توقيع الإصدار: يُقرأ من android/key.properties (غير مُدرج في المستودع — لا أسرار هنا).
// الملف يحتوي: storePassword, keyPassword, keyAlias, storeFile
import java.util.Properties

val keyPropertiesFile = rootProject.file("key.properties")
if (!keyPropertiesFile.isFile) {
    throw GradleException("Release signing file android/key.properties is missing.")
}

val keystoreProps = Properties().apply {
    keyPropertiesFile.inputStream().use { load(it) }
}

listOf("storePassword", "keyPassword", "keyAlias", "storeFile").forEach { propertyName ->
    if (keystoreProps.getProperty(propertyName).isNullOrBlank()) {
        throw GradleException("Required release signing property '$propertyName' is missing.")
    }
}

val releaseKeystoreFile = rootProject.file(keystoreProps.getProperty("storeFile"))
if (!releaseKeystoreFile.isFile) {
    throw GradleException("Release keystore does not exist: ${releaseKeystoreFile.absolutePath}")
}

android {
    namespace = "com.souga.souga"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.souga.souga"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProps.getProperty("keyAlias")
            keyPassword = keystoreProps.getProperty("keyPassword")
            storeFile = releaseKeystoreFile
            storePassword = keystoreProps.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
