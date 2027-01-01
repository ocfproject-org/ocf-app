import java.util.Base64
import java.security.MessageDigest
import groovy.json.JsonSlurper
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val storeUnsigned = providers.gradleProperty("ocf-store-unsigned").orNull == "true"
val previewUnsigned = providers.gradleProperty("ocf-preview-unsigned").orNull == "true"
val fdroidGuidedUnsigned = providers.gradleProperty("ocf-fdroid-guided-unsigned").orNull == "true"
check(!fdroidGuidedUnsigned || (!storeUnsigned && !previewUnsigned)) { "F-Droid qualification is a separate unsigned identity route." }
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
// Credential-free ordinary qualification uses an explicit native+Dart marker.
// Preserve Play's absence of the direct GitHub installer and do not reuse the
// separate Labs package, updater or signing identity.
val mainGuidedVisuals = providers.gradleProperty("ocf-main-guided-visuals").orNull == "true"
val mainGuidedVisualsDart = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(',').filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }.any { it == "OCF_MAIN_GUIDED_VISUALS=true" }
check(mainGuidedVisuals == mainGuidedVisualsDart) { "Guided visual native and Dart admission must agree." }
check(!mainGuidedVisuals || (!privateLabs && (storeUnsigned || previewUnsigned)) || (fdroidGuidedUnsigned && !privateLabs)) {
    "Guided visual qualification requires the explicitly selected ordinary unsigned output."
}
val mainGuidedRelease = providers.gradleProperty("ocf-guided-release-candidate").orNull == "true"
val mainGuidedReleaseDart = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(',').filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }.any { it == "OCF_MAIN_GUIDED_RELEASE_CANDIDATE=true" }
val guidedReleasePolicyDigest = providers.gradleProperty("ocf-guided-release-policy-sha256").orNull.orEmpty()
val fdroidGuidedDart = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(',').filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }.any { it == "OCF_FDROID_GUIDED_QUALIFICATION=true" }
check(fdroidGuidedUnsigned == fdroidGuidedDart) { "F-Droid native and Dart qualification marks must agree." }
var fdroidExpectedSigner = ""
if (fdroidGuidedUnsigned) {
    check(mainGuidedVisuals && !mainGuidedRelease && !privateLabs && mainProjectM && labsNativeLibs != null && projectMNotices != null)
    check(providers.gradleProperty("ocf-play-armv7-rehearsal").orNull != "true") { "F-Droid must not use the Play ABI proof mark." }
    val storeDart = providers.gradleProperty("dart-defines").orNull.orEmpty().split(',').filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }.any { it == "OCF_STORE_BUILD=true" }
    check(storeDart) { "F-Droid uses the common store identity, not the Play channel." }
    val policy = file("../../packaging/fdroid/guided-reproducibility-policy.json")
    val stage = file("src/fdroidGuided/assets/ocf-fdroid-guided/qualification-receipt.json")
    check(policy.isFile && stage.isFile)
    val parsed = JsonSlurper().parse(policy) as? Map<*, *> ?: error("Missing held F-Droid policy")
    check(parsed["activation"] == "held" && parsed["admitted"] == false && parsed["publication_authorized"] == false)
    fdroidExpectedSigner = parsed["draft_developer_signer_sha256"] as? String ?: error("Missing F-Droid draft signer pin")
    check(fdroidExpectedSigner.matches(Regex("[a-f0-9]{64}")))
    val staged = JsonSlurper().parse(stage) as? Map<*, *> ?: error("Missing F-Droid qualification receipt")
    val digest = MessageDigest.getInstance("SHA-256").digest(policy.readBytes()).joinToString("") { "%02x".format(it.toInt() and 0xff) }
    check(staged["policy_sha256"] == digest && staged["channel"] == "fdroid" && staged["publication_authorized"] == false)
}
check(mainGuidedRelease == mainGuidedReleaseDart &&
      (mainGuidedRelease || guidedReleasePolicyDigest.isEmpty())) { "Guided production native/Dart/policy marks must agree." }
if (mainGuidedRelease) {
    check(mainGuidedVisuals && !privateLabs && (storeUnsigned || previewUnsigned))
    val policy = file("../../packaging/guided-android-release-policy.json")
    val nativePolicy = file("src/guidedRelease/assets/ocf-guided-release-policy.json")
    check(policy.isFile && nativePolicy.isFile && policy.readBytes().contentEquals(nativePolicy.readBytes()))
    val digest = MessageDigest.getInstance("SHA-256").digest(policy.readBytes()).joinToString("") { "%02x".format(it.toInt() and 0xff) }
    check(guidedReleasePolicyDigest.matches(Regex("[a-f0-9]{64}")) && digest == guidedReleasePolicyDigest)
    val guidedPolicy = JsonSlurper().parse(policy) as? Map<*, *>
    val guidedQualification = guidedPolicy?.get("qualification") as? Map<*, *>
    val previewAlphaCandidate = guidedPolicy?.get("activation") == "preview-alpha-pending-store" &&
        guidedQualification?.get("scope") == "existing-preview-and-closed-alpha-only" &&
        guidedQualification?.get("store_proof") == "pending-after-existing-alpha"
    check(guidedPolicy?.get("activation") == "qualified" || previewAlphaCandidate) {
        "Held guided source cannot be a production signing input."
    }
    // Exact source/host/device qualification is independently checked by the
    // protected candidate route and signer admission; local flags authorize nothing.
}


// Explicit opt-in only for public GitHub Preview; never a generic Preview default.
val githubPreviewInstaller = providers.gradleProperty("ocf-github-preview-installer")
    .orNull == "true"
check(!githubPreviewInstaller || (previewUnsigned && !storeUnsigned && !privateLabs)) {
    "The GitHub Preview installer cannot be included in a Play or F-Droid build."
}
// A distinct unsigned, visibly non-publishable local Sources qualification
// may exercise the exact direct and Play package source sets. It cannot also
// carry the protected production marker.
val sourcesQualification = providers.gradleProperty("ocf-audio-sources-qualification").orNull == "true"
check(!sourcesQualification || (!mainGuidedRelease && mainGuidedVisuals && !privateLabs && !fdroidGuidedUnsigned &&
    (previewUnsigned != storeUnsigned) && flutter.versionName == "0.1.0-alpha.999999" &&
    flutter.versionCode == (if (storeUnsigned) 1 else 1001999)))
check(!mainGuidedVisuals || !githubPreviewInstaller || mainGuidedRelease || sourcesQualification) {
    "Guided visual qualification is not a direct installer signing input."
}
check(!fdroidGuidedUnsigned || !githubPreviewInstaller) { "F-Droid cannot include a direct updater." }
check(!mainGuidedRelease || storeUnsigned || githubPreviewInstaller) {
    "Guided release candidate requires the exact ordinary direct or Play identity."
}
// SDK admission is explicit and ABI-specific. The historical private route
// cannot supply binary bytes to the ordinary direct release route.
val privateAudioSources = providers.gradleProperty("ocf-private-audio-sources").orNull == "true"
val publicAudioSources = providers.gradleProperty("ocf-public-audio-sources").orNull == "true"
val audioSourcesEnabled = privateAudioSources || publicAudioSources
val audioSourcesDartDefines = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(',').filter { it.isNotEmpty() }.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }
check(!(privateAudioSources && publicAudioSources))
check(!sourcesQualification || publicAudioSources)
check(privateAudioSources == audioSourcesDartDefines.contains("OCF_PRIVATE_AUDIO_SOURCES=true"))
check(publicAudioSources == audioSourcesDartDefines.contains("OCF_PUBLIC_AUDIO_SOURCES=true"))
val privateSourcesNativeDir = providers.environmentVariable("OCF_PRIVATE_AUDIO_SOURCES_NATIVE_DIR").orNull
val publicSourcesNativeDir = providers.environmentVariable("OCF_PUBLIC_AUDIO_SOURCES_NATIVE_DIR").orNull
check(privateAudioSources || privateSourcesNativeDir == null)
check(publicAudioSources || publicSourcesNativeDir == null)
val audioSourcesNativeDir = if (publicAudioSources) publicSourcesNativeDir else privateSourcesNativeDir
if (audioSourcesEnabled) {
    val directSources = githubPreviewInstaller && previewUnsigned && !storeUnsigned
    val playSources = storeUnsigned && !githubPreviewInstaller && !previewUnsigned
    val targets = providers.gradleProperty("target-platform").orNull.orEmpty().split(',')
    val supportedTargets = mapOf("android-arm64" to "arm64-v8a", "android-x64" to "x86_64", "android-arm" to "armeabi-v7a")
    val expectedAbis = targets.map { supportedTargets[it] ?: error("Unsupported Sources target ABI") }.toSet()
    check(!privateLabs && !fdroidGuidedUnsigned && (mainGuidedRelease || sourcesQualification) && (directSources || playSources))
    check(!sourcesQualification || publicAudioSources)
    check(targets.size == expectedAbis.size && (if (directSources) targets.size == 1 else targets.size >= 2))
    check(!privateAudioSources || (directSources && expectedAbis == setOf("arm64-v8a")))
    val nativeDir = file(requireNotNull(audioSourcesNativeDir))
    check(nativeDir.list()?.toSet() == expectedAbis)
    val stageReceipt = if (publicAudioSources)
        JsonSlurper().parse(nativeDir.parentFile.resolve("receipt.json")) as Map<*, *> else null
    val receipts = if (expectedAbis.size == 1) mapOf(expectedAbis.first() to stageReceipt)
        else (stageReceipt?.get("artifacts") as? Map<*, *> ?: error("Missing SDK artifact-set receipt"))
    check(receipts.keys == expectedAbis)
    for (abi in expectedAbis) {
        val binary = nativeDir.resolve("$abi/libmega.so")
        check(binary.parentFile.list()?.toSet() == setOf("libmega.so") && binary.isFile)
        val digest = MessageDigest.getInstance("SHA-256").digest(binary.readBytes()).joinToString("") { "%02x".format(it.toInt() and 0xff) }
        if (privateAudioSources) {
            check(digest == "f7d19443145cde0e9de2d70ae66543451b76f5d0e17bd4d542ab95466a4e2aad") { "Pinned private SDK artifact changed." }
        } else {
            val receipt = receipts[abi] as Map<*, *>
            check(receipt["sdk_revision"] == "c9b4bb1648595a27a566f0854694332bca58dd78" &&
                receipt["vcpkg_revision"] == "9e593bb18ea69cc5095e012465dcd675a822ed0d" &&
                receipt["ndk"] == "27.1.12297006" && receipt["abi"] == abi &&
                receipt["min_api"] == 28 && receipt["sha256"] == digest &&
                receipt["jni_sha256"] == "46f079b2a95c9210c17e037472408b12c4d5194032bf5eb241f7c041ee637900") { "Public Sources SDK receipt mismatch." }
        }
    }
}
// Ordinary locale builds must be explicitly staged. Empty properties keep
// the current English distribution unchanged. A partial marker is invalid.
val regularLocaleChannel = providers.gradleProperty("ocf-regular-locale-channel").orNull.orEmpty()
val regularLocaleReceipt = providers.gradleProperty("ocf-regular-locale-receipt-sha256").orNull.orEmpty()
val regularLocaleRevision = providers.gradleProperty("ocf-regular-locale-app-revision").orNull.orEmpty()
check(!fdroidGuidedUnsigned || regularLocaleChannel == "fdroid") { "F-Droid requires its own exact locale receipt." }
if (fdroidGuidedUnsigned) {
    val staged = JsonSlurper().parse(file("src/fdroidGuided/assets/ocf-fdroid-guided/qualification-receipt.json")) as Map<*, *>
    check(staged["source"] == regularLocaleRevision && staged["locale_receipt_sha256"] == regularLocaleReceipt && staged["package"] == "org.ocfproject.ocf") {
        "F-Droid qualification and locale source receipts must agree."
    }
}
check(!mainGuidedRelease || regularLocaleChannel == (if (githubPreviewInstaller) "github-preview" else "play")) {
    "Guided production candidate requires exact ordinary locale content."
}
if (regularLocaleChannel.isNotEmpty() || regularLocaleReceipt.isNotEmpty() || regularLocaleRevision.isNotEmpty()) {
    check(
        !privateLabs && regularLocaleReceipt.matches(Regex("[a-f0-9]{64}")) &&
            regularLocaleRevision.matches(Regex("[a-f0-9]{40}")) &&
            ((regularLocaleChannel == "github-preview" && githubPreviewInstaller && previewUnsigned && !storeUnsigned) ||
                (regularLocaleChannel == "play" && storeUnsigned && !previewUnsigned && !githubPreviewInstaller) ||
                (regularLocaleChannel == "fdroid" && fdroidGuidedUnsigned && !storeUnsigned && !previewUnsigned && !githubPreviewInstaller))
    ) { "Regular locale receipt requires an exact ordinary Android distribution." }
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
    // The SDK is already a pinned stripped artifact. Preserve its exact bytes in private packages.
    if (audioSourcesEnabled) packaging.jniLibs.keepDebugSymbols.add("**/libmega.so")
    sourceSets {
        getByName("main").java.srcDir(
            if (githubPreviewInstaller) "src/githubPreview/kotlin" else "src/noPreviewInstaller/kotlin"
        )
        getByName("main").java.srcDir(if (mainGuidedVisuals) "src/stillwater/kotlin" else "src/noStillwater/kotlin")
        if (mainGuidedVisuals) {
            val assets = file("src/stillwater/assets")
            check(listOf("stillwater", "stillwater-light-box", "stillwater-paths").all {
                assets.resolve("$it/index.html").isFile
            }) { "Verified offline guided visual runtime is missing." }
            getByName("main").assets.srcDir(assets)
        }
        if (mainGuidedRelease) {
            getByName("main").assets.srcDir(file("src/guidedRelease/assets"))
        }
        if (fdroidGuidedUnsigned) {
            getByName("main").assets.srcDir(file("src/fdroidGuided/assets"))
        }
        if (regularLocaleChannel.isNotEmpty()) {
            val staged = file("src/regularLocaleNotifications/res")
            check(staged.isDirectory) { "Missing native notification locale stage." }
            getByName("release").res.srcDir(staged)
        }
        if (sourcesQualification) getByName("main").assets.srcDir("src/audioSourcesQualification/assets")
        if (audioSourcesEnabled) {
            getByName("main").java.srcDirs("src/audioSources/kotlin", "src/audioSources/java")
            getByName("main").java.srcDirs("../audio-sources/bridge", "../audio-sources/sdk-artifacts/generated", "../audio-sources/sdk-artifacts/wrapper")
            // Desktop Swing adapters are excluded from the Android wrapper source root.
            getByName("main").jniLibs.srcDir(requireNotNull(audioSourcesNativeDir))
            getByName("main").assets.srcDir("../audio-sources/notice-assets")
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
            storeUnsigned || fdroidGuidedUnsigned -> "org.ocfproject.ocf"
            else -> "org.ocfproject.ocf.preview"
        }
        manifestPlaceholders["ocfAppLabel"] =
            if (privateLabs) "OCF Labs" else if (storeUnsigned || fdroidGuidedUnsigned) "Open Consciousness Functions" else "OCF Preview"
        buildConfigField("boolean", "OCF_PRIVATE_LABS", privateLabs.toString())
        buildConfigField("boolean", "OCF_MAIN_GUIDED_VISUALS", mainGuidedVisuals.toString())
        buildConfigField("boolean", "OCF_FDROID_GUIDED_QUALIFICATION", fdroidGuidedUnsigned.toString())
        buildConfigField("String", "OCF_FDROID_EXPECTED_SIGNER_SHA256", "\"$fdroidExpectedSigner\"")
        buildConfigField("boolean", "OCF_MAIN_GUIDED_RELEASE_CANDIDATE", mainGuidedRelease.toString())
        buildConfigField("String", "OCF_GUIDED_RELEASE_POLICY_SHA256", "\"$guidedReleasePolicyDigest\"")
        buildConfigField("boolean", "OCF_DIRECT_GITHUB_PREVIEW", githubPreviewInstaller.toString())
        buildConfigField("boolean", "OCF_PRIVATE_AUDIO_SOURCES", audioSourcesEnabled.toString())
        buildConfigField("boolean", "OCF_AUDIO_SOURCES_QUALIFICATION", sourcesQualification.toString())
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
            val playArmv7 = providers.gradleProperty("ocf-play-armv7-rehearsal").orNull == "true"
            val targets = if (playArmv7) "android-arm,android-arm64,android-x64" else "android-arm64,android-x64"
            check(providers.gradleProperty("target-platform").orNull == targets) {
                "Store build requires the exact explicitly selected Flutter targets."
            }
            check(!playArmv7 || (labsNativeLibs != null && regularLocaleChannel == "play")) {
                "ARMv7 Play rehearsal requires native renderer and exact locale payload."
            }
            ndk { abiFilters += if (playArmv7) listOf("armeabi-v7a", "arm64-v8a", "x86_64") else listOf("arm64-v8a", "x86_64") }
        }
        if (fdroidGuidedUnsigned) {
            check(providers.gradleProperty("disable-abi-filtering").orNull == "true" &&
                providers.gradleProperty("target-platform").orNull == "android-arm,android-arm64,android-x64") {
                "Full F-Droid qualification requires all three supported Android ABIs."
            }
            ndk { abiFilters += listOf("armeabi-v7a", "arm64-v8a", "x86_64") }
        }
        if (previewUnsigned) {
            val targets = providers.gradleProperty("target-platform").orNull
            val abis = when (targets) {
                "android-arm" -> listOf("armeabi-v7a")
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
        if (!storeUnsigned && !previewUnsigned && !fdroidGuidedUnsigned) create("localPreview") {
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
            if (!storeUnsigned && !previewUnsigned && !fdroidGuidedUnsigned) signingConfig = signingConfigs.getByName("localPreview")
            proguardFiles("proguard-rules.pro")
            if (audioSourcesEnabled) proguardFiles("../audio-sources/private-proguard-rules.pro")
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
dependencies {
    if (audioSourcesEnabled) implementation("androidx.exifinterface:exifinterface:1.4.1")
}
flutter { source = "../.." }
