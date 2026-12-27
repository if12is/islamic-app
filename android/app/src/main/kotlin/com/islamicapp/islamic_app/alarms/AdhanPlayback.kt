package com.islamicapp.islamic_app.alarms

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.KeyEvent
import androidx.annotation.RequiresApi
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/**
 * Decides whether an adhan is played by [AdhanPlaybackService] or left to its
 * notification channel, and hands it over.
 *
 * Why not the channel alone: Android cuts a notification's sound the moment a
 * volume key is pressed. Playing it ourselves lets the keys change its volume
 * instead, and lets turning the phone over stop it.
 *
 * One rule above the rest: an adhan is never lost. Anything that stands in the
 * way of the service (not allowed to start, too slow, a sound that will not
 * open) returns false, and the caller posts to the channel as before.
 */
object AdhanPlayback {
    private const val TAG = "PrayerAlarms"

    /** Every adhan channel starts with this; see NotificationService.channelAdhan. */
    private const val ADHAN_CHANNEL_PREFIX = "prayer_adhan_"

    /** Silent twins of the adhan channel: the service makes the sound itself. */
    private const val CHANNEL_VIBRATING = "adhan_playing_v1"
    private const val CHANNEL_STILL = "adhan_playing_still_v1"

    /** How long the service gets to begin before the channel takes over. */
    private const val START_TIMEOUT_MS = 5_000L

    const val EXTRA_TOKEN = "adhan_token"

    /** What the native side reads of the Dart settings, with no engine running. */
    private const val FLUTTER_PREFS = "FlutterSharedPreferences"
    private const val KEY_PREFERENCES = "flutter.notification_prefs_v1"
    private const val KEY_LOCALE = "flutter.app_locale"

    /** One hand-over from the engine's thread to the service on the main one. */
    class Request(val item: PlanItem, val sound: Uri, val channel: String) {
        private val state = AtomicInteger(PENDING)
        private val done = CountDownLatch(1)

        @Volatile
        private var playing = false

        /** The service takes it on; false once the caller has given up. */
        fun claim(): Boolean = state.compareAndSet(PENDING, CLAIMED)

        fun report(started: Boolean) {
            playing = started
            done.countDown()
        }

        /** True when the service is making the sound. */
        fun await(timeoutMs: Long): Boolean {
            if (!done.await(timeoutMs, TimeUnit.MILLISECONDS)) {
                // Not begun yet: withdraw it, so it cannot sound on top of the
                // channel later. Already begun: give it as long again.
                if (state.compareAndSet(PENDING, ABANDONED)) return false
                done.await(timeoutMs, TimeUnit.MILLISECONDS)
            }
            return playing
        }

        private companion object {
            const val PENDING = 0
            const val CLAIMED = 1
            const val ABANDONED = 2
        }
    }

    private val requests = ConcurrentHashMap<Int, Request>()
    private val tokens = AtomicInteger()

    fun take(token: Int): Request? = requests.remove(token)

    /**
     * Play [item] through the service. False means it was not, for whatever
     * reason, and the caller must post it to its channel.
     *
     * Never call on the main thread: it waits for the service, which starts
     * there.
     */
    fun play(context: Context, item: PlanItem): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        if (!item.alarm || item.silent || !item.channel.startsWith(ADHAN_CHANNEL_PREFIX)) return false
        if (Looper.myLooper() == Looper.getMainLooper()) return false

        val app = context.applicationContext
        val token = tokens.incrementAndGet()
        return try {
            val request = requestFor(app, item) ?: return false
            requests[token] = request
            app.startForegroundService(
                Intent(app, AdhanPlaybackService::class.java).putExtra(EXTRA_TOKEN, token),
            )
            val playing = request.await(START_TIMEOUT_MS)
            PrayerPlan.log(app, if (playing) "adhan playing" else "adhan to channel", "${item.id}")
            playing
        } catch (error: Exception) {
            // ForegroundServiceStartNotAllowedException on Android 12+, when
            // the alarm was inexact and so earned no exemption.
            Log.w(TAG, "Adhan service not started: ${error.javaClass.simpleName}: ${error.message}")
            PrayerPlan.log(app, "adhan to channel", "${item.id} ${error.javaClass.simpleName}")
            false
        } finally {
            requests.remove(token)
        }
    }

    /**
     * What to play and where to post it, or null when the user has asked for
     * quiet in a way only the channel path honours.
     */
    @RequiresApi(Build.VERSION_CODES.O)
    private fun requestFor(context: Context, item: PlanItem): Request? {
        if (!AlarmNotifier.notificationsEnabled(context)) return null
        val manager = context.getSystemService(NotificationManager::class.java) ?: return null
        val audio = context.getSystemService(AudioManager::class.java) ?: return null

        // The user's own channel stays in charge: switched off, turned down
        // below the level that makes a sound, or set to "no sound" means the
        // channel path, which then behaves as they chose. Its sound is also
        // what plays, so a tone changed in system settings is followed.
        val original = manager.getNotificationChannel(item.channel) ?: return null
        if (original.importance < NotificationManager.IMPORTANCE_DEFAULT) return null
        val sound = original.sound?.takeIf { it != Uri.EMPTY } ?: return null

        // Total silence, a call ringing or in progress.
        if (manager.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_NONE) return null
        if (audio.mode != AudioManager.MODE_NORMAL) return null

        val channel = silentChannel(context, manager, original)
        if (manager.getNotificationChannel(channel)?.importance == NotificationManager.IMPORTANCE_NONE) {
            return null
        }
        return Request(item, sound, channel)
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun silentChannel(
        context: Context,
        manager: NotificationManager,
        original: NotificationChannel,
    ): String {
        // A channel's vibration is frozen, hence one for each choice.
        val vibrates = original.shouldVibrate()
        val id = if (vibrates) CHANNEL_VIBRATING else CHANNEL_STILL
        val arabic = isArabic(context)
        val name = when {
            vibrates -> if (arabic) "الأذان أثناء التشغيل" else "Adhan while playing"
            else -> if (arabic) "الأذان أثناء التشغيل (بدون اهتزاز)" else "Adhan while playing (no vibration)"
        }
        val channel = NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH)
        channel.setSound(null, null)
        channel.enableVibration(vibrates)
        if (vibrates) {
            original.vibrationPattern?.let { channel.vibrationPattern = it }
        }
        channel.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        manager.createNotificationChannel(channel)
        return id
    }

    fun isArabic(context: Context): Boolean =
        context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
            .getString(KEY_LOCALE, "ar") != "en"

    /** Whether turning the phone face down stops the adhan; on unless chosen. */
    fun flipStops(context: Context): Boolean = try {
        val raw = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
            .getString(KEY_PREFERENCES, null)
        raw == null || JSONObject(raw).optBoolean("flipToStopAdhan", true)
    } catch (error: Exception) {
        true
    }

    /**
     * The volume keys while the app is on screen. The recitation's media
     * controller is attached to the activity and would send them to the music
     * stream, so while an adhan plays they are taken for its own. Main thread.
     */
    fun onVolumeKey(context: Context, event: KeyEvent): Boolean {
        val direction = when (event.keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> AudioManager.ADJUST_RAISE
            KeyEvent.KEYCODE_VOLUME_DOWN -> AudioManager.ADJUST_LOWER
            else -> return false
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !AdhanPlaybackService.isPlaying()) {
            return false
        }
        if (event.action == KeyEvent.ACTION_DOWN) {
            context.getSystemService(AudioManager::class.java)?.adjustStreamVolume(
                AudioManager.STREAM_ALARM,
                direction,
                AudioManager.FLAG_SHOW_UI,
            )
        }
        return true
    }

    /**
     * Stop the adhan of [id], or whichever is playing when null. [remove] takes
     * its notification with it.
     */
    fun stop(id: Int?, remove: Boolean = true) {
        Handler(Looper.getMainLooper()).post { AdhanPlaybackService.stop(id, remove) }
    }
}
