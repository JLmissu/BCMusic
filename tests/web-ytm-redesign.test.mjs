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

test('DynamicBackground hides when disabled or idle and renders ambient cover when active', async () => {
  const harness = createHookHarness();
  let settings = { dynamicBackground: false };
  let song = { id: '1', thumbnail: 'https://i.ytimg.com/vi/1/hqdefault.jpg' };

  const { default: DynamicBackground } = await loadModule('src/components/DynamicBackground.js', {
    react: harness.react,
    '@/lib/store': {
      useMusicStore: selector => selector({ currentSong: song }),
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
  assert.equal(harness.render(DynamicBackground), null, 'idle player renders neutral Graphite background only');

  song = { id: '2', thumbnail: 'https://i.ytimg.com/vi/2/hqdefault.jpg' };
  const tree = harness.render(DynamicBackground);
  const imgs = findAll(tree, node => node.type === 'img');
  assert.ok(imgs.length >= 1, 'active track renders thumbnail ambient layer');
  harness.unmount();
});

test('ListenAgainSection displays history, favorites, and playlists above ranking with tabs and recent playlist order', async () => {
  const harness = createHookHarness();
  const played = [];
  const recordedPlaylists = [];
  const favorites = [{ id: 'fav-1', title: 'Liked Song', artist: 'Artist F', thumbnail: 'https://i.ytimg.com/vi/fav1/mqdefault.jpg' }];
  const playlists = [
    { id: 'pl-older', name: 'Older Mix', songs: [{ id: 's1', title: 'S1', thumbnail: 'https://i.ytimg.com/vi/s1/hqdefault.jpg' }] },
    { id: 'pl-recent', name: 'Recent Mix', songs: [{ id: 's2', title: 'S2', thumbnail: 'https://i.ytimg.com/vi/s2/hqdefault.jpg' }] },
  ];
  const history = [{ id: 'hist-1', title: 'History Track', artist: 'Artist H', thumbnail: 'https://i.ytimg.com/vi/hist1/hqdefault.jpg' }];

  const MockImage = props => createElement('img', props);
  const { default: ListenAgainSection } = await loadModule('src/components/ListenAgainSection.js', {
    react: harness.react,
    'next/image': { default: MockImage },
    'next/link': { default: ({ children, ...props }) => createElement('a', props, children) },
    '@/lib/store': {
      useMusicStore: selector => selector({
        favorites,
        currentSong: null,
        startPlayback: (song, list) => played.push({ song, list }),
        setViewingSong() {},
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

  const text = textContent(tree);
  assert.ok(text.includes('Nghe lại'));
  assert.ok(text.includes('History Track'));
  assert.ok(text.includes('Liked Song'));
  assert.ok(text.includes('Recent Mix'));

  // Recent playlist must appear before older playlist.
  assert.ok(text.indexOf('Recent Mix') < text.indexOf('Older Mix'));

  // hqdefault.jpg thumbnails get yt-thumb-fill so YouTube 4:3 black bars are cropped.
  const hqImages = findAll(tree, node => (node.type === 'img' || node.type === MockImage) && node.props.src?.includes('hqdefault.jpg'));
  assert.ok(hqImages.length >= 1);
  assert.ok(hqImages.every(img => String(img.props.className || '').includes('yt-thumb-fill')));

  // Switch to Playlist tab and trigger playback on Recent Mix.
  const playlistTab = find(tree, node => node.type === 'button' && textContent(node) === 'Playlist');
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

test('NowPlayingPanel unifies Shuffle/Previous/Play/Next/Repeat controls with Player and applies full-bleed yt-thumb-fill', async () => {
  const harness = createHookHarness();
  const browser = new EventTarget();
  let shuffled = 0;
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
        repeatMode: 'off',
        shuffle: false,
        toggleShuffle: () => { shuffled++; },
        setNowPlayingOpen() {},
        startPlayback() {},
        addFavorite() {},
        removeFavorite() {},
        cycleRepeatMode() {},
      }),
      useSettingsStore: selector => selector({ language: 'vi', volume: 80, dynamicBackground: true }),
    },
    'next-auth/react': { useSession: () => ({ data: null }) },
    'next/image': { default: MockImage },
  }, {
    window: browser,
    document: Object.assign(new EventTarget(), { hidden: false, body: { style: {} } }),
    CustomEvent,
  });

  const tree = harness.render(Panel);
  const shuffleBtn = find(tree, node => node.type === 'button' && node.props['aria-label'] === 'Phát ngẫu nhiên');
  assert.ok(shuffleBtn, 'NowPlayingPanel must expose Shuffle matching home Player bar');
  shuffleBtn.props.onClick();
  assert.equal(shuffled, 1);

  const playBtn = find(tree, node => node.type === 'button' && node.props.className?.includes('focus-play-button'));
  assert.ok(playBtn, 'NowPlayingPanel must keep white circular play button');

  const coverImg = find(tree, node => (node.type === 'img' || node.type === MockImage) && node.props.className?.includes('focus-cover-image'));
  assert.ok(coverImg);
  assert.ok(coverImg.props.className.includes('yt-thumb-fill'), 'NowPlaying artwork must crop letterboxed YouTube bars');
  harness.unmount();
});

test('CSS and home page satisfy monochrome Graphite theme and ListenAgain placement without AI purple gradients', async () => {
  const [globalsCss, discoveryCss, pageJs, topbarJs, playerJs, songModalJs] = await Promise.all([
    readFile('src/app/globals.css', 'utf8'),
    readFile('src/components/discovery.css', 'utf8'),
    readFile('src/app/page.js', 'utf8'),
    readFile('src/components/Topbar.js', 'utf8'),
    readFile('src/components/Player.js', 'utf8'),
    readFile('src/components/SongModal.js', 'utf8'),
  ]);

  assert.equal(globalsCss.includes('#ec4899'), false, 'globals.css must remove AI pink/magenta colors');
  assert.equal(globalsCss.includes('#8b5cf6'), false, 'globals.css must remove AI purple gradients');
  assert.equal(discoveryCss.includes('#ec4899'), false, 'discovery.css must remove AI pink accent');
  assert.ok(globalsCss.includes('.yt-thumb-fill'), 'globals.css must define .yt-thumb-fill for YouTube full-bleed thumbnails');
  assert.ok(globalsCss.includes('--player-bg: #09090b;'), 'globals.css dark player bar must be opaque to avoid bleed-through');
  assert.equal(topbarJs.includes('type="search"'), false, 'Topbar search input must avoid native Chromium duplicate clear button');
  assert.equal(playerJs.includes('player-title-marquee'), false, 'Player bar must use clean single-line truncation instead of duplicate marquee copies');
  assert.ok(songModalJs.includes('whitespace-nowrap'), 'SongModal primary play CTA must stay single-line');

  const listenPos = pageJs.indexOf('ListenAgainSection');
  const rankPos = pageJs.indexOf('LoadedRanking');
  assert.ok(listenPos > 0 && rankPos > listenPos, 'Home page must render ListenAgainSection above RankingSection');
});
