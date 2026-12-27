package com.islamicapp.islamic_app

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.PowerManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.KeyEvent
import com.islamicapp.islamic_app.alarms.AdhanPlayback
import com.islamicapp.islamic_app.alarms.AlarmChannel
import com.islamicapp.islamic_app.alarms.AlarmEngine
import com.islamicapp.islamic_app.alarms.AlarmNotifier
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Extends AudioServiceActivity so Quran recitation keeps playing in the
 * background with lock-screen and headset controls (just_audio_background).
 *
 * Also hosts the adhan-sound channel: Android will only play a notification
 * sound it can read itself, so a file the user picks is copied into the shared
 * MediaStore notifications collection and referenced by its content:// URI.
 */
class MainActivity : AudioServiceActivity() {

    private var pendingResult: MethodChannel.Result? = null
    private var launchPayload: String? = null
    private var launchAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Honor Magic Capsule ignores the LOW-importance channel audio_service
        // would create. Pre-create it louder so the plugin reuses ours.
        ensureMediaNotificationChannel()
        super.onCreate(savedInstanceState)
        captureLaunch(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WebViewGuard.register(flutterEngine)
        DisplayChannel.register(this, flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handleCall(call, result) }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AlarmChannel.NAME)
            .setMethodCallHandler { call, result ->
                if (call.method == "takeLaunch") {
                    result.success(takeLaunch())
                } else {
                    AlarmChannel.handle(applicationContext, call, result)
                }
            }
    }

    /**
     * What the user tapped to get here, handed over once.
     *
     * A prayer alert shown by the alarm engine opens this activity with the
     * payload attached, the way the notification plugin's own launch details
     * work — so the app lands on the screen the alert was about.
     */
    private fun takeLaunch(): Map<String, String?>? {
        val payload = launchPayload
        val action = launchAction
        launchPayload = null
        launchAction = null
        if (payload == null && action == null) return null
        return mapOf("payload" to payload, "action" to action)
    }

    private fun captureLaunch(intent: Intent?) {
        val payload = intent?.getStringExtra(AlarmNotifier.EXTRA_PAYLOAD)
        val action = intent?.getStringExtra(AlarmNotifier.EXTRA_ACTION)
        if (payload != null || action != null) {
            launchPayload = payload
            launchAction = action
        }
        // A button under an alert opens the app but leaves the alert in the
        // shade; the plugin used to clear it, so this does.
        val notificationId = intent?.getIntExtra(AlarmNotifier.EXTRA_NOTIFICATION_ID, -1) ?: -1
        if (action != null && notificationId >= 0) {
            AlarmNotifier.dismiss(applicationContext, notificationId)
        } else if (notificationId >= 0 &&
            intent?.getBooleanExtra(AlarmNotifier.EXTRA_FULL_SCREEN, false) == false &&
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        ) {
            // A tap on the alert: the adhan stops, as the channel's would.
            AdhanPlayback.stop(notificationId)
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        AdhanPlayback.onVolumeKey(this, event) || super.dispatchKeyEvent(event)

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        captureLaunch(intent)
    }

    override fun onResume() {
        super.onResume()
        DisplayChannel.apply(this)
        // Opening the app is the one moment that recovers from the system
        // having stopped it, which cancels every alarm it held. Off the main
        // thread: the plan is a file of a few hundred kilobytes.
        AlarmEngine.armAsync(applicationContext, "foreground")
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "importAudioFile" -> startImport(result)
            "installSound" -> installSound(
                call.argument<String>("path"),
                call.argument<String>("name"),
                result,
            )
            "pickSystemSound" -> startSystemPicker(result)
            "soundTitle" -> result.success(titleFor(call.argument<String>("uri")))
            "deleteSound" -> result.success(deleteOwnSound(call.argument<String>("uri")))
            "isIgnoringBatteryOptimizations" ->
                result.success(isIgnoringBatteryOptimizations())
            "requestIgnoreBatteryOptimizations" ->
                result.success(requestIgnoreBatteryOptimizations())
            "openAppNotificationSettings" ->
                result.success(openAppNotificationSettings())
            "openAutostartSettings" -> result.success(openAutostartSettings())
            "deviceManufacturer" -> result.success(Build.MANUFACTURER ?: "")
            "deviceAbis" -> result.success(Build.SUPPORTED_ABIS.toList())
            else -> result.notImplemented()
        }
    }

    /**
     * Whether the system has stopped putting this app to sleep.
     *
     * This is the single biggest reason a scheduled adhan never sounds: Android
     * doze, and the far more aggressive vendor layers on top of it, drop exact
     * alarms for apps they consider idle. Nothing in the app can override that;
     * it can only ask, and then say plainly whether the answer was yes.
     */
    /**
     * Honor's Magic Capsule (and several other OEM islands) only promote a
     * media session whose notification channel is DEFAULT or higher.
     * `audio_service` hard-codes IMPORTANCE_LOW, but it reuses a channel that
     * already exists — so we create the same id first, louder, silent.
     */
    private fun ensureMediaNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val id = MEDIA_CHANNEL_ID
        val existing = manager.getNotificationChannel(id)
        if (existing != null && existing.importance < NotificationManager.IMPORTANCE_DEFAULT) {
            manager.deleteNotificationChannel(id)
        }
        if (manager.getNotificationChannel(id) != null) return
        val channel = NotificationChannel(
            id,
            getString(R.string.quran_playback_channel),
            NotificationManager.IMPORTANCE_DEFAULT
        )
        channel.description = getString(R.string.quran_playback_channel_desc)
        channel.setShowBadge(true)
        channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        channel.setSound(null, null)
        channel.enableVibration(false)
        manager.createNotificationChannel(channel)
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val power = getSystemService(Context.POWER_SERVICE) as? PowerManager
            ?: return false
        return power.isIgnoringBatteryOptimizations(packageName)
    }

    private fun declaresPermission(permission: String): Boolean = try {
        packageManager
            .getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
            .requestedPermissions
            ?.contains(permission) == true
    } catch (error: Exception) {
        false
    }

    private fun requestIgnoreBatteryOptimizations(): Boolean {
        if (isIgnoringBatteryOptimizations()) return true
        // The Google Play build does not declare the permission behind the
        // direct dialog (Play restricts it), so it goes to the list instead.
        if (!declaresPermission(Manifest.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)) {
            return openIntent(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
        return try {
            startActivity(
                Intent(
                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    Uri.parse("package:$packageName")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            true
        } catch (error: Exception) {
            // Some builds hide this dialog; the settings list is the fallback.
            openIntent(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }

    private fun openAppNotificationSettings(): Boolean {
        return openIntent(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        ) || openIntent(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.parse("package:$packageName"))
        )
    }

    /**
     * Open the vendor screen that decides whether this app may start itself.
     *
     * Xiaomi, Oppo, Vivo, Huawei and Samsung each keep their own list, none of
     * them reachable through a documented Android intent. An app left off that
     * list is force-stopped, and a force-stopped app has no alarms at all — so
     * these are worth trying even though every one of them is a guess.
     */
    private fun openAutostartSettings(): Boolean {
        // This phone's own screen first. The list below is tried in order and
        // most entries belong to other vendors, so a Xiaomi would otherwise
        // walk through Honor's and Huawei's components before reaching its
        // own — harmless, but it only takes one of them to resolve to the
        // wrong screen for the user to be left in the wrong place.
        for (intent in vendorCandidates()) {
            if (openIntent(intent)) return true
        }

        val candidates = listOf(
            // Honor, since it split from Huawei: its own system manager, with
            // the startup list under a package of its own.
            Intent().setClassName(
                "com.hihonor.systemmanager",
                "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
            ),
            Intent().setClassName(
                "com.hihonor.systemmanager",
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
            ),
            Intent().setClassName(
                "com.hihonor.systemmanager",
                "com.hihonor.systemmanager.optimize.process.ProtectActivity"
            ),
            // Huawei, and older Honor builds that still ship Huawei's manager.
            Intent().setClassName(
                "com.huawei.systemmanager",
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
            ),
            Intent().setClassName(
                "com.huawei.systemmanager",
                "com.huawei.systemmanager.optimize.process.ProtectActivity"
            ),
            // OnePlus: OxygenOS calls it "chain launch". Newer builds fold it
            // into the Oppo security centre, since the two now share a base.
            Intent().setClassName(
                "com.oneplus.security",
                "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"
            ),
            Intent().setClassName(
                "com.oneplus.security",
                "com.oneplus.security.chainlaunch.view.ChainLaunchAppListAlarmActivity"
            ),
            // Xiaomi / Redmi / POCO
            Intent().setClassName(
                "com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity"
            ),
            // Oppo / Realme — also the fallback for recent OnePlus.
            Intent().setClassName(
                "com.coloros.safecenter",
                "com.coloros.safecenter.startupapp.StartupAppListActivity"
            ),
            Intent().setClassName(
                "com.coloros.safecenter",
                "com.coloros.safecenter.permission.startup.StartupAppListActivity"
            ),
            Intent().setClassName(
                "com.oppo.safe",
                "com.oppo.safe.permission.startup.StartupAppListActivity"
            ),
            // Vivo
            Intent().setClassName(
                "com.vivo.permissionmanager",
                "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"
            ),
            Intent().setClassName(
                "com.iqoo.secure",
                "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"
            ),
            // Samsung
            Intent().setClassName(
                "com.samsung.android.lool",
                "com.samsung.android.sm.ui.battery.BatteryActivity"
            ),
            // Letv, Asus and friends fall back to the app's own settings page.
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.parse("package:$packageName")),
        )

        for (intent in candidates) {
            if (openIntent(intent)) return true
        }
        return false
    }

    /**
     * The screens that matter on this make of phone, in the order they help.
     *
     * Each vendor keeps its own list of apps allowed to start themselves, and
     * an app left off it is force-stopped — which cancels every alarm it
     * holds. None of these components is documented or promised; they are
     * tried, and the generic app-details page catches whatever is left.
     */
    private fun vendorCandidates(): List<Intent> {
        val brand = "${Build.MANUFACTURER} ${Build.BRAND}".lowercase()
        fun component(pkg: String, cls: String) = Intent().setClassName(pkg, cls)

        return when {
            brand.contains("xiaomi") || brand.contains("redmi") || brand.contains("poco") ->
                listOf(
                    component(
                        "com.miui.securitycenter",
                        "com.miui.permcenter.autostart.AutoStartManagementActivity"
                    ),
                    component(
                        "com.miui.powerkeeper",
                        "com.miui.powerkeeper.ui.HiddenAppsConfigActivity"
                    ),
                )

            brand.contains("honor") ->
                listOf(
                    component(
                        "com.hihonor.systemmanager",
                        "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
                    ),
                    component(
                        "com.hihonor.systemmanager",
                        "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
                    ),
                    component(
                        "com.hihonor.systemmanager",
                        "com.hihonor.systemmanager.optimize.process.ProtectActivity"
                    ),
                )

            brand.contains("huawei") ->
                listOf(
                    component(
                        "com.huawei.systemmanager",
                        "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
                    ),
                    component(
                        "com.huawei.systemmanager",
                        "com.huawei.systemmanager.optimize.process.ProtectActivity"
                    ),
                )

            brand.contains("oppo") || brand.contains("realme") ->
                listOf(
                    component(
                        "com.coloros.safecenter",
                        "com.coloros.safecenter.permission.startup.StartupAppListActivity"
                    ),
                    component(
                        "com.coloros.safecenter",
                        "com.coloros.safecenter.startupapp.StartupAppListActivity"
                    ),
                    component(
                        "com.oppo.safe",
                        "com.oppo.safe.permission.startup.StartupAppListActivity"
                    ),
                )

            brand.contains("vivo") || brand.contains("iqoo") ->
                listOf(
                    component(
                        "com.iqoo.secure",
                        "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"
                    ),
                    component(
                        "com.iqoo.secure",
                        "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"
                    ),
                    component(
                        "com.vivo.permissionmanager",
                        "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"
                    ),
                )

            // Sleeping apps, which Samsung re-fills by itself after an update.
            brand.contains("samsung") ->
                listOf(
                    component(
                        "com.samsung.android.lool",
                        "com.samsung.android.sm.battery.ui.usage.CheckableAppListActivity"
                    ),
                    component(
                        "com.samsung.android.lool",
                        "com.samsung.android.sm.battery.ui.BatteryActivity"
                    ),
                    component(
                        "com.samsung.android.lool",
                        "com.samsung.android.sm.ui.battery.BatteryActivity"
                    ),
                )

            brand.contains("oneplus") ->
                listOf(
                    Intent("com.android.settings.action.BACKGROUND_OPTIMIZE"),
                    component(
                        "com.oneplus.security",
                        "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"
                    ),
                    component(
                        "com.coloros.safecenter",
                        "com.coloros.safecenter.permission.startup.StartupAppListActivity"
                    ),
                )

            brand.contains("asus") ->
                listOf(
                    component(
                        "com.asus.mobilemanager",
                        "com.asus.mobilemanager.autostart.AutoStartActivity"
                    ),
                    component(
                        "com.asus.mobilemanager",
                        "com.asus.mobilemanager.powersaver.PowerSaverSettings"
                    ),
                )

            brand.contains("letv") ->
                listOf(
                    component("com.letv.android.letvsafe", "com.letv.android.letvsafe.AutobootManageActivity")
                )

            brand.contains("nokia") ->
                listOf(
                    component(
                        "com.evenwell.powersaving.g3",
                        "com.evenwell.powersaving.g3.exception.PowerSaverExceptionActivity"
                    )
                )

            // Transsion (Tecno, Infinix, itel) and Meizu keep their auto-start
            // list inside their own manager app with no component anyone has
            // documented, so the app's own page and written steps are all
            // there is.
            else -> emptyList()
        }
    }

    /** Start [intent] if anything on this device can handle it. */
    private fun openIntent(intent: Intent): Boolean {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val resolved = packageManager.queryIntentActivities(
            intent,
            PackageManager.MATCH_DEFAULT_ONLY
        )
        if (resolved.isEmpty()) return false
        return try {
            startActivity(intent)
            true
        } catch (error: Exception) {
            false
        }
    }

    private fun startImport(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error(
                "unsupported",
                "Importing an adhan file needs Android 10 or newer",
                null
            )
            return
        }
        if (!claimPending(result)) return

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "audio/*"
        }
        startActivityForResult(intent, REQUEST_IMPORT)
    }

    private fun startSystemPicker(result: MethodChannel.Result) {
        if (!claimPending(result)) return

        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(
                RingtoneManager.EXTRA_RINGTONE_TYPE,
                RingtoneManager.TYPE_NOTIFICATION
            )
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, false)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
        }
        startActivityForResult(intent, REQUEST_PICK)
    }

    /** Only one picker can be open at a time. */
    private fun claimPending(result: MethodChannel.Result): Boolean {
        if (pendingResult != null) {
            result.error("busy", "Another picker is already open", null)
            return false
        }
        pendingResult = result
        return true
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode != REQUEST_IMPORT && requestCode != REQUEST_PICK) {
            return
        }

        val result = pendingResult ?: return
        pendingResult = null

        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return
        }

        when (requestCode) {
            REQUEST_IMPORT -> finishImport(data.data, result)
            REQUEST_PICK -> finishPick(data, result)
        }
    }

    private fun finishImport(source: Uri?, result: MethodChannel.Result) {
        if (source == null) {
            result.success(null)
            return
        }

        try {
            val name = displayNameFor(source) ?: "adhan.mp3"
            val target = copyIntoNotificationSounds(
                name,
                contentResolver.getType(source) ?: "audio/mpeg",
            ) { contentResolver.openInputStream(source) }
            result.success(mapOf("uri" to target.toString(), "title" to name))
        } catch (error: Exception) {
            result.error("copy_failed", error.message, null)
        }
    }

    /**
     * Make an adhan downloaded from the library playable as a notification
     * sound — the same route an imported file takes, from a file the app
     * already holds instead of one the user picked.
     */
    private fun installSound(path: String?, name: String?, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("unsupported", "Installing an adhan needs Android 10 or newer", null)
            return
        }
        val file = path?.let { java.io.File(it) }
        if (file == null || !file.exists()) {
            result.error("missing", "The downloaded file is not there", null)
            return
        }
        try {
            val display = name?.takeIf { it.isNotBlank() } ?: file.name
            val target = copyIntoNotificationSounds("$display.mp3", "audio/mpeg") {
                file.inputStream()
            }
            result.success(mapOf("uri" to target.toString(), "title" to display))
        } catch (error: Exception) {
            result.error("copy_failed", error.message, null)
        }
    }

    /**
     * Copy audio into the shared notification sounds, where Android's own
     * notification player can read it. A file in the app's private storage
     * is invisible to the system, so a channel pointed at one plays nothing.
     */
    private fun copyIntoNotificationSounds(
        name: String,
        mime: String,
        open: () -> java.io.InputStream?,
    ): Uri {
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, name)
            put(MediaStore.Audio.Media.MIME_TYPE, mime)
            put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
            put(MediaStore.Audio.Media.IS_MUSIC, 0)
            put(
                MediaStore.Audio.Media.RELATIVE_PATH,
                Environment.DIRECTORY_NOTIFICATIONS
            )
        }

        val collection =
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val target = contentResolver.insert(collection, values)
            ?: throw IllegalStateException("Could not create the sound file")

        open().use { input ->
            contentResolver.openOutputStream(target).use { output ->
                if (input == null || output == null) {
                    throw IllegalStateException("Unreadable audio file")
                }
                input.copyTo(output)
            }
        }
        return target
    }

    /**
     * Delete a sound this app copied into MediaStore. Anything another owner
     * made (a system sound the user only picked) is left alone.
     */
    private fun deleteOwnSound(uri: String?): Boolean {
        if (uri.isNullOrEmpty() || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        return try {
            val target = Uri.parse(uri)
            val owner = contentResolver.query(
                target,
                arrayOf(MediaStore.MediaColumns.OWNER_PACKAGE_NAME),
                null,
                null,
                null
            )?.use { if (it.moveToFirst()) it.getString(0) else null }
            owner == packageName && contentResolver.delete(target, null, null) > 0
        } catch (error: Exception) {
            false
        }
    }

    private fun finishPick(data: Intent, result: MethodChannel.Result) {
        val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            data.getParcelableExtra(
                RingtoneManager.EXTRA_RINGTONE_PICKED_URI,
                Uri::class.java
            )
        } else {
            @Suppress("DEPRECATION")
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        }

        if (uri == null) {
            result.success(null)
            return
        }

        result.success(
            mapOf("uri" to uri.toString(), "title" to (titleFor(uri.toString()) ?: ""))
        )
    }

    private fun displayNameFor(uri: Uri): String? {
        contentResolver.query(
            uri,
            arrayOf(OpenableColumns.DISPLAY_NAME),
            null,
            null,
            null
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) {
                    return cursor.getString(index)
                }
            }
        }
        return null
    }

    private fun titleFor(uri: String?): String? {
        if (uri.isNullOrEmpty()) return null
        return try {
            RingtoneManager.getRingtone(this, Uri.parse(uri))?.getTitle(this)
        } catch (error: Exception) {
            null
        }
    }

    companion object {
        private const val CHANNEL = "islamic_app/adhan_sound"
        private const val MEDIA_CHANNEL_ID = "com.islamicapp.islamic_app.audio"
        private const val REQUEST_IMPORT = 4201
        private const val REQUEST_PICK = 4202
    }
}
