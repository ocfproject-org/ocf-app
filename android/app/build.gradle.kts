import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val storeUnsigned = providers.gradleProperty("ocf-store-unsigned").orNull == "true"
val labsSource = providers.environmentVariable("OCF_LABS_PROJECTM_SOURCE").orNull
val privateLabs = labsSource != null
check(!privateLabs || !storeUnsigned) { "Labs cannot be built as a Play package." }
val testingIdentity = file(
    providers.environmentVariable("OCF_ANDROID_SIGNING_DIR").orElse(
        providers.systemProperty("user.home").map { "$it/.local/opt/ocf-m1/android-signing" }
    ).get()
)
val keyFile = testingIdentity.resolve("test-identity.p12")
val secretFile = testingIdentity.resolve("secret")

val buildDateUtc = providers.environmentVariable("SOURCE_DATE_EPOCH").map {
    Instant.ofEpochSecond(it.toLong()).atOffset(ZoneOffset.UTC).toLocalDate().toString()
}.orElse(providers.provider { LocalDate.now(ZoneOffset.UTC).toString() }).get()

android {
    buildFeatures { buildConfig = true }
    namespace = "org.ocfproject.ocf.preview"
    compileSdk = 36
    ndkVersion = "27.1.12297006"
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    defaultConfig {
        applicationId = when {
            privateLabs -> "org.ocfproject.ocf.labs"
            storeUnsigned -> "org.ocfproject.ocf"
            else -> "org.ocfproject.ocf.preview"
        }
        manifestPlaceholders["ocfAppLabel"] =
            if (privateLabs) "OCF Labs" else if (storeUnsigned) "Open Consciousness Functions" else "OCF Preview"
        buildConfigField("boolean", "OCF_PRIVATE_LABS", privateLabs.toString())
        if (labsSource != null) {
            externalNativeBuild {
                cmake {
                    arguments += listOf(
                        "-DOCF_LABS_PROJECTM_SOURCE=$labsSource",
                        "-DOCF_LABS_VISUAL_AUDIO=ON",
                        "-DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON",
                    )
                }
            }
        }
        minSdk = 24
        targetSdk = 36
        if (storeUnsigned) {
            check(providers.gradleProperty("disable-abi-filtering").orNull == "true") {
                "Store build requires explicit ABI filtering."
            }
            check(providers.gradleProperty("target-platform").orNull == "android-arm64,android-x64") {
                "Store build requires matching ARM64 and x86_64 Flutter targets."
            }
            ndk { abiFilters += listOf("arm64-v8a", "x86_64") }
        }
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        buildConfigField("String", "OCF_BUILD_DATE_UTC", "\"$buildDateUtc\"")
    }
    externalNativeBuild {
        cmake {
            path = file("../../native/CMakeLists.txt")
            version = "3.22.1"
        }
    }
    signingConfigs {
        if (!storeUnsigned) create("localPreview") {
            storeFile = keyFile
            storeType = "PKCS12"
            keyAlias = "ocf-preview"
            if (secretFile.isFile) {
                storePassword = secretFile.readText().trim()
                keyPassword = storePassword
            }
        }
    }
    buildTypes {
        release {
            if (!storeUnsigned) signingConfig = signingConfigs.getByName("localPreview")
            proguardFiles("proguard-rules.pro")
        }
    }
}
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
flutter { source = "../.." }
