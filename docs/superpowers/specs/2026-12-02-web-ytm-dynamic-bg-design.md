# BCMusic Web — YouTube Music Client, Dynamic Background, Listen Again & Lyrics Recovery Design

**Date:** 2026-12-02
**Scope:** Web app (`src/`, `tests/`). Android (`mobile/`) and desktop app packaging are out of scope for now.

## 1. Visual Direction & Theme
- **Aesthetic:** YouTube Music Client look with clean monochrome **white controls & text** (`#ffffff`, `#f4f4f5`, `#d4d4d8`, `#a1a1aa`; white circular primary Play/Pause `#ffffff` with `#09090b` dark icons) over a neutral Graphite ramp (`#09090b`, `#0f0f10`, `#18181b`, `#232326`, hairline `rgba(255,255,255,0.08)`), letting the song's Dynamic Background provide the color.
- **De-slop:** Remove all AI-looking purple/pink/cyan radial glows (`--hero-glow-one`, `--hero-glow-two`), gradient buttons (`linear-gradient(135deg, #ec4899, #8b5cf6)`), gradient `bg-clip-text` headlines, and `animate-ping` dots across `globals.css`, `discovery.css`, `music-scene.css`, and app/component files.
- **Smoothness:** Eliminate expensive `backdrop-filter` and giant box-shadows on scrolling `.surface-card` grids; avoid `transition-all`; animate only compositor-friendly properties (`opacity`, `transform`, colors).

## 2. Layout Architecture (YouTube Music Client)
- **Topbar (`src/components/Topbar.js`):** Fixed 60px top header with left sidebar toggle + BCMusic logo, center direct search bar (`/search?q=...`), and right History, Settings, and Account buttons.
- **Collapsible Sidebar (`src/components/Sidebar.js`):** Supports `72px` compact rail and `220px` expanded YouTube Music navigation list.
- **Home (`src/app/page.js`, `src/components/HomeHeader.js`):**
  - Remove `MusicScene` 3D block from `HomeHeader` (keep `MusicScene.js` cleaned for unit test compatibility).
  - Compact category pills immediately below the topbar.
  - **`Nghe lại` / `Listen again` (`src/components/ListenAgainSection.js`)** placed directly **above `RankingSection`**: shows recently played tracks (`/api/history`), favorited tracks (`useMusicStore.favorites`), and user playlists (`/api/playlist`, ordered with recently played playlists first via `recentPlaylistIds`), filterable with crisp white-outlined tabs (`Tất cả`, `Đã nghe`, `Đã tim`, `Playlist`).

## 3. Dynamic Background
- **`DynamicBackground` (`src/components/DynamicBackground.js`):** Fixed, pointer-events-none dual-layer thumbnail crossfade (`800ms ease`) behind the shell when enabled and a track thumbnail exists; dark neutral scrim ensures crisp white text readability. Animation freezes when paused, tab hidden, or `prefers-reduced-motion`.
- Toggleable in `SettingsPanel.js` via `useSettingsStore.dynamicBackground` (default `true`).
- Upgraded `NowPlayingPanel` background to match: dual-layer crossfade + pause-aware gentle drift + dark neutral contrast scrim.

## 4. Full-Bleed YouTube Artwork & Unified Player Controls
- **`src/lib/artwork.js`:** Detects legacy 4:3 letterboxed YouTube thumbnails (`hqdefault.jpg`, `sddefault.jpg`, `default.jpg` on `ytimg.com`/`img.youtube.com`) and applies `yt-thumb-fill` CSS (`transform: scale(1.36)` inside `overflow: hidden`) so square thumbnails fill edge-to-edge without black top/bottom bars.
- **Player & Now Playing parity:** Both the bottom `Player` bar (YTM layout: full-width top progress bar, left playback controls + time, center track + heart, right volume/timer/lyrics/close) and `NowPlayingPanel` share the same white control hierarchy (`Shuffle`, `Previous`, white circular `Play/Pause`, `Next`, `Repeat`).

## 5. Web Lyrics Recovery
- **`src/lib/lyrics.js`:** Strip media/soundtrack qualifiers inside parens/brackets (e.g. `(From "Cyberpunk: Edgerunners")`, `[OST]`, `(Audio Only)`) while preserving musical versions like `(Live Remix)` and `(Remix)`. Add `selectRelaxedLyrics` for title-only LRCLIB matches when YouTube uploader names differ from official artist credits, rejecting unrequested remix/cover/nightcore variants and mismatched durations (`> 15s` when duration known).
- **`src/lib/lyrics-provider.js` & `src/app/api/lyrics/route.js`:** When `allowTitleFallback: true` (used by `/api/lyrics`), fall back to `https://lrclib.net/api/search?q=<title>` before `lyrics.ovh`, and treat clean-miss `lyrics.ovh` timeouts/errors gracefully as `unavailable` instead of failing with HTTP 503. Do not cache `unavailable` (`Cache-Control: no-store`). Keep `Tìm theo tên khác` accessible in empty/error states in `LyricsPanel.js`.
