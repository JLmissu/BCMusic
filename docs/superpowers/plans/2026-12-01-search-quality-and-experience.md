# BCMusic Search Quality & Experience Implementation Plan (Stage 2 & Stage 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eliminate wrong song titles, uploader-name artist misattribution, and noisy non-song/unrequested variant results in search (Stage 2), and upgrade plain single-string search into sorted, filtered, paginated, local-aware search across Web and Android (Stage 3).

**Architecture:** Extract pure, zero-dependency metadata normalization, filter matching, and query-aware relevance ranking into `src/lib/track-metadata.js`, wire it into `src/lib/youtube.js` and `src/app/api/search/route.js` alongside HTML-entity decoding for artists across Web UI components, and mirror clean title/artist parsing in Kotlin `TrackTitleParser.kt` for direct-link resolution. On the frontend, unify Web search entrypoints onto `/search` with `order` and `filter` URL state, and extend Flutter `DiscoveryController` / `WebsiteDiscoveryRepository` / `SearchScreen` with backward-compatible `PaginatedDiscoverySearch`, sort/filter chips, pagination, and accent-insensitive instant local library matching.

**Tech Stack:** Next.js 16.4.3 (App Router), React 19, Mongoose 9.7.2, Node `node:test`, Flutter/Dart (`flutter_test`), Android Kotlin/JUnit.

**Deferred (Out of Scope):** Stage 1 (app intro/splash video & `v1.3.3` version bump) is explicitly deferred by user request and must not be modified here.

**Coding Style:** `/ponytail` (smallest complete diff, zero new dependencies, reuse existing helpers) + `/unslop` (4px spacing grid, sentence case, quiet hairline borders, `aria-pressed` controls) + strict TDD (write RED tests and observe failure before production edits).

---

## Global Constraints

- **Zero new dependencies:** Add no npm, pub, or Gradle packages.
- **API contract compatibility:** Preserve `GET /api/search` JSON keys `{ items, nextPageToken, prevPageToken }`; optional `filter` query param defaults to `'all'` and is whitelisted to `['all', 'official', 'remix', 'instrumental']` (any invalid value returns HTTP `400`).
- **Preserve all 253 existing Web tests and 125 existing Flutter tests without altering existing assertions:**
  - `filterMusicSongs` and the empty-result safety fallback in `src/lib/youtube.js` must still rescue **non-blacklisted** long videos (preserving `tests/youtube-music-search.test.mjs`), while **never** leaking `BLACKLIST_REGEX` items (`reaction`, `podcast`, `trailer`, `full movie`, episodes) through safety fallback.
  - Re-ranking in `fetchFromYouTube` must sort within Tier 1 (`videoCategoryId=10`) and Tier 2 (`official audio` fallback) separately so Tier 1 results always remain ahead of Tier 2.
  - `filterMusicSongs` must inspect `song.rawTitle || song.title` so stripping `[Official Audio]` / `[MV]` during normalization never breaks `STRONG_MUSIC_REGEX` detection.
  - Keep `DiscoveryRepository.search(String query)` signature unchanged; define `abstract interface class PaginatedDiscoverySearch` implemented by `WebsiteDiscoveryRepository` (mirroring `SearchSuggestions`) so existing Dart test doubles do not break.
  - Keep `SearchScreen` constructor backward-compatible with optional `localTracks = const []` and optional `onPlayLocal`.
- **Variant & fallback integrity:** Never strip musical variant words (`Remix`, `Lofi`, `Acoustic`, `Live`, `Cover`, `Instrumental`, `Karaoke`, `Sped Up`, `Slowed`) from display `title`. Never emit empty `title` or empty `artist` after normalization (fall back to decoded `rawTitle` / cleaned `channelTitle`).

## Review Focus

1. **Vietnamese reversed vs standard reup titles:** `"Nàng Thơ - Hoàng Dũng | Official MV"` on `"Hoàng Dũng Official"` (song first, artist second) vs `"Sơn Tùng M-TP - Lạc Trôi (Official MV)"` on `"Nhạc Chill 24h"` (artist first, song second) — use channel-name disambiguation so title and artist do not swap. Pinned in Task 1 & Task 2 (`normalizeSearchTrack`).
2. **Blacklist safety-fallback leak:** When every video returned by YouTube matches `BLACKLIST_REGEX` (trailers, reactions, podcasts), `getYouTubeSongs` must return `[]` rather than restoring blacklisted items via safety fallback, while still rescuing non-blacklisted long videos. Pinned in Task 1 & Task 3 (`getYouTubeSongs`).
3. **Explicit variant queries:** Queries like `"Nàng Thơ karaoke"` or `"Lạc Trôi remix"` must NOT penalize/demote `karaoke` or `remix` results. Pinned in Task 1 & Task 2 (`rankSearchSongs`).
4. **HTML entities in artist names across Web UI:** Strings containing `&amp;`, `&#39;`, `&quot;` in `song.artist` must render decoded in `SongCard`, `DiscoverySongCard`, `SongModal`, `NowPlayingPanel`, `NowPlayingDetails`, and `Player`, as well as API payloads. Pinned in Task 1 & Task 4.
5. **Stale async pagination & filter-switch races on Mobile:** Switching `order`/`filter` or starting a new query must invalidate in-flight `loadMoreSearch()` / older `search()` calls and deduplicate appended songs by `song.id`. Pinned in Task 1 & Task 6.

---

## File Structure

| File | Responsibility |
| --- | --- |
| `tests/search-quality-and-experience.test.mjs` | Web RED/GREEN test suite covering metadata parser, ranking, YouTube safety fallback, `/api/search` filter validation, artist entity decoding, and Web search UI/routing |
| `mobile/test/search_quality_and_experience_test.dart` | Flutter RED/GREEN test suite covering `DiscoverySong` raw metadata, `DiscoveryController` sort/filter/pagination/race safety, `WebsiteDiscoveryRepository.searchPage`, `SearchScreen` controls, and `AppShell` instant local search |
| `src/lib/track-metadata.js` | Pure metadata extraction (`normalizeSearchTrack`), noise/variant classifiers (`isNoiseVariantTitle`, `matchesSearchFilter`), and query-aware ranking (`rankSearchSongs`) |
| `src/lib/youtube.js` | Apply `normalizeSearchTrack`, blacklist-safe fallback, per-tier `rankSearchSongs`, `filter` filtering, and `youtube-music-v4:` cache keying |
| `src/models/SongCache.js` | Store optional `rawTitle` and `channelTitle` fields on `CachedSongSchema` |
| `src/app/api/search/route.js` | Whitelist and forward `filter` (`all`, `official`, `remix`, `instrumental`) to `getYouTubeSongs` |
| `src/components/SongCard.js`, `DiscoverySongCard.js`, `SongModal.js`, `NowPlayingPanel.js`, `NowPlayingDetails.js`, `Player.js` | Decode HTML entities on `artist` using `decodeSongTitle` |
| `src/components/SearchBar.js`, `BottomNav.js`, `src/app/page.js`, `SearchView.js`, `src/lib/i18n.js` | Route search bars to `/search?q=...`, bump `/?search=...` `maxResults` to `10`, and add `order` + `filter` chips and URL sync in `SearchView` |
| `mobile/android/app/src/main/kotlin/app/bcmusic/personal/TrackTitleParser.kt`, `TrackResolver.kt`, `mobile/android/app/src/test/kotlin/app/bcmusic/personal/TrackTitleParserTest.kt` | Parse clean `title`/`artist` from YouTube titles + uploader channel when resolving direct links on Android |
| `mobile/lib/discovery.dart` | Optional `rawTitle`/`channelTitle` on `DiscoverySong`, `SearchPage`, `SearchOrder`, `SearchFilter`, `PaginatedDiscoverySearch`, and `DiscoveryController` sort/filter/pagination state |
| `mobile/lib/discovery_screen.dart`, `mobile/lib/app_shell.dart` | Instant accent-insensitive local track matching (`matchLocalTracks`), filter/sort chips, and `"Tải thêm kết quả"` button in `SearchScreen` |

---

### Task 1: RED Test Suites (Web & Mobile)

**Files:**
- Create: `tests/search-quality-and-experience.test.mjs`
- Create: `mobile/test/search_quality_and_experience_test.dart`

**Interfaces:**
- Consumes existing `tests/helpers.mjs` (`loadModule`), `tests/ui-harness.mjs` (`createHookHarness`, `deferredFetch`, `find`, `findAll`, `settle`, `textContent`), `mobile/test/controller_test.dart` (`FakeMusicPlatform`).
- Pins all Stage 2 & Stage 3 public signatures for Tasks 2–7.

- [ ] **Step 1: Write the failing Web test file `tests/search-quality-and-experience.test.mjs`**

Tests cover:
1. `normalizeSearchTrack` (reup `Artist - Title`, Vietnamese reversed `Title - Artist` matching channel, pipe `Title | Artist | Official MV`, K-Pop `Group 'Title'`, `- Topic`/`VEVO`/`Official` stripping, `feat.`, HTML entity decoding).
2. `normalizeSearchTrack` preservation of variant words (`Remix`, `Lofi`, `Acoustic`, `Karaoke`) and non-empty fallback on noise-only titles.
3. `matchesSearchFilter` across `'all'`, `'official'`, `'remix'`, `'instrumental'`.
4. `rankSearchSongs` boosting official matches, demoting unrequested noise variants, honoring explicit `'Nàng Thơ karaoke'` queries, and honoring `{ order: 'viewCount' }`.
5. `getYouTubeSongs` normalizing `title`/`artist`, keeping `rawTitle`/`channelTitle`, and ranking official track above karaoke within Tier 1.
6. `getYouTubeSongs` returning `[]` when all YouTube candidates match `BLACKLIST_REGEX` (never leaking via safety fallback).
7. `GET /api/search` rejecting invalid `filter` (`400`) and forwarding `order` + `filter` to `getYouTubeSongs`.
8. `SongCard` and `DiscoverySongCard` decoding `&amp;` and `&#39;` in `song.artist`.
9. `SearchBar` pushing `/search?q=...`.
10. `Home` `/?search=...` requesting `maxResults >= 10`.
11. `SearchView` rendering `aria-pressed` filter/sort buttons synced with `/api/search`.

- [ ] **Step 2: Write the failing Flutter test file `mobile/test/search_quality_and_experience_test.dart`**

Tests cover (using `dynamic` only for not-yet-implemented Dart APIs so `flutter analyze` exits 0):
1. `DiscoverySong.parseItems` preserving optional `rawTitle` and `channelTitle`.
2. `DiscoveryController` default `searchOrder == 'relevance'`, `searchFilter == 'all'`, and `setSearchOrder` / `setSearchFilter` re-querying current search.
3. `DiscoveryController.loadMoreSearch()` appending next page, deduplicating by `id`, and ignoring stale late responses.
4. `WebsiteDiscoveryRepository.searchPage` contract.
5. `SearchScreen` rendering filter chips (`Tất cả`, `Bản gốc`, `Remix / Lofi`, `Không lời`) and sort chips (`Phù hợp nhất`, `Nhiều lượt xem`, `Mới nhất`) + pagination trigger.
6. `AppShell` Search tab showing `"Trong thư viện của bạn"` with accent-insensitive local `OfflineTrack` match while typing `'nang tho'`.

- [ ] **Step 3: Run tests to verify RED failure**

Run:
`node --experimental-vm-modules --test --experimental-test-isolation=none tests/search-quality-and-experience.test.mjs`
Expected: Exit non-zero, 11/11 tests fail (missing `src/lib/track-metadata.js` or missing Stage 2/3 behaviors; zero syntax/harness errors).

Run:
`cd mobile && flutter analyze --no-pub test/search_quality_and_experience_test.dart && flutter test --no-pub test/search_quality_and_experience_test.dart`
Expected: `flutter analyze` reports `No issues found!`; `flutter test` exits non-zero with 6/6 tests failing (`NoSuchMethodError` / `TestFailure`).

---

### Task 2: Pure Metadata Normalization, Filtering & Ranking (`src/lib/track-metadata.js`)

**Files:**
- Create: `src/lib/track-metadata.js`
- Reuse: `decodeSongTitle` from `src/lib/song-title.js`
- Test: `tests/search-quality-and-experience.test.mjs`

**Interfaces:**
- Produces:
  - `SEARCH_FILTERS = ['all', 'official', 'remix', 'instrumental']`
  - `normalizeSearchTrack(rawSong: { title?: string, artist?: string, [key: string]: any }): object`
  - `isNoiseVariantTitle(title: string): boolean`
  - `matchesSearchFilter(song: { title?: string, rawTitle?: string, artist?: string, channelTitle?: string }, filter?: string): boolean`
  - `rankSearchSongs(songs: Array, query: string, options?: { order?: string, filter?: string }): Array`

- [ ] **Step 1: Implement `cleanChannelName(channel)` and `normalizeSearchTrack(rawSong)` in `src/lib/track-metadata.js`**

Behavior:
- Decode HTML entities on both `rawSong.title` and `rawSong.artist` via `decodeSongTitle`, storing originals in `rawTitle` and `channelTitle`.
- Strip trailing hashtags (`#shorts`, `#music`, ...), trailing/bracketed presentation labels (`[Official MV]`, `(Official Music Video)`, `[Official Audio]`, `(Lyrics Video)`, `| MV`, `prod. by ...`), while **preserving** musical variants (`Remix`, `Lofi`, `Acoustic`, `Live`, `Cover`, `Instrumental`, `Karaoke`, `Sped Up`, `Slowed`).
- Clean channel suffix noise (`- Topic`, `VEVO`, `Official`, `Channel`, `Records`) for artist comparison/fallback.
- Split `"Left - Right"` (`-`, `–`, `—`) using channel-name disambiguation:
  - If folded `left` matches or shares primary credit with folded `cleanedChannel` (e.g. `"Sơn Tùng M-TP - Lạc Trôi"` on `"Sơn Tùng M-TP Official"`), `artist = left`, `title = right`.
  - Else if folded `right` matches or shares primary credit with folded `cleanedChannel` (e.g. `"Nàng Thơ - Hoàng Dũng"` on `"Hoàng Dũng Official"`), `artist = right`, `title = left`.
  - Otherwise default to `artist = left`, `title = right` (standard YouTube upload format `"Artist - Title"`).
- Support pipe separator (`"Title | Artist"` when left does not contain `-` and right is not a presentation label, e.g. `"Nơi Này Có Anh | Sơn Tùng M-TP"`), and K-Pop quoted format (`"Group (KR) 'Title'"` -> `artist = Group`, `title = Title`).
- Extract `(feat. X)` / `ft. X` into `artist` credits and strip duplicate channel alias (`"HNGLE / hưng lê"` -> `"HNGLE"`).
- Fallback: if `title` becomes empty after stripping, restore decoded `rawTitle`; if `artist` becomes empty, restore `cleanedChannel || channelTitle`.

- [ ] **Step 2: Implement `isNoiseVariantTitle`, `matchesSearchFilter`, and `rankSearchSongs` in `src/lib/track-metadata.js`**

Behavior:
- `isNoiseVariantTitle(text)`: matches word boundaries for `karaoke`, `beat`, `instrumental`, `nhạc nền`, `beat chuẩn`, `sped up`, `slowed`, `reverb`, `nightcore`, `8d audio`, `cover`, `mashup`, `reaction`, `parody`.
- `matchesSearchFilter(song, filter)`: inspects folded `rawTitle || title`:
  - `'all'` -> `true`
  - `'official'` -> `!isNoiseVariantTitle(text)` (unless title explicitly contains `official` + `audio`/`music video`/`mv`)
  - `'remix'` -> matches `remix|lofi|chill|mashup|vinahouse|nonstop|edm|house|sped up|slowed`
  - `'instrumental'` -> matches `instrumental|piano|guitar|violin|nhạc không lời|không lời|acoustic|beat`
- `rankSearchSongs(songs, query, { order = 'relevance', filter = 'all' } = {})`:
  - Filter with `matchesSearchFilter(song, filter)`.
  - When `order === 'viewCount'`, sort descending by `Number(song.viewCount) || 0` (preserve order on ties).
  - When `order === 'date'`, sort descending by `Date.parse(song.publishedAt) || 0`.
  - When `order === 'relevance'`: score each track deterministically (stable tie-break by original index):
    - Query token coverage across folded `title` and `artist` (+40 full title or artist match, +15 per matched token).
    - +18 if `channelTitle` indicates official source (`- Topic`, `VEVO`, `Official`) or `rawTitle` has `official audio` / `official music video` / `official mv`.
    - -30 if `isNoiseVariantTitle(rawTitle || title)` AND folded query does **not** explicitly ask for any noise/variant keyword (`karaoke`, `beat`, `cover`, `sped up`, `slowed`, `nightcore`, `instrumental`, `8d`, `mashup`, `remix`).

- [ ] **Step 3: Run Web metadata/ranking tests (Tests 1–4)**

Run:
`node --experimental-vm-modules --test --experimental-test-isolation=none tests/search-quality-and-experience.test.mjs`
Expected: Tests 1–4 PASS; Tests 5–9 still FAIL until Tasks 3–4.

- [ ] **Step 4: Commit**

```bash
git add src/lib/track-metadata.js
git commit -m "feat(search): add track metadata normalization and relevance ranking"
```

---

### Task 3: YouTube Search Pipeline, Cache Schema & API Route (`src/lib/youtube.js`, `src/models/SongCache.js`, `src/app/api/search/route.js`)

**Files:**
- Modify: `src/lib/youtube.js`
- Modify: `src/models/SongCache.js:3-14`
- Modify: `src/app/api/search/route.js`
- Test: `tests/search-quality-and-experience.test.mjs`, `tests/youtube-music-search.test.mjs`, `tests/youtube-cache-performance.test.mjs`

**Interfaces:**
- Consumes: `normalizeSearchTrack`, `rankSearchSongs`, `matchesSearchFilter`, `SEARCH_FILTERS` from `@/lib/track-metadata`.
- Produces: `getYouTubeSongs(searchQuery, pageToken = '', order = 'relevance', maxResults = 5, filter = 'all')`.

- [ ] **Step 1: Update `CachedSongSchema` in `src/models/SongCache.js`**

Add optional `rawTitle: { type: String }` and `channelTitle: { type: String }` to `CachedSongSchema` so cached entries preserve original metadata alongside normalized `title`/`artist`.

- [ ] **Step 2: Update `src/lib/youtube.js`**

Key changes:
1. Update `buildCacheKey(query, order, maxResults, pageToken, filter = 'all')` to prefix `youtube-music-v4:` (and append `__${filter}` when `filter !== 'all'`) so old `v3` cache entries with raw `channelTitle` never poison `v4` results.
2. In `filterMusicSongs(songs, query)`: read `const title = (song.rawTitle || song.title || '').normalize('NFC');` so cleaned titles still keep `STRONG_MUSIC_REGEX` visibility.
3. In `queryYouTubeAPI`: map each item through `normalizeSearchTrack(...)` right after constructing `{ id, title: item.snippet.title, artist: item.snippet.channelTitle, ... }`.
4. In `fetchFromYouTube(searchQuery, pageToken, order, maxResults, filter = 'all')`:
   - Apply `tier1Ranked = rankSearchSongs(tier1Filtered, searchQuery, { order, filter })`.
   - When Tier 2 runs, rank `tier2Filtered` separately with `rankSearchSongs(tier2Filtered, searchQuery, { order, filter })` and append deduplicated items after Tier 1 (so Tier 1 always stays ahead of Tier 2).
   - **Fix blacklist leak in safety fallback:** Only fall back when `finalItems.length === 0 && result1.items.length > 0` by taking `rankSearchSongs(result1.items.filter(item => !BLACKLIST_REGEX.test((item.rawTitle || item.title || '').normalize('NFC'))), searchQuery, { order, filter })` — non-blacklisted long videos still rescue empty feeds, while trailers/reactions/podcasts are **never** restored.
5. In `loadSongs`: pass `filter` through `getYouTubeSongs` -> `loadSongs` -> `fetchFromYouTube` and apply `matchesSearchFilter` / `rankSearchSongs` on cached reads when `filter !== 'all'`.

- [ ] **Step 3: Update `src/app/api/search/route.js`**

Accept `const filter = searchParams.get('filter') || 'all';`, validate against `SEARCH_FILTERS` (`400` on invalid), and call `getYouTubeSongs(query, pageToken, order, Math.min(50, Math.max(1, maxResults)), filter)`.

- [ ] **Step 4: Run search & regression tests**

Run:
`node --experimental-vm-modules --test --experimental-test-isolation=none tests/search-quality-and-experience.test.mjs tests/youtube-music-search.test.mjs tests/youtube-cache-performance.test.mjs tests/youtube-shorts.test.mjs`
Expected: Tests 1–7 in `search-quality-and-experience.test.mjs` PASS; all existing tests in `youtube-music-search.test.mjs`, `youtube-cache-performance.test.mjs`, and `youtube-shorts.test.mjs` PASS.

- [ ] **Step 5: Commit**

```bash
git add src/lib/youtube.js src/models/SongCache.js src/app/api/search/route.js
git commit -m "fix(search): normalize YouTube metadata, rank relevance, and prevent blacklist fallback leaks"
```

---

### Task 4: Web Artist Entity Decoding & Search Experience (`src/components/*`, `src/app/page.js`, `src/lib/i18n.js`)

**Files:**
- Modify: `src/components/SongCard.js`, `src/components/DiscoverySongCard.js`, `src/components/SongModal.js`, `src/components/NowPlayingPanel.js`, `src/components/NowPlayingDetails.js`, `src/components/Player.js`
- Modify: `src/components/SearchBar.js`, `src/components/BottomNav.js`, `src/app/page.js`, `src/components/SearchView.js`, `src/lib/i18n.js`
- Test: `tests/search-quality-and-experience.test.mjs`, `tests/ui-regressions.test.mjs`, `tests/search-suggestions-ui.test.mjs`

- [ ] **Step 1: Decode `artist` everywhere on Web**

Import `decodeSongTitle` in `NowPlayingDetails.js` and apply `decodeSongTitle(song.artist)` across `SongCard.js`, `DiscoverySongCard.js`, `SongModal.js`, `NowPlayingPanel.js`, `NowPlayingDetails.js`, and `Player.js`.

- [ ] **Step 2: Unify Web search routing & home fallback limit**

- In `SearchBar.js` and `BottomNav.js`: submit non-empty queries to `/search?q=${encodeURIComponent(trimmed)}` and empty queries to `/search` (instead of `/?search=...`).
- In `src/app/page.js:73`: pass `maxResults = 10` (`getYouTubeSongs(currentSearch, currentToken, "relevance", 10)`) for direct `/?search=` URLs.

- [ ] **Step 3: Add sort & filter controls to `SearchView.js` and `src/lib/i18n.js`**

- Add Vietnamese/English labels in `i18n.js` `searchPage`:
  - `filters`: `{ all: 'Tất cả' / 'All', official: 'Bản gốc' / 'Original', remix: 'Remix / Lofi' / 'Remix / Lofi', instrumental: 'Không lời' / 'Instrumental' }`
  - `orders`: `{ relevance: 'Phù hợp nhất' / 'Relevance', viewCount: 'Nhiều lượt xem' / 'Most viewed', date: 'Mới nhất' / 'Newest' }`
  - `resetFilters`: `'Hiển thị tất cả'` / `'Show all'`
- In `SearchView.js`:
  - Read `order` (`'relevance'` default) and `filter` (`'all'` default) from `useSearchParams()`.
  - Include `order` and `filter` in `requestKey` and `/api/search?q=...&pageToken=...&maxResults=10&order=...&filter=...`.
  - Render calm sentence-case filter & sort chips with `aria-pressed={...}` (4px spacing grid, `border-[var(--border)]`, no gradients/glows per `/unslop`), navigating via `router.push(...)` and clearing `token` when `order`/`filter` changes.
  - Preserve `order` & `filter` in `handlePageChange(token)`; when filtered results are empty while `filter !== 'all'`, offer a `"Hiển thị tất cả"` reset button.

- [ ] **Step 4: Run all Web tests**

Run:
`node --experimental-vm-modules --test --experimental-test-isolation=none tests/search-quality-and-experience.test.mjs`
and then:
`npm test`
Expected: All 11 tests in `search-quality-and-experience.test.mjs` PASS; full `npm test` suite passes (0 failures).

- [ ] **Step 5: Commit**

```bash
git add src/components/SongCard.js src/components/DiscoverySongCard.js src/components/SongModal.js src/components/NowPlayingPanel.js src/components/NowPlayingDetails.js src/components/Player.js src/components/SearchBar.js src/components/BottomNav.js src/app/page.js src/components/SearchView.js src/lib/i18n.js
git commit -m "feat(web-search): decode artist entities, unify /search routing, and add sort/filter controls"
```

---

### Task 5: Android Native Title/Artist Parser (`TrackTitleParser.kt`, `TrackResolver.kt`)

**Files:**
- Create: `mobile/android/app/src/main/kotlin/app/bcmusic/personal/TrackTitleParser.kt`
- Modify: `mobile/android/app/src/main/kotlin/app/bcmusic/personal/TrackResolver.kt:58-60`
- Create: `mobile/android/app/src/test/kotlin/app/bcmusic/personal/TrackTitleParserTest.kt`

**Interfaces:**
- Produces: `internal object TrackTitleParser { data class ParsedTrackTitle(val title: String, val artist: String); fun parse(rawTitle: String, rawChannel: String): ParsedTrackTitle }`

- [ ] **Step 1: Create failing Kotlin unit test `TrackTitleParserTest.kt`**

Exact assertions:
```kotlin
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
}
```

- [ ] **Step 2: Run Gradle test to verify RED compile/fail**

Run:
`cd mobile && .\tool\bcmusic.ps1 -Task android-test`
Expected: FAIL (`Unresolved reference 'TrackTitleParser'`).

- [ ] **Step 3: Implement `TrackTitleParser.kt` and wire into `TrackResolver.kt`**

Mirror `src/lib/track-metadata.js` splitting/cleaning rules in `TrackTitleParser.kt`, then replace `info.name.take(500), info.uploaderName.take(300)` at `TrackResolver.kt:59` with `val parsed = TrackTitleParser.parse(info.name, info.uploaderName)` -> `parsed.title.take(500), parsed.artist.take(300)`.

- [ ] **Step 4: Run Android unit tests to verify GREEN**

Run:
`cd mobile && .\tool\bcmusic.ps1 -Task android-test`
Expected: All Android unit tests PASS (including `TrackTitleParserTest`).

- [ ] **Step 5: Commit**

```bash
git add mobile/android/app/src/main/kotlin/app/bcmusic/personal/TrackTitleParser.kt mobile/android/app/src/main/kotlin/app/bcmusic/personal/TrackResolver.kt mobile/android/app/src/test/kotlin/app/bcmusic/personal/TrackTitleParserTest.kt
git commit -m "fix(android): parse clean song title and artist when resolving YouTube links"
```

---

### Task 6: Mobile Search Data Layer (`mobile/lib/discovery.dart`)

**Files:**
- Modify: `mobile/lib/discovery.dart`
- Test: `mobile/test/search_quality_and_experience_test.dart`, `mobile/test/discovery_test.dart`

**Interfaces:**
- Consumes: `/api/search` JSON `{ items, nextPageToken, prevPageToken }`.
- Produces on `DiscoverySong`: optional `rawTitle = ''`, `channelTitle = ''` + `DiscoverySong.parsePage(Map<String, dynamic> response) -> SearchPage`.
- Produces types:
  - `class SearchPage { const SearchPage({required this.items, this.nextPageToken}); final List<DiscoverySong> items; final String? nextPageToken; }`
  - `abstract interface class PaginatedDiscoverySearch { Future<SearchPage> searchPage(String query, {String order = 'relevance', String filter = 'all', String pageToken = ''}); }`
- Produces on `DiscoveryController`: `String searchOrder`, `String searchFilter`, `String? searchNextPageToken`, `bool loadingMoreSearch`, `bool get hasMoreSearchResults`, `Future<void> setSearchOrder(String order)`, `Future<void> setSearchFilter(String filter)`, `Future<void> loadMoreSearch()`.

- [ ] **Step 1: Add `SearchPage`, `rawTitle`/`channelTitle` on `DiscoverySong`, and `PaginatedDiscoverySearch` in `mobile/lib/discovery.dart`**

Keep `DiscoverySong.parseItems` returning `List<DiscoverySong>` (calling `parsePage` or sharing row parser) and read optional `rawTitle` / `channelTitle`. Implement `PaginatedDiscoverySearch` on `WebsiteDiscoveryRepository` calling `/api/search` with `q`, `maxResults: '20'`, `order`, `filter`, and `pageToken` (when non-empty).

- [ ] **Step 2: Extend `DiscoveryController` with sort, filter, pagination & race safety**

- `search(String input, {String? order, String? filter})` increments `_searchRequest`, resets `searchNextPageToken = null` and `loadingMoreSearch = false`, calls `PaginatedDiscoverySearch.searchPage` when implemented by `repository` or falls back to `repository.search(query)`.
- `setSearchOrder(String order)` / `setSearchFilter(String filter)` update state and re-run `search(query)` if `query.isNotEmpty`.
- `loadMoreSearch()` guards `!searching && !loadingMoreSearch && searchNextPageToken != null && query.isNotEmpty`, captures `request == _searchRequest`, appends only items whose `id` is not already in `searchResults`, and ignores late responses if `request != _searchRequest`.

- [ ] **Step 3: Run Flutter data tests (Tests 1–4)**

Run:
`cd mobile && flutter test --no-pub test/discovery_test.dart test/search_quality_and_experience_test.dart`
Expected: `discovery_test.dart` PASSES; Tests 1–4 in `search_quality_and_experience_test.dart` PASS; Tests 5–6 fail until Task 7.

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/discovery.dart
git commit -m "feat(mobile): add search order, filter, and paginated search to DiscoveryController"
```

---

### Task 7: Mobile Search UI & Instant Local Library Matching (`mobile/lib/discovery_screen.dart`, `mobile/lib/app_shell.dart`)

**Files:**
- Modify: `mobile/lib/discovery_screen.dart:925-1333`
- Modify: `mobile/lib/app_shell.dart:313-320`
- Test: `mobile/test/search_quality_and_experience_test.dart`, `mobile/test/home_screen_test.dart`

**Interfaces:**
- Produces in `discovery_screen.dart`:
  - `List<OfflineTrack> matchLocalTracks(String query, List<OfflineTrack> tracks)` (Vietnamese diacritic-folded substring match on `title` + `artist`, completed tracks first, max 5).
  - Optional `SearchScreen` parameters: `this.localTracks = const []`, `this.onPlayLocal`.

- [ ] **Step 1: Add `matchLocalTracks` and wire `localTracks` / `onPlayLocal` from `AppShell` to `SearchScreen`**

In `mobile/lib/app_shell.dart:313-320`, pass `localTracks: _music.tracks` and `onPlayLocal: (track) => _music.play(track)` to `SearchScreen`.

- [ ] **Step 2: Upgrade `SearchScreen` UI (`mobile/lib/discovery_screen.dart`)**

- While `showSuggestions` and `query.isNotEmpty`, render `"Trong thư viện của bạn"` section above keyword suggestions when `matchLocalTracks(query, widget.localTracks)` is non-empty, displaying `TrackArtwork`, `track.title`, `track.artist`, and tapping calls `widget.onPlayLocal?.call(track)`.
- On results view (and even when a narrow `filter` yields 0 items while `controller.query.isNotEmpty`), render two compact horizontal `ChoiceChip` rows (4px spacing, sentence case):
  - Filter chips: `('all', 'Tất cả')`, `('official', 'Bản gốc')`, `('remix', 'Remix / Lofi')`, `('instrumental', 'Không lời')`.
  - Sort chips: `('relevance', 'Phù hợp nhất')`, `('viewCount', 'Nhiều lượt xem')`, `('date', 'Mới nhất')`.
- At the bottom of `controller.searchResults`, if `controller.hasMoreSearchResults`, render an `OutlinedButton` `"Tải thêm kết quả"` (or inline `CircularProgressIndicator` while `controller.loadingMoreSearch`).

- [ ] **Step 3: Run full verification across Web, Flutter, and Android**

Run in order:
1. `npm test` — Expected: all tests PASS (0 failed).
2. `npm run lint` — Check ESLint status on modified files.
3. `npm run build` — Expected: production Next.js build succeeds.
4. `cd mobile && flutter analyze --no-pub` — Expected: `No issues found!`.
5. `cd mobile && flutter test --no-pub --concurrency=1` — Expected: all Flutter tests PASS (including `search_quality_and_experience_test.dart`).
6. `cd mobile && .\tool\bcmusic.ps1 -Task check` — Expected: Flutter analyze/test + Gradle `:app:testDebugUnitTest` + `:app:lintDebug` PASS.

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/discovery_screen.dart mobile/lib/app_shell.dart
git commit -m "feat(mobile-search): add filter/sort chips, pagination, and instant local matches"
```
