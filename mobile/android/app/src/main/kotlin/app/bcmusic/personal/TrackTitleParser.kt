package app.bcmusic.personal

import java.text.Normalizer
import java.util.Locale

/**
 * Splits and cleans noisy YouTube video/channel metadata into clean song title and artist strings,
 * mirroring the web app's `normalizeSearchTrack` rules while preserving musical variant tags.
 */
internal object TrackTitleParser {
    data class ParsedTrackTitle(val title: String, val artist: String)

    private data class SplitResult(val title: String, val artist: String)
    private data class ExtractedFeatures(val title: String, val featured: List<String>)

    private val NAMED_ENTITIES = mapOf(
        "amp" to "&",
        "lt" to "<",
        "gt" to ">",
        "quot" to "\"",
        "apos" to "'",
        "nbsp" to "\u00A0",
    )
    private val HTML_ENTITY_REGEX = Regex(
        """&(#x[\da-f]+|#\d+|amp|lt|gt|quot|apos|nbsp);""",
        RegexOption.IGNORE_CASE,
    )

    private val WHITESPACE_REGEX = Regex("""[\s\u00A0]+""")
    private val COMBINING_MARKS_REGEX = Regex("""[\u0300-\u036f]+""")
    private val NON_ALNUM_REGEX = Regex("""[^\p{L}\p{N}]""")

    private val PRESENTATION_KEYWORDS = listOf(
        """official(?:\s++(?:music\s++video|video|audio|mv|m/v|lyric(?:s)?(?:\s++video)?|visualizer|channel|music))?""",
        """music\s++video""",
        """lyric(?:s)?\s++video""",
        """video\s++lyric(?:s)?""",
        """official\s++lyric(?:s)?""",
        """lyric(?:s)?""",
        """full\s++mv""",
        """m/v""",
        """mv""",
        """audio""",
        """visualizer""",
        """teaser""",
        """vietsub(?:\s*+[+&/]\s*+lyric(?:s)?)?""",
        """engsub""",
        """full\s++hd""",
        """4k""",
        """uhd""",
        """1080p""",
        """hd""",
        """hq""",
    ).joinToString("|")

    private fun keywordSeparator(symbols: String): String =
        """(?:\s++(?:[$symbols]\s*+)?|[$symbols]\s*+)"""

    private val PURE_VARIANT_KEYWORDS =
        """lofi|lo-fi|acoustic|live|cover|instrumental|karaoke|sped[\s-]++up|slowed|reverb|nightcore|mashup|vinahouse|non[\s-]?stop|edm|house|piano|guitar|violin|beat|8d(?:\s++audio)?|remix|unplugged|demo|explicit|clean|version|ver\.?"""
    private val VARIANT_SEPARATOR = keywordSeparator("""-+&/,""")

    private val VARIANT_GUARD_REGEX = Regex(
        """(?<![\p{L}\p{N}])(?:remix|lofi|lo-fi|acoustic|live|cover|instrumental|karaoke|sped[\s-]+up|slowed|reverb|nightcore|mashup|vinahouse|non[\s-]?stop|edm|house|piano|guitar|violin|beat|8d|unplugged|demo|session)(?![\p{L}\p{N}])""",
        RegexOption.IGNORE_CASE,
    )
    // Atomic keyword group + unambiguous non-zero separator prevent exponential backtracking on repeated tokens.
    private val PURE_VARIANT_REGEX = Regex(
        """^(?>$PURE_VARIANT_KEYWORDS)(?:$VARIANT_SEPARATOR(?>$PURE_VARIANT_KEYWORDS))*+$""",
        RegexOption.IGNORE_CASE,
    )

    private val BRACKETED_PRESENTATION_REGEX = Regex("""\s*(?:\(([^()]*)\)|\[([^\[\]]*)\]|【([^【】]*)】)""")
    private val PRESENTATION_SEPARATOR = keywordSeparator("""-\u2013\u2014|\u2022\u00B7+&/,""")
    private val PIPED_PRESENTATION_SEPARATOR = keywordSeparator("""-\u2013\u2014+&/,""")
    private val EXACT_PRESENTATION_CONTENT_REGEX = Regex(
        """^(?>$PRESENTATION_KEYWORDS)(?:$PRESENTATION_SEPARATOR(?>$PRESENTATION_KEYWORDS))*+$""",
        RegexOption.IGNORE_CASE,
    )
    private val PROD_BRACKET_CONTENT_REGEX = Regex("""^prod(?:\.|\s+by)\s+.+$""", RegexOption.IGNORE_CASE)

    private val TRAILING_HASHTAG_REGEX = Regex(
        """(?:\s+#(?!\d+(?:\s|$))[\p{L}\p{N}_-]+)+$""",
        RegexOption.IGNORE_CASE,
    )
    private val TRAILING_PROD_REGEX = Regex(
        """(?:\s*[|\u2022\u00B7\-\u2013\u2014]?\s*|\s+)prod(?:\.|\s+by)\s+[^()\[\]|]+$""",
        RegexOption.IGNORE_CASE,
    )
    private val TRAILING_PIPED_PRESENTATION_REGEX = Regex(
        """\s*+\|\s*+(?>$PRESENTATION_KEYWORDS)(?:$PIPED_PRESENTATION_SEPARATOR(?>$PRESENTATION_KEYWORDS))*+\s*+$""",
        RegexOption.IGNORE_CASE,
    )
    private val TRAILING_UNBRACKETED_PRESENTATION_REGEX = Regex(
        """(?:\s*[\u2022\u00B7]?\s*|\s+)(?:official\s+(?:music\s+video|video|audio|mv|m/v|lyric(?:s)?(?:\s+video)?|visualizer)|music\s+video|lyric(?:s)?\s+video|video\s+lyric(?:s)?|full\s+mv|m/v)\s*$""",
        RegexOption.IGNORE_CASE,
    )
    private val TRAILING_SEPARATOR_REGEX = Regex("""\s*[|\u2022\u00B7-]\s*$""")

    private val KPOP_QUOTED_REGEX = Regex("""^(.+?)\s+['\u2018\u201C"]([^'\u2019\u201D"]+)['\u2019\u201D"]$""")
    private val KPOP_PREFIX_HINT_REGEX = Regex(
        """(?:\([^)]+\)\s*$|[\u1100-\u11FF\u3130-\u318F\uAC00-\uD7AF\u3040-\u30FF\u4E00-\u9FFF])"""
    )
    private val KPOP_SEPARATOR_GUARD_REGEX = Regex("""\s+[-\u2013\u2014]\s+|\|""")

    private val DASH_SPLIT_REGEX = Regex("""\s+[-\u2013\u2014]\s+""")
    private val PIPE_SPLIT_REGEX = Regex("""\s*\|\s*""")

    private val CHANNEL_ALIAS_SPLIT_REGEX = Regex("""\s+/\s+""")
    private val VEVO_UPPER_REGEX = Regex("""(?:\s*[-\u2013\u2014]?\s*)VEVO(?=$|[\s,&|/()\[\]-])""")
    private val VEVO_TITLE_REGEX = Regex("""(?<=[a-z0-9])Vevo(?=$|[\s,&|/()\[\]-])""")
    private val VEVO_ANY_REGEX = Regex(
        """(?:\s*[-\u2013\u2014]\s*|(?<![\p{L}\p{N}]))vevo(?=$|[\s,&|/()\[\]-])""",
        RegexOption.IGNORE_CASE,
    )
    private val TOPIC_SUFFIX_REGEX = Regex("""\s*[-\u2013\u2014]\s*topic$""", RegexOption.IGNORE_CASE)
    private val BRACKETED_CHANNEL_SUFFIX_REGEX = Regex(
        """\s*[(\[]\s*(?:official(?:\s+(?:channel|music|artist))?|topic)\s*[)\]]$""",
        RegexOption.IGNORE_CASE,
    )
    private val TRAILING_CHANNEL_ROLE_REGEX = Regex(
        """\s*[-\u2013\u2014|]?\s*(?<![\p{L}\p{N}])(?:official(?:\s+(?:music|channel))?|channel|records)(?![\p{L}\p{N}])$""",
        RegexOption.IGNORE_CASE,
    )
    private val CHANNEL_EDGE_PUNCT_REGEX = Regex("""^[-\u2013\u2014|,\s]+|[-\u2013\u2014|,\s]+$""")

    private val CREDIT_BRACKETS_REGEX = Regex("""[()\[\]]""")
    private val CREDIT_SPLIT_REGEX = Regex(
        """\s*(?:,|&|\+|/|\bx\b|\bfeaturing\b|\bfeat\.?|\bft\.?|\bwith\b)\s*""",
        RegexOption.IGNORE_CASE,
    )
    private val FEAT_BRACKET_REGEX = Regex(
        """\s*[(\[]\s*(?:feat\.?|ft\.?|featuring)\s+([^)\]]+?)\s*[)\]]""",
        RegexOption.IGNORE_CASE,
    )
    private val FEAT_INLINE_REGEX = Regex(
        """\s+(?:feat\.?|ft\.?|featuring)\s+([^(\[)\]]+?)(?=\s*[(\[]|$)""",
        RegexOption.IGNORE_CASE,
    )
    private val FEAT_SPLIT_REGEX = Regex("""\s+(?:feat\.?|ft\.?|featuring)\s+""", RegexOption.IGNORE_CASE)

    fun parse(rawTitle: String, rawChannel: String): ParsedTrackTitle {
        val decodedTitle = decodeHtmlEntities(rawTitle).trim()
        val decodedChannel = decodeHtmlEntities(rawChannel).trim()
        val cleanedChannel = cleanChannelName(decodedChannel)
        val channelAliases = getChannelAliases(decodedChannel)

        val workingTitle = stripPresentationNoise(decodedTitle)
        val split = splitTitleAndArtist(workingTitle, cleanedChannel, channelAliases)

        val cleanedTitle = stripPresentationNoise(split.title)
        val extractedTitle = extractFeaturedArtists(cleanedTitle)
        val cleanedArtist = stripPresentationNoise(split.artist)
        val extractedArtist = extractFeaturedArtists(cleanedArtist)

        val title = extractedTitle.title.ifEmpty { decodedTitle }
        val artist = mergeArtists(
            extractedArtist.title,
            extractedArtist.featured + extractedTitle.featured,
        ).ifEmpty { cleanedChannel.ifEmpty { decodedChannel } }

        return ParsedTrackTitle(title = title, artist = artist)
    }

    private fun decodeHtmlEntities(value: String): String {
        if (value.isEmpty() || '&' !in value) return value
        return HTML_ENTITY_REGEX.replace(value) { match ->
            val name = match.groupValues[1]
            if (!name.startsWith('#')) {
                return@replace NAMED_ENTITIES[name.lowercase(Locale.ROOT)] ?: match.value
            }
            val hex = name.length > 1 && (name[1] == 'x' || name[1] == 'X')
            val code = name.substring(if (hex) 2 else 1).toIntOrNull(if (hex) 16 else 10)
            if (code != null && code in 1..0x10FFFF && code !in 0xD800..0xDFFF) {
                String(Character.toChars(code))
            } else {
                match.value
            }
        }
    }

    private fun collapseSpaces(value: String): String = WHITESPACE_REGEX.replace(value, " ").trim()

    private fun foldText(value: String): String {
        if (value.isEmpty()) return ""
        // Normalizer.Form.NFD does not decompose Vietnamese đ/Đ into d/D + mark.
        val replaced = value.replace('đ', 'd').replace('Đ', 'D')
        val normalized = Normalizer.normalize(replaced, Normalizer.Form.NFD)
        return collapseSpaces(COMBINING_MARKS_REGEX.replace(normalized, "").lowercase(Locale.ROOT))
    }

    private fun containsPhrase(foldedHaystack: String, foldedNeedle: String): Boolean {
        if (foldedHaystack.isEmpty() || foldedNeedle.isEmpty()) return false
        val pattern = Regex("""(?<![\p{L}\p{N}])${Regex.escape(foldedNeedle)}(?![\p{L}\p{N}])""")
        return pattern.containsMatchIn(foldedHaystack)
    }

    private fun stripChannelSuffixes(value: String): String {
        var result = collapseSpaces(value)
        var previous: String
        do {
            previous = result
            result = result
                .replace(VEVO_UPPER_REGEX, "")
                .replace(VEVO_TITLE_REGEX, "")
                .replace(VEVO_ANY_REGEX, "")
                .replace(TOPIC_SUFFIX_REGEX, "")
                .replace(BRACKETED_CHANNEL_SUFFIX_REGEX, "")
                .replace(TRAILING_CHANNEL_ROLE_REGEX, "")
                .replace(CHANNEL_EDGE_PUNCT_REGEX, "")
            result = collapseSpaces(result)
        } while (result != previous)
        return result
    }

    private fun cleanChannelName(decodedChannel: String): String {
        if (decodedChannel.isEmpty()) return ""
        val primaryAlias = decodedChannel.split(CHANNEL_ALIAS_SPLIT_REGEX, limit = 2).first()
        return stripChannelSuffixes(primaryAlias)
    }

    private fun getChannelAliases(decodedChannel: String): List<String> {
        if (decodedChannel.isEmpty()) return emptyList()
        return decodedChannel
            .split(CHANNEL_ALIAS_SPLIT_REGEX)
            .map(::stripChannelSuffixes)
            .filter { it.isNotEmpty() }
            .distinct()
    }

    private fun splitArtistCredits(text: String): List<String> {
        if (text.isEmpty()) return emptyList()
        return text
            .replace(CREDIT_BRACKETS_REGEX, " ")
            .split(CREDIT_SPLIT_REGEX)
            .map(::foldText)
            .filter { it.isNotEmpty() }
    }

    private fun creditsMatch(a: String, b: String): Boolean {
        if (a.isEmpty() || b.isEmpty()) return false
        if (a == b) return true
        val compactA = a.replace(NON_ALNUM_REGEX, "")
        val compactB = b.replace(NON_ALNUM_REGEX, "")
        if (compactA.length >= 4 && compactA == compactB) return true
        if (a.length >= 4 && b.startsWith("$a ")) return true
        if (b.length >= 4 && a.startsWith("$b ")) return true
        return false
    }

    private fun matchesChannel(side: String, channelAliases: List<String>): Boolean {
        val foldedSide = foldText(side)
        if (foldedSide.isEmpty() || channelAliases.isEmpty()) return false
        val sideCredits = splitArtistCredits(side)

        for (alias in channelAliases) {
            val foldedAlias = foldText(alias)
            if (creditsMatch(foldedSide, foldedAlias)) return true
            val aliasCredits = splitArtistCredits(alias)
            for (sc in sideCredits) {
                if (creditsMatch(sc, foldedAlias)) return true
                for (ac in aliasCredits) {
                    if (creditsMatch(sc, ac)) return true
                }
            }
        }
        return false
    }

    private fun isPresentationLabel(text: String): Boolean {
        val folded = foldText(text)
        if (folded.isEmpty() || VARIANT_GUARD_REGEX.containsMatchIn(folded)) return false
        return EXACT_PRESENTATION_CONTENT_REGEX.matches(folded) || PROD_BRACKET_CONTENT_REGEX.matches(folded)
    }

    private fun stripPresentationNoise(text: String): String {
        var result = collapseSpaces(text)
        var previous: String
        do {
            previous = result
            result = result
                .replace(TRAILING_HASHTAG_REGEX, "")
                .replace(TRAILING_PIPED_PRESENTATION_REGEX, "")
                .replace(TRAILING_PROD_REGEX, "")
                .replace(TRAILING_UNBRACKETED_PRESENTATION_REGEX, "")
            result = BRACKETED_PRESENTATION_REGEX.replace(result) { match ->
                val inner = match.groupValues.drop(1).firstOrNull { it.isNotEmpty() } ?: ""
                if (isPresentationLabel(inner)) "" else match.value
            }
            result = collapseSpaces(result.replace(TRAILING_SEPARATOR_REGEX, ""))
        } while (result != previous)
        return result
    }

    private fun extractFeaturedArtists(title: String): ExtractedFeatures {
        val featured = mutableListOf<String>()
        var cleanTitle = FEAT_BRACKET_REGEX.replace(title) { match ->
            val names = match.groupValues[1].trim()
            if (names.isNotEmpty()) featured += names
            ""
        }
        cleanTitle = FEAT_INLINE_REGEX.replace(cleanTitle) { match ->
            val names = match.groupValues[1].trim()
            if (names.isNotEmpty()) featured += names
            ""
        }
        return ExtractedFeatures(title = collapseSpaces(cleanTitle), featured = featured)
    }

    private fun mergeArtists(baseArtist: String, featured: List<String>): String {
        var result = collapseSpaces(baseArtist.replace(FEAT_SPLIT_REGEX, ", "))
        for (name in featured) {
            val foldedExisting = foldText(result)
            val foldedGuest = foldText(name)
            if (foldedGuest.isEmpty()) continue
            result = when {
                foldedExisting.isEmpty() -> name
                !containsPhrase(foldedExisting, foldedGuest) -> "$result, $name"
                else -> result
            }
        }
        return result
    }

    private fun splitTitleAndArtist(
        workingTitle: String,
        cleanedChannel: String,
        channelAliases: List<String>,
    ): SplitResult {
        KPOP_QUOTED_REGEX.matchEntire(workingTitle)?.let { match ->
            val cleanPrefix = match.groupValues[1].trim()
            val cleanQuoted = match.groupValues[2].trim()
            val hasDashOrPipe = KPOP_SEPARATOR_GUARD_REGEX.containsMatchIn(cleanPrefix)
            val isVariantQuote = PURE_VARIANT_REGEX.matches(foldText(cleanQuoted))
            val hasKpopHint = KPOP_PREFIX_HINT_REGEX.containsMatchIn(cleanPrefix) ||
                matchesChannel(cleanPrefix, channelAliases)
            if (!hasDashOrPipe && !isVariantQuote && hasKpopHint) {
                return SplitResult(title = cleanQuoted, artist = cleanPrefix)
            }
        }

        val dashParts = workingTitle.split(DASH_SPLIT_REGEX)
        if (dashParts.size >= 2) {
            val lastPart = dashParts.last()
            val (left, right) = if (dashParts.size > 2 && PURE_VARIANT_REGEX.matches(foldText(lastPart))) {
                dashParts.first() to dashParts.drop(1).joinToString(" - ")
            } else if (dashParts.size > 2 &&
                matchesChannel(lastPart, channelAliases) &&
                !matchesChannel(dashParts.first(), channelAliases)
            ) {
                dashParts.dropLast(1).joinToString(" - ") to lastPart
            } else {
                dashParts.first() to dashParts.drop(1).joinToString(" - ")
            }

            if (!PURE_VARIANT_REGEX.matches(foldText(right))) {
                return when {
                    matchesChannel(left, channelAliases) -> SplitResult(title = right, artist = left)
                    matchesChannel(right, channelAliases) -> SplitResult(title = left, artist = right)
                    else -> SplitResult(title = right, artist = left)
                }
            }
        }

        if ('|' in workingTitle) {
            val pipeParts = workingTitle.split(PIPE_SPLIT_REGEX).filter { it.isNotEmpty() }
            if (pipeParts.size == 2) {
                val (left, right) = pipeParts
                val rightFolded = foldText(right)
                if ('-' !in left && !isPresentationLabel(right) && !PURE_VARIANT_REGEX.matches(rightFolded)) {
                    return if (matchesChannel(left, channelAliases) && !matchesChannel(right, channelAliases)) {
                        SplitResult(title = right, artist = left)
                    } else {
                        SplitResult(title = left, artist = right)
                    }
                }
            }
        }

        return SplitResult(title = workingTitle, artist = cleanedChannel)
    }
}
