package com.islamicapp.islamic_app.alarms

/**
 * "The phone was turned face down", from gravity readings.
 *
 * Only a turn counts: the phone must first be seen not face down, so one that
 * was already lying on its face when the adhan began still sounds. And it must
 * then stay down for [holdMs], so a phone swung about in a hand does not.
 */
class FlipDetector(private val holdMs: Long = 700L) {
    private var armed = false
    private var downSince = -1L

    /** True once, when the turn is complete. */
    fun onSample(x: Float, y: Float, z: Float, atMs: Long): Boolean {
        val faceDown = z < -FACE_DOWN_G && x * x + y * y < SIDEWAYS_G * SIDEWAYS_G
        if (!faceDown) {
            // Well clear of face down, not merely wobbling at its edge.
            if (z > -TURNED_UP_G) armed = true
            downSince = -1L
            return false
        }
        if (!armed) return false
        if (downSince < 0) downSince = atMs
        if (atMs - downSince < holdMs) return false
        armed = false
        return true
    }

    private companion object {
        const val FACE_DOWN_G = 8.5f
        const val SIDEWAYS_G = 4.5f
        const val TURNED_UP_G = 6f
    }
}
