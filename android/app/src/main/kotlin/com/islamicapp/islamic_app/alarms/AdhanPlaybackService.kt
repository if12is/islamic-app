package com.islamicapp.islamic_app.alarms

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import androidx.annotation.RequiresApi
import androidx.core.app.NotificationCompat
import com.islamicapp.islamic_app.R

/**
 * Sounds one adhan, for as long as it lasts.
 *
 * The media session, reporting itself as playing on the alarm stream, is what
 * sends the hardware volume keys to that stream, screen on or off. The adhan
 * ends by itself, from the notification (dismiss, stop, tap), by turning the
 * phone face down, or when a call takes the audio.
 */
@RequiresApi(Build.VERSION_CODES.O)
class AdhanPlaybackService : Service(), SensorEventListener {
    private var item: PlanItem? = null
    private var channel = ""
    private var player: MediaPlayer? = null
    private var session: MediaSession? = null
    private var focus: AudioFocusRequest? = null
    private var wakeLock: PowerManager.WakeLock? = null
    /** One for each sensor listened to, so their readings never mix. */
    private val flips = mutableMapOf<Sensor, FlipDetector>()
    private val main = Handler(Looper.getMainLooper())
    private val overrun = Runnable { finish(remove = false, why = "timed out") }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = this
    }

    override fun onDestroy() {
        release()
        if (running === this) running = null
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            val id = intent.getIntExtra(AlarmEngine.EXTRA_ID, -1)
            val remove = intent.getBooleanExtra(EXTRA_REMOVE, true)
            if (item?.id == id) finish(remove, "notification")
            if (item == null) stopSelf()
            return START_NOT_STICKY
        }

        val request = AdhanPlayback.take(intent?.getIntExtra(AdhanPlayback.EXTRA_TOKEN, -1) ?: -1)
        if (request == null || !request.claim()) {
            standDown()
            return START_NOT_STICKY
        }
        try {
            begin(request)
            request.report(true)
        } catch (error: Exception) {
            Log.w(TAG, "Adhan ${request.item.id} not played: $error")
            standDown()
            request.report(false)
        }
        return START_NOT_STICKY
    }

    /** Throws, leaving whatever was playing alone, if it cannot begin. */
    private fun begin(request: AdhanPlayback.Request) {
        val audio = getSystemService(AudioManager::class.java)!!
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        // Opened before anything is shown: a sound that will not open goes to
        // the channel without the phone having buzzed twice.
        val next = MediaPlayer()
        try {
            next.setAudioAttributes(attributes)
            next.setDataSource(applicationContext, request.sound)
            next.prepare()
        } catch (error: Exception) {
            next.release()
            throw error
        }

        // A newer adhan, or a test, takes the place of the one before it.
        val previous = item
        val previousChannel = channel
        release()

        val asked = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(attributes)
            .setOnAudioFocusChangeListener({ change ->
                if (change == AudioManager.AUDIOFOCUS_LOSS ||
                    change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
                ) {
                    finish(remove = false, why = "audio focus lost")
                }
            }, main)
            .build()

        try {
            item = request.item
            channel = request.channel
            val notification = notification(request.item, request.channel, playing = true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    request.item.id,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
                )
            } else {
                startForeground(request.item.id, notification)
            }
            // Moving the service to a new id takes the old notification away.
            if (previous != null && previous.id != request.item.id) {
                post(previous, previousChannel)
            }

            if (audio.requestAudioFocus(asked) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
                throw IllegalStateException("audio focus refused")
            }
            focus = asked

            wakeLock = getSystemService(PowerManager::class.java)
                ?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "$packageName:adhan")
                ?.apply { acquire(MAX_MS) }

            session = MediaSession(this, "adhan").apply {
                setPlaybackToLocal(attributes)
                setCallback(object : MediaSession.Callback() {
                    override fun onPause() = finish(remove = false, why = "media button")

                    override fun onStop() = finish(remove = false, why = "media button")
                }, main)
                setPlaybackState(
                    PlaybackState.Builder()
                        .setActions(
                            PlaybackState.ACTION_PAUSE or
                                PlaybackState.ACTION_STOP or
                                PlaybackState.ACTION_PLAY_PAUSE
                        )
                        .setState(PlaybackState.STATE_PLAYING, 0L, 1f)
                        .build()
                )
                isActive = true
            }

            next.setOnCompletionListener { finish(remove = false, why = "completed") }
            next.setOnErrorListener { _, what, extra ->
                // Broke after starting: let the channel have it after all.
                failOver("player error $what/$extra")
                true
            }
            player = next
            next.start()
            // A tone marked to loop would otherwise never end.
            main.postDelayed(overrun, MAX_MS)
            listenForFlip()
        } catch (error: Exception) {
            next.release()
            release()
            item = null
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            throw error
        }
    }

    /**
     * Started with nothing to play. Android requires startForeground after
     * every start all the same, and kills the app without it: under the adhan
     * already playing if there is one, otherwise on an id of its own so no
     * alert already posted is replaced.
     */
    private fun standDown() {
        val current = item
        if (current != null) {
            try {
                startForeground(current.id, notification(current, channel, playing = true, again = true))
            } catch (error: Exception) {
                Log.w(TAG, "Could not keep adhan ${current.id} in front: $error")
            }
            return
        }
        try {
            val manager = getSystemService(NotificationManager::class.java)!!
            val id = "adhan_standby_v1"
            if (manager.getNotificationChannel(id) == null) {
                manager.createNotificationChannel(
                    NotificationChannel(id, "Adhan", NotificationManager.IMPORTANCE_LOW)
                        .apply { setSound(null, null) },
                )
            }
            startForeground(
                PLACEHOLDER_ID,
                NotificationCompat.Builder(this, id).setSmallIcon(R.drawable.ic_stat_fajr).build(),
            )
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (error: Exception) {
            Log.w(TAG, "Could not stand the adhan service down: $error")
        }
        stopSelf()
    }

    /** [again] when it is already showing, so it neither buzzes nor takes the screen. */
    private fun notification(
        item: PlanItem,
        channel: String,
        playing: Boolean,
        again: Boolean = !playing,
    ) =
        AlarmNotifier.builder(this, item, channel).apply {
            setOnlyAlertOnce(again)
            if (playing) {
                if (item.fullScreen && !again) {
                    setFullScreenIntent(AlarmNotifier.fullScreenPending(this@AdhanPlaybackService, item), true)
                }
                setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                val label = if (AdhanPlayback.isArabic(this@AdhanPlaybackService)) "إيقاف الأذان" else "Stop adhan"
                addAction(0, label, stopPending(item, remove = false))
                setDeleteIntent(stopPending(item, remove = true))
            }
        }.build()

    private fun post(item: PlanItem, channel: String) {
        try {
            getSystemService(NotificationManager::class.java)
                ?.notify(item.id, notification(item, channel, playing = false))
        } catch (error: SecurityException) {
            Log.w(TAG, "Could not keep alert ${item.id}: $error")
        }
    }

    private fun stopPending(item: PlanItem, remove: Boolean): PendingIntent =
        PendingIntent.getService(
            this,
            item.id,
            Intent(this, AdhanPlaybackService::class.java).apply {
                action = ACTION_STOP
                data = android.net.Uri.parse("adhan-stop://${item.id}/$remove")
                putExtra(AlarmEngine.EXTRA_ID, item.id)
                putExtra(EXTRA_REMOVE, remove)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /** End the adhan; [remove] takes the notification with it. */
    private fun finish(remove: Boolean, why: String) {
        val current = item ?: return
        Log.i(TAG, "Adhan ${current.id} ended: $why")
        release()
        item = null
        if (remove) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            // Kept in the shade, as the channel's would be, without Stop.
            stopForeground(STOP_FOREGROUND_DETACH)
            post(current, channel)
        }
        stopSelf()
        val app = applicationContext
        AlarmEngine.submit { PrayerPlan.log(app, "adhan ended", "${current.id} $why") }
    }

    private fun failOver(why: String) {
        val current = item ?: return
        Log.w(TAG, "Adhan ${current.id} failed: $why")
        release()
        item = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        AlarmNotifier.post(this, current)
        stopSelf()
    }

    /** Sound, session, sensors, focus and wake lock; safe to call twice. */
    private fun release() {
        main.removeCallbacks(overrun)
        if (flips.isNotEmpty()) {
            getSystemService(SensorManager::class.java)?.unregisterListener(this)
            flips.clear()
        }
        player?.release()
        player = null
        session?.release()
        session = null
        focus?.let { getSystemService(AudioManager::class.java)?.abandonAudioFocusRequest(it) }
        focus = null
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    /**
     * The ordinary accelerometer, and the wake-up one where the phone has it:
     * some makers stop delivering the ordinary one once the screen is off,
     * wake lock or not. Whichever sees the turn first ends the adhan.
     */
    private fun listenForFlip() {
        if (!AdhanPlayback.flipStops(this)) return
        val sensors = getSystemService(SensorManager::class.java) ?: return
        val found = listOfNotNull(
            sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER),
            sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER, true),
        ).distinct()
        for (sensor in found) {
            // No batching: a reading kept back is a flip answered late.
            if (sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_GAME, 0, main)) {
                flips[sensor] = FlipDetector()
            }
        }
        Log.i(TAG, "Listening for a flip: ${flips.keys.joinToString { "${it.name} wake=${it.isWakeUpSensor}" }}")
    }

    override fun onSensorChanged(event: SensorEvent) {
        val detector = flips[event.sensor] ?: return
        val (x, y, z) = event.values
        if (detector.onSample(x, y, z, event.timestamp / 1_000_000)) {
            finish(remove = false, why = "turned face down")
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    companion object {
        private const val TAG = "PrayerAlarms"
        private const val ACTION_STOP = "com.islamicapp.islamic_app.ADHAN_STOP"
        private const val EXTRA_REMOVE = "remove"
        private const val PLACEHOLDER_ID = 987000
        private const val MAX_MS = 10 * 60 * 1000L

        private var running: AdhanPlaybackService? = null

        /** Main thread only. */
        fun isPlaying(): Boolean = running?.item != null

        /** Main thread only; see [AdhanPlayback.stop]. */
        fun stop(id: Int?, remove: Boolean) {
            val service = running ?: return
            if (id == null || service.item?.id == id) service.finish(remove, "app")
        }
    }
}
