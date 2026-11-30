import assert from 'node:assert/strict';
import test from 'node:test';
import { loadModule } from './helpers.mjs';
import { createHookHarness, deferredFetch, find, findAll, settle, textContent } from './ui-harness.mjs';

const SYNCED = '[00:01.00]First synced line\n[00:04.00]Second synced line';

test('lyricsMetadata strips YouTube MV/prod/vietsub noise, Official artist suffix, and K-Pop quotes while keeping Live/Remix', async () => {
  const { lyricsMetadata } = await loadModule('src/lib/lyrics.js');

  const mv = lyricsMetadata({ title: 'Andree Right Hand - Chơi Như Tụi Mỹ | Official MV #trending', artist: 'Andree Right Hand' }, 194.4);
  assert.equal(mv.title, 'Chơi Như Tụi Mỹ');
  assert.equal(mv.artist, 'Andree Right Hand');
  assert.equal(mv.duration, 194);

  const prod = lyricsMetadata({ title: 'Không Thể Say (prod. by Kewtiie) [MV] [Vietsub + Lyrics]', artist: 'HIEUTHUHAI Official' }, 228);
  assert.equal(prod.title, 'Không Thể Say');
  assert.equal(prod.artist, 'HIEUTHUHAI');

  const slash = lyricsMetadata({ title: 'Tìm em (M/V)', artist: 'HNGLE / hưng lê' }, 272);
  assert.equal(slash.title, 'Tìm em');
  assert.equal(slash.artist, 'HNGLE');

  const kpop = lyricsMetadata({ title: "BTS (방탄소년단) &#39;Dynamite&#39; Official MV", artist: 'HYBE LABELS' }, 224);
  assert.equal(kpop.title, 'Dynamite');
  assert.equal(kpop.artist, 'BTS');

  assert.equal(lyricsMetadata({ title: 'Artist - Song | Live', artist: 'Artist' }, 180).title, 'Song | Live');
  assert.equal(lyricsMetadata({ title: 'Artist - Song (Remix) [Official MV]', artist: 'Artist' }, 180).title, 'Song (Remix)');
});

test('selectLyrics matches Vietnamese diacritics and single-channel collabs when duration matches, still blocking mismatches', async () => {
  const { selectLyrics } = await loadModule('src/lib/lyrics.js');

  const vn = selectLyrics([
    { id: 8171561, trackName: 'Chúng Ta Của Tương Lai', artistName: 'Son Tung M-TP', duration: 250, syncedLyrics: SYNCED },
  ], { title: 'CHÚNG TA CỦA TƯƠNG LAI', artist: 'Sơn Tùng M-TP', duration: 250 });
  assert.equal(vn.status, 'synced');
  assert.equal(vn.lrclibId, 8171561);

  const collabMatch = selectLyrics([
    { id: 30401453, trackName: 'APT.', artistName: 'ROSÉ & Bruno Mars', duration: 170, syncedLyrics: SYNCED },
  ], { title: 'APT.', artist: 'ROSÉ', duration: 171 });
  assert.equal(collabMatch.status, 'synced');
  assert.equal(collabMatch.lrclibId, 30401453);

  const collabWrongDuration = selectLyrics([
    { id: 30401453, trackName: 'APT.', artistName: 'ROSÉ & Bruno Mars', duration: 170, syncedLyrics: SYNCED },
  ], { title: 'APT.', artist: 'ROSÉ', duration: 210 });
  assert.equal(collabWrongDuration.status, 'unavailable');

  const soloRejected = selectLyrics([
    { id: 99, trackName: 'Tìm Em', artistName: 'Hngle', duration: 272, syncedLyrics: SYNCED },
  ], { title: 'Tìm em', artist: 'Hngle, Bảo Anh', duration: 272 });
  assert.equal(soloRejected.status, 'unavailable');

  const remixRejected = selectLyrics([
    { id: 100, trackName: 'APT. (Remix)', artistName: 'ROSÉ & Bruno Mars', duration: 170, syncedLyrics: SYNCED },
  ], { title: 'APT.', artist: 'ROSÉ', duration: 170 });
  assert.equal(remixRejected.status, 'unavailable');
});

test('selectLyrics keeps multi-line synced lyrics for Official MVs within 90s while preferring exact duration and rejecting compilations', async () => {
  const { selectLyrics } = await loadModule('src/lib/lyrics.js');

  const mvSynced = selectLyrics([
    { id: 7934876, trackName: 'Chơi Như Tụi Mỹ', artistName: 'Andree Right Hand', duration: 161, syncedLyrics: SYNCED },
  ], { title: 'Chơi Như Tụi Mỹ', artist: 'Andree Right Hand', duration: 194 });
  assert.equal(mvSynced.status, 'synced');
  assert.equal(mvSynced.lines.length, 2);

  const exactPreferred = selectLyrics([
    { id: 7257237, trackName: 'Dynamite', artistName: 'BTS', duration: 199, syncedLyrics: SYNCED },
    { id: 7918617, trackName: 'Dynamite', artistName: 'BTS', duration: 223, syncedLyrics: SYNCED },
  ], { title: 'Dynamite', artist: 'BTS', duration: 224 });
  assert.equal(exactPreferred.status, 'synced');
  assert.equal(exactPreferred.lrclibId, 7918617);

  const unknownDur = selectLyrics([
    { id: 7934876, trackName: 'Chơi Như Tụi Mỹ', artistName: 'Andree Right Hand', duration: 161, syncedLyrics: SYNCED },
  ], { title: 'Chơi Như Tụi Mỹ', artist: 'Andree Right Hand', duration: 0 });
  assert.equal(unknownDur.status, 'plain');
  assert.equal(unknownDur.lines.length, 0);

  const mixtape = selectLyrics([
    { id: 7934876, trackName: 'Chơi Như Tụi Mỹ', artistName: 'Andree Right Hand', duration: 161, syncedLyrics: SYNCED },
  ], { title: 'Chơi Như Tụi Mỹ', artist: 'Andree Right Hand', duration: 3600 });
  assert.equal(mixtape.status, 'plain');
  assert.equal(mixtape.lines.length, 0);
});

test('LyricsPointer only caches LRCLIB pointers and ignores legacy lyrics.ovh pointers', async () => {
  const written = [];
  const model = {
    findOne: () => ({
      lean: async () => ({
        songId: 'abc12345678',
        lrclibId: null,
        cleanTitle: 'Dynamite',
        cleanArtist: 'BTS',
        provider: 'lyrics.ovh',
        status: 'plain',
        expiresAt: new Date(Date.now() + 86400_000),
      }),
    }),
    findOneAndUpdate: async (_filter, update) => { written.push(update); return update; },
  };
  const { readLyricsPointer, writeLyricsPointer } = await loadModule('src/lib/lyrics-pointer.js', {
    '@/lib/mongodb': { default: async () => {} },
    '@/models/LyricsPointer': { default: model },
  });
  assert.equal(await readLyricsPointer('abc12345678'), null);
  await writeLyricsPointer('abc12345678', { title: 'Dynamite', artist: 'BTS' }, { status: 'plain', source: 'lyrics.ovh', plainLyrics: 'x', lines: [] });
  assert.equal(written.length, 0);
});

test('lyrics.ovh TimeoutError degrades to unavailable when LRCLIB succeeded, but still rejects on LRCLIB outage', async () => {
  const { lookupLyrics } = await loadModule('src/lib/lyrics-provider.js', {}, {
    fetch: async url => {
      const parsed = new URL(url);
      if (parsed.hostname === 'lrclib.net') {
        return parsed.pathname === '/api/get' ? new Response(null, { status: 404 }) : Response.json([]);
      }
      throw new DOMException('The operation was aborted due to timeout', 'TimeoutError');
    },
  });
  const missing = await lookupLyrics({ title: 'No Such Song', artist: 'Artist', duration: 200 });
  assert.equal(missing.status, 'unavailable');

  const bothOutage = await loadModule('src/lib/lyrics-provider.js', {}, {
    fetch: async () => { throw new DOMException('Timed out', 'TimeoutError'); },
  });
  await assert.rejects(bothOutage.lookupLyrics({ title: 'Song', artist: 'Artist', duration: 200 }));
});

test('lookupLyricsByPointer fetches LRCLIB by ID in one request and respects caller duration', async () => {
  const requests = [];
  const { lookupLyricsByPointer } = await loadModule('src/lib/lyrics-provider.js', {}, {
    fetch: async url => {
      requests.push(new URL(url));
      return Response.json({ id: 16232, trackName: 'Yellow', artistName: 'Coldplay', duration: 267, syncedLyrics: SYNCED });
    },
  });
  const pointer = { songId: 'yKNxeF4KMsY', lrclibId: 16232, cleanTitle: 'Yellow', cleanArtist: 'Coldplay', provider: 'LRCLIB', status: 'synced' };

  const synced = await lookupLyricsByPointer(pointer, { title: 'Yellow', artist: 'Coldplay', duration: 266 });
  assert.equal(synced.status, 'synced');
  assert.equal(synced.lines.length, 2);
  assert.equal(requests.length, 1);
  assert.equal(requests[0].pathname, '/api/get/16232');

  const plain = await lookupLyricsByPointer(pointer, { title: 'Yellow', artist: 'Coldplay', duration: 0 });
  assert.equal(plain.status, 'plain');
  assert.equal(plain.lines.length, 0);
});

function createPointerRouteFixture({ pointerDoc = null, dbThrows = false, fetchImpl } = {}) {
  const written = [];
  let dbCalls = 0;
  let rateCalls = 0;
  const model = {
    findOne: query => ({
      lean: async () => {
        if (dbThrows) throw new Error('DB down');
        return pointerDoc && pointerDoc.songId === query.songId ? pointerDoc : null;
      },
    }),
    findOneAndUpdate: async (filter, update) => {
      if (dbThrows) throw new Error('DB down');
      written.push({ filter, update });
      return update;
    },
  };
  return {
    written,
    get dbCalls() { return dbCalls; },
    get rateCalls() { return rateCalls; },
    async load() {
      return loadModule('src/app/api/lyrics/route.js', {
        '@/lib/mongodb': { default: async () => { dbCalls++; if (dbThrows) throw new Error('DB down'); } },
        '@/models/LyricsPointer': { default: model },
        '@/lib/rate-limit': { clientKey: () => 'test', consumeRateLimit: async () => { rateCalls++; return true; } },
        'next/server': { NextResponse: { json: (data, options) => Response.json(data, options) } },
      }, {
        process: { env: { MONGODB_URI: 'mongodb://example.invalid/test' } },
        fetch: fetchImpl,
      });
    },
  };
}

test('GET /api/lyrics validates songId, writes pointer without lyric text on miss, uses pointer on hit, and fails open', async () => {
  const upstreamCalls = [];
  const fetchImpl = async url => {
    const parsed = new URL(url);
    upstreamCalls.push(parsed.pathname);
    if (parsed.pathname === '/api/get/16232') {
      return Response.json({ id: 16232, trackName: 'Yellow', artistName: 'Coldplay', duration: 267, syncedLyrics: SYNCED });
    }
    if (parsed.pathname === '/api/get') {
      return Response.json({ id: 16232, trackName: 'Yellow', artistName: 'Coldplay', duration: 267, syncedLyrics: SYNCED });
    }
    return Response.json([]);
  };

  // 1. Invalid songId rejected before rate-limit / DB / upstream
  const invalidFixture = createPointerRouteFixture({ fetchImpl });
  const { GET: invalidGet } = await invalidFixture.load();
  for (const bad of ['../bad', '$gt', 'a'.repeat(129), '']) {
    const res = await invalidGet(new Request(`http://localhost/api/lyrics?title=Yellow&artist=Coldplay&songId=${encodeURIComponent(bad)}`));
    assert.equal(res.status, 400, `Expected 400 for songId=${JSON.stringify(bad)}`);
  }
  assert.equal(invalidFixture.rateCalls, 0);
  assert.equal(invalidFixture.dbCalls, 0);

  // 2. Cache miss writes pointer metadata ONLY (zero lyric text) with 30d TTL for synced
  const missFixture = createPointerRouteFixture({ fetchImpl });
  const { GET: missGet } = await missFixture.load();
  const missRes = await missGet(new Request('http://localhost/api/lyrics?title=Yellow&artist=Coldplay&duration=267&songId=dQw4w9WgXcQ'));
  assert.equal(missRes.status, 200);
  const missBody = await missRes.json();
  assert.equal(missBody.status, 'synced');
  assert.equal('lrclibId' in missBody, false);
  assert.equal(missFixture.written.length, 1);
  const saved = missFixture.written[0].update;
  assert.equal(saved.songId, 'dQw4w9WgXcQ');
  assert.equal(saved.lrclibId, 16232);
  assert.equal(saved.provider, 'LRCLIB');
  assert.equal(saved.plainLyrics, undefined);
  assert.equal(saved.lines, undefined);
  const ttlDays = (saved.expiresAt.getTime() - Date.now()) / 86400_000;
  assert.ok(ttlDays > 29 && ttlDays <= 30.1, `Expected ~30d TTL, got ${ttlDays}`);

  // 3. Cache hit calls /api/get/16232 directly without /api/search
  upstreamCalls.length = 0;
  const hitFixture = createPointerRouteFixture({
    pointerDoc: { songId: 'dQw4w9WgXcQ', lrclibId: 16232, cleanTitle: 'Yellow', cleanArtist: 'Coldplay', provider: 'LRCLIB', status: 'synced', expiresAt: new Date(Date.now() + 3600_000) },
    fetchImpl,
  });
  const { GET: hitGet } = await hitFixture.load();
  const hitRes = await hitGet(new Request('http://localhost/api/lyrics?title=Yellow&artist=Coldplay&duration=267&songId=dQw4w9WgXcQ'));
  assert.equal(hitRes.status, 200);
  assert.deepEqual(upstreamCalls, ['/api/get/16232']);
  assert.equal(hitFixture.written.length, 0);

  // 4. DB failure fails open and still serves upstream lyrics
  const failOpenFixture = createPointerRouteFixture({ dbThrows: true, fetchImpl });
  const { GET: failOpenGet } = await failOpenFixture.load();
  const failOpenRes = await failOpenGet(new Request('http://localhost/api/lyrics?title=Yellow&artist=Coldplay&duration=267&songId=dQw4w9WgXcQ'));
  assert.equal(failOpenRes.status, 200);
  assert.equal((await failOpenRes.json()).status, 'synced');

  // 5. Omitting songId (manual search / legacy APK 1.3.2) never reads or writes LyricsPointer
  const noIdFixture = createPointerRouteFixture({ fetchImpl });
  const { GET: noIdGet } = await noIdFixture.load();
  const noIdRes = await noIdGet(new Request('http://localhost/api/lyrics?title=Yellow&artist=Coldplay&duration=267'));
  assert.equal(noIdRes.status, 200);
  assert.equal(noIdFixture.dbCalls, 0);
  assert.equal(noIdFixture.written.length, 0);
});

test('SongModal renders LyricsPanel instead of static placeholder and NowPlayingPanel passes song.durationSeconds', async () => {
  const song = { id: 'yKNxeF4KMsY', title: 'Coldplay - Yellow', artist: 'Coldplay', durationSeconds: 267 };
  const modalHarness = createHookHarness();
  const StubLyrics = () => null;
  const { default: SongModal } = await loadModule('src/components/SongModal.js', {
    react: modalHarness.react,
    '@/components/LyricsPanel': { default: StubLyrics },
    '@/lib/store': {
      useMusicStore: () => ({ viewingSong: song, viewingPlaylist: [song], setViewingSong() {}, startPlayback() {}, enqueueSong() {}, playNextSong() {} }),
      useSettingsStore: selector => selector({ language: 'vi' }),
    },
    'next-auth/react': { useSession: () => ({ data: null }) },
    'next/image': { default: () => null },
  });
  const modalTree = modalHarness.render(SongModal);
  const lyricsNode = find(modalTree, node => node.type === StubLyrics);
  assert.ok(lyricsNode, 'SongModal must render LyricsPanel');
  assert.equal(lyricsNode.props.duration, 267);
  assert.equal(lyricsNode.props.compact, true);
  assert.equal(textContent(modalTree).includes('khung lời'), false);
  modalHarness.unmount();

  const npHarness = createHookHarness();
  const browser = new EventTarget();
  const { default: NowPlayingPanel } = await loadModule('src/components/NowPlayingPanel.js', {
    react: npHarness.react,
    '@/components/LyricsPanel': { default: StubLyrics },
    '@/lib/store': {
      useMusicStore: () => ({ currentSong: song, nowPlayingOpen: true, favorites: [], playlist: [song], repeatMode: 'off', setNowPlayingOpen() {}, startPlayback() {}, addFavorite() {}, removeFavorite() {} }),
      useSettingsStore: selector => selector({ language: 'vi', volume: 80 }),
    },
    'next-auth/react': { useSession: () => ({ data: null }) },
    'next/image': { default: () => null },
  }, { window: browser, CustomEvent });
  const npTree = npHarness.render(NowPlayingPanel);
  const npLyrics = find(npTree, node => node.type === StubLyrics);
  assert.equal(npLyrics.props.duration, 267);
  npHarness.unmount();
});

test('LyricsPanel sends songId automatically, omits songId on manual search override, persists to localStorage, and resets', async () => {
  const storage = new Map();
  const localStorage = {
    getItem: key => storage.has(key) ? storage.get(key) : null,
    setItem: (key, value) => storage.set(key, String(value)),
    removeItem: key => storage.delete(key),
  };
  const harness = createHookHarness();
  const deferred = deferredFetch();
  const { default: Panel } = await loadModule('src/components/LyricsPanel.js', { react: harness.react }, {
    fetch: deferred.fetch,
    localStorage,
    window: { matchMedia: () => ({ matches: false }) },
  });

  const props = { song: { id: 'yKNxeF4KMsY', title: 'Unknown Clip', artist: 'Random Channel' }, duration: 267, currentTime: 0, language: 'vi' };
  let tree = harness.render(Panel, props);
  harness.flushEffects();
  assert.equal(deferred.requests.length, 1);
  assert.equal(deferred.requests[0].query.get('songId'), 'yKNxeF4KMsY');
  deferred.requests[0].resolve({ status: 'unavailable', source: null, plainLyrics: '', lines: [] });
  await settle();

  tree = harness.render(Panel, props);
  const toggleBtn = find(tree, node => node.type === 'button' && textContent(node).includes('Tìm theo tên khác'));
  assert.ok(toggleBtn, 'Expected manual search toggle button');
  toggleBtn.props.onClick();

  tree = harness.render(Panel, props);
  const inputs = findAll(tree, node => node.type === 'input');
  assert.equal(inputs.length, 2);
  inputs[0].props.onChange({ target: { value: 'Yellow' } });
  inputs[1].props.onChange({ target: { value: 'Coldplay' } });
  tree = harness.render(Panel, props);
  const form = find(tree, node => node.type === 'form');
  form.props.onSubmit({ preventDefault() {} });

  tree = harness.render(Panel, props);
  harness.flushEffects();
  assert.equal(deferred.requests.length, 2);
  assert.equal(deferred.requests[1].query.get('title'), 'Yellow');
  assert.equal(deferred.requests[1].query.get('artist'), 'Coldplay');
  assert.equal(deferred.requests[1].query.get('songId'), null, 'Manual override must NOT send songId');
  assert.ok(storage.get('bcmusic-lyrics-overrides')?.includes('Yellow'));

  deferred.requests[1].resolve({ status: 'plain', source: 'LRCLIB', plainLyrics: 'Look at the stars', lines: [] });
  await settle();
  tree = harness.render(Panel, props);
  assert.ok(textContent(tree).includes('Look at the stars'));

  const resetBtn = find(tree, node => node.type === 'button' && textContent(node).includes('Đặt lại'));
  assert.ok(resetBtn, 'Expected reset button when override is active');
  resetBtn.props.onClick();
  tree = harness.render(Panel, props);
  harness.flushEffects();
  assert.equal(deferred.requests.length, 3);
  assert.equal(deferred.requests[2].query.get('songId'), 'yKNxeF4KMsY');
  harness.unmount();
});
