package app.bcmusic.personal

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TickerPolicyTest {
    @Test
    fun stopsTickerWhenIdleOrWithoutListeners() {
        assertFalse(
            MusicLibrary.shouldRunTicker(
                hasListeners = true,
                isPlaying = false,
                hasActiveDownloads = false,
                hasSleepTimer = false,
            ),
        )
        assertFalse(
            MusicLibrary.shouldRunTicker(
                hasListeners = false,
                isPlaying = true,
                hasActiveDownloads = true,
                hasSleepTimer = true,
            ),
        )
    }

    @Test
    fun runsTickerWhenPlayingDownloadingOrSleepTimerActiveWithListeners() {
        assertTrue(
            MusicLibrary.shouldRunTicker(
                hasListeners = true,
                isPlaying = true,
                hasActiveDownloads = false,
                hasSleepTimer = false,
            ),
        )
        assertTrue(
            MusicLibrary.shouldRunTicker(
                hasListeners = true,
                isPlaying = false,
                hasActiveDownloads = true,
                hasSleepTimer = false,
            ),
        )
        assertTrue(
            MusicLibrary.shouldRunTicker(
                hasListeners = true,
                isPlaying = false,
                hasActiveDownloads = false,
                hasSleepTimer = true,
            ),
        )
    }

    @Test
    fun emitsFullSnapshotOnTickOnlyDuringActiveDownloads() {
        assertFalse(MusicLibrary.shouldEmitFullSnapshotOnTick(hasActiveDownloads = false))
        assertTrue(MusicLibrary.shouldEmitFullSnapshotOnTick(hasActiveDownloads = true))
    }
}
