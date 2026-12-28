package com.follow.clashx.service.models

import com.google.gson.Gson
import com.google.gson.JsonParseException
import java.util.Locale

/** Gson fills it from the Core's JSON, and R8 keeps this package's field names for it. */
data class NotificationStats(
    val up: Long = 0,
    val down: Long = 0,
    val node: String? = "",
) {
    private val rates: String
        get() = "↓ ${rate(down)}  ↑ ${rate(up)}"

    /** The rates come first so a long node name is what the ellipsis cuts. */
    val text: String
        get() = if (node.isNullOrEmpty()) rates else "$rates · $node"

    val expandedText: String
        get() = if (node.isNullOrEmpty()) rates else "$rates\n$node"

    companion object {
        private val gson = Gson()
        private val units = listOf("B", "KB", "MB", "GB", "TB")

        fun parse(json: String): NotificationStats? {
            if (json.isEmpty()) return null
            return try {
                gson.fromJson(json, NotificationStats::class.java)
            } catch (_: JsonParseException) {
                null
            }
        }

        fun rate(bytes: Long): String {
            var size = bytes.coerceAtLeast(0).toDouble()
            var unit = 0
            while (size >= 1024 && unit < units.lastIndex) {
                size /= 1024
                unit++
            }
            val value = String.format(Locale.ROOT, "%.1f", size).removeSuffix(".0")
            return "$value${units[unit]}/s"
        }
    }
}
