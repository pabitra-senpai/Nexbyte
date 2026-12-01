package io.nexbyte.app

import org.junit.Assert.assertEquals
import org.junit.Test

class ServiceStartPolicyTest {

    @Test
    fun foregroundServiceOnlyGetsNotificationUpdates() {
        assertEquals(ServiceAction.UPDATE_NOTIFICATION, decideServiceAction(true, 0, 10_000))
        // Even with an old start request still recorded.
        assertEquals(ServiceAction.UPDATE_NOTIFICATION, decideServiceAction(true, 1_000, 10_000))
    }

    @Test
    fun noServiceMeansStart() {
        assertEquals(ServiceAction.START, decideServiceAction(false, 0, 10_000))
    }

    @Test
    fun aFreshStartRequestIsNotRepeated() {
        assertEquals(ServiceAction.WAIT, decideServiceAction(false, 9_000, 10_000))
        assertEquals(ServiceAction.WAIT, decideServiceAction(false, 7_001, 10_000))
    }

    @Test
    fun aLostStartRequestIsRepeated() {
        // Refused or dropped by the system: onStartCommand never ran, so ask again after 3 s.
        assertEquals(ServiceAction.START, decideServiceAction(false, 7_000, 10_000))
        assertEquals(ServiceAction.START, decideServiceAction(false, 1_000, 10_000))
    }

    @Test
    fun theStaleRunningFlagScenario() {
        // Old bug: service stopped by the system (foreground=false) while the flag still said running.
        // Now the foreground state is cleared in onDestroy, so the next update starts it again.
        assertEquals(ServiceAction.START, decideServiceAction(false, 0, 50_000))
    }
}
