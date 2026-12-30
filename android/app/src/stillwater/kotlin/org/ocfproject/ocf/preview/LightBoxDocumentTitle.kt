// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

import java.io.ByteArrayInputStream
import java.io.DataInputStream
import java.io.IOException
import java.io.InputStream
import java.io.SequenceInputStream

/** Establish the localized accessible document title before WebView parses it.
 * onPageFinished alone is too late for Android's cached accessibility tree.
 * Preserve the audited viewer, attribution, assets and all remaining bytes.
 */
internal object LightBoxDocumentTitle {
    private const val lightBoxHeader =
        "<!doctype html>\n<html lang=\"en\">\n<head>\n" +
        "<meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1,viewport-fit=cover\">\n" +
        "<meta name=\"theme-color\" content=\"#07111c\">\n" +
        "<title>Stillwater · Light and Box</title>\n"

    private const val modelHeader =
        "<!doctype html>\n<html lang=\"en\">\n<head>\n<meta charset=\"utf-8\">\n" +
        "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'none'; img-src data:; media-src 'none'; worker-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'\">\n" +
        "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1,viewport-fit=cover\">\n" +
        "<title>Stillwater · OCF model viewer</title>\n"

    fun modelTitle(energyBar: Boolean, locale: String): String =
        if (energyBar) when (locale) {
            "es" -> "Aprende la barra de energía"
            "pt" -> "Aprenda a barra de energia"
            "fr" -> "Apprendre la barre d’énergie"
            "zh" -> "学习能量棒工具"
            else -> "Learn Energy Bar Tool"
        } else when (locale) {
            "es" -> "3D detallado"
            "pt" -> "3D detalhado"
            "fr" -> "3D détaillée"
            "zh" -> "精细 3D"
            else -> "Detailed 3D"
        }

    fun title(mode: String, locale: String): String {
        require(mode in setOf("trip", "box"))
        return if (mode == "trip") "Focus 15 → 21" else when (locale) {
            "es" -> "Caja de conversión de energía · 3D"
            "pt" -> "Caixa de conversão de energia · 3D"
            "fr" -> "Boîte de conversion d’énergie · 3D"
            "zh" -> "能量转换盒 · 3D"
            else -> "Energy Conversion Box · 3D"
        }
    }

    fun localized(source: InputStream, mode: String, locale: String): InputStream =
        localizedHeader(source, lightBoxHeader, "Stillwater · Light and Box", locale) {
            title(mode, locale)
        }

    fun localizedModel(source: InputStream, energyBar: Boolean, locale: String): InputStream =
        localizedHeader(source, modelHeader, "Stillwater · OCF model viewer", locale) {
            modelTitle(energyBar, locale)
        }

    private fun localizedHeader(source: InputStream, sourceHeader: String, oldTitle: String,
        locale: String, title: () -> String): InputStream {
        try {
            require(locale in setOf("en", "es", "pt", "fr", "zh"))
            val original = sourceHeader.toByteArray(Charsets.UTF_8)
            val prefix = ByteArray(original.size)
            DataInputStream(source).readFully(prefix)
            if (!prefix.contentEquals(original)) {
                throw IOException("The verified visual practice header is unavailable.")
            }
            val language = if (locale == "zh") "zh-Hans" else locale
            val localized = sourceHeader
                .replace("<html lang=\"en\">", "<html lang=\"$language\">")
                .replace("<title>$oldTitle</title>", "<title>${title()}</title>")
                .toByteArray(Charsets.UTF_8)
            return SequenceInputStream(ByteArrayInputStream(localized), source)
        } catch (e: Exception) {
            source.close()
            throw e
        }
    }
}
