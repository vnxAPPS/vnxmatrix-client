package com.follow.clashx.service.models

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class NotificationStatsTest {
    @Test
    fun `rates read like the app's traffic`() {
        assertEquals("0B/s", NotificationStats.rate(0))
        assertEquals("512B/s", NotificationStats.rate(512))
        assertEquals("1KB/s", NotificationStats.rate(1024))
        assertEquals("1.5KB/s", NotificationStats.rate(1536))
        assertEquals("3.2MB/s", NotificationStats.rate(3_355_443))
    }

    @Test
    fun `the text puts the rates before the node`() {
        val stats = NotificationStats(up = 1024, down = 2048, node = "Sweden")

        assertEquals("↓ 2KB/s  ↑ 1KB/s · Sweden", stats.text)
        assertEquals("↓ 2KB/s  ↑ 1KB/s\nSweden", stats.expandedText)
    }

    @Test
    fun `a stat without a node shows only the rates`() {
        assertEquals("↓ 0B/s  ↑ 0B/s", NotificationStats().text)
    }

    @Test
    fun `the Core's answer parses, and an empty one reads as none`() {
        assertEquals(
            NotificationStats(up = 10, down = 20, node = "Auto"),
            NotificationStats.parse("""{"up":10,"down":20,"node":"Auto"}"""),
        )
        assertNull(NotificationStats.parse(""))
        assertNull(NotificationStats.parse("not json"))
    }

    @Test
    fun `a null node from the Core reads as no node`() {
        val stats = NotificationStats.parse("""{"up":0,"down":0,"node":null}""")

        assertEquals("↓ 0B/s  ↑ 0B/s", stats?.text)
    }
}
