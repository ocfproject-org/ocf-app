// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import android.app.Activity
import android.os.Bundle
import android.os.Process
import android.util.Log
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File

// Synthetic fixture only; no network permission, no production APK or key.
class ProbeActivity : Activity() {
    private fun report(text: String) { Log.i("OcfAospProbe", text) }
    override fun onResume() {
        super.onResume()
        report("resumeReadiness=${PreviewSystemInstaller.readiness(this)}")
    }
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences("synthetic", MODE_PRIVATE)
        val launch = intent.getBooleanExtra("seed", false)
        if (BuildConfig.VERSION_CODE == 992011 && launch) {
            check(prefs.edit().putString("saved", "keep-private-marker").commit())
        }
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 200, 32, 0)
        }
        val status = TextView(this)
        layout.addView(status)
        fun button(label: String, action: () -> Unit) {
            layout.addView(Button(this).apply { text = label; setOnClickListener { action() } })
        }
        val installed = installedDirectPreview(this)
        val state = "version=${BuildConfig.VERSION_CODE} uid=${Process.myUid()} saved=${prefs.getString("saved", "MISSING")} abi=${installed?.get("abi")}"
        status.text = state
        report(state)
        button("Open Android source settings") {
            report("openSettings=${PreviewSystemInstaller.openSourceSettings(this)}")
        }
        button("Check synthetic candidate") {
            val ready = PreviewSystemInstaller.readiness(this)
            report("readiness=$ready")
            if (ready != "ready") {
                report("candidateReads=0")
                return@button
            }
            try {
                val dir = File(cacheDir, "direct-preview-apk/pending-probe01")
                check(dir.isDirectory || dir.mkdirs())
                val payload = File(dir, "payload.apk")
                assets.open("synthetic-next.apk").use { input -> payload.outputStream().use { input.copyTo(it) } }
                report("candidateReads=1")
                val verified = PreviewSystemInstaller.verify(this, "pending-probe01", mapOf(
                    "tag" to "v0.1.0-alpha.990012", "build" to 992012, "bytes" to payload.length(),
                    "minimumSdk" to 24,
                    "sha256" to assets.open("synthetic-next.sha").bufferedReader().use { it.readText().trim() },
                    "identity" to directPreviewPackage, "abi" to "x86_64", "signerSha256" to directPreviewSigner,
                    "filename" to "ocf-preview_0.1.0-alpha.990012_android_x64.apk",
                ))
                report("verify=${verified.status} handoff=${PreviewSystemInstaller.handoff(this, verified)}")
            } catch (error: Exception) { report("fixtureFailure=${error.javaClass.simpleName}") }
        }
        setContentView(layout)
    }
}
