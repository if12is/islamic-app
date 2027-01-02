package com.islamicapp.islamic_app.alarms

import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Readings every 20 ms, as SENSOR_DELAY_GAME gives them. */
class FlipDetectorTest {
    private val detector = FlipDetector()
    private val noise = Random(7)
    private var now = 0L

    /** Turned [degrees] from flat on its back: 90 upright, 180 on its face. */
    private fun at(degrees: Double, shake: Double = 0.0, push: Double = 0.0): Boolean {
        now += 20
        val turn = degrees * PI / 180
        fun jitter() = (noise.nextDouble() * 2 - 1) * shake
        return detector.onSample(
            jitter().toFloat(),
            (G * sin(turn) + jitter() + push).toFloat(),
            (G * cos(turn) + jitter()).toFloat(),
            now,
        )
    }

    private fun hold(degrees: Double, ms: Int, shake: Double = 0.0): Long? {
        repeat(ms / 20) { if (at(degrees, shake)) return now }
        return null
    }

    private fun turn(from: Double, to: Double, ms: Int, shake: Double = 0.0): Long? {
        val steps = ms / 20
        for (step in 1..steps) {
            if (at(from + (to - from) * step / steps, shake)) return now
        }
        return null
    }

    @Test
    fun `a quick flip in the hand is answered at once`() {
        assertNull(hold(30.0, 1000, shake = 0.6))
        val start = now
        val heard = turn(30.0, 165.0, 250, shake = 2.0) ?: hold(165.0, 1000, shake = 2.0)
        assertNotNull(heard)
        assertTrue("took ${heard!! - start} ms", heard - start <= 450)
    }

    @Test
    fun `it need not end up flat`() {
        hold(20.0, 500)
        assertNotNull(turn(20.0, 142.0, 300) ?: hold(142.0, 300, shake = 0.5))
    }

    @Test
    fun `turned onto a table, the knock does not start it over`() {
        hold(10.0, 500)
        assertNull(turn(10.0, 150.0, 200))
        now += 20
        assertEquals(false, detector.onSample(0f, 0f, -38f, now))
        now += 20
        assertEquals(false, detector.onSample(0f, 0f, 1f, now))
        assertNotNull(hold(180.0, 200))
    }

    @Test
    fun `already on its face when the adhan began, it still sounds`() {
        assertNull(hold(180.0, 5000, shake = 0.3))
        // Picked up and laid down again, it is a turn like any other.
        assertNull(turn(180.0, 40.0, 400))
        assertNotNull(turn(40.0, 180.0, 300) ?: hold(180.0, 300))
    }

    @Test
    fun `looked at, tilted or stood upright, it keeps sounding`() {
        assertNull(hold(0.0, 2000, shake = 1.0))
        assertNull(turn(0.0, 100.0, 500, shake = 1.0))
        assertNull(hold(100.0, 2000, shake = 1.0))
        assertNull(turn(100.0, 25.0, 500, shake = 1.0))
    }

    @Test
    fun `walking with it in a pocket keeps sounding`() {
        repeat(1500) { step ->
            val swing = 90 + 25 * sin(step * 20 / 1000.0 * 2 * PI * 0.9)
            val stride = 4 * sin(step * 20 / 1000.0 * 2 * PI * 1.8)
            assertEquals(false, at(swing, shake = 1.5, push = stride))
        }
    }

    @Test
    fun `it answers once for one turn`() {
        hold(0.0, 200)
        assertNotNull(turn(0.0, 180.0, 200) ?: hold(180.0, 400))
        assertNull(hold(180.0, 3000, shake = 0.5))
    }

    private companion object {
        const val G = 9.81
    }
}
