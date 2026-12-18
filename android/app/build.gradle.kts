import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val storeUnsigned = providers.gradleProperty("ocf-store-unsigned").orNull == "true"
// Explicit opt-in only for public GitHub Preview; never a generic Preview default.
val githubPreviewInstaller = providers.gradleProperty("ocf-github-preview-installer")
    .orElse(providers.environmentVariable("OCF_GITHUB_PREVIEW_INSTALLER"))
    .orNull == "true"
check(!githubPreviewInstaller || !storeUnsigned) {
    "The GitHub Preview installer cannot be included in a Play or F-Droid build."
}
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
    sourceSets {
        getByName("main").java.srcDir(
            if (githubPreviewInstaller) "src/githubPreview/kotlin" else "src/noPreviewInstaller/kotlin"
        )
        if (githubPreviewInstaller) {
            getByName("release") {
                manifest.srcFile("src/githubPreview/AndroidManifest.xml")
                res.srcDir("src/githubPreview/res")
            }
        }
    }
    namespace = "org.ocfproject.ocf.preview"
    compileSdk = 36
    ndkVersion = "27.1.12297006"
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    defaultConfig {
        applicationId = if (storeUnsigned) "org.ocfproject.ocf" else "org.ocfproject.ocf.preview"
        manifestPlaceholders["ocfAppLabel"] =
            if (storeUnsigned) "Open Consciousness Functions" else "OCF Preview"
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
androidComponents {
    finalizeDsl { config ->
        if (githubPreviewInstaller) {
            check(
                config.defaultConfig.applicationId == "org.ocfproject.ocf.preview" &&
                    config.productFlavors.isEmpty() &&
                    config.buildTypes.getByName("release").applicationIdSuffix.isNullOrEmpty()
            ) { "The GitHub installer requires the exact Preview application ID." }
        }
    }
    beforeVariants(selector().all()) { variant ->
        if (githubPreviewInstaller && variant.buildType != "release") variant.enable = false
    }
}
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
flutter { source = "../.." }
