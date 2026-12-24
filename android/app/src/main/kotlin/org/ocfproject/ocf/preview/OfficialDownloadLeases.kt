// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview

/** One foreground service generation, with isolated progress and cancellation per transfer. */
internal class OfficialDownloadLeases {
    data class Progress(val title: String, val status: String, val percent: Int? = null)
    data class Start(val generation: String, val needsService: Boolean)

    private val entries = linkedMapOf<String, Progress>()
    var generation: String? = null
        private set

    fun add(token: String, title: String, status: String): Start {
        require(token !in entries)
        val previous = generation
        val current = previous ?: token
        generation = current
        entries[token] = Progress(title.take(160), status.take(240))
        return Start(current, previous == null)
    }

    fun contains(token: String?): Boolean = token != null && token in entries

    fun update(token: String, status: String, percent: Int?, title: String? = null): Boolean {
        val previous = entries[token] ?: return false
        entries[token] = previous.copy(
            title = title?.take(160) ?: previous.title,
            status = status.take(240),
            percent = percent?.coerceIn(0, 100),
        )
        return true
    }

    fun remove(token: String?): Boolean {
        if (token == null || entries.remove(token) == null) return false
        if (entries.isEmpty()) generation = null
        return true
    }

    fun clear(expectedGeneration: String?) {
        if (expectedGeneration == null || generation != expectedGeneration) return
        entries.clear()
        generation = null
    }

    fun progress(): List<Progress> = entries.values.toList()
}
