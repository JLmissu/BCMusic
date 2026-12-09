package app.bcmusic.personal

import com.grack.nanojson.JsonArray
import com.grack.nanojson.JsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SoundCloudFormatTest {
    @Test fun recognizesCurrentAac96kHlsPreset() {
        val format = SoundCloudFormat.parse("aac_96k", "hls", false)!!
        assertEquals(96, format.bitrate)
        assertEquals("application/x-mpegURL", format.mimeType)
    }
    @Test fun skipsEncryptedPreviewAndUnknownFormats() {
        assertNull(SoundCloudFormat.parse("aac_96k", "encrypted_hls", false))
        assertNull(SoundCloudFormat.parse("aac_96k", "hls", true))
        assertNull(SoundCloudFormat.parse("abr_sq", "hls", false))
        assertNull(SoundCloudFormat.parse("aac_96k", "unknown", false))
    }
    @Test fun hydratesStubPlaylistTracksBeyondFirstFiveInOrder() {
        val raw = JsonArray()
        val hydrated = mutableMapOf<Long, JsonObject>()
        for (i in 1L..58L) {
            if (i <= 5L) {
                raw.add(JsonObject(mapOf(
                    "id" to (2000L + i),
                    "title" to "Full $i",
                    "permalink_url" to "https://soundcloud.com/a/track-$i",
                    "duration" to 120000L
                )))
            } else {
                raw.add(JsonObject(mapOf("id" to (2000L + i), "kind" to "track")))
                hydrated[2000L + i] = JsonObject(mapOf(
                    "id" to (2000L + i),
                    "title" to "Hydrated $i",
                    "permalink_url" to "https://soundcloud.com/a/track-$i",
                    "duration" to 150000L,
                    "artwork_url" to "https://i1.sndcdn.com/art-$i-large.jpg"
                ))
            }
        }
        val stubs = SoundCloudResolver.collectStubTrackIds(raw)
        assertEquals(53, stubs.size)
        assertEquals(2006L, stubs.first())
        assertEquals(2058L, stubs.last())

        val assembled = SoundCloudResolver.assemblePlaylistTracks(raw, hydrated, "Uploader", null)
        assertEquals(58, assembled.size)
        assertEquals("Full 1", assembled[0].title)
        assertEquals("Hydrated 6", assembled[5].title)
        assertEquals("Hydrated 58", assembled[57].title)
        assertEquals("https://i1.sndcdn.com/art-58-t500x500.jpg", assembled[57].artworkUrl)
    }
}
