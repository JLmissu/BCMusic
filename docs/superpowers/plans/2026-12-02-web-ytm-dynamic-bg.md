# BCMusic Web YTM Redesign, Dynamic Background & Lyrics Recovery Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (or superpowers:subagent-driven-development) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign BCMusic Web into a smooth YouTube Music Client UI with monochrome white-on-graphite chrome, GPU-light Dynamic Background, a Listen Again shelf above Top Trending, full-bleed YouTube artwork, unified Player/Now Playing controls, and reliable Web Lyrics lookup.

**Architecture:** Extract shared artwork letterbox-crop detection into `src/lib/artwork.js`, add a low-cost dual-layer `DynamicBackground` plus `Topbar`/`ListenAgainSection` to `PersistentShell` and `page.js`, strip all purple/pink/cyan AI glows from stylesheets and pages, and upgrade `/api/lyrics` with soundtrack qualifier stripping + title-only LRCLIB fallback while isolating existing provider tests behind an opt-in option.

**Tech Stack:** Next.js 16 (App Router), React 19, Tailwind CSS v4, Zustand, Lucide React, Node built-in test runner (`node --test`).

**Spec:** `docs/superpowers/specs/2026-12-02-web-ytm-dynamic-bg-design.md`

## Global Constraints
- Touch Web files (`src/`, `tests/`, `docs/superpowers/`) ONLY; never modify `mobile/` or push to remote.
- Zero new npm dependencies.
- Pure monochrome white controls/text (`#ffffff` / `#f4f4f5`) over neutral Graphite surfaces + Dynamic Background; zero purple/pink/cyan gradients or glows or `animate-ping`.
- Preserve all existing `tests/*.test.mjs` contracts without weakening assertions.

## Review Focus
- `(From "...")` or `[OST]` suffixes on soundtrack uploads blocking `lrclib.net/api/get` -> pinned by `web-lyrics-recovery.test.mjs`.
- Uploader channel names (e.g. `Sam B Music - Topic`) failing `artist_name` match even when title + duration match -> pinned by `selectRelaxedLyrics` + title-only fallback tests.
- `api.lyrics.ovh` timing out with 504 masking clean LRCLIB lookup as 503 error -> pinned by graceful `unavailable` fallback test.
- Legacy `hqdefault.jpg` / `sddefault.jpg` YouTube artwork showing top/bottom black bars inside square containers -> pinned by `artwork.js` + `NowPlayingPanel` / `ListenAgainSection` tests.
- SSR hydration mismatch in `HomeHeader` or mocked store properties in `tests/now-playing.test.mjs` -> pinned by defensive optional selectors and existing regression suites.

---

### Task 1: Design Spec, Plan & RED Test Suites

**Files:**
- Create: `docs/superpowers/specs/2026-12-02-web-ytm-dynamic-bg-design.md`
- Create: `docs/superpowers/plans/2026-12-02-web-ytm-dynamic-bg.md`
- Create: `tests/web-lyrics-recovery.test.mjs`
- Create: `tests/web-ytm-redesign.test.mjs`

- [ ] **Step 1:** Save spec, plan, and both RED test suites.
- [ ] **Step 2:** Run `node --experimental-vm-modules --test --experimental-test-isolation=none tests/web-lyrics-recovery.test.mjs tests/web-ytm-redesign.test.mjs` and verify RED failures.
- [ ] **Step 3:** Commit plan, spec, and RED tests.

---

### Task 2: Overhaul Web Lyrics Lookup

**Files:**
- Modify: `src/lib/lyrics.js`
- Modify: `src/lib/lyrics-provider.js`
- Modify: `src/app/api/lyrics/route.js`
- Modify: `src/components/LyricsPanel.js`
- Test: `tests/web-lyrics-recovery.test.mjs`, `tests/lyrics*.test.mjs`

**Interfaces:**
- Produces: `selectRelaxedLyrics(records, metadata)` in `src/lib/lyrics.js`; `lookupLyrics(metadata, pointer = null, { allowTitleFallback = false } = {})` in `src/lib/lyrics-provider.js`.

- [ ] **Step 1:** Expand `PRESENTATION_LABEL` and export `selectRelaxedLyrics` in `src/lib/lyrics.js`.
- [ ] **Step 2:** Update `lookupLyrics` and `lookupLyricsByPointer` in `src/lib/lyrics-provider.js` to support `allowTitleFallback` title-only search (`?q=`) and non-fatal backup failures when LRCLIB answered cleanly.
- [ ] **Step 3:** Enable `{ allowTitleFallback: true }` and `no-store` unavailable header in `src/app/api/lyrics/route.js`; keep search-other trigger visible in empty/error state of `src/components/LyricsPanel.js`.
- [ ] **Step 4:** Verify all 6 lyrics test suites pass (`tests/lyrics*.test.mjs` + `tests/web-lyrics-recovery.test.mjs`) and commit.

---

### Task 3: Full-Bleed Artwork Helper, Store State & `DynamicBackground`

**Files:**
- Create: `src/lib/artwork.js`
- Create: `src/components/DynamicBackground.js`
- Modify: `src/lib/store.js`, `src/lib/i18n.js`, `src/components/SettingsPanel.js`
- Test: `tests/web-ytm-redesign.test.mjs`

**Interfaces:**
- Produces: `isLetterboxedYouTubeThumbnail(url)`, `artworkImageClass(url, baseClass = 'object-cover')` in `src/lib/artwork.js`; `dynamicBackground`, `setDynamicBackground`, `recentPlaylistIds`, `recordRecentPlaylist` in `src/lib/store.js`.

- [ ] **Step 1:** Implement `src/lib/artwork.js`.
- [ ] **Step 2:** Add persisted `dynamicBackground` and `recentPlaylistIds` actions to `src/lib/store.js` and localization keys to `src/lib/i18n.js`.
- [ ] **Step 3:** Implement `src/components/DynamicBackground.js` and add toggle + Graphite white styling to `src/components/SettingsPanel.js`.
- [ ] **Step 4:** Verify artwork & DynamicBackground tests pass and commit.

---

### Task 4: YouTube Music Shell (`Topbar`, Collapsible `Sidebar`, `ListenAgainSection`, Home Cleanup)

**Files:**
- Create: `src/components/Topbar.js`, `src/components/ListenAgainSection.js`
- Modify: `src/components/Sidebar.js`, `src/components/PersistentShell.js`, `src/components/HomeHeader.js`, `src/app/page.js`, `src/app/playlist/page.js`
- Test: `tests/web-ytm-redesign.test.mjs`, `tests/hydration-regressions.test.mjs`, `tests/home-genre.test.mjs`

- [ ] **Step 1:** Implement `Topbar.js`, collapsible `Sidebar.js`, and wire `<DynamicBackground />` + `<Topbar />` in `PersistentShell.js`.
- [ ] **Step 2:** Remove `<MusicScene />` from `HomeHeader.js` while preserving SSR hydration greeting contract.
- [ ] **Step 3:** Implement `ListenAgainSection.js` (`Tất cả`, `Đã nghe`, `Đã tim`, `Playlist` sorted by `recentPlaylistIds`) and place it above `RankingSection` in `src/app/page.js`. Record `recordRecentPlaylist` when playing playlists in `src/app/playlist/page.js`.
- [ ] **Step 4:** Verify hydration, home-genre, music-scene, and YTM redesign tests pass, then commit.

---

### Task 5: Unify `Player` & `NowPlayingPanel` Controls, Apply Full-Bleed Artwork & Monochrome Graphite Polish

**Files:**
- Modify: `src/components/Player.js`, `src/components/NowPlayingPanel.js`, `src/components/now-playing.css`
- Modify: `src/app/globals.css`, `src/components/discovery.css`, `src/components/music-scene.css`
- Modify artwork/theme classes in `DiscoverySongCard.js`, `SongCard.js`, `PlaylistArtwork.js`, `SongModal.js`, `HistoryView.js`, `SearchView.js`, `SearchSuggestionList.js`, `GenreExplorer.js`, `HomeEmptyState.js`, `AuthModal.js`, `SoundCloudLibrary.js`, `BottomNav.js`, `for-you/page.js`, `profile/page.js`, `shared/[id]/page.js`

- [ ] **Step 1:** Restructure `Player.js` into YTM bottom bar (top progress bar, white playback controls + timer on left, track + heart center, volume/repeat/timer/lyrics/close right, zero pink/cyan/`animate-ping`).
- [ ] **Step 2:** Upgrade `NowPlayingPanel.js` & `now-playing.css` to match controls (`Shuffle`, `Previous`, white circular `Play/Pause`, `Next`, `Repeat`), apply `artworkImageClass`, and upgrade crossfading Dynamic Background scrim.
- [ ] **Step 3:** Clean all remaining purple/pink/cyan glows/gradients and apply `artworkImageClass` + smoothness CSS fixes across remaining components & stylesheets.
- [ ] **Step 4:** Run full `npm test`, `npm run lint`, `npm run build`, grep for stray purple/pink/cyan classes, verify clean `git diff --check`, and commit.
