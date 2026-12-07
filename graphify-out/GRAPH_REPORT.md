# Graph Report - music  (2026-12-03)

## Corpus Check
- 314 files · ~199,997 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 21 file(s) not represented in the graph (top: .xml 10, (none) 4, .properties 2)

## Summary
- 3418 nodes · 6275 edges · 158 communities (95 shown, 63 thin omitted)
- Extraction: 98% EXTRACTED · 2% INFERRED · 0% AMBIGUOUS · INFERRED: 130 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Flutter App Controller
- Flutter Domain Models
- Flutter Preview Environment
- Player Controls & Progress
- Android App Preferences
- Flutter Lyrics Engine
- Playlist Screen & Accounts
- App Theme & Palettes
- Flutter Platform Bridge
- Discovery Screen UI
- Discovery Service & Cache
- App Shell Navigation
- Android System Primitives
- Lyrics Recovery Tests
- Web Account & Feed Pages
- Web Lyrics API & Matcher
- Liquid Glass UI Components
- Sleep Timer Tests
- Controller Unit Tests
- Queue Repeat Tests
- Web Library API Routes
- Media3 Audio & Rendering
- Web Audit Regression Tests
- Web Package & ESLint Config
- Web Search & Auth Modal
- Player Queue Widget Tests
- Playlist Add Flow Tests
- Account Playlist Tests
- Lyrics Widget Tests
- Web YouTube API Routes
- Offline Track Widgets
- Android Music Library
- Fake Music Platform Stub
- Header Greeting & Shell Tests
- Playlist Backup & Export
- Mobile Controllers & Downloads
- App Update Checker
- Smoothness Optimization Tests
- Search Quality & Mock HTTP
- Android Track Title Parser
- Mobile Home Screen
- Splash Overlay & Painters
- Android Account Client
- Animated Tab & Account States
- Web Track Metadata Parser
- Mobile Profile Screen
- Backup & Downloads Tests
- Android Architecture Specs
- Web Settings & Version API
- ExoPlayer & Playback Service
- YouTube Sync Widget Tests
- Music Scene & Carousel Tests
- Home Screen Widget Tests
- Pending Playlist Store
- GSAP Scrollbar & Bottom Nav
- Web Home Discovery Feed
- Web YouTube Feed Client
- Web Now Playing & Lyrics Tests
- Audit Fixes & Lyrics Sync Docs
- Library Sort & Backup Tests
- Web Auth & History Routes
- Android Playback Spectrum
- Mobile Backup Screen
- MongoDB Verification & Avatar API
- Mobile Settings Screen
- Android Cookie & Crypto Auth
- Android Source Network Layer
- App-Web Contract & Guest Tests
- Web Explore & Register Routes
- YouTube OAuth & Sync Helpers
- Mobile Config & Update Tests
- Native Platform I/O Client
- Mobile Account Screen
- Flutter Pubspec Dependencies
- Guest Identity & Merge API
- Android Offline Cache Tests
- SoundCloud Resolver & Formats
- Android Local Playlist Store
- Web API Security Tests
- Android Playlist Store Tests
- Android MainActivity Channels
- Web Lyrics & Now Playing Panel
- Android Music Download Service
- Mobile Storage Summary
- Android Track Resolver & Models
- Android Source URL Parser
- Track Quality Selection Tests
- Mobile App Config
- Discovery Repository Interfaces
- Web Root Layout & Providers
- SoundCloud Pending Playlist Tests
- Secure Account Storage
- MusicPlatform Test Doubles
- Lyrics Pointer Recovery Tests
- Pending Playlist Store Tests
- Android Recent Activity
- Native Queue Repeat Mode Tests
- Android Ticker Policy Tests
- Mobile OAuth Sign-In Page
- Web Crossfade Controller Tests
- Mobile Smoothness & YTM Specs
- Hydration & GSAP Motion Tests
- YouTube Shorts Filtering Tests
- Android Offline Cache Reader
- Flutter Analysis Lint Options
- Platform & Preview Adapters
- Lyrics Recovery Plan & Cache
- BCMusic Android Chrome Logo
- Mobile Liquid Chrome Logo
- Agent Docs & Category Suspense
- Mobile Cat Mascot Logo
- Web Site Cat Mascot Logo
- Media3 Offline Playback Spec
- Per-Tier Search Ranking Plan
- JSConfig Path Aliases
- Android hdpi Launcher Icon
- Android mdpi Launcher Icon
- Android xhdpi Launcher Icon
- Android xxhdpi Launcher Icon
- Android xxxhdpi Launcher Icon
- Next.js Config
- Public Globe SVG Icon
- Public Next.js Wordmark SVG
- Paginated Search Plan
- YTM Thumbnail Letterbox Crop
- PostCSS Config
- Public File SVG Icon
- Public Vercel SVG Logo
- Public Window SVG Icon
- Listening History Sync Gap
- Shared Playlists & Queue Docs
- PKCE Auth & Keystore Spec
- Flutter Real-Time Greeting

## God Nodes (most connected - your core abstractions)
1. `dbConnect()` - 60 edges
2. `MusicLibrary` - 59 edges
3. `next` - 58 edges
4. `loadModule()` - 57 edges
5. `useSettingsStore` - 56 edges
6. `getDictionary()` - 50 edges
7. `react` - 46 edges
8. `SourceFailure` - 45 edges
9. `getRequestUserId()` - 42 edges
10. `MainActivity` - 39 edges

## Surprising Connections (you probably didn't know these)
- `BCMusic UI Refresh & Turntable Identity` --conceptually_related_to--> `BCMusic Web Application`  [INFERRED]
  docs/ui-refresh.md → README.md
- `YouTube Timeout & Stale Cache Fallback` --conceptually_related_to--> `Strict YouTube Discovery & Shorts Filtering (shortsFilterVersion: 3)`  [INFERRED]
  TEST-REPORT.md → docs/youtube-filtering.md
- `Flutter Web Preview Entry (index.html)` --conceptually_related_to--> `BCMusic Android Shell Spec`  [INFERRED]
  mobile/web/index.html → docs/specs/SPEC-android-shell.md
- `Android-Web API Contract Sync` --references--> `BCMusic Android App (Flutter + Kotlin)`  [INFERRED]
  docs/app-web-sync-2026-11-07.md → README.md
- `MongoDB Fixed-Window Rate Limiter` --conceptually_related_to--> `Platform-Gated IP Rate Limiting`  [INFERRED]
  docs/audit-fixes-2026-11-06.md → README.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Bounded Two-Provider Lyrics Resolution Pipeline** — readme_lrclib_lyrics_ovh, docs_player_lyrics_lrclib_matching, docs_playlist_and_lyrics_fallback_lyrics_backup, docs_player_lyrics_stream_security_and_pointer [EXTRACTED 1.00]
- **YouTube Discovery Filtering and Resilient SongCache Pipeline** — readme_youtube_data_api, docs_youtube_filtering_strict_policy, docs_category_performance_songcache_dedup, test_report_youtube_timeout_stale_fallback [INFERRED 0.85]
- **BCMusic Web and Android Contract Parity** — readme_mobile_android_app, readme_nextauth_jwt, docs_app_web_sync_2026_11_07_endpoint_contract_parity, docs_app_web_sync_2026_11_07_mobile_google_pkce [EXTRACTED 1.00]
- **BCMusic Android Offline Architecture** — docs_specs_capability_map_android_bcmusic_android, docs_specs_spec_android_shell_android_shell, docs_specs_spec_source_resolver_spec_source_resolver, docs_specs_spec_offline_library_spec_offline_library, docs_specs_spec_native_playback_spec_native_playback, docs_specs_spec_bcmusic_handoff_spec_bcmusic_handoff [EXTRACTED 1.00]
- **Search Metadata Normalization, Filtering & Ranking Pipeline** — docs_superpowers_plans_2026_12_01_search_quality_and_experience_normalizesearchtrack, docs_superpowers_plans_2026_12_01_search_quality_and_experience_matchessearchfilter, docs_superpowers_plans_2026_12_01_search_quality_and_experience_ranksearchsongs, docs_superpowers_plans_2026_12_01_search_quality_and_experience_blacklist_safe_fallback [EXTRACTED 1.00]
- **BCMusic Web YTM Client & Dynamic Background System** — docs_superpowers_specs_2026_12_02_web_ytm_dynamic_bg_design_spec, docs_superpowers_specs_2026_12_02_web_ytm_dynamic_bg_design_monochrome_graphite_theme, docs_superpowers_plans_2026_12_02_web_ytm_dynamic_bg_dynamicbackground, docs_superpowers_plans_2026_12_02_web_ytm_dynamic_bg_listenagainsection, docs_superpowers_plans_2026_12_02_web_ytm_dynamic_bg_artworkimageclass [EXTRACTED 1.00]

## Communities (158 total, 63 thin omitted)

### Community 0 - "Flutter App Controller"
Cohesion: 0.02
Nodes (126): _accept, addSourceToPlaylist, addToPlaylist, _applyOnlineShuffle, authenticate, cancelSleepTimer, canSkip, checkSleepTimer (+118 more)

### Community 1 - "Flutter Domain Models"
Cohesion: 0.02
Nodes (77): account, accountError, AccountProfile, AppPreferences, artist, artworkUrl, available, avatarVersion (+69 more)

### Community 2 - "Flutter Preview Environment"
Cohesion: 0.02
Nodes (76): _account, addToPlaylist, authenticate, cancelSleepTimer, clearWallpaperImage, controller, createNamedPlaylist, createPlaylist (+68 more)

### Community 3 - "Player Controls & Progress"
Cohesion: 0.03
Nodes (71): PlaybackProgress, animation, _artistCtrl, build, _buildFavoriteButton, _buildHeader, _buildLandscapeDetailsPanel, _buildLandscapeLayout (+63 more)

### Community 4 - "Android App Preferences"
Cohesion: 0.06
Nodes (10): AppPreferences, PreferenceStore, AppPreferencesTest, CrossfadeCancellationTest, TestFadeManager, CrossfadeRampTest, VolumeRampController, LiveSourcesTest (+2 more)

### Community 5 - "Flutter Lyrics Engine"
Cohesion: 0.03
Nodes (64): activeLyricIndex, artist, _artistCredits, _bracketLabelRe, candidates, _canonicalPointerSongId, cleanArtist, cleanSongTitle (+56 more)

### Community 6 - "Playlist Screen & Accounts"
Cohesion: 0.03
Nodes (60): AccountPlaylist, account, _accountKey, _accountPlaylists, accountSongTile, active, _add, AddToPlaylistChoice (+52 more)

### Community 7 - "App Theme & Palettes"
Cohesion: 0.03
Nodes (46): active, animation, AppPalette, artworkPath, artworkUrl, BCMusicPalette, bcmusicTheme, blur (+38 more)

### Community 8 - "Flutter Platform Bridge"
Cohesion: 0.03
Nodes (58): addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, clearWallpaperImage, createNamedPlaylist, createPlaylist, deletePlaylist (+50 more)

### Community 9 - "Discovery Screen UI"
Cohesion: 0.03
Nodes (51): active, build, _buildChipRow, _buildLocalMatchTile, _buildSearchChip, child, color, controller (+43 more)

### Community 10 - "Discovery Service & Cache"
Cohesion: 0.04
Nodes (54): _cache, _cached, clearSearch, _client, _decode, _deduplicateById, defaultWebsiteHost, DiscoveryFailure (+46 more)

### Community 11 - "App Shell Navigation"
Cohesion: 0.04
Nodes (38): _addToPlaylist, AppShell, _AppShellState, axis, build, _checkUpdate, children, controller (+30 more)

### Community 13 - "Lyrics Recovery Tests"
Cohesion: 0.04
Nodes (45): LyricsRepository, addToPlaylist, authenticate, calls, cancelSleepTimer, clearAccountError, createPlaylist, customArtist (+37 more)

### Community 14 - "Web Account & Feed Pages"
Cohesion: 0.14
Nodes (29): next-auth, ForYouPage(), PlaylistPage(), ProfilePage(), SharedPlaylistPage(), metadata, SoundCloudPage(), ExploreResults() (+21 more)

### Community 15 - "Web Lyrics API & Matcher"
Cohesion: 0.10
Nodes (36): GET(), artistCredits(), BRACKET_LABEL_RE, foldAscii(), formatLrclibTrack(), isValidLrclibTrack(), lyricsMetadata(), lyricsSearchParameters() (+28 more)

### Community 16 - "Liquid Glass UI Components"
Cohesion: 0.05
Nodes (41): AppBackdrop, EqualizerBars, LiquidGlassCard, DataMessage, DiscoveryScreen, FeedCarousel, FeedRows, ListeningHero (+33 more)

### Community 17 - "Sleep Timer Tests"
Cohesion: 0.04
Nodes (42): addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, createPlaylist, deletePlaylist, enqueue, enqueueAndAddToPlaylist (+34 more)

### Community 18 - "Controller Unit Tests"
Cohesion: 0.05
Nodes (43): addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, createPlaylist, deletePlaylist, enqueue, enqueueAndAddToPlaylist (+35 more)

### Community 19 - "Queue Repeat Tests"
Cohesion: 0.05
Nodes (43): addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, createPlaylist, deletePlaylist, enqueue, enqueueAndAddToPlaylist (+35 more)

### Community 20 - "Web Library API Routes"
Cohesion: 0.16
Nodes (34): DELETE(), GET(), POST(), SOURCES, GET(), POST(), SOURCES, DELETE() (+26 more)

### Community 22 - "Web Audit Regression Tests"
Cohesion: 0.09
Nodes (12): authFixture(), boundaries, scSong, jsonRequest(), require, root, { transformSync }, metadata (+4 more)

### Community 23 - "Web Package & ESLint Config"
Cohesion: 0.06
Nodes (37): eslintConfig, dependencies, framer-motion@^12.40.0, lucide-react@^1.17.0, mongoose@9.7.2, next@16.4.3, next-auth@4.24.15, react@19.2.4 (+29 more)

### Community 24 - "Web Search & Auth Modal"
Cohesion: 0.11
Nodes (26): next, metadata, SearchPage(), AuthModal(), AuthModalDialog(), GoogleIcon(), CategoryScroller(), getGreeting() (+18 more)

### Community 25 - "Player Queue Widget Tests"
Cohesion: 0.05
Nodes (39): addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, createPlaylist, deletePlaylist, enqueue, enqueueAndAddToPlaylist (+31 more)

### Community 26 - "Playlist Add Flow Tests"
Cohesion: 0.05
Nodes (39): addedToLocal, addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, createdPlaylists, createPlaylist, deletePlaylist (+31 more)

### Community 27 - "Account Playlist Tests"
Cohesion: 0.05
Nodes (38): addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, createPlaylist, deletePlaylist, deletions, enqueue (+30 more)

### Community 28 - "Lyrics Widget Tests"
Cohesion: 0.05
Nodes (38): addToPlaylist, authenticate, cachedLyrics, cancelSleepTimer, clearAccountError, createPlaylist, deletePlaylist, enqueue (+30 more)

### Community 29 - "Web YouTube API Routes"
Cohesion: 0.13
Nodes (31): GET(), POST(), GET(), GET(), POST(), filterMusicSongs(), parseYouTubeDuration(), buildCollectionsPayload() (+23 more)

### Community 30 - "Offline Track Widgets"
Cohesion: 0.05
Nodes (32): OfflineTrack, PlaylistPreview, build, busy, _candidateIndex, createState, didUpdateWidget, ext (+24 more)

### Community 32 - "Fake Music Platform Stub"
Cohesion: 0.05
Nodes (37): addToPlaylist, authenticate, cancelSleepTimer, clearAccountError, createPlaylist, deletePlaylist, enqueue, enqueueAndAddToPlaylist (+29 more)

### Community 33 - "Header Greeting & Shell Tests"
Cohesion: 0.07
Nodes (20): GlassNavigationBar, main, main, cachedLyrics, getLyrics, main, _ParityPlatform, prefUpdates (+12 more)

### Community 34 - "Playlist Backup & Export"
Cohesion: 0.05
Nodes (32): added, BackupPlaylist, BackupTrack, byId, _canonicalUrl, _cleanText, created, decoded (+24 more)

### Community 35 - "Mobile Controllers & Downloads"
Cohesion: 0.06
Nodes (24): MusicController, DiscoveryController, build, _confirm, controller, createState, _deleteAll, _deleteSelected (+16 more)

### Community 36 - "App Update Checker"
Cohesion: 0.06
Nodes (31): 0, AppUpdate, assets, checkForUpdate, client, compareVersions, currentVersion, day (+23 more)

### Community 37 - "Smoothness Optimization Tests"
Cohesion: 0.07
Nodes (24): autoUncompress, close, compressionState, contentLength, dispose, _FakeHeaders, _FakeImageResponse, FakeMusicPlatform (+16 more)

### Community 38 - "Search Quality & Mock HTTP"
Cohesion: 0.06
Nodes (27): SearchPage, _FakeImageHttpClient, _FakeImageRequest, abort, _body, calls, close, connectionTimeout (+19 more)

### Community 39 - "Android Track Title Parser"
Cohesion: 0.13
Nodes (5): TrackTitleParser, ExtractedFeatures, ParsedTrackTitle, SplitResult, TrackTitleParserTest

### Community 40 - "Mobile Home Screen"
Cohesion: 0.06
Nodes (28): _addTrack, build, controller, createState, dispose, _filter, HomeScreen, _HomeScreenState (+20 more)

### Community 41 - "Splash Overlay & Painters"
Cohesion: 0.06
Nodes (26): _SparkleStarPainter, build, child, _childKey, _controller, createState, didChangeDependencies, didUpdateWidget (+18 more)

### Community 42 - "Android Account Client"
Cohesion: 0.26
Nodes (3): AccountClient, AccountCookies, SourceFailure

### Community 43 - "Animated Tab & Account States"
Cohesion: 0.10
Nodes (28): AccountScreen, _AccountScreenState, _AnimatedTabStack, _AnimatedTabStackState, _SymmetricThemeCurve, _SymmetricThemeCurveState, _RotatingCover, _RotatingCoverState (+20 more)

### Community 44 - "Web Track Metadata Parser"
Cohesion: 0.15
Nodes (30): BRACKETED_PRESENTATION_REGEX, cleanChannelName(), collapseSpaces(), containsPhrase(), creditsMatch(), escapeRegExp(), extractFeaturedArtists(), foldText() (+22 more)

### Community 45 - "Mobile Profile Screen"
Cohesion: 0.07
Nodes (23): account, build, _chooseImage, _collections, controller, createState, dispose, _edit (+15 more)

### Community 46 - "Backup & Downloads Tests"
Cohesion: 0.08
Nodes (16): close, getList, JsonClient, localArtwork, readLyricsFile, writeLyricsFile, _backup, main (+8 more)

### Community 47 - "Android Architecture Specs"
Cohesion: 0.09
Nodes (23): BCMusic Android Capability Map, NewPipeExtractor v0.26.5 & OkHttp 4.12.0, BCMusic Android Shell Spec, BCMusic Personal Android Spec, sourceFromSharedText, BCMusic Handoff Module Spec, Native Playback Module Spec, OfflineLibrary (+15 more)

### Community 48 - "Web Settings & Version API"
Cohesion: 0.15
Nodes (24): GET(), metadata, SettingsPage(), PLAYBACK_RATES, SECTION_IDS, SettingsPageView(), SettingsSwitch(), EMBED_HOSTS (+16 more)

### Community 49 - "ExoPlayer & Playback Service"
Cohesion: 0.10
Nodes (3): MusicPlaybackService, Callback, DefaultRenderersFactory

### Community 50 - "YouTube Sync Widget Tests"
Cohesion: 0.07
Nodes (25): LibrarySnapshot, available, connectCalls, connected, createdPlaylists, createNamedPlaylist, disconnectCalls, disconnectYouTube (+17 more)

### Community 51 - "Music Scene & Carousel Tests"
Cohesion: 0.10
Nodes (11): render(), fixture(), find(), findAll(), visit(), genreFixture(), listA, listB (+3 more)

### Community 52 - "Home Screen Widget Tests"
Cohesion: 0.07
Nodes (17): dispose, events, favorites, feed, getFavoriteIds, getProfileCollections, getState, lastFavorite (+9 more)

### Community 54 - "GSAP Scrollbar & Bottom Nav"
Cohesion: 0.16
Nodes (18): gsap@3.15.0, @gsap/react@2.1.2, gsap, @gsap/react, react, AutoHideScrollbar(), computeScrollbarMetrics(), BottomNav() (+10 more)

### Community 55 - "Web Home Discovery Feed"
Cohesion: 0.19
Nodes (18): lucide-react, categories, Home(), legacyQueries, LoadedPagination(), LoadedRanking(), LoadedRow(), revalidate (+10 more)

### Community 56 - "Web YouTube Feed Client"
Cohesion: 0.11
Nodes (24): aboveMinimumDuration(), BLACKLIST_REGEX, buildCacheKey(), emptyResult(), FEED_CACHE_TTL_MS, fetchFromYouTube(), inFlight, isLongFormQuery() (+16 more)

### Community 57 - "Web Now Playing & Lyrics Tests"
Cohesion: 0.13
Nodes (9): fixture(), uiStores(), youtubeMocks, fixture(), createHookHarness(), deferredFetch(), sameDependencies(), settle() (+1 more)

### Community 58 - "Audit Fixes & Lyrics Sync Docs"
Cohesion: 0.08
Nodes (14): Android-Web API Contract Sync, Zero-Vulnerability Dependency Remediation, Now Playing & /api/lyrics Contract, System & Provider Verification Report (2026-10-28), getYouTubeSongs Shared Discovery Pipeline, BCMusic Web Application, LRCLIB & lyrics.ovh Lyrics Providers, BCMusic Android App (Flutter + Kotlin) (+6 more)

### Community 59 - "Library Sort & Backup Tests"
Cohesion: 0.09
Nodes (17): idsSortedBy, main, _track, tracks, main, playlists, _track, _trackA (+9 more)

### Community 60 - "Web Auth & History Routes"
Cohesion: 0.17
Nodes (16): bcryptjs@^3.0.3, bcryptjs, handler, POST(), POST(), GET(), POST(), authOptions (+8 more)

### Community 62 - "Mobile Backup Screen"
Cohesion: 0.09
Nodes (22): build, controller, _copyBackup, createState, dispose, _done, _error, _input (+14 more)

### Community 63 - "MongoDB Verification & Avatar API"
Cohesion: 0.10
Nodes (12): mongoose, main(), pendingCleanup, GET(), AVATAR_HOSTS, isAllowedAvatar(), dnsServers, FavoriteSchema (+4 more)

### Community 64 - "Mobile Settings Screen"
Cohesion: 0.10
Nodes (16): _activeSection, _blur, build, controller, createState, _dim, dispose, _fold (+8 more)

### Community 68 - "App-Web Contract & Guest Tests"
Cohesion: 0.13
Nodes (15): boundaries, favoritesRoute(), playlistSongRoute(), { NextRequest }, requestIdentity(), require, loadModule(), external() (+7 more)

### Community 69 - "Web Explore & Register Routes"
Cohesion: 0.22
Nodes (14): POST(), GET(), ORDERS, GET(), GET(), ORDERS, GET(), clientKey() (+6 more)

### Community 70 - "YouTube OAuth & Sync Helpers"
Cohesion: 0.18
Nodes (19): describeReason(), escapeHtml(), finishRedirect(), GET(), readCookie(), GET(), POST(), buildYouTubeAuthUrl() (+11 more)

### Community 72 - "Mobile Config & Update Tests"
Cohesion: 0.11
Nodes (10): main, dispose, feed, main, requests, search, _apk, _githubReleaseV130 (+2 more)

### Community 73 - "Native Platform I/O Client"
Cohesion: 0.11
Nodes (15): _client, close, _connectionTimeout, exists, file, gaplessPlayback, _getJson, getList (+7 more)

### Community 74 - "Mobile Account Screen"
Cohesion: 0.11
Nodes (14): build, _busy, controller, createState, _displayName, dispose, _error, _form (+6 more)

### Community 75 - "Flutter Pubspec Dependencies"
Cohesion: 0.11
Nodes (17): dependencies, flutter, description, dev_dependencies, flutter_lints, flutter_test, environment, flutter (+9 more)

### Community 76 - "Guest Identity & Merge API"
Cohesion: 0.23
Nodes (11): POST(), createGuestToken(), GUEST_COOKIE, readGuestId(), sign(), mergeByKey(), mergeGuestData(), HistorySchema (+3 more)

### Community 78 - "SoundCloud Resolver & Formats"
Cohesion: 0.18
Nodes (5): ResolvedPlaylist, ResolvedPlaylistTrack, SoundCloudFormat, SoundCloudResolver, SoundCloudFormatTest

### Community 80 - "Web API Security Tests"
Cohesion: 0.12
Nodes (3): endpoints, scSong, song

### Community 83 - "Web Lyrics & Now Playing Panel"
Cohesion: 0.23
Nodes (12): EMPTY_LINES, LyricsPanel(), messages, persistOverrides(), providerLinks, readOverrides(), NowPlayingDetails(), SimilarSongs() (+4 more)

### Community 85 - "Mobile Storage Summary"
Cohesion: 0.15
Nodes (10): failedCount, formatBytes, from, gb, isFailedTrack, kb, mb, readyCount (+2 more)

### Community 86 - "Android Track Resolver & Models"
Cohesion: 0.29
Nodes (3): ResolvedTrack, TrackMetadata, TrackResolver

### Community 89 - "Mobile App Config"
Cohesion: 0.18
Nodes (9): _, appVersion, BCMusicConfig, defaultWebsiteHost, defaultWebsiteOrigin, latestReleaseUri, releaseRepo, userAgent (+1 more)

### Community 90 - "Discovery Repository Interfaces"
Cohesion: 0.24
Nodes (11): DiscoveryRepository, PaginatedDiscoverySearch, SearchSuggestions, WebsiteDiscoveryRepository, _PreviewDiscovery, FakeDiscoveryRepository, EmptyDiscoveryRepository, _SuggestedSearchRepository (+3 more)

### Community 91 - "Web Root Layout & Providers"
Cohesion: 0.24
Nodes (6): geistMono, geistSans, metadata, RootLayout(), GuestDataMerger(), Providers()

### Community 94 - "MusicPlatform Test Doubles"
Cohesion: 0.20
Nodes (10): MusicPlatform, AccountPlaylistTestPlatform, FakeMusicPlatform, _StubPlatform, _LyricsMockPlatform, WidgetTestPlatform, PlaylistAddFlowMockPlatform, QueueTestMusicPlatform (+2 more)

### Community 101 - "Mobile OAuth Sign-In Page"
Cohesion: 0.39
Nodes (5): describeOAuthError(), MobileSignIn(), google(), metadata, MobileSignInPage()

### Community 103 - "Mobile Smoothness & YTM Specs"
Cohesion: 0.29
Nodes (5): Mobile Smoothness Optimization Plan, DynamicBackground, ListenAgainSection, Web YTM Redesign, Dynamic Background & Lyrics Recovery Plan, Web YTM Client & Dynamic Background Design Spec

### Community 104 - "Hydration & GSAP Motion Tests"
Cohesion: 0.33
Nodes (3): react-dom, animationBoundary(), motionFixture()

### Community 105 - "YouTube Shorts Filtering Tests"
Cohesion: 0.38
Nodes (4): Clock, regularPage(), shortPage(), youtubeFixture()

### Community 107 - "Flutter Analysis Lint Options"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 108 - "Platform & Preview Adapters"
Cohesion: 0.33
Nodes (6): AndroidMusicPlatform, PlaybackProgressStream, _PreviewPlatform, _AccountPlaylistPlatform, _ProgressFakePlatform, _YouTubeMockPlatform

### Community 110 - "Lyrics Recovery Plan & Cache"
Cohesion: 0.40
Nodes (4): LyricsPointer Pointer+TTL Cache, BCMusic Lyrics Recovery Implementation Plan, resolveLyricsQuery, selectRelaxedLyrics

### Community 112 - "BCMusic Android Chrome Logo"
Cohesion: 0.50
Nodes (5): BCMusic Android App Brand Asset, Solid Black Circular Badge Background, Metallic Four-Pointed Star Emblem, BCMusic Circular Chrome Logo (bcmusic_logo.png), Metallic Silver Orbital Swoosh Ring

### Community 114 - "Mobile Liquid Chrome Logo"
Cohesion: 0.50
Nodes (5): Mobile App Circular Logo, Monochrome Liquid Chrome Aesthetic, Solid Black Circular Background, Metallic Four-Pointed Star, Metallic Orbital Ring Swoosh

### Community 115 - "Agent Docs & Category Suspense"
Cohesion: 0.50
Nodes (3): Next.js Local Documentation (node_modules/next/dist/docs/), Next.js Agent Rules, CLAUDE.md Entrypoint

### Community 116 - "Mobile Cat Mascot Logo"
Cohesion: 0.67
Nodes (4): 2D Cel-Shaded Cartoon Illustration Style, Mobile App Logo Image (logo.jpg), Stylized Black Cat Character Mascot, Olive-Green Wooden Wall and Floor Background

### Community 117 - "Web Site Cat Mascot Logo"
Cohesion: 0.67
Nodes (4): 2D Animated Black Cat Character (Luo Xiaohei style), Application Brand Logo and Avatar, Site Logo (public/logo.jpg), Olive-Green Wooden Plank Background

### Community 122 - "Android hdpi Launcher Icon"
Cohesion: 0.67
Nodes (3): Android hdpi App Launcher Icon Asset, Default Flutter Framework Logo Emblem, Android Launcher Icon (mipmap-hdpi)

### Community 123 - "Android mdpi Launcher Icon"
Cohesion: 0.67
Nodes (3): Default Flutter Logo (Blue Folded Ribbon), Android mdpi Launcher Icon (ic_launcher.png), Android mipmap-mdpi App Launcher Resource

### Community 124 - "Android xhdpi Launcher Icon"
Cohesion: 0.67
Nodes (3): Android xhdpi Mipmap Launcher Resource, Default Flutter Geometric Ribbon Logo, ic_launcher.png (Android xhdpi Launcher Icon)

### Community 125 - "Android xxhdpi Launcher Icon"
Cohesion: 0.67
Nodes (3): Android mipmap-xxhdpi App Launcher Asset, Default Flutter Blue Ribbon Logo, Android xxhdpi Launcher Icon (ic_launcher.png)

### Community 126 - "Android xxxhdpi Launcher Icon"
Cohesion: 0.67
Nodes (3): Default Uncustomized Flutter Android Launcher Branding, Default Flutter Geometric Blue Ribbon Logo, Android mipmap-xxxhdpi App Launcher Icon (ic_launcher.png)

### Community 129 - "Public Globe SVG Icon"
Cohesion: 1.00
Nodes (3): ClipPath #a (16x16 Viewport), Globe Vector Path (#666), globe.svg (16x16 Globe Icon)

## Knowledge Gaps
- **1541 isolated node(s):** `controller`, `register`, `_loginUsername`, `_form`, `_username` (+1536 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 2023 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **63 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `SourceFailure` connect `Android Account Client` to `Android Library MediaItems`, `Android App Preferences`, `Android System Primitives`, `SoundCloud Resolver & Formats`, `Android Google PKCE Helper`, `Android Local Playlist Store`, `Media3 Audio & Rendering`, `Pending Playlist Store`, `Android Track Resolver & Models`, `Android Source URL Parser`, `Secure Account Storage`, `Android Music Library`?**
  _High betweenness centrality (0.077) - this node is a cross-community bridge._
- **Are the 8 inferred relationships involving `MusicLibrary` (e.g. with `AccountClient` and `SecureAccountStorage`) actually correct?**
  _`MusicLibrary` has 8 INFERRED edges - model-reasoned connections that need verification._
- **What connects `controller`, `register`, `_loginUsername` to the rest of the system?**
  _1541 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Flutter App Controller` be split into smaller, more focused modules?**
  _Cohesion score 0.015151515151515152 - nodes in this community are weakly interconnected._
- **Why does `MusicLibrary` connect `Android Music Library` to `Android Library MediaItems`, `Kotlin Coroutines & Downloaders`, `Native Queue Repeat Mode Tests`, `Android App Preferences`, `Android Ticker Policy Tests`, `Android Recent Activity`, `Android Account Client`, `Android Local Playlist Store`, `ExoPlayer & Playback Service`, `Android Playback Spectrum`, `Media3 Audio & Rendering`, `Pending Playlist Store`, `Android Track Resolver & Models`, `Secure Account Storage`?**
  _High betweenness centrality (0.037) - this node is a cross-community bridge._
- **Should `Flutter Domain Models` be split into smaller, more focused modules?**
  _Cohesion score 0.02247191011235955 - nodes in this community are weakly interconnected._
- **Why does `CoverMp4Exporter` connect `Media3 Audio & Rendering` to `Android System Primitives`, `Android Music Library`?**
  _High betweenness centrality (0.035) - this node is a cross-community bridge._