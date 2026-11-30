# BCMusic Lyrics Recovery Implementation Plan

**Goal:** Recover missing lyrics on both BCMusic Web (`src/`) and Android App (`mobile/`) by fixing YouTube/SoundCloud metadata normalization and matching, isolating `lyrics.ovh` timeouts, adding a lightweight MongoDB Pointer+TTL cache (storing zero lyric text), connecting real lyrics to `SongModal`, fixing `duration = 0` races, adding local manual search, and deleting dead lyrics code/CSS/copy.

**Architecture:** Keep `src/lib/lyrics-provider.js` pure HTTP (only `https://lrclib.net` and `https://api.lyrics.ovh`, max 2 LRCLIB requests). Add a single MongoDB pointer collection (`LyricsPointer`) keyed by validated optional `songId` with `expiresAt` TTL (30 days synced/instrumental, 3 days plain) and fail-open behavior so legacy APK `1.3.2` and manual user queries (which omit `songId`) never break or poison shared cache. Mirror metadata extraction and duration handling on Flutter (`mobile/lib/lyrics.dart`, `mobile/lib/player_controls.dart`).

**Tech Stack:** Next.js 16.4.3 (App Router), React 19, Mongoose 9.7.2, Node `node:test`, Flutter/Dart (`flutter_test`).

**Coding Style:** `/ponytail` — smallest complete diff, zero new dependencies, reuse existing patterns, delete obsolete code. Strict TDD: write failing tests first and verify RED before any production edit.

---

## Global Constraints

- Never store lyric text (`plainLyrics`, `lines`) in MongoDB (`LyricsPointer` stores pointer metadata only).
- Keep `src/lib/lyrics-provider.js` free of top-level `@/lib/mongodb` imports so existing VM unit tests without `MONGODB_URI` keep passing.
- Do not use LRCLIB `?q=` (times out in production); use indexed `/api/get`, `/api/get/{id}`, and `/api/search?track_name=...&artist_name=...`.
- Preserve strict mismatch protection: never strip `Live`, `Remix`, or `Cover`; never accept a solo track or wrong collaborator when metadata names featured artists; keep HTTP 503/malformed backup rejection behavior.
- Keep `GET /api/lyrics` response shape `{ status, source, plainLyrics, lines }` and backward compatibility when `songId` is omitted.

## Failure Modes & Test Matrix (Written First in RED Phase)

1. **YouTube noisy titles & label channels:** `| Official MV`, `[MV]`, `(M/V)`, `(prod. by ...)`, `[Vietsub + Lyrics]`, `#shorts`, trailing `Official` on artist, slash channel alias (`HNGLE / hưng lê`), and K-Pop quoted titles (`BTS (방탄소년단) 'Dynamite' Official MV` on `HYBE LABELS`).
2. **Vietnamese diacritic & single-channel collaboration matching:** `Sơn Tùng M-TP` vs `Son Tung M-TP`; single-credit channel (`ROSÉ`) matching `ROSÉ & Bruno Mars` only when duration matches within ±3s, while still rejecting solo/wrong collaborator/unrequested remix or cover.
3. **`lyrics.ovh` timeout turning `unavailable` into 503:** LRCLIB 404/`[]` + `lyrics.ovh` `TimeoutError` must return `unavailable` (HTTP 200), whereas LRCLIB outage + `lyrics.ovh` timeout still rejects (HTTP 503).
4. **MongoDB Pointer+TTL safety:** reject invalid `songId` (`400`), store pointer without lyric text (`30d` synced/instrumental, `3d` plain), fast hit via `/api/get/{id}`, fall back on expired/404 pointer, fail open when MongoDB throws, and never touch DB when `songId` is omitted.
5. **Web UI regressions & races:** `SongModal` loads real lyrics via `LyricsPanel` (no placeholder text); `NowPlayingPanel` uses `currentSong.durationSeconds` before `timeupdate`; `LyricsPanel` sends `songId` automatically, omits `songId` on manual search, persists override in `localStorage`, and resets cleanly.
6. **Mobile App regressions & races:** `resolveLyricsQuery` keeps artist from `Artist - Title` and K-Pop quoted format; `_NowPlaying` falls back to `track.durationMs` when `playback.durationMs == 0`; manual search sheet submits custom title/artist with `forceRefresh: true`.

---

## Tasks

- [x] **Task 1 — Test Harness & RED Test Suites**
  - Modify: `tests/helpers.mjs` (add `importModuleDynamically` for VM dynamic imports)
  - Create: `tests/lyrics-pointer-and-recovery.test.mjs`
  - Create: `mobile/test/lyrics_recovery_test.dart`
  - Verify RED: `npm test` and `flutter test test/lyrics_recovery_test.dart` fail on missing features/bugs.

- [x] **Task 2 — Web Backend Metadata, Provider & Pointer-TTL Cache**
  - Modify: `src/lib/lyrics.js`, `src/lib/lyrics-provider.js`, `src/app/api/lyrics/route.js`
  - Create: `src/models/LyricsPointer.js`, `src/lib/lyrics-pointer.js`

- [x] **Task 3 — Web UI (`SongModal`, `NowPlayingPanel`, `LyricsPanel`) & Dead Code Deletion**
  - Modify: `src/components/NowPlayingPanel.js`, `src/components/LyricsPanel.js`, `src/components/SongModal.js`, `src/components/now-playing.css`
  - Clean/Delete obsolete copy & CSS: `src/lib/i18n.js` (`lyrics.close`, `unavailableTitle`, `unavailableDescription`, `hint`), `src/app/globals.css` (`.np-lyrics-section`, `.np-lyrics-text`, `.lyrics-panel`)
  - Update docs: `docs/player-lyrics.md`

- [x] **Task 4 — Mobile App (`mobile/lib/lyrics.dart`, `mobile/lib/player_controls.dart`)**
  - Add `resolveLyricsQuery`, `songId` support, `customTitle`/`customArtist`/`forceRefresh`, and LRCLIB `/api/search` fallback in `mobile/lib/lyrics.dart`.
  - Fix `durationMs = 0` fallback/upgrade and add `"Tìm theo tên khác"` modal sheet in `mobile/lib/player_controls.dart`.

- [x] **Task 5 — Full Verification**
  - Run `npm test`, `npm run lint`, `npm run build`, `flutter analyze`, `flutter test`, and `git diff --check`.
