# BCMusic Mobile Smoothness Optimization Plan

> **For agentic workers:** Strict TDD order — write failing RED tests first, observe failure before production edits, verify all Flutter + Android unit/lint checks GREEN before running `flutter build apk --release`, then benchmark on real `SM A125F` (`R58R11PPL7R`) via `dumpsys gfxinfo`.

**Goal:** Eliminate scroll stutter, per-second full-tree rebuilds, unbounded image decodes, and GPU blur overdraw across Android phones (especially mid/low-end devices like Galaxy A12 `SM A125F`).

**Root Causes Observed in Code & Device Telemetry:**
1. **Unconditional 1s full-snapshot ticker + 5-tab root `ListenableBuilder`:** `MusicLibrary.kt:127-135,258-285` serializes the entire database (`tracks`, `playlists`, `history`, connectivity check) every 1000ms even when idle, and `AppShell` (`app_shell.dart:270-335`) wraps all 5 `IndexedStack` tabs in one `ListenableBuilder` listening to `[_music, widget.discovery]`.
2. **Scrolling `BackdropFilter` passes & extreme `sigma=70` background blur:** `LiquidGlassCard` defaults to `BackdropFilter(sigmaX: 28, sigmaY: 28)` (`app_theme.dart:354,385`), `GlassNavigationBar` uses `blur: 32`, `PlayerControls` uses `blur: 28` over scrolling lists, and `_NowPlaying._buildPlayerBackground` blurs a full-res image at `sigmaX: 70, sigmaY: 70` without `RepaintBoundary` (`player_controls.dart:614-624`).
3. **Unbounded artwork decoding:** `TrackArtwork` (`track_widgets.dart:53`) and `localArtwork` (`platform_io_native.dart:116`) decode full-resolution images without `cacheWidth` or `gaplessPlayback`.
4. **Missing `RepaintBoundary` isolation** around rotating vinyl cover, 80ms PCM spectrum bars, mini-player, and navigation bar.

---

## Global Constraints

- **Zero new dependencies:** Add no npm, pub, or Gradle packages.
- **Backward compatibility across test doubles & APIs:**
  - Keep `MusicPlatform.events` signature unchanged; introduce `abstract interface class PlaybackProgressStream` implemented by `AndroidMusicPlatform`.
  - Preserve `LiquidGlassCard.gradient` and `borderColor` behavior (`home_screen_test.dart:119-120`).
  - Keep `localArtwork` optional args backward-compatible on both `platform_io_native.dart` and `platform_io_stub.dart`.
- **No release APK build until all unit/widget/lint checks pass with 0 failures.**
- **Out of scope:** Stage 1 (intro/splash video & `v1.3.3` bump) and Web `src/` files must remain untouched.

## File Structure

| File | Responsibility |
| --- | --- |
| `mobile/test/mobile_smoothness_optimization_test.dart` | Flutter RED/GREEN tests covering `LiquidGlassCard` blur opt-in, mini-player/nav zero-blur, `TrackArtwork` `ResizeImage` `cacheWidth`, `DiscoveryScreen`/`SearchScreen` standalone rebuild isolation, `playbackProgress` decoupling, and `_NowPlaying` background `RepaintBoundary` + `cacheWidth` + bounded sigma |
| `mobile/android/app/src/test/kotlin/app/bcmusic/personal/TickerPolicyTest.kt` | JUnit tests for idle-stop ticker policy and progress-only tick gating |
| `mobile/android/app/src/main/kotlin/app/bcmusic/personal/MusicLibrary.kt`, `MusicPlaybackService.kt`, `MainActivity.kt` | Smart `syncTicker()`, lightweight `progressSnapshot()` + `app.bcmusic.personal/progress` `EventChannel` paused when backgrounded |
| `mobile/lib/models.dart`, `platform_bridge.dart`, `app_controller.dart` | `PlaybackProgress`, `PlaybackProgressStream`, and `MusicController.playbackProgress` `ValueNotifier` updated without triggering full `notifyListeners()` |
| `mobile/lib/app_shell.dart`, `discovery_screen.dart`, `player_controls.dart` | Decouple `widget.discovery` from `AppShell`, move `ListenableBuilder` into `DiscoveryScreen`/`SearchScreen`, isolate progress UI with `ValueListenableBuilder<PlaybackProgress>`, wrap high-frequency regions in `RepaintBoundary` |
| `mobile/lib/app_theme.dart`, `track_widgets.dart`, `platform_io_native.dart`, `platform_io_stub.dart` | Default `LiquidGlassCard.blur = 0` (conditional `BackdropFilter` only when `blur > 0`), `TrackArtwork` bounded `cacheWidth` + `gaplessPlayback`, `_NowPlaying` `cacheWidth: 96` + `sigma: 24` |

## Tasks

1. **Task 1:** Write plan and Flutter RED tests (`mobile/test/mobile_smoothness_optimization_test.dart`); verify RED (`flutter analyze` clean, `flutter test` fails on missing optimizations).
2. **Task 2:** Android Kotlin TDD (`TickerPolicyTest.kt` RED -> `MusicLibrary.kt`, `MusicPlaybackService.kt`, `MainActivity.kt` GREEN via `.\tool\bcmusic.ps1 -Task android-test`).
3. **Task 3:** Flutter `PlaybackProgress` notifier and standalone `DiscoveryScreen`/`SearchScreen` rebuild isolation (`models.dart`, `platform_bridge.dart`, `app_controller.dart`, `app_shell.dart`, `discovery_screen.dart`, `player_controls.dart`).
4. **Task 4:** GPU blur removal on scrolling chrome + `TrackArtwork` `cacheWidth` + `_NowPlaying` background optimization (`app_theme.dart`, `app_shell.dart`, `player_controls.dart`, `track_widgets.dart`, `platform_io_native.dart`, `platform_io_stub.dart`).
5. **Task 5:** Full verification gate (`flutter analyze`, `flutter test --no-pub --concurrency=1`, `.\tool\bcmusic.ps1 -Task check`), then `--release` APK build, USB install (`-r`), and `dumpsys gfxinfo` smoothness verification on `SM A125F`.
