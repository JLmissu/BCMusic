import assert from 'node:assert/strict';
import test from 'node:test';
import { loadModule } from './helpers.mjs';

const sampleLrc = '[00:08.00]I couldn\'t wait for you to come clear the cupboards\n[00:15.00]But now you\'re going to leave with nothing but a sign';

test('lyricsMetadata strips soundtrack and game/anime qualifiers while keeping musical versions', async () => {
  const { lyricsMetadata } = await loadModule('src/lib/lyrics.js');

  const ost = lyricsMetadata({
    title: 'I Really Want to Stay at Your House (From "Cyberpunk: Edgerunners")',
    artist: 'Sam B Music - Topic',
  }, 249);
  assert.equal(ost.title, 'I Really Want to Stay at Your House');
  assert.equal(ost.artist, 'Sam B Music');
  assert.equal(ost.duration, 249);

  const bracketedOst = lyricsMetadata({
    title: 'Composer - Dawn Theme [Original Motion Picture Soundtrack]',
    artist: 'Composer',
  }, 210);
  assert.equal(bracketedOst.title, 'Dawn Theme');

  const remix = lyricsMetadata({
    title: 'Artist - Song (Live Remix)',
    artist: 'Artist',
  }, 190);
  assert.equal(remix.title, 'Song (Live Remix)');
});

test('selectRelaxedLyrics matches by clean title and duration while rejecting remixes or wrong lengths', async () => {
  const { selectRelaxedLyrics } = await loadModule('src/lib/lyrics.js');
  assert.equal(typeof selectRelaxedLyrics, 'function', 'selectRelaxedLyrics must be exported');

  const metadata = { title: 'I Really Want to Stay at Your House', artist: 'Sam B Music', duration: 249 };
  const result = selectRelaxedLyrics([
    { id: 1, trackName: 'I Really Want to Stay at Your House', artistName: 'shirobeats/mugi', duration: 136, syncedLyrics: sampleLrc },
    { id: 2, trackName: 'I Really Want to Stay at Your House (Nightcore Remix)', artistName: 'Someone', duration: 247, syncedLyrics: sampleLrc },
    { id: 3, trackName: 'I Really Want to Stay at Your House', artistName: 'Rosa Walton', duration: 247, plainLyrics: 'Plain line' },
    { id: 4, trackName: 'I Really Want to Stay at Your House', artistName: 'Samuel Kim', duration: 247, syncedLyrics: sampleLrc },
  ], metadata);

  assert.equal(result.status, 'synced');
  assert.equal(result.source, 'LRCLIB');
  assert.equal(result.lrclibId, 4);
});

test('lookupLyrics with allowTitleFallback uses title-only LRCLIB search and tolerates slow/failing backup', async () => {
  const requests = [];
  const { lookupLyrics } = await loadModule('src/lib/lyrics-provider.js', {}, {
    fetch: async url => {
      const parsed = new URL(url);
      requests.push(parsed);
      if (parsed.hostname === 'lrclib.net' && parsed.pathname === '/api/get') {
        return new Response(null, { status: 404 });
      }
      if (parsed.hostname === 'lrclib.net' && parsed.pathname === '/api/search' && parsed.searchParams.has('track_name')) {
        return Response.json([]);
      }
      if (parsed.hostname === 'lrclib.net' && parsed.pathname === '/api/search' && parsed.searchParams.get('q')) {
        return Response.json([
          { id: 77, trackName: 'I Really Want to Stay at Your House', artistName: 'Rosa Walton', duration: 247, syncedLyrics: sampleLrc },
        ]);
      }
      throw new Error('lyrics.ovh must not be needed when title-only LRCLIB matched');
    },
  });

  const found = await lookupLyrics(
    { title: 'I Really Want to Stay at Your House', artist: 'Sam B Music', duration: 249 },
    null,
    { allowTitleFallback: true },
  );
  assert.equal(found.status, 'synced');
  assert.equal(found.lrclibId, 77);
  assert.equal(requests.some(u => u.pathname === '/api/search' && u.searchParams.get('q') === 'I Really Want to Stay at Your House'), true);

  // Clean LRCLIB miss + failing lyrics.ovh resolves cleanly as unavailable when allowTitleFallback is true.
  const graceful = await loadModule('src/lib/lyrics-provider.js', {}, {
    fetch: async url => {
      const parsed = new URL(url);
      if (parsed.hostname === 'lrclib.net') {
        return parsed.pathname === '/api/get' ? new Response(null, { status: 404 }) : Response.json([]);
      }
      return new Response(null, { status: 504 });
    },
  });
  const missing = await graceful.lookupLyrics(
    { title: 'Completely Unknown Song', artist: 'Uploader', duration: 200 },
    null,
    { allowTitleFallback: true },
  );
  assert.equal(missing.status, 'unavailable');
  assert.equal(missing.lines.length, 0);
});

test('/api/lyrics route passes allowTitleFallback and avoids caching unavailable responses', async () => {
  const seenOptions = [];
  const { GET } = await loadModule('src/app/api/lyrics/route.js', {
    '@/lib/lyrics-provider': {
      lookupLyrics: async (_meta, _pointer, options) => {
        seenOptions.push(options);
        return { status: 'unavailable', source: null, plainLyrics: '', lines: [] };
      },
    },
    '@/lib/lyrics-pointer': {
      isValidSongId: () => true,
      readLyricsPointer: async () => null,
      writeLyricsPointer: async () => {},
    },
    '@/lib/rate-limit': { clientKey: () => 'client', consumeRateLimit: async () => true },
    'next/server': { NextResponse: { json: (data, options) => Response.json(data, options) } },
  });

  const res = await GET(new Request('http://localhost/api/lyrics?title=Song&artist=Artist&duration=180'));
  assert.equal(res.status, 200);
  assert.equal(seenOptions[0]?.allowTitleFallback, true);
  assert.equal(res.headers.get('cache-control'), 'no-store');
});
