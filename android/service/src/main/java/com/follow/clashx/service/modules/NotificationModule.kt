package com.follow.clashx.service.modules

import android.app.Notification.FOREGROUND_SERVICE_IMMEDIATE
import android.app.Service
import android.app.Service.STOP_FOREGROUND_REMOVE
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import com.follow.clashx.common.Components
import com.follow.clashx.common.GlobalState
import com.follow.clashx.common.QuickAction
import com.follow.clashx.common.ensureNotificationChannel
import com.follow.clashx.common.quickIntent
import com.follow.clashx.common.receiveBroadcastFlow
import com.follow.clashx.common.startForeground
import com.follow.clashx.common.toPendingIntent
import com.follow.clashx.core.Core
import com.follow.clashx.service.R
import com.follow.clashx.service.ServiceConfig
import com.follow.clashx.service.models.NotificationParams
import com.follow.clashx.service.models.NotificationStats
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onStart
import kotlinx.coroutines.flow.runningFold
import kotlinx.coroutines.launch

internal class NotificationModule(
    private val service: Service,
    private val scope: CoroutineScope,
) : ServiceModule {
    private val lock = Any()
    private var stopped = false
    private var posted: Rendered? = null
    private var unlocks = -1

    override fun start() {
        service.ensureNotificationChannel()
        update(ServiceConfig.notificationParams.value, null)
        val power = service.getSystemService(PowerManager::class.java)
        scope.launch {
            // Some ROMs, vivo's among them, drop updates posted behind the
            // keyguard, so unlocking posts once more. SystemUI, an app, sends
            // USER_PRESENT, which a receiver that is not exported never gets;
            // the action is protected.
            val unlocked = service.receiveBroadcastFlow(exported = true) {
                addAction(Intent.ACTION_USER_PRESENT)
            }.runningFold(0) { count, _ -> count + 1 }
            val interactive = service.receiveBroadcastFlow {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_SCREEN_OFF)
            }.map { power.isInteractive }.onStart { emit(power.isInteractive) }
            combine(unlocked, ServiceConfig.notificationParams, interactive, ::Inputs)
                .collectLatest { inputs ->
                    if (inputs.unlocks != unlocks) {
                        unlocks = inputs.unlocks
                        synchronized(lock) { posted = null }
                    }
                    val params = inputs.params
                    if (!params.showStats || !inputs.screenOn) {
                        update(params, null)
                        return@collectLatest
                    }
                    while (true) {
                        val stats = readStats(params)
                        // The Core answers synchronously, so a stop or a new
                        // input can land while it does.
                        currentCoroutineContext().ensureActive()
                        update(params, stats)
                        delay(STATS_INTERVAL_MS)
                    }
                }
        }
    }

    private data class Inputs(
        val unlocks: Int,
        val params: NotificationParams,
        val screenOn: Boolean,
    )

    private data class Rendered(
        val title: String,
        val text: String?,
        val expandedText: String?,
        val stopText: String?,
    )

    private fun readStats(params: NotificationParams): NotificationStats? = runCatching {
        NotificationStats.parse(Core.notificationStats(params.statsGroup, params.onlyStatisticsProxy))
    }.getOrNull()

    private val notificationBuilder: NotificationCompat.Builder by lazy {
        val intent = Intent().setComponent(Components.mainActivity)

        NotificationCompat.Builder(
            service,
            GlobalState.NOTIFICATION_CHANNEL,
        ).apply {
            setSmallIcon(R.drawable.ic_service)
            setContentTitle("FlClashX")
            setContentIntent(intent.toPendingIntent)
            setPriority(NotificationCompat.PRIORITY_LOW)
            setCategory(NotificationCompat.CATEGORY_SERVICE)
            setOngoing(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                foregroundServiceBehavior = FOREGROUND_SERVICE_IMMEDIATE
            }
            setShowWhen(true)
            setOnlyAlertOnce(true)
        }
    }

    private val stopIntent by lazy { QuickAction.STOP.quickIntent.toPendingIntent }

    private fun update(params: NotificationParams, stats: NotificationStats?) = synchronized(lock) {
        val rendered = Rendered(
            title = params.title,
            text = stats?.text,
            expandedText = stats?.expandedText,
            stopText = params.stopText.takeIf { params.showStopAction },
        )
        if (stopped || rendered == posted) return@synchronized
        service.startForeground(
            with(notificationBuilder) {
                setContentTitle(rendered.title)
                setContentText(rendered.text)
                setStyle(rendered.expandedText?.let { NotificationCompat.BigTextStyle().bigText(it) })
                clearActions()
                rendered.stopText?.let { addAction(0, it, stopIntent) }
                build()
            },
        )
        posted = rendered
    }

    private companion object {
        const val STATS_INTERVAL_MS = 1_000L
    }

    @Suppress("DEPRECATION")
    override fun stop() = synchronized(lock) {
        stopped = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            service.stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            service.stopForeground(true)
        }
    }
}
