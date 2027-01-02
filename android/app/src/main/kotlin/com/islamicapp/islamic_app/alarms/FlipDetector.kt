package com.islamicapp.islamic_app.alarms

import kotlin.math.exp
import kotlin.math.sqrt

/**
 * "The phone was turned face down", from raw accelerometer readings.
 *
 * It has to answer a quick flip in the hand as readily as a phone laid on a
 * table, so it asks how far the screen has turned over rather than whether the
 * phone is lying flat and still: within about 45 degrees of face down, for
 * [holdMs]. The accelerometer is read directly, with only a hand's tremor
 * smoothed away, because the gravity sensor trails a fast turn.
 *
 * Only a turn counts: the phone must first be seen not face down, so one that
 * was already lying on its face when the adhan began still sounds.
 */
class FlipDetector(private val holdMs: Long = 120L) {
    private val smooth = FloatArray(3)
    private var lastMs = -1L
    private var armed = false
    private var downSince = -1L

    /** True once, when the turn is complete. */
    fun onSample(x: Float, y: Float, z: Float, atMs: Long): Boolean {
        // Thrown, dropped or knocking the table: such a reading says nothing
        // about which way is down, so it neither counts nor starts over.
        val raw = sqrt(x * x + y * y + z * z)
        if (raw < MIN_G || raw > MAX_G) return false

        val weight = if (lastMs < 0) 1f else 1f - exp(-(atMs - lastMs).coerceAtLeast(0L) / SMOOTH_MS)
        lastMs = atMs
        smooth[0] += weight * (x - smooth[0])
        smooth[1] += weight * (y - smooth[1])
        smooth[2] += weight * (z - smooth[2])
        val size = sqrt(smooth[0] * smooth[0] + smooth[1] * smooth[1] + smooth[2] * smooth[2])
        if (size < 1f) return false

        // 1 is flat on its back, 0 upright, -1 flat on its face.
        val facing = smooth[2] / size
        if (facing > TURNED_UP) {
            armed = true
            downSince = -1L
            return false
        }
        // Between the two it may only be wobbling: keep what was counted.
        if (!armed || facing > FACE_DOWN) return false
        if (downSince < 0) downSince = atMs
        if (atMs - downSince < holdMs) return false
        armed = false
        downSince = -1L
        return true
    }

    private companion object {
        const val FACE_DOWN = -0.70f
        const val TURNED_UP = -0.45f
        const val MIN_G = 4f
        const val MAX_G = 20f
        const val SMOOTH_MS = 40f
    }
}
