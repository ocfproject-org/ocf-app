// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import java.io.File
import java.io.IOException
import java.security.MessageDigest
import java.util.zip.ZipFile

/** No intent or permission. Prepare a cache root and independently verify
 * a staged APK before a future explicit Android system installer handoff. */
internal object PreviewApkArchive {
    private const val directory = "direct-preview-apk"
    private const val apkName = "payload.apk"
    private const val maxBytes = 512L * 1024L * 1024L
    private const val expireMillis = 60L * 60L * 1000L
    private val stageName = Regex("pending-[a-zA-Z0-9_]{6,32}")
    private val hex = Regex("[a-f0-9]{64}")
    private val tag = Regex("v[0-9]{1,8}[.][0-9]{1,8}[.][0-9]{1,8}-alpha[.][0-9]{1,8}")
    private val requiredLibraries = setOf("libapp.so", "libflutter.so", "libocf_engine.so")

    private fun integer(value: Any?): Long? = when (value) {
        is Int -> value.toLong()
        is Long -> value
        else -> null
    }

    private fun root(context: Context) = File(context.cacheDir.canonicalFile, directory)

    fun stagingRoot(context: Context): String? {
        if (installedDirectPreview(context) == null) return null
        return try {
            val root = root(context)
            if ((!root.isDirectory && !root.mkdir()) || root.canonicalFile != root) return null
            val now = System.currentTimeMillis()
            var active = 0
            for (child in root.listFiles().orEmpty()) {
                if (!stageName.matches(child.name) || !child.isDirectory || child.canonicalFile != child) continue
                val payload = File(child, apkName)
                val age = now - (if (payload.isFile) payload.lastModified() else child.lastModified())
                if (age >= expireMillis) {
                    if (payload.isFile && payload.canonicalFile == payload) payload.delete()
                    if (!child.delete()) active++
                } else {
                    active++
                }
            }
            if (active >= 2) null else root.absolutePath
        } catch (_: IOException) {
            null
        }
    }

    fun verifiedFile(context: Context, stage: String, expected: Map<*, *>): File? {
        if (!verify(context, stage, expected)) return null
        return File(File(root(context), stage), apkName)
    }

    @Suppress("DEPRECATION", "UNNECESSARY_SAFE_CALL")
    fun verify(context: Context, stage: String, expected: Map<*, *>): Boolean {
        val installed = installedDirectPreview(context) ?: return false
        val expectedTag = expected["tag"] as? String ?: return false
        val bytes = integer(expected["bytes"]) ?: return false
        val build = integer(expected["build"]) ?: return false
        val minimumSdk = expected["minimumSdk"] as? Int ?: return false
        val sha = expected["sha256"] as? String ?: return false
        val abi = installed["abi"] as? String ?: return false
        val currentBuild = installed["build"] as? Long ?: return false
        if (!stageName.matches(stage) || !tag.matches(expectedTag) ||
            bytes !in 1L..maxBytes || build !in (currentBuild + 1)..2100000000L ||
            minimumSdk !in 1..Build.VERSION.SDK_INT || !hex.matches(sha) ||
            expected["identity"] != directPreviewPackage ||
            expected["abi"] != abi ||
            expected["signerSha256"] != directPreviewSigner) {
            return false
        }
        val architecture = when (abi) {
            "armeabi-v7a" -> "armv7"
            "arm64-v8a" -> "arm64"
            "x86_64" -> "x64"
            else -> return false
        }
        if (expected["filename"] != "ocf-preview_${expectedTag.substring(1)}_android_$architecture.apk") {
            return false
        }
        return try {
            val root = root(context)
            if (root.canonicalFile != root) return false
            val parent = File(root, stage)
            val apk = File(parent, apkName)
            if (parent.canonicalFile != parent || apk.canonicalFile != apk ||
                !apk.isFile || apk.length() != bytes) return false

            val digest = MessageDigest.getInstance("SHA-256")
            var read = 0L
            apk.inputStream().buffered().use { source ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val count = source.read(buffer)
                    if (count < 0) break
                    read += count
                    if (read > bytes) return false
                    digest.update(buffer, 0, count)
                }
            }
            if (read != bytes || lowercaseSha(digest.digest()) != sha) return false
            val flags = if (Build.VERSION.SDK_INT >= 28) {
                PackageManager.GET_SIGNING_CERTIFICATES
            } else {
                PackageManager.GET_SIGNATURES
            }
            val data = context.packageManager.getPackageArchiveInfo(apk.absolutePath, flags) ?: return false
            val application = data.applicationInfo ?: return false
            if (data.packageName != directPreviewPackage ||
                data.versionName != expectedTag.substring(1) ||
                androidPackageBuild(data) != build ||
                application.minSdkVersion != minimumSdk ||
                androidSigner(data) != directPreviewSigner ||
                data.splitNames?.isNotEmpty() == true) return false

            ZipFile(apk).use { archive ->
                if (archive.size() > 20000 || archive.getEntry("classes.dex") == null) return false
                val libraries = mutableSetOf<String>()
                for (entry in archive.entries()) {
                    if (entry.isDirectory || !entry.name.startsWith("lib/") || !entry.name.endsWith(".so")) continue
                    val parts = entry.name.split('/')
                    if (parts.size != 3 || parts[1] != abi || !libraries.add(parts[2])) return false
                }
                libraries.containsAll(requiredLibraries)
            }
        } catch (_: IOException) {
            false
        } catch (_: SecurityException) {
            false
        } catch (_: IllegalArgumentException) {
            false
        }
    }
}
