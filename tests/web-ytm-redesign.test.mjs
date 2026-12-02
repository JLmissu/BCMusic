import assert from 'node:assert/strict';
import test from 'node:test';
import { readFile } from 'node:fs/promises';
import { createElement } from 'react';
import { loadModule } from './helpers.mjs';
import { createHookHarness, find, findAll, settle, textContent } from './ui-harness.mjs';

test('artwork helper detects letterboxed 4:3 YouTube thumbnails and applies yt-thumb-fill', async () => {
  const { isLetterboxedYouTubeThumbnail, artworkImageClass } = await loadModule('src/lib/artwork.js');
  assert.equal(isLetterboxedYouTubeThumbnail('https://i.ytimg.com/vi/abc123/hqdefault.jpg'), true);
  assert.equal(isLetterboxedYouTubeThumbnail('https://i.ytimg.com/vi/abc123/sddefault.jpg?sqp=1'), true);
  assert.equal(isLetterboxedYouTubeThumbnail('https://img.youtube.com/vi/abc123/default.jpg'), true);
  assert.equal(isLetterboxedYouTubeThumbnail('https://i.ytimg.com/vi/abc123/mqdefault.jpg'), false);
  assert.equal(isLetterboxedYouTubeThumbnail('https://i.ytimg.com/vi/abc123/maxresdefault.jpg'), false);
  assert.equal(isLetterboxedYouTubeThumbnail('https://i1.sndcdn.com/artworks-0001-t500x500.jpg'), false);
  assert.equal(isLetterboxedYouTubeThumbnail('/logo.jpg'), false);

  assert.equal(artworkImageClass('https://i.ytimg.com/vi/abc123/hqdefault.jpg', 'focus-cover-image'), 'focus-cover-image yt-thumb-fill');
  assert.equal(artworkImageClass('https://i.ytimg.com/vi/abc123/maxresdefault.jpg', 'focus-cover-image'), 'focus-cover-image');
});

test('HomeHeader no longer renders MusicScene hero on home page', async () => {
  const source = await readFile('src/components/HomeHeader.js', 'utf8');
  assert.equal(source.includes('MusicScene'), false, 'MusicScene 3D block should be removed from HomeHeader');
});

test('DynamicBackground hides when disabled or idle and renders ambient cover from active track or ambient fallback', async () => {
  const harness = createHookHarness();
  let settings = { dynamicBackground: false };
  let song = { id: '1', thumbnail: 'https://i.ytimg.com/vi/1/hqdefault.jpg' };
  let ambient = null;

  const { default: DynamicBackground } = await loadModule('src/components/DynamicBackground.js', {
    react: harness.react,
    '@/lib/store': {
      useMusicStore: selector => selector({ currentSong: song, ambientThumbnail: ambient }),
      useSettingsStore: selector => selector(settings),
    },
  }, {
    window: new EventTarget(),
    document: Object.assign(new EventTarget(), { hidden: false }),
    CustomEvent,
  });

  assert.equal(harness.render(DynamicBackground), null, 'disabled setting hides DynamicBackground');
  settings = { dynamicBackground: true };
  song = null;
  ambient = null;
  assert.equal(harness.render(DynamicBackground), null, 'completely idle state renders base Graphite background');

  ambient = 'https://i.ytimg.com/vi/ambient/mqdefault.jpg';
  const ambientTree = harness.render(DynamicBackground);
  assert.ok(findAll(ambientTree, node => node.type === 'img').length >= 1, 'ambient fallback renders ambient cover before playback');

  song = { id: '2', thumbnail: 'https://i.ytimg.com/vi/2/hqdefault.jpg' };
  const tree = harness.render(DynamicBackground);
  const imgs = findAll(tree, node => node.type === 'img');
  assert.ok(imgs.length >= 1, 'active track renders thumbnail ambient layer');
  harness.unmount();
});

test('ListenAgainSection displays history, favorites, and playlists as discovery cards above categories with tabs and recent order', async () => {
  const harness = createHookHarness();
  const played = [];
  const recordedPlaylists = [];
  const ambientCalls = [];
  const favorites = [{ id: 'fav-1', title: 'Liked Song', artist: 'Artist F', thumbnail: 'https://i.ytimg.com/vi/fav1/mqdefault.jpg' }];
  const playlists = [
    { id: 'pl-older', name: 'Older Mix', songs: [{ id: 's1', title: 'S1', thumbnail: 'https://i.ytimg.com/vi/s1/hqdefault.jpg' }] },
    { id: 'pl-recent', name: 'Recent Mix', songs: [{ id: 's2', title: 'S2', thumbnail: 'https://i.ytimg.com/vi/s2/hqdefault.jpg' }] },
  ];
  const history = [{ id: 'hist-1', title: 'History Track', artist: 'Artist H', thumbnail: 'https://i.ytimg.com/vi/hist1/hqdefault.jpg' }];

  const MockImage = props => createElement('img', props);
  const MockSongCarousel = ({ title, headerExtra, children }) => createElement('div', null, title, headerExtra, children);
  const { default: ListenAgainSection } = await loadModule('src/components/ListenAgainSection.js', {
    react: harness.react,
    'next/image': { default: MockImage },
    'next/link': { default: ({ children, ...props }) => createElement('a', props, children) },
    '@/components/SongCarousel': { default: MockSongCarousel },
    '@/lib/store': {
      useMusicStore: selector => selector({
        favorites,
        currentSong: null,
        startPlayback: (song, list) => played.push({ song, list }),
        setViewingSong() {},
        setAmbientThumbnail: url => ambientCalls.push(url),
      }),
      useSettingsStore: selector => selector({
        language: 'vi',
        recentPlaylistIds: ['pl-recent'],
        recordRecentPlaylist: id => recordedPlaylists.push(id),
      }),
    },
  }, {
    fetch: async url => {
      if (String(url).startsWith('/api/history')) return Response.json({ success: true, data: history });
      if (String(url).startsWith('/api/playlist')) return Response.json({ success: true, data: playlists });
      return Response.json({ success: false }, { status: 404 });
    },
  });

  harness.render(ListenAgainSection);
  harness.flushEffects();
  await settle();
  let tree = harness.render(ListenAgainSection);
  harness.flushEffects();

  const carousel = find(tree, node => node.type === MockSongCarousel);
  assert.ok(carousel, 'ListenAgainSection must use SongCarousel');
  assert.equal(carousel.props.title, 'Nghe lại');

  const text = textContent(tree);
  assert.ok(text.includes('History Track'));
  assert.ok(text.includes('Liked Song'));
  assert.ok(text.includes('Recent Mix'));

  const cards = findAll(tree, node => node.type === 'article' && String(node.props.className || '').includes('discovery-card'));
  assert.ok(cards.length >= 3, 'ListenAgain items should render as Top Thịnh Hành style discovery cards');
  assert.ok(ambientCalls.length >= 1, 'ListenAgain should seed ambient background from recent cover');

  // Recent playlist must appear before older playlist.
  assert.ok(text.indexOf('Recent Mix') < text.indexOf('Older Mix'));

  // hqdefault.jpg thumbnails get yt-thumb-fill so YouTube 4:3 black bars are cropped.
  const hqImages = findAll(tree, node => (node.type === 'img' || node.type === MockImage) && node.props.src?.includes('hqdefault.jpg'));
  assert.ok(hqImages.length >= 1);
  assert.ok(hqImages.every(img => String(img.props.className || '').includes('yt-thumb-fill')));

  // Switch to Playlist tab and trigger playback on Recent Mix.
  const playlistTab = find(carousel.props.headerExtra, node => node.type === 'button' && textContent(node) === 'Playlist');
  assert.ok(playlistTab);
  playlistTab.props.onClick();
  tree = harness.render(ListenAgainSection);
  assert.equal(textContent(tree).includes('History Track'), false);
  const playPlaylistBtn = find(tree, node => node.type === 'button' && node.props['aria-label']?.includes('Recent Mix'));
  assert.ok(playPlaylistBtn);
  playPlaylistBtn.props.onClick();
  assert.deepEqual(recordedPlaylists, ['pl-recent']);
  assert.equal(played[0]?.song?.id, 's2');

  harness.unmount();
});

test('NowPlayingPanel opens non-modally under persistent Player bar, omits duplicate controls, and crops YouTube artwork', async () => {
  const harness = createHookHarness();
  const browser = new EventTarget();
  const MockImage = props => createElement('img', props);
  const currentSong = {
    id: 'cyber',
    title: 'I Really Want to Stay at Your House',
    artist: 'Sam B Music',
    thumbnail: 'https://i.ytimg.com/vi/cyber/hqdefault.jpg',
  };
  const { default: Panel } = await loadModule('src/components/NowPlayingPanel.js', {
    react: harness.react,
    '@/lib/store': {
      useMusicStore: () => ({
        currentSong,
        nowPlayingOpen: true,
        favorites: [],
        playlist: [currentSong],
        setNowPlayingOpen() {},
        startPlayback() {},
        addFavorite() {},
        removeFavorite() {},
      }),
      useSettingsStore: selector => selector({ language: 'vi', dynamicBackground: true }),
    },
    'next-auth/react': { useSession: () => ({ data: null }) },
    'next/image': { default: MockImage },
  }, {
    window: browser,
    document: Object.assign(new EventTarget(), { hidden: false, body: { style: {} } }),
    CustomEvent,
  });

  const tree = harness.render(Panel);
  const dialogNode = find(tree, node => node.type === 'dialog');
  assert.ok(dialogNode);
  let showCalled = 0;
  let showModalCalled = 0;
  dialogNode.props.ref.current = {
    open: false,
    show() { this.open = true; showCalled++; },
    showModal() { this.open = true; showModalCalled++; },
    close() { this.open = false; },
  };
  harness.flushEffects();
  assert.equal(showCalled, 1, 'NowPlayingPanel must open non-modally so persistent bottom Player bar stays visible');
  assert.equal(showModalCalled, 0, 'NowPlayingPanel must not use top-layer showModal() that hides Player bar');

  assert.equal(find(tree, node => node.type === 'button' && node.props.className?.includes('focus-play-button')), undefined, 'NowPlayingPanel should rely on shared bottom Player bar controls');
  assert.equal(find(tree, node => node.type === 'input' && node.props.type === 'range'), undefined, 'NowPlayingPanel should not duplicate scrub or volume sliders');

  const coverImg = find(tree, node => (node.type === 'img' || node.type === MockImage) && node.props.className?.includes('focus-cover-image'));
  assert.ok(coverImg);
  assert.ok(coverImg.props.className.includes('yt-thumb-fill'), 'NowPlaying artwork must crop letterboxed YouTube bars');
  harness.unmount();
});

test('CSS and home page satisfy monochrome Graphite theme, Dynamic Background visibility, and ListenAgain above category pills', async () => {
  const [globalsCss, discoveryCss, nowPlayingCss, pageJs, homeHeaderJs, topbarJs, playerJs, songModalJs] = await Promise.all([
    readFile('src/app/globals.css', 'utf8'),
    readFile('src/components/discovery.css', 'utf8'),
    readFile('src/components/now-playing.css', 'utf8'),
    readFile('src/app/page.js', 'utf8'),
    readFile('src/components/HomeHeader.js', 'utf8'),
    readFile('src/components/Topbar.js', 'utf8'),
    readFile('src/components/Player.js', 'utf8'),
    readFile('src/components/SongModal.js', 'utf8'),
  ]);

  assert.equal(globalsCss.includes('#ec4899'), false, 'globals.css must remove AI pink/magenta colors');
  assert.equal(globalsCss.includes('#8b5cf6'), false, 'globals.css must remove AI purple gradients');
  assert.equal(discoveryCss.includes('#ec4899'), false, 'discovery.css must remove AI pink accent');
  assert.ok(globalsCss.includes('.yt-thumb-fill'), 'globals.css must define .yt-thumb-fill for YouTube full-bleed thumbnails');
  assert.ok(globalsCss.includes('--player-bg: #09090b;'), 'globals.css dark player bar must be opaque to avoid bleed-through');
  assert.ok(globalsCss.includes('margin: 0 auto 2rem;'), 'category row must keep comfortable spacing above Top Thịnh Hành');
  assert.ok(globalsCss.includes('.sidebar-nav-label {\r\n  display: none;') || globalsCss.includes('.sidebar-nav-label {\n  display: none;'), 'collapsed sidebar must hide text labels');
  assert.equal(globalsCss.includes('rgba(15, 15, 16, 0.84)'), false, 'Dynamic Background scrim must not crush cover color to black');
  assert.ok(nowPlayingCss.includes('z-index: 72;'), 'NowPlaying overlay must layer below persistent Player bar (z-index 75)');
  assert.ok(nowPlayingCss.includes('filter: blur(1.2px)'), 'inactive synced lyrics should soften with depth blur');
  assert.ok(nowPlayingCss.includes('.focus-lyric-line--active { color: #ffffff; filter: blur(0); }'), 'active synced lyric line must stay crisp');
  assert.equal(topbarJs.includes('type="search"'), false, 'Topbar search input must avoid native Chromium duplicate clear button');
  assert.equal(playerJs.includes('player-title-marquee'), false, 'Player bar must use clean single-line truncation instead of duplicate marquee copies');
  assert.ok(playerJs.indexOf('player-center-track') < playerJs.indexOf('player-controls-left'), 'Player bar must place track info on the left and playback controls in the center');
  assert.ok(songModalJs.includes('whitespace-nowrap'), 'SongModal primary play CTA must stay single-line');

  const childrenPos = homeHeaderJs.indexOf('{!currentSearch && children}');
  const scrollerPos = homeHeaderJs.indexOf('<CategoryScroller');
  assert.ok(childrenPos > 0 && scrollerPos > childrenPos, 'HomeHeader must place ListenAgain children above CategoryScroller');

  const listenPos = pageJs.indexOf('ListenAgainSection');
  const rankPos = pageJs.indexOf('LoadedRanking');
  assert.ok(listenPos > 0 && rankPos > listenPos, 'Home page must render ListenAgainSection above RankingSection');
});

test('safeBackgroundImageUrl allows https, IndexedDB wallpaper sentinel, and raster data URLs while rejecting unsafe schemes', async () => {
  const { safeBackgroundImageUrl } = await loadModule('src/lib/url-policy.js');
  assert.equal(safeBackgroundImageUrl('https://images.example.com/wall.jpg'), 'https://images.example.com/wall.jpg');
  assert.equal(safeBackgroundImageUrl('idb:custom-wallpaper?v=1796227000'), 'idb:custom-wallpaper?v=1796227000');
  assert.equal(safeBackgroundImageUrl('idb:other-key'), null);
  const tinyJpg = 'data:image/jpeg;base64,/9j/4AAQSkZJRg==';
  assert.equal(safeBackgroundImageUrl(tinyJpg), tinyJpg);
  assert.equal(safeBackgroundImageUrl('http://insecure.example.com/wall.jpg'), null);
  assert.equal(safeBackgroundImageUrl('javascript:alert(1)'), null);
  assert.equal(safeBackgroundImageUrl('data:image/svg+xml;base64,PHN2Zz48L3N2Zz4='), null);
  assert.equal(safeBackgroundImageUrl(`data:image/png;base64,${'A'.repeat(1_600_000)}`), null);
});

test('computeWallpaperDimensions preserves original 4K images and keeps 10240x2880 ultrawide sharp at 4K vertical height', async () => {
  const { computeWallpaperDimensions } = await loadModule('src/lib/wallpaper-storage.js');

  // 4K 16:9 stays completely untouched (zero lossy re-encode).
  assert.deepEqual({ ...computeWallpaperDimensions(3840, 2160) }, { width: 3840, height: 2160, needsResize: false });
  // 1080p stays untouched.
  assert.deepEqual({ ...computeWallpaperDimensions(1920, 1080) }, { width: 1920, height: 1080, needsResize: false });
  // 10240x2880 dual-5K panorama keeps 4K height (2160px) and GPU-safe width (7680px), NOT crushed 1600x450!
  assert.deepEqual({ ...computeWallpaperDimensions(10240, 2880) }, { width: 7680, height: 2160, needsResize: true });
  // 8K 16:9 scales smoothly to crisp 4K (3840x2160).
  assert.deepEqual({ ...computeWallpaperDimensions(7680, 4320) }, { width: 3840, height: 2160, needsResize: true });
});

test('DynamicBackground renders custom background image mode with blur=0 crisp filter:none and blur>0 soft filter', async () => {
  const harness = createHookHarness();
  let settings = {
    dynamicBackground: true,
    backgroundMode: 'custom',
    customBackgroundImage: 'https://images.example.com/sky.jpg',
    customBackgroundBlur: 0,
    customBackgroundDim: 55,
  };

  const { default: DynamicBackground } = await loadModule('src/components/DynamicBackground.js', {
    react: harness.react,
    '@/lib/store': {
      useMusicStore: selector => selector({ currentSong: null, ambientThumbnail: null }),
      useSettingsStore: selector => selector(settings),
    },
  }, {
    window: new EventTarget(),
    document: Object.assign(new EventTarget(), { hidden: false }),
    CustomEvent,
  });

  let tree = harness.render(DynamicBackground);
  assert.equal(tree?.props['data-mode'], 'custom');
  let img = find(tree, node => node.type === 'img');
  assert.equal(img?.props.src, 'https://images.example.com/sky.jpg');
  assert.equal(img?.props.style?.filter, 'none', 'blur=0 must disable CSS filter pass for pixel-sharp rendering');

  settings = { ...settings, customBackgroundBlur: 24 };
  tree = harness.render(DynamicBackground);
  img = find(tree, node => node.type === 'img');
  assert.ok(String(img?.props.style?.filter || '').includes('blur(24px)'));

  settings = { ...settings, backgroundMode: 'off', dynamicBackground: false };
  assert.equal(harness.render(DynamicBackground), null);
  harness.unmount();
});

test('Topbar removes history button, restores search suggestions, and SettingsPageView applies custom wallpaper URL', async () => {
  const [topbarJs, settingsPanelJs] = await Promise.all([
    readFile('src/components/Topbar.js', 'utf8'),
    readFile('src/components/SettingsPanel.js', 'utf8'),
  ]);
  assert.equal(topbarJs.includes('href="/history"'), false, 'Topbar must remove redundant history icon button');
  assert.ok(topbarJs.includes('useSearchSuggestions'), 'Topbar must wire useSearchSuggestions');
  assert.ok(topbarJs.includes('SearchSuggestionList'), 'Topbar must render SearchSuggestionList dropdown');
  assert.ok(settingsPanelJs.includes('href="/settings"'), 'Settings trigger must link to dedicated /settings page');

  const harness = createHookHarness();
  const applied = [];
  let cleared = 0;
  const storeState = {
    theme: 'dark',
    language: 'vi',
    volume: 80,
    playbackRate: 1,
    crossfade: false,
    dynamicBackground: true,
    backgroundMode: 'dynamic',
    customBackgroundImage: '',
    customBackgroundBlur: 18,
    customBackgroundDim: 48,
    searchHistory: ['cyberpunk'],
    setTheme() {},
    setLanguage() {},
    setVolume() {},
    setPlaybackRate() {},
    setCrossfade() {},
    setDynamicBackground() {},
    setBackgroundMode() {},
    setCustomBackgroundImage: url => { applied.push(url); storeState.customBackgroundImage = url; storeState.backgroundMode = 'custom'; },
    clearCustomBackgroundImage: () => { cleared++; storeState.customBackgroundImage = ''; storeState.backgroundMode = 'dynamic'; },
    setCustomBackgroundBlur() {},
    setCustomBackgroundDim() {},
    clearSearchHistory() {},
  };

  const { default: SettingsPageView } = await loadModule('src/components/SettingsPageView.js', {
    react: harness.react,
    'next/link': { default: ({ children, ...props }) => createElement('a', props, children) },
    'next-auth/react': { useSession: () => ({ data: null }) },
    '@/lib/store': { useSettingsStore: () => storeState },
  });

  let tree = harness.render(SettingsPageView);
  assert.ok(textContent(tree).includes('Cài đặt'));
  assert.ok(textContent(tree).includes('Ảnh nền tùy chỉnh'));

  // Reject unsafe URL with inline error.
  const urlInput = find(tree, node => node.type === 'input' && node.props.inputMode === 'url');
  assert.ok(urlInput);
  urlInput.props.onChange({ target: { value: 'javascript:alert(1)' } });
  tree = harness.render(SettingsPageView);
  const urlForm = find(tree, node => node.type === 'form');
  urlForm.props.onSubmit({ preventDefault() {} });
  tree = harness.render(SettingsPageView);
  assert.equal(applied.length, 0);
  assert.ok(find(tree, node => node.props?.role === 'alert'));

  // Apply valid HTTPS wallpaper URL and then clear it.
  find(tree, node => node.type === 'input' && node.props.inputMode === 'url').props.onChange({
    target: { value: 'https://images.example.com/bg.webp' },
  });
  tree = harness.render(SettingsPageView);
  find(tree, node => node.type === 'form').props.onSubmit({ preventDefault() {} });
  tree = harness.render(SettingsPageView);
  assert.deepEqual(applied, ['https://images.example.com/bg.webp']);

  const removeBtn = find(tree, node => node.type === 'button' && textContent(node).includes('Xóa ảnh nền'));
  assert.ok(removeBtn);
  removeBtn.props.onClick();
  assert.equal(cleared, 1);
  harness.unmount();
});

test('highResYouTubeCandidates upgrades 11-char YouTube covers with graceful fallback in NowPlayingPanel', async () => {
  const { highResYouTubeCandidates } = await loadModule('src/lib/artwork.js');
  assert.deepEqual(
    [...highResYouTubeCandidates('https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg')],
    [
      'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg',
      'https://i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg',
      'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
    ]
  );
  assert.deepEqual(
    [...highResYouTubeCandidates('https://i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg')],
    [
      'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg',
      'https://i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg',
    ]
  );
  assert.deepEqual(
    [...highResYouTubeCandidates('https://i1.sndcdn.com/artworks-123-t500x500.jpg')],
    ['https://i1.sndcdn.com/artworks-123-t500x500.jpg']
  );

  const harness = createHookHarness();
  const browser = new EventTarget();
  const MockImage = props => createElement('img', props);
  const currentSong = {
    id: 'dQw4w9WgXcQ',
    title: 'Sharp Cover Track',
    artist: 'Artist',
    thumbnail: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
  };
  const { default: Panel } = await loadModule('src/components/NowPlayingPanel.js', {
    react: harness.react,
    '@/lib/store': {
      useMusicStore: () => ({
        currentSong,
        nowPlayingOpen: true,
        favorites: [],
        playlist: [currentSong],
        setNowPlayingOpen() {},
        startPlayback() {},
        addFavorite() {},
        removeFavorite() {},
      }),
      useSettingsStore: selector => selector({ language: 'vi', dynamicBackground: true }),
    },
    'next-auth/react': { useSession: () => ({ data: null }) },
    'next/image': { default: MockImage },
  }, {
    window: browser,
    document: Object.assign(new EventTarget(), { hidden: false, body: { style: {} } }),
    CustomEvent,
  });

  let tree = harness.render(Panel);
  let coverImg = find(tree, node => (node.type === 'img' || node.type === MockImage) && node.props.className?.includes('focus-cover-image'));
  assert.equal(coverImg.props.src, 'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg');
  assert.equal(coverImg.props.className.includes('yt-thumb-fill'), false, '16:9 maxresdefault should not apply 4:3 letterbox zoom');

  // Simulate YouTube 120x90 stub load -> falls back to sddefault with letterbox crop.
  coverImg.props.onLoad({ currentTarget: { naturalWidth: 120 } });
  tree = harness.render(Panel);
  coverImg = find(tree, node => (node.type === 'img' || node.type === MockImage) && node.props.className?.includes('focus-cover-image'));
  assert.equal(coverImg.props.src, 'https://i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg');
  assert.equal(coverImg.props.className.includes('yt-thumb-fill'), true);

  // Simulate error on sddefault -> falls back to original hqdefault.
  coverImg.props.onError();
  tree = harness.render(Panel);
  coverImg = find(tree, node => (node.type === 'img' || node.type === MockImage) && node.props.className?.includes('focus-cover-image'));
  assert.equal(coverImg.props.src, 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg');
  harness.unmount();
});

test('YouTube API requests snippet thumbnails, NowPlaying reading pane has frosted box & wider artwork, and synced lyrics poll tightly', async () => {
  const [youtubeJs, nowPlayingCss, playerJs, lyricsPanelJs] = await Promise.all([
    readFile('src/lib/youtube.js', 'utf8'),
    readFile('src/components/now-playing.css', 'utf8'),
    readFile('src/components/Player.js', 'utf8'),
    readFile('src/components/LyricsPanel.js', 'utf8'),
  ]);

  assert.ok(youtubeJs.includes('part=snippet,statistics,contentDetails'), 'youtube.js must request snippet thumbnails at 0 extra quota');
  assert.ok(youtubeJs.includes('thumbs?.maxres?.url'), 'youtube.js must prefer maxres YouTube cover thumbnails');
  assert.ok(nowPlayingCss.includes('minmax(300px,430px)'), 'NowPlaying stage must widen cover artwork frame');
  const readingRule = nowPlayingCss.match(/\.focus-player-reading\s*\{[^}]*\}/)?.[0] || '';
  const tabsRule = nowPlayingCss.match(/\.focus-player-tabs\s*\{[^}]*\}/)?.[0] || '';
  assert.equal(readingRule.includes('backdrop-filter'), false, 'NowPlaying lyrics area must stay open without an outer box');
  assert.ok(tabsRule.includes('backdrop-filter: blur(18px)'), 'NowPlaying 3-tab rail (Lyrics / Up next / Details) must have its own frosted box');
  assert.ok(playerJs.includes('setInterval(syncTime, 150)'), 'Player must poll YouTube playback time at <= 200ms so lyrics stay synced');
  assert.ok(lyricsPanelJs.includes('LYRIC_SYNC_LEAD_SECONDS'), 'LyricsPanel must compensate slight smooth-scroll/render latency');
  assert.ok(nowPlayingCss.includes('@keyframes focus-sheet-in') && nowPlayingCss.includes('@keyframes focus-sheet-out'), 'NowPlayingPanel must animate both opening and closing sheets symmetrically');
});

test('NowPlayingPanel animates out with data-state="closing" before unmounting and cancels exit if reopened mid-flight', async () => {
  const harness = createHookHarness();
  const browser = new EventTarget();
  const timers = [];
  let storeState = {
    currentSong: { id: 'dQw4w9WgXcQ', title: 'Exit Slide Track', artist: 'Artist', thumbnail: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg' },
    nowPlayingOpen: true,
    favorites: [],
    playlist: [],
    setNowPlayingOpen(val) { storeState.nowPlayingOpen = val; },
    startPlayback() {},
    addFavorite() {},
    removeFavorite() {},
  };
  const doc = Object.assign(new EventTarget(), { hidden: false, body: { style: { overflow: 'auto' } }, activeElement: null });
  const { default: Panel } = await loadModule('src/components/NowPlayingPanel.js', {
    react: harness.react,
    '@/lib/store': {
      useMusicStore: () => storeState,
      useSettingsStore: selector => selector({ language: 'vi', dynamicBackground: true }),
    },
    'next-auth/react': { useSession: () => ({ data: null }) },
    'next/image': { default: props => createElement('img', props) },
  }, {
    window: Object.assign(browser, { matchMedia: () => ({ matches: false }) }),
    document: doc,
    CustomEvent,
    setTimeout: (fn, ms) => { const entry = { fn, ms, cleared: false }; timers.push(entry); return entry; },
    clearTimeout: entry => { if (entry) entry.cleared = true; },
  });

  let tree = harness.render(Panel);
  const dialogNode = find(tree, node => node.type === 'dialog');
  assert.equal(dialogNode.props['data-state'], 'open');
  const element = { open: false, show() { this.open = true; }, close() { this.open = false; } };
  dialogNode.props.ref.current = element;
  harness.flushEffects();
  assert.equal(element.open, true);
  assert.equal(doc.body.style.overflow, 'hidden');

  // Closing (even while also clearing currentSong like clicking X) keeps the sheet mounted in closing state.
  storeState = { ...storeState, nowPlayingOpen: false, currentSong: null };
  tree = harness.render(Panel);
  harness.flushEffects();
  const closingDialog = find(tree, node => node.type === 'dialog');
  assert.ok(closingDialog, 'NowPlayingPanel must remain mounted during slide-down exit animation');
  assert.equal(closingDialog.props['data-state'], 'closing');
  assert.equal(element.open, true, 'dialog must remain open until exit animation finishes');
  assert.equal(doc.body.style.overflow, 'auto', 'body scroll should unlock immediately when closing starts');

  // Completing the exit timer closes and unmounts cleanly.
  const exitTimer = timers.find(t => !t.cleared && t.ms >= 300);
  assert.ok(exitTimer, 'closing state must schedule an exit timer');
  exitTimer.fn();
  tree = harness.render(Panel);
  harness.flushEffects();
  assert.equal(tree, null);
  assert.equal(element.open, false);

  // Re-open, begin closing, then re-open mid-flight cancels the exit timer.
  storeState = {
    ...storeState,
    currentSong: { id: 'dQw4w9WgXcQ', title: 'Exit Slide Track', artist: 'Artist', thumbnail: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg' },
    nowPlayingOpen: true,
  };
  tree = harness.render(Panel);
  find(tree, node => node.type === 'dialog').props.ref.current = element;
  harness.flushEffects();
  storeState = { ...storeState, nowPlayingOpen: false };
  harness.render(Panel);
  harness.flushEffects();
  const midFlightTimer = timers.at(-1);
  assert.equal(midFlightTimer.cleared, false);
  storeState = { ...storeState, nowPlayingOpen: true };
  tree = harness.render(Panel);
  harness.flushEffects();
  assert.equal(midFlightTimer.cleared, true, 'reopening mid-exit must cancel the pending close timer');
  assert.equal(find(tree, node => node.type === 'dialog').props['data-state'], 'open');
  harness.unmount();
});

test('AutoHideScrollbar hides native gutter and computes overlay thumb metrics accurately', async () => {
  const [{ computeScrollbarMetrics }, globalsCss, shellJs] = await Promise.all([
    loadModule('src/components/AutoHideScrollbar.js'),
    readFile('src/app/globals.css', 'utf8'),
    readFile('src/components/PersistentShell.js', 'utf8'),
  ]);

  assert.equal(computeScrollbarMetrics(0, 800, 900, 700).scrollable, false);
  const top = computeScrollbarMetrics(0, 2400, 800, 600);
  assert.equal(top.scrollable, true);
  assert.equal(top.thumbHeight, 200);
  assert.equal(top.thumbOffset, 0);

  const bottom = computeScrollbarMetrics(1600, 2400, 800, 600);
  assert.equal(bottom.thumbOffset, 400);

  // Very long page still respects minimum 36px thumb height.
  const tiny = computeScrollbarMetrics(5000, 50000, 800, 600);
  assert.equal(tiny.thumbHeight, 36);

  assert.ok(globalsCss.includes('html::-webkit-scrollbar') && globalsCss.includes('.page-overlay-scrollbar'), 'globals.css must hide native scrollbar gutter and style floating overlay scrollbar');
  assert.ok(shellJs.includes('<AutoHideScrollbar />'), 'PersistentShell must mount AutoHideScrollbar globally');
});
