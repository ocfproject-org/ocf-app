import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val storeUnsigned = providers.gradleProperty("ocf-store-unsigned").orNull == "true"
val previewUnsigned = providers.gradleProperty("ocf-preview-unsigned").orNull == "true"
check(!(storeUnsigned && previewUnsigned)) { "Select a single unsigned package identity." }
val labsNativeLibs = providers.environmentVariable("OCF_LABS_NATIVE_LIBS").orNull
val mainProjectM = providers.gradleProperty("ocf-main-projectm").orNull == "true"
check(!mainProjectM || labsNativeLibs != null) {
    "Main Eyes Open requires the verified, bundled Android renderer libraries."
}
val projectMNotices = providers.environmentVariable("OCF_PROJECTM_NOTICES").orNull
check(!previewUnsigned || (mainProjectM && projectMNotices != null)) {
    "Unsigned Eyes Open Preview requires the feature libraries and notices."
}
val privateLabs = labsNativeLibs != null && !mainProjectM
check(!privateLabs || !storeUnsigned) { "Labs cannot be built as a Play package." }
val canaryLocale = providers.gradleProperty("ocf-preview-locale-canary").orNull
val canaryReceipt = providers.gradleProperty("ocf-preview-locale-receipt-sha256").orNull
check(canaryLocale == null && canaryReceipt == null ||
    (canaryLocale in listOf("es", "pt-BR", "es,pt-BR") && canaryReceipt?.matches(Regex("[a-f0-9]{64}")) == true)) {
    "Provide one allowed Preview locale or the fixed es,pt-BR pair and its exact receipt digest."
}
check(canaryLocale == null || (!storeUnsigned && !privateLabs)) {
    "Only the direct Android Preview may be a locale canary."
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
            if (privateLabs) "OCF Labs" else if (storeUnsigned) "Open Consciousness Functions"
            else if (canaryLocale != null) "OCF Preview (Language Test)" else "OCF Preview"
        buildConfigField("boolean", "OCF_PRIVATE_LABS", privateLabs.toString())
        buildConfigField("String", "OCF_PREVIEW_LOCALE_CANARY", "\"${canaryLocale.orEmpty()}\"")
        buildConfigField("String", "OCF_PREVIEW_LOCALE_RECEIPT_SHA256", "\"${canaryReceipt.orEmpty()}\"")

        buildConfigField("boolean", "OCF_ANDROID_PROJECTM", (labsNativeLibs != null).toString())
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
        if (previewUnsigned) {
            check(providers.gradleProperty("target-platform").orNull == "android-arm64" ||
                providers.gradleProperty("target-platform").orNull == "android-arm64,android-x64") {
                "Eyes Open Preview requires explicitly selected supported Flutter ABIs."
            }
            check(providers.gradleProperty("disable-abi-filtering").orNull == "true")
            val targets = providers.gradleProperty("target-platform").orNull
            ndk { abiFilters += if (targets == "android-arm64") {
                listOf("arm64-v8a")
            } else { listOf("arm64-v8a", "x86_64") } }
        }
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        buildConfigField("String", "OCF_BUILD_DATE_UTC", "\"$buildDateUtc\"")
    }
    if (labsNativeLibs == null) {
        externalNativeBuild {
            cmake {
                path = file("../../native/CMakeLists.txt")
                version = "3.22.1"
            }
        }
    } else {
        val libraries = file(labsNativeLibs)
        check(libraries.isDirectory && libraries.listFiles().orEmpty().isNotEmpty()) {
            "Build and verify the private Labs native libraries before packaging."
        }
        sourceSets.getByName("main").jniLibs.srcDir(libraries)
    }
    if (projectMNotices != null) {
        check(mainProjectM && file(projectMNotices).isDirectory)
        sourceSets.getByName("main").assets.srcDir(projectMNotices)
    }
    signingConfigs {
        if (!storeUnsigned && !previewUnsigned) create("localPreview") {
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
            if (!storeUnsigned && !previewUnsigned) signingConfig = signingConfigs.getByName("localPreview")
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
