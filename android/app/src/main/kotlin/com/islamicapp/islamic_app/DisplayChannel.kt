package com.islamicapp.islamic_app

import android.app.Activity
import android.app.UiModeManager
import android.content.Context
import android.os.Build
import android.view.Display
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * The screen's refresh rate and the app's own light or dark mode.
 *
 * Many vendors hold a third-party app at 60 Hz until its window asks for a
 * faster mode, so the window asks: a display mode of the current resolution,
 * by id. The request belongs to the window and is made again on every resume.
 */
object DisplayChannel {
    private const val NAME = "islamic_app/display"

    /** The rate asked for, in whole Hz; null is the fastest there is. */
    private var wanted: Int? = null
    private var asked = false

    fun register(activity: Activity, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "refreshRates" -> result.success(rates(activity))
                    "setRefreshRate" -> {
                        wanted = call.argument<Int>("rate")
                        asked = true
                        apply(activity)
                        result.success(null)
                    }
                    "setNightMode" -> {
                        setNightMode(activity, call.argument<Boolean>("dark") == true)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    fun apply(activity: Activity) {
        if (!asked || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val modes = sameResolution(activity)
        if (modes.isEmpty()) return
        val rate = wanted
        val mode = if (rate == null) {
            modes.maxByOrNull { it.refreshRate }
        } else {
            modes.minByOrNull { abs(it.refreshRate - rate) }
        } ?: return
        val attributes = activity.window.attributes
        if (attributes.preferredDisplayModeId == mode.modeId) return
        attributes.preferredDisplayModeId = mode.modeId
        activity.window.attributes = attributes
    }

    private fun rates(activity: Activity): List<Int> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return emptyList()
        return sameResolution(activity)
            .map { it.refreshRate.roundToInt() }
            .distinct()
            .sorted()
    }

    private fun sameResolution(activity: Activity): List<Display.Mode> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return emptyList()
        @Suppress("DEPRECATION")
        val display = activity.windowManager.defaultDisplay ?: return emptyList()
        val current = display.mode
        return display.supportedModes.filter {
            it.physicalWidth == current.physicalWidth &&
                it.physicalHeight == current.physicalHeight
        }
    }

    /**
     * Android 12 onwards remembers this for the app and picks `values-night`
     * by it, so the window painted before Flutter starts matches the theme.
     */
    private fun setNightMode(activity: Activity, dark: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        val manager = activity.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
            ?: return
        manager.setApplicationNightMode(
            if (dark) UiModeManager.MODE_NIGHT_YES else UiModeManager.MODE_NIGHT_NO
        )
    }
}
