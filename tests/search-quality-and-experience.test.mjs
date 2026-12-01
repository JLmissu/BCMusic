import assert from 'node:assert/strict';
import test from 'node:test';
import { loadModule } from './helpers.mjs';
import { createHookHarness, deferredFetch, find, findAll, settle, textContent } from './ui-harness.mjs';

const youtubeMocks = {
  '@/lib/mongodb': { default: async () => {} },
  '@/models/SongCache': {
    default: {
      findOne: () => ({ lean: async () => null }),
      findOneAndUpdate: async () => {},
    },
  },
};

function handleShortsRedirect(url) {
  if (url.hostname === 'www.youtube.com') {
    const id = url.pathname.split('/').pop();
    return new Response(null, { status: 303, headers: { location: `https://www.youtube.com/watch?v=${id}` } });
  }
  return new Response(null, { status: 404 });
}

async function uiStores(language = 'vi') {
  const loaded = await loadModule('src/lib/store.js', {
    'zustand/middleware': { persist: initializer => initializer },
  });
  const bind = bound => Object.assign(selector => (selector ? selector(bound.getState()) : bound.getState()), {
    getState: bound.getState,
    setState: bound.setState,
  });
  loaded.useSettingsStore.setState({ language, searchHistory: [] });
  return {
    musicState: loaded.useMusicStore,
    hooks: {
      useMusicStore: bind(loaded.useMusicStore),
      useSettingsStore: bind(loaded.useSettingsStore),
      useUserStore: bind(loaded.useUserStore),
    },
  };
}

test('normalizeSearchTrack extracts artist and clean title across reup, reversed, pipe, K-Pop, Topic/VEVO, feat., and HTML entity inputs', async () => {
  const { normalizeSearchTrack } = await loadModule('src/lib/track-metadata.js');

  const reup = normalizeSearchTrack({
    id: 'YT000000001',
    title: 'Sơn Tùng M-TP - Lạc Trôi (Official Music Video) #shorts',
    artist: 'Nhạc Chill 24h',
  });
  assert.equal(reup.title, 'Lạc Trôi');
  assert.equal(reup.artist, 'Sơn Tùng M-TP');
  assert.equal(reup.rawTitle, 'Sơn Tùng M-TP - Lạc Trôi (Official Music Video) #shorts');
  assert.equal(reup.channelTitle, 'Nhạc Chill 24h');

  const reversed = normalizeSearchTrack({
    id: 'YT000000002',
    title: 'Nàng Thơ - Hoàng Dũng | Official MV',
    artist: 'Hoàng Dũng Official',
  });
  assert.equal(reversed.title, 'Nàng Thơ');
  assert.equal(reversed.artist, 'Hoàng Dũng');

  const piped = normalizeSearchTrack({
    id: 'YT000000003',
    title: 'Nơi Này Có Anh | Sơn Tùng M-TP | Official MV',
    artist: 'Sơn Tùng M-TP Official',
  });
  assert.equal(piped.title, 'Nơi Này Có Anh');
  assert.equal(piped.artist, 'Sơn Tùng M-TP');

  const kpop = normalizeSearchTrack({
    id: 'YT000000004',
    title: "BTS (방탄소년단) 'Dynamite' Official MV",
    artist: 'HYBE LABELS',
  });
  assert.equal(kpop.title, 'Dynamite');
  assert.equal(kpop.artist, 'BTS (방탄소년단)');

  const topic = normalizeSearchTrack({
    id: 'YT000000005',
    title: 'Chờ Đợi Có Đáng Sợ (feat. Quang Đăng Trần)',
    artist: 'Andiez - Topic',
  });
  assert.equal(topic.title, 'Chờ Đợi Có Đáng Sợ');
  assert.equal(topic.artist, 'Andiez, Quang Đăng Trần');

  const vevo = normalizeSearchTrack({
    id: 'YT000000006',
    title: 'A &amp; B &#39;Acoustic&#39; [Official Audio]',
    artist: 'TaylorSwiftVEVO &amp; Friends',
  });
  assert.equal(vevo.title, "A & B 'Acoustic'");
  assert.equal(vevo.artist, 'TaylorSwift & Friends');
});

test('normalizeSearchTrack never strips musical variant tags or returns empty title/artist', async () => {
  const { normalizeSearchTrack } = await loadModule('src/lib/track-metadata.js');

  const remix = normalizeSearchTrack({
    id: 'YT000000007',
    title: 'Cắt Đôi Nỗi Sầu (Lofi Remix) [Official Audio]',
    artist: 'Tăng Duy Tân - Topic',
  });
  assert.equal(remix.title, 'Cắt Đôi Nỗi Sầu (Lofi Remix)');
  assert.equal(remix.artist, 'Tăng Duy Tân');

  const karaoke = normalizeSearchTrack({
    id: 'YT000000008',
    title: 'Nàng Thơ (Karaoke)',
    artist: 'Hoàng Dũng',
  });
  assert.equal(karaoke.title, 'Nàng Thơ (Karaoke)');

  const minimal = normalizeSearchTrack({
    id: 'YT000000009',
    title: '[Official MV]',
    artist: 'Official',
  });
  assert.ok(minimal.title.length > 0);
  assert.ok(minimal.artist.length > 0);
});

test('matchesSearchFilter filters official, remix, and instrumental variants accurately', async () => {
  const { matchesSearchFilter } = await loadModule('src/lib/track-metadata.js');

  const official = { title: 'Nàng Thơ', rawTitle: 'Nàng Thơ - Hoàng Dũng (Official MV)', artist: 'Hoàng Dũng' };
  const karaoke = { title: 'Nàng Thơ (Karaoke)', rawTitle: 'Nàng Thơ (Karaoke Beat Chuẩn)', artist: 'Karaoke Channel' };
  const remix = { title: 'Nàng Thơ (Lofi Remix)', rawTitle: 'Nàng Thơ (Lofi Remix)', artist: 'Lofi Chill' };
  const piano = { title: 'Nàng Thơ (Piano Instrumental)', rawTitle: 'Nàng Thơ (Piano Instrumental)', artist: 'Piano Cover' };

  assert.equal(matchesSearchFilter(karaoke, 'all'), true);
  assert.equal(matchesSearchFilter(official, 'official'), true);
  assert.equal(matchesSearchFilter(karaoke, 'official'), false);
  assert.equal(matchesSearchFilter(remix, 'official'), false);
  assert.equal(matchesSearchFilter(remix, 'remix'), true);
  assert.equal(matchesSearchFilter(official, 'remix'), false);
  assert.equal(matchesSearchFilter(piano, 'instrumental'), true);
  assert.equal(matchesSearchFilter(official, 'instrumental'), false);
});

test('rankSearchSongs boosts official exact matches, demotes unrequested noise variants, respects explicit variant queries, and honors viewCount ordering', async () => {
  const { rankSearchSongs } = await loadModule('src/lib/track-metadata.js');

  const candidates = [
    {
      id: 'KAR00000001',
      title: 'Nàng Thơ (Karaoke)',
      rawTitle: 'Nàng Thơ (Karaoke) - Hoàng Dũng',
      artist: 'Hoàng Dũng',
      channelTitle: 'Karaoke Pro',
      viewCount: '9000000',
      publishedAt: '2025-01-01T00:00:00Z',
    },
    {
      id: 'COV00000001',
      title: 'Nàng Thơ (Cover)',
      rawTitle: 'Nàng Thơ (Cover Acoustic)',
      artist: 'Random Singer',
      channelTitle: 'Random Singer',
      viewCount: '500000',
      publishedAt: '2026-01-01T00:00:00Z',
    },
    {
      id: 'OFF00000001',
      title: 'Nàng Thơ',
      rawTitle: 'Nàng Thơ - Hoàng Dũng (Official MV)',
      artist: 'Hoàng Dũng',
      channelTitle: 'Hoàng Dũng Official',
      viewCount: '1200000',
      publishedAt: '2020-08-01T00:00:00Z',
    },
  ];

  const defaultRanked = rankSearchSongs(candidates, 'Nàng Thơ Hoàng Dũng');
  assert.equal(defaultRanked[0].id, 'OFF00000001');
  assert.equal(defaultRanked.at(-1).id, 'KAR00000001');

  const karaokeQuery = rankSearchSongs(candidates, 'Nàng Thơ karaoke');
  assert.equal(karaokeQuery[0].id, 'KAR00000001');

  const byViews = rankSearchSongs(candidates, 'Nàng Thơ', { order: 'viewCount' });
  assert.deepEqual(byViews.map(item => item.id), ['KAR00000001', 'OFF00000001', 'COV00000001']);
});

test('getYouTubeSongs normalizes title/artist, preserves rawTitle/channelTitle, and ranks official track above karaoke within Tier 1', async () => {
  const { getYouTubeSongs } = await loadModule('src/lib/youtube.js', youtubeMocks, {
    process: { env: { YOUTUBE_API_KEY: 'test-api-key' } },
    fetch: async (input) => {
      const url = new URL(input);
      if (url.pathname.endsWith('/search')) {
        return Response.json({
          items: [
            {
              id: { videoId: 'KARAOKE0001' },
              snippet: {
                title: 'Nàng Thơ (Karaoke) - Hoàng Dũng',
                channelTitle: 'Karaoke Beat',
                publishedAt: '2024-01-01T00:00:00Z',
              },
            },
            {
              id: { videoId: 'OFFICIAL001' },
              snippet: {
                title: 'Hoàng Dũng - Nàng Thơ (Official MV)',
                channelTitle: 'Nhạc Chill 24h',
                publishedAt: '2024-02-01T00:00:00Z',
              },
            },
          ],
        });
      }
      if (url.pathname.endsWith('/videos')) {
        const ids = (url.searchParams.get('id') || '').split(',').filter(Boolean);
        return Response.json({
          items: ids.map(id => ({ id, statistics: { viewCount: '5000' }, contentDetails: { duration: 'PT4M15S' } })),
        });
      }
      return handleShortsRedirect(url);
    },
  });

  const result = await getYouTubeSongs('Nàng Thơ Hoàng Dũng', '', 'relevance', 5);
  assert.equal(result.items.length, 2);
  assert.equal(result.items[0].id, 'OFFICIAL001');
  assert.equal(result.items[0].title, 'Nàng Thơ');
  assert.equal(result.items[0].artist, 'Hoàng Dũng');
  assert.equal(result.items[0].rawTitle, 'Hoàng Dũng - Nàng Thơ (Official MV)');
  assert.equal(result.items[0].channelTitle, 'Nhạc Chill 24h');
});

test('getYouTubeSongs never leaks BLACKLIST_REGEX videos through safety fallback when all results are blacklisted', async () => {
  const { getYouTubeSongs } = await loadModule('src/lib/youtube.js', youtubeMocks, {
    process: { env: { YOUTUBE_API_KEY: 'test-api-key' } },
    fetch: async (input) => {
      const url = new URL(input);
      if (url.pathname.endsWith('/search')) {
        const cat = url.searchParams.get('videoCategoryId');
        if (cat === '10') {
          return Response.json({
            items: [
              { id: { videoId: 'BLACKLIST01' }, snippet: { title: 'Nàng Thơ Reaction Video', channelTitle: 'Streamer' } },
              { id: { videoId: 'BLACKLIST02' }, snippet: { title: 'Nàng Thơ Official Trailer', channelTitle: 'Cinema' } },
              { id: { videoId: 'BLACKLIST03' }, snippet: { title: 'Nàng Thơ Podcast Show', channelTitle: 'Radio' } },
            ],
          });
        }
        return Response.json({ items: [] });
      }
      if (url.pathname.endsWith('/videos')) {
        const ids = (url.searchParams.get('id') || '').split(',').filter(Boolean);
        return Response.json({
          items: ids.map(id => ({ id, statistics: { viewCount: '100' }, contentDetails: { duration: 'PT5M0S' } })),
        });
      }
      return handleShortsRedirect(url);
    },
  });

  const result = await getYouTubeSongs('Nàng Thơ', '', 'relevance', 5);
  assert.equal(result.items.length, 0);
});

test('GET /api/search validates filter parameter whitelist and forwards order and filter to getYouTubeSongs', async () => {
  const calls = [];
  const { GET } = await loadModule('src/app/api/search/route.js', {
    '@/lib/youtube': {
      getYouTubeSongs: async (...args) => {
        calls.push(args);
        return { items: [], nextPageToken: null, prevPageToken: null };
      },
    },
    '@/lib/rate-limit': {
      clientKey: () => 'test-client',
      consumeRateLimit: async () => true,
    },
    'next/server': {
      NextResponse: { json: (data, options = {}) => Response.json(data, options) },
    },
  });

  const invalidRes = await GET(new Request('http://localhost/api/search?q=nang+tho&filter=invalid'));
  assert.equal(invalidRes.status, 400);
  assert.equal(calls.length, 0);

  const validRes = await GET(new Request('http://localhost/api/search?q=n%C3%A0ng%20th%C6%A1&order=viewCount&filter=official'));
  assert.equal(validRes.status, 200);
  assert.deepEqual(Array.from(calls[0]), ['nàng thơ', '', 'viewCount', 10, 'official']);
});

test('SongCard and DiscoverySongCard decode HTML entities in artist names', async () => {
  const { hooks } = await uiStores('vi');
  const song = {
    id: 'VID12345678',
    title: 'Rock &amp; Roll',
    artist: 'A &amp; B &#39;Band&#39;',
    viewCount: '1200',
  };

  const { default: SongCard } = await loadModule('src/components/SongCard.js', {
    '@/lib/store': hooks,
    'next/image': { default: () => null },
  });
  const songCardText = textContent(SongCard({ song, playlist: [song] }));
  assert.match(songCardText, /A & B 'Band'/);
  assert.equal(songCardText.includes('&amp;') || songCardText.includes('&#39;'), false);

  const { default: DiscoverySongCard } = await loadModule('src/components/DiscoverySongCard.js', {
    '@/lib/store': hooks,
    'next/image': { default: () => null },
  });
  const discoveryText = textContent(DiscoverySongCard({ song, playlist: [song], rank: 1 }));
  assert.match(discoveryText, /A & B 'Band'/);
  assert.equal(discoveryText.includes('&amp;') || discoveryText.includes('&#39;'), false);
});

test('SearchBar submits queries to /search?q=...', async () => {
  const { hooks } = await uiStores('vi');
  const barHarness = createHookHarness();
  const pushed = [];
  const { default: SearchBar } = await loadModule('src/components/SearchBar.js', {
    react: barHarness.react,
    'next/navigation': { useRouter: () => ({ push: url => pushed.push(url) }) },
    '@/lib/store': hooks,
  });
  let barTree = barHarness.render(SearchBar, { currentSearch: '' });
  find(barTree, node => node.type === 'input').props.onChange({ target: { value: 'nàng thơ' } });
  barTree = barHarness.render(SearchBar, { currentSearch: '' });
  find(barTree, node => node.type === 'form').props.onSubmit({ preventDefault() {} });
  assert.equal(pushed[0], '/search?q=n%C3%A0ng%20th%C6%A1');
  barHarness.unmount();
});

test('Home /?search=... requests at least 10 results', async () => {
  const homeCalls = [];
  const noopComponents = Object.fromEntries(
    ['DualViewSection', 'GenreExplorer', 'HomeEmptyState', 'HomeHeader', 'PaginationControls', 'RankingSection', 'SongCard'].map(
      name => [`@/components/${name}`, { default: () => null, ...(name === 'DualViewSection' ? { SongRowSection: () => null } : {}) }],
    ),
  );
  const { default: Home } = await loadModule('src/app/page.js', {
    ...noopComponents,
    '@/lib/youtube': {
      getYouTubeSongs: async (...args) => {
        homeCalls.push(args);
        return { items: [], nextPageToken: null, prevPageToken: null };
      },
    },
  });
  await Home({ searchParams: Promise.resolve({ search: 'nàng thơ' }) });
  assert.ok((homeCalls[0]?.[3] ?? 0) >= 10);
});

test('SearchView exposes sort/filter controls and syncs order and filter with /api/search', async () => {
  const { hooks } = await uiStores('vi');
  const viewHarness = createHookHarness();
  const deferred = deferredFetch();
  const viewPushed = [];
  const params = new URLSearchParams('q=nang+tho&order=viewCount&filter=official');
  const { default: SearchView } = await loadModule('src/components/SearchView.js', {
    react: { ...viewHarness.react, Suspense: ({ children }) => children },
    'next/navigation': {
      useRouter: () => ({ push: url => viewPushed.push(url) }),
      useSearchParams: () => params,
    },
    '@/lib/store': hooks,
    '@/components/MotionList': { default: ({ children }) => children },
    '@/components/SongCard': { default: ({ song }) => song.title },
    '@/components/SearchSuggestionList': { default: () => null },
    '@/components/useSearchSuggestions': {
      default: () => ({ show: false, items: [], activeIndex: -1, open() {}, close() {}, onBlur() {}, onKeyDown() {} }),
    },
  }, { fetch: deferred.fetch });

  const shell = viewHarness.render(SearchView);
  const SearchContent = find(shell, node => typeof node?.type === 'function' && node.type.name === 'SearchContent')?.type;
  assert.ok(SearchContent);
  viewHarness.render(SearchContent);
  viewHarness.flushEffects();
  assert.equal(deferred.requests.length, 1);
  assert.equal(deferred.requests[0].query.get('order'), 'viewCount');
  assert.equal(deferred.requests[0].query.get('filter'), 'official');

  deferred.requests[0].resolve({
    items: [{ id: 'VID12345678', title: 'Nàng Thơ', artist: 'Hoàng Dũng' }],
    nextPageToken: null,
    prevPageToken: null,
  });
  await settle();
  const viewTree = viewHarness.render(SearchContent);
  const buttons = findAll(viewTree, node => node.type === 'button');
  for (const label of ['Bản gốc', 'Remix / Lofi', 'Không lời', 'Phù hợp nhất', 'Nhiều lượt xem', 'Mới nhất']) {
    const btn = buttons.find(node => textContent(node).includes(label));
    assert.ok(btn, `Expected button "${label}"`);
    assert.ok('aria-pressed' in btn.props, `Expected aria-pressed on "${label}"`);
  }
  const remixBtn = buttons.find(node => textContent(node).includes('Remix / Lofi'));
  remixBtn.props.onClick();
  assert.ok(viewPushed.some(url => url.includes('filter=remix') && url.includes('order=viewCount')));
  viewHarness.unmount();
});

test('normalizeSearchTrack resists ReDoS on repeated tokens and matches Android parser parity on glued variants, Vietsub combos, and dash separators', async () => {
  const { normalizeSearchTrack } = await loadModule('src/lib/track-metadata.js');

  const startMs = performance.now();

  const repeatedBracket = `Song (${'Official MV '.repeat(25)}Edit)`;
  const bracketParsed = normalizeSearchTrack({ title: repeatedBracket, artist: 'Artist' });
  assert.equal(bracketParsed.title, repeatedBracket);
  assert.equal(bracketParsed.artist, 'Artist');

  const repeatedPiped = `Song | ${'Official MV '.repeat(25)}Edit`;
  const pipedParsed = normalizeSearchTrack({ title: repeatedPiped, artist: 'Artist' });
  assert.equal(pipedParsed.title, 'Song');
  assert.equal(pipedParsed.artist, `${'Official MV '.repeat(25)}Edit`);

  const repeatedVariantSuffix = `${'remix '.repeat(30)}mix`;
  const variantParsed = normalizeSearchTrack({ title: `Artist - ${repeatedVariantSuffix}`, artist: 'Channel' });
  assert.equal(variantParsed.title, repeatedVariantSuffix);
  assert.equal(variantParsed.artist, 'Artist');

  const elapsedMs = performance.now() - startMs;
  assert.ok(elapsedMs < 50, `Expected linear-time parsing under 50ms, took ${elapsedMs.toFixed(2)}ms`);

  const gluedVariant = normalizeSearchTrack({ title: 'Artist - remixlofi', artist: 'Channel' });
  assert.equal(gluedVariant.title, 'remixlofi');
  assert.equal(gluedVariant.artist, 'Artist');

  const multiDashVariant = normalizeSearchTrack({ title: 'Artist - Song - Lofi Remix', artist: 'Channel' });
  assert.equal(multiDashVariant.title, 'Song - Lofi Remix');
  assert.equal(multiDashVariant.artist, 'Artist');

  const vietsubLyricVideo = normalizeSearchTrack({ title: 'Nàng Thơ (Vietsub + Lyric Video)', artist: 'Hoàng Dũng' });
  assert.equal(vietsubLyricVideo.title, 'Nàng Thơ');
  assert.equal(vietsubLyricVideo.artist, 'Hoàng Dũng');

  const vietsubLyric = normalizeSearchTrack({ title: 'Nàng Thơ (Vietsub + Lyric)', artist: 'Hoàng Dũng' });
  assert.equal(vietsubLyric.title, 'Nàng Thơ');

  const vietsubPiped = normalizeSearchTrack({ title: 'Nàng Thơ | Vietsub + Lyric Video', artist: 'Hoàng Dũng' });
  assert.equal(vietsubPiped.title, 'Nàng Thơ');

  const unofficialMv = normalizeSearchTrack({ title: 'Unofficial MV', artist: 'Indie Band' });
  assert.equal(unofficialMv.title, 'Unofficial MV');
  assert.equal(unofficialMv.artist, 'Indie Band');

  const reprod = normalizeSearchTrack({ title: 'Reprod. by Metro', artist: 'Indie Band' });
  assert.equal(reprod.title, 'Reprod. by Metro');
  assert.equal(reprod.artist, 'Indie Band');

  const enDash = normalizeSearchTrack({ title: 'Song \u2013 (Official MV)', artist: 'Artist' });
  assert.equal(enDash.title, 'Song');
  assert.equal(enDash.artist, 'Artist');

  const emDash = normalizeSearchTrack({ title: 'Song \u2014 (Official MV)', artist: 'Artist' });
  assert.equal(emDash.title, 'Song');
  assert.equal(emDash.artist, 'Artist');
});
