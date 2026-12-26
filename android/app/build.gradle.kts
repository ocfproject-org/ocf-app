import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset
import java.util.Base64

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val storeUnsigned = providers.gradleProperty("ocf-store-unsigned").orNull == "true"
val previewUnsigned = providers.gradleProperty("ocf-preview-unsigned").orNull == "true"
val labsUnsigned = providers.gradleProperty("ocf-labs-unsigned").orNull == "true"
check(listOf(storeUnsigned, previewUnsigned, labsUnsigned).count { it } <= 1) { "Select a single unsigned package identity." }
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
check(!labsUnsigned || (privateLabs && projectMNotices != null)) {
    "Unsigned Labs requires the verified private renderer and notices."
}
val visualPracticeLabs = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(',').filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }.any { it == "OCF_VISUAL_PRACTICE_LABS=true" }
check(!visualPracticeLabs || (labsUnsigned && privateLabs)) {
    "Visual practice Labs is restricted to the explicit unsigned private Labs output."
}

// Explicit opt-in only for public GitHub Preview; never a generic Preview default.
val githubPreviewInstaller = providers.gradleProperty("ocf-github-preview-installer")
    .orNull == "true"
check(!githubPreviewInstaller || (previewUnsigned && !storeUnsigned && !privateLabs)) {
    "The GitHub Preview installer cannot be included in a Play or F-Droid build."
}
// Ordinary locale builds must be explicitly staged. Empty properties keep
// the current English distribution unchanged. A partial marker is invalid.
val regularLocaleChannel = providers.gradleProperty("ocf-regular-locale-channel").orNull.orEmpty()
val regularLocaleReceipt = providers.gradleProperty("ocf-regular-locale-receipt-sha256").orNull.orEmpty()
val regularLocaleRevision = providers.gradleProperty("ocf-regular-locale-app-revision").orNull.orEmpty()
if (regularLocaleChannel.isNotEmpty() || regularLocaleReceipt.isNotEmpty() || regularLocaleRevision.isNotEmpty()) {
    check(
        regularLocaleReceipt.matches(Regex("[a-f0-9]{64}")) &&
            regularLocaleRevision.matches(Regex("[a-f0-9]{40}")) &&
            ((!privateLabs && ((regularLocaleChannel == "github-preview" && githubPreviewInstaller && previewUnsigned && !storeUnsigned) ||
                (regularLocaleChannel == "play" && storeUnsigned && !previewUnsigned && !githubPreviewInstaller))) ||
                (regularLocaleChannel == "private-labs" && privateLabs && labsUnsigned && visualPracticeLabs &&
                    !storeUnsigned && !previewUnsigned && !githubPreviewInstaller))
    ) { "Regular locale receipt requires an exact ordinary Android or explicitly isolated private Labs distribution." }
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
        if (regularLocaleChannel.isNotEmpty()) {
            val staged = file("src/regularLocaleNotifications/res")
            check(staged.isDirectory) { "Missing native notification locale stage." }
            getByName("release").res.srcDir(staged)
        }
        if (githubPreviewInstaller) {
            getByName("release") {
                manifest.srcFile("src/githubPreview/AndroidManifest.xml")
                res.srcDir("src/githubPreview/res")
            }
        }
    }
    if (regularLocaleChannel == "play") {
        bundle { language { enableSplit = false } }
    }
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
        buildConfigField("boolean", "OCF_DIRECT_GITHUB_PREVIEW", githubPreviewInstaller.toString())
        buildConfigField("boolean", "OCF_ANDROID_PROJECTM", (labsNativeLibs != null).toString())
        buildConfigField("String", "OCF_REGULAR_LOCALE_CHANNEL", "\"$regularLocaleChannel\"")
        buildConfigField("String", "OCF_REGULAR_LOCALE_RECEIPT_SHA256", "\"$regularLocaleReceipt\"")
        buildConfigField("String", "OCF_REGULAR_LOCALE_APP_REVISION", "\"$regularLocaleRevision\"")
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
        if (previewUnsigned || labsUnsigned) {
            val targets = providers.gradleProperty("target-platform").orNull
            val abis = when (targets) {
                "android-arm64" -> listOf("arm64-v8a")
                "android-x64" -> listOf("x86_64")
                "android-arm64,android-x64" -> listOf("arm64-v8a", "x86_64")
                else -> error("Eyes Open Preview requires explicitly selected supported Flutter ABIs.")
            }
            check(!githubPreviewInstaller || abis.size == 1) {
                "GitHub Preview installer output requires one ABI."
            }
            check(providers.gradleProperty("disable-abi-filtering").orNull == "true")
            ndk { abiFilters += abis }
        }
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        if (regularLocaleChannel == "private-labs") {
            val match = Regex("0\\.1\\.0-labs\\.([1-9][0-9]{0,8})").matchEntire(versionName ?: "")
            check(match != null && versionCode == 5000 + match.groupValues[1].toInt()) {
                "Private Labs locale marker requires its exact Labs version and code."
            }
        }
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
        check((mainProjectM || privateLabs) && file(projectMNotices).isDirectory)
        sourceSets.getByName("main").assets.srcDir(projectMNotices)
    }
    signingConfigs {
        if (!storeUnsigned && !previewUnsigned && !labsUnsigned) create("localPreview") {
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
            if (!storeUnsigned && !previewUnsigned && !labsUnsigned) signingConfig = signingConfigs.getByName("localPreview")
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
        if ((githubPreviewInstaller || regularLocaleChannel.isNotEmpty()) && variant.buildType != "release") variant.enable = false
    }
}
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
flutter { source = "../.." }
