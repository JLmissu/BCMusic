package app.bcmusic.personal

import org.junit.Assert.assertEquals
import org.junit.Test

class TrackTitleParserTest {
    @Test
    fun parsesStandardReupTitleFromNoiseChannel() {
        val parsed = TrackTitleParser.parse(
            "Sơn Tùng M-TP - Lạc Trôi (Official Music Video) #shorts",
            "Nhạc Chill 24h",
        )
        assertEquals("Lạc Trôi", parsed.title)
        assertEquals("Sơn Tùng M-TP", parsed.artist)
    }

    @Test
    fun disambiguatesVietnameseReversedTitleUsingUploaderChannel() {
        val parsed = TrackTitleParser.parse(
            "Nàng Thơ - Hoàng Dũng | Official MV",
            "Hoàng Dũng Official",
        )
        assertEquals("Nàng Thơ", parsed.title)
        assertEquals("Hoàng Dũng", parsed.artist)
    }

    @Test
    fun keepsVariantTagsAndCleansTopicAndVevoChannels() {
        val remix = TrackTitleParser.parse("Cắt Đôi Nỗi Sầu (Lofi Remix)", "Tăng Duy Tân - Topic")
        assertEquals("Cắt Đôi Nỗi Sầu (Lofi Remix)", remix.title)
        assertEquals("Tăng Duy Tân", remix.artist)

        val vevo = TrackTitleParser.parse("Blank Space (Official Audio)", "TaylorSwiftVEVO")
        assertEquals("Blank Space", vevo.title)
        assertEquals("TaylorSwift", vevo.artist)
    }

    @Test
    fun parsesPipeKpopFeaturedEntitiesAndVietnameseDStroke() {
        val piped = TrackTitleParser.parse(
            "Nơi Này Có Anh | Sơn Tùng M-TP | Official MV",
            "Sơn Tùng M-TP Official",
        )
        assertEquals("Nơi Này Có Anh", piped.title)
        assertEquals("Sơn Tùng M-TP", piped.artist)

        val kpop = TrackTitleParser.parse("BTS (방탄소년단) 'Dynamite' Official MV", "HYBE LABELS")
        assertEquals("Dynamite", kpop.title)
        assertEquals("BTS (방탄소년단)", kpop.artist)

        val featured = TrackTitleParser.parse(
            "Chờ Đợi Có Đáng Sợ (feat. Quang Đăng Trần)",
            "Andiez - Topic",
        )
        assertEquals("Chờ Đợi Có Đáng Sợ", featured.title)
        assertEquals("Andiez, Quang Đăng Trần", featured.artist)

        val entities = TrackTitleParser.parse(
            "A &amp; B &#39;Acoustic&#39; [Official Audio]",
            "TaylorSwiftVEVO &amp; Friends",
        )
        assertEquals("A & B 'Acoustic'", entities.title)
        assertEquals("TaylorSwift & Friends", entities.artist)

        val dStroke = TrackTitleParser.parse(
            "Lối Nhỏ - Đen Vâu (Official MV)",
            "Den Vau Official",
        )
        assertEquals("Lối Nhỏ", dStroke.title)
        assertEquals("Đen Vâu", dStroke.artist)
    }

    @Test
    fun preservesVariantsAndFallsBackSafelyOnNoiseOrBlankInputs() {
        val karaoke = TrackTitleParser.parse("Nàng Thơ (Karaoke)", "Hoàng Dũng")
        assertEquals("Nàng Thơ (Karaoke)", karaoke.title)
        assertEquals("Hoàng Dũng", karaoke.artist)

        val noiseOnly = TrackTitleParser.parse("[Official MV]", "Official")
        assertEquals("[Official MV]", noiseOnly.title)
        assertEquals("Official", noiseOnly.artist)

        val blank = TrackTitleParser.parse("   ", "   ")
        assertEquals("", blank.title)
        assertEquals("", blank.artist)
    }
}
