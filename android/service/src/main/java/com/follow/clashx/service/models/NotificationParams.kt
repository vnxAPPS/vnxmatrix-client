package com.follow.clashx.service.models

data class NotificationParams(
    val title: String = "FlClashX",
    val stopText: String = "STOP",
    val showStopAction: Boolean = true,
    val showStats: Boolean = false,
    val statsGroup: String = "",
    val onlyStatisticsProxy: Boolean = false,
)
