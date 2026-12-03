import assert from 'node:assert/strict';
import test from 'node:test';
import { loadModule } from './helpers.mjs';

const song = { id: 'NORMAL00001', title: 'Original test song', durationSeconds: 120 };

async function fixture({ cached = null, writeFails = false, searchFails = false, empty = false } = {}) {
  const requests = [];
  const writes = [];
  const { getYouTubeSongs } = await loadModule('src/lib/youtube.js', {
    '@/lib/mongodb': { default: async () => {} },
    '@/models/SongCache': { default: {
      findOne: () => ({ lean: async () => cached }),
      findOneAndUpdate: async (...args) => { writes.push(args); if (writeFails) throw new Error('Cache write unavailable'); },
    } },
  }, {
    process: { env: { YOUTUBE_API_KEY: 'public-test-key' } },
    fetch: async (input, options) => {
      const url = new URL(input);
      requests.push({ url, options });
      if (url.pathname.endsWith('/search')) return searchFails ? Response.json({ error: { message: 'Test outage' } }, { status: 503 })
        : Response.json({ items: empty ? [] : [song.id, 'NORMAL00002', 'NORMAL00003', 'NORMAL00004', 'NORMAL00005'].map((id, i) => ({ id: { videoId: id }, snippet: { title: i === 0 ? song.title : `Song ${id}`, channelTitle: 'Artist', thumbnails: { high: { url: 'https://i.ytimg.com/test.jpg' } } } })), nextPageToken: 'next' });
      if (url.pathname.endsWith('/videos')) {
        const ids = (url.searchParams.get('id') || '').split(',').filter(Boolean);
        return Response.json({ items: ids.map(id => ({ id, statistics: { viewCount: '50' }, contentDetails: { duration: 'PT2M' } })) });
      }
      return new Response(null, { status: 303, headers: { location: `https://www.youtube.com/watch?v=${url.pathname.split('/').pop()}` } });
    },
  });
  return { getYouTubeSongs, requests, writes };
}

test('a fresh filtered cache answers without YouTube API calls or Shorts probes', async () => {
  const cached = { cachedAt: new Date(), shortsFiltered: true, shortsFilterVersion: 3, songs: [song], nextPageToken: 'cached-next' };
  const f = await fixture({ cached });
  const result = await f.getYouTubeSongs('music');
  assert.equal(result.items[0].id, song.id);
  assert.equal(result.nextPageToken, 'cached-next');
  assert.equal(f.requests.length, 0);
  assert.equal(f.writes.length, 0);
});

test('a legacy cache is filtered once and upgraded without extending its original TTL', async () => {
  const cached = { cachedAt: new Date(Date.now() - 60000), songs: [song] };
  const original = JSON.stringify(cached);
  const f = await fixture({ cached });
  const result = await f.getYouTubeSongs('music');
  assert.equal(result.items.length, 1);
  assert.equal(JSON.stringify(cached), original);
  assert.equal(f.writes.length, 1);
  assert.equal(f.writes[0][1].$set.shortsFiltered, true);
  assert.equal(f.writes[0][1].$set.shortsFilterVersion, 3);
  assert.equal('cachedAt' in f.writes[0][1].$set, false);
  assert.equal(f.writes[0][2]?.upsert, undefined);
});

test('the current strict cache still applies the duration cutoff without rewriting stored data', async () => {
  const cached = { cachedAt: new Date(), shortsFiltered: true, shortsFilterVersion: 3,
    songs: [0, 30, 30.1, 93600, null].map((durationSeconds, index) => ({ ...song, id: `VIDEO00000${index}`, durationSeconds })) };
  const before = JSON.stringify(cached);
  const f = await fixture({ cached });
  const result = await f.getYouTubeSongs('music');
  assert.deepEqual(Array.from(result.items, item => item.durationSeconds), [30.1, 93600]);
  assert.equal(JSON.stringify(cached), before);
  assert.equal(f.requests.length, 0);
  assert.equal(f.writes.length, 0);
});

test('simultaneous identical cache misses share one YouTube request pipeline', async () => {
  const f = await fixture();
  const results = await Promise.all(Array.from({ length: 6 }, () => f.getYouTubeSongs('music')));
  assert.ok(results.every(result => result.items[0].id === song.id));
  assert.equal(f.requests.filter(r => r.url.pathname.endsWith('/search')).length, 1);
  assert.equal(f.writes.length, 1);
});

test('a cache write failure returns fetched songs without repeating the YouTube search', async () => {
  const f = await fixture({ writeFails: true });
  assert.equal((await f.getYouTubeSongs('music')).items[0].id, song.id);
  assert.equal(f.requests.filter(r => r.url.pathname.endsWith('/search')).length, 1);
});

test('successful empty results are cached, while API failures are not', async () => {
  const empty = await fixture({ empty: true });
  assert.equal((await empty.getYouTubeSongs('music')).items.length, 0);
  assert.equal(empty.writes.length, 1);
  assert.equal(empty.writes[0][1].shortsFiltered, true);
  const failed = await fixture({ searchFails: true });
  assert.equal((await failed.getYouTubeSongs('music')).items.length, 0);
  assert.equal(failed.writes.length, 0);
});

test('YouTube search and statistics have explicit request deadlines', async () => {
  const f = await fixture();
  await f.getYouTubeSongs('music');
  assert.ok(f.requests.filter(r => r.url.hostname === 'www.googleapis.com').every(r => r.options.signal instanceof AbortSignal));
});

test('the cache schema preserves optional duration, Shorts filtering metadata, and 7-day stale TTL', async () => {
  const { default: SongCache, SONG_CACHE_STALE_TTL_SECONDS } = await loadModule('src/models/SongCache.js');
  const document = new SongCache({ cacheKey: 'test', query: 'test', order: 'relevance', songs: [song], shortsFiltered: true, shortsFilterVersion: 3 }).toObject();
  assert.equal(document.songs[0].durationSeconds, 120);
  assert.equal(document.shortsFiltered, true);
  assert.equal(document.shortsFilterVersion, 3);
  assert.equal(SONG_CACHE_STALE_TTL_SECONDS, 7 * 24 * 60 * 60);
  const ttlIndex = SongCache.schema.indexes().find(([fields]) => fields.cachedAt === 1);
  assert.equal(ttlIndex?.[1]?.expireAfterSeconds, 604800);
});

test('a YouTube timeout or failure falls back to stale cache without overwriting it', async () => {
  const staleCached = {
    cachedAt: new Date(Date.now() - 8 * 3600 * 1000), // 8 hours ago (past 6h search TTL)
    shortsFiltered: true,
    shortsFilterVersion: 3,
    songs: [song],
    nextPageToken: 'stale-token',
  };
  const f = await fixture({ cached: staleCached, searchFails: true });
  const result = await f.getYouTubeSongs('music');
  assert.equal(result.items.length, 1);
  assert.equal(result.items[0].id, song.id);
  assert.equal(result.stale, true);
  assert.equal(f.writes.length, 0, 'stale cache should not be overwritten on provider failure');
});

test('tiered cache TTL serves 4h searches and 12h discovery feeds from cache without YouTube API calls', async () => {
  const fourHourSearch = { cachedAt: new Date(Date.now() - 4 * 3600 * 1000), shortsFiltered: true, shortsFilterVersion: 3, songs: [song] };
  const fSearch = await fixture({ cached: fourHourSearch, searchFails: true });
  const searchRes = await fSearch.getYouTubeSongs('music');
  assert.equal(searchRes.items[0].id, song.id);
  assert.equal(searchRes.stale, undefined);
  assert.equal(fSearch.requests.length, 0);

  const twelveHourFeed = { cachedAt: new Date(Date.now() - 12 * 3600 * 1000), shortsFiltered: true, shortsFilterVersion: 3, songs: [song] };
  const fFeed = await fixture({ cached: twelveHourFeed, searchFails: true });
  const feedRes = await fFeed.getYouTubeSongs('rnb soul', '', 'viewCount', 5, 'all', { cacheScope: 'feed' });
  assert.equal(feedRes.items[0].id, song.id);
  assert.equal(feedRes.stale, undefined);
  assert.equal(fFeed.requests.length, 0);

  const twentyFiveHourFeed = { cachedAt: new Date(Date.now() - 25 * 3600 * 1000), shortsFiltered: true, shortsFilterVersion: 3, songs: [song] };
  const fExpiredFeed = await fixture({ cached: twentyFiveHourFeed, searchFails: true });
  const staleFeedRes = await fExpiredFeed.getYouTubeSongs('rnb soul', '', 'viewCount', 5, 'all', { cacheScope: 'feed' });
  assert.equal(staleFeedRes.items[0].id, song.id);
  assert.equal(staleFeedRes.stale, true);
});

test('equivalent queries differing only in case or spacing share one cache key and one in-flight YouTube search', async () => {
  const f = await fixture();
  const [a, b, c] = await Promise.all([
    f.getYouTubeSongs('Hngle'),
    f.getYouTubeSongs('  hngle  '),
    f.getYouTubeSongs('HNGLE'),
  ]);
  assert.equal(a.items[0].id, song.id);
  assert.equal(b.items[0].id, song.id);
  assert.equal(c.items[0].id, song.id);
  assert.equal(f.requests.filter(r => r.url.pathname.endsWith('/search')).length, 1);
  assert.equal(f.writes[0][0].cacheKey, 'youtube-music-v3:hngle__relevance__5__first');
});

test('Tier 2 fallback skips extra 100-unit search when Tier 1 already returns 3 valid music songs', async () => {
  const requests = [];
  const { getYouTubeSongs } = await loadModule('src/lib/youtube.js', {
    '@/lib/mongodb': { default: async () => {} },
    '@/models/SongCache': { default: { findOne: () => ({ lean: async () => null }), findOneAndUpdate: async () => {} } },
  }, {
    process: { env: { YOUTUBE_API_KEY: 'test-key' } },
    fetch: async (input) => {
      const url = new URL(input);
      requests.push(url);
      if (url.pathname.endsWith('/search')) {
        return Response.json({
          items: [
            { id: { videoId: 'MUSIC000001' }, snippet: { title: 'Song One Official Audio', channelTitle: 'Artist' } },
            { id: { videoId: 'MUSIC000002' }, snippet: { title: 'Song Two Official MV', channelTitle: 'Artist' } },
            { id: { videoId: 'MUSIC000003' }, snippet: { title: 'Song Three Lyrics', channelTitle: 'Artist' } },
            { id: { videoId: 'TRAILER0001' }, snippet: { title: 'Official Trailer', channelTitle: 'Cinema' } },
          ],
        });
      }
      if (url.pathname.endsWith('/videos')) {
        const ids = (url.searchParams.get('id') || '').split(',').filter(Boolean);
        return Response.json({ items: ids.map(id => ({ id, statistics: { viewCount: '100' }, contentDetails: { duration: 'PT3M' } })) });
      }
      return new Response(null, { status: 303, headers: { location: `https://www.youtube.com/watch?v=${url.pathname.split('/').pop()}` } });
    },
  });
  const result = await getYouTubeSongs('rnb soul', '', 'relevance', 5);
  assert.equal(result.items.length, 3);
  assert.equal(requests.filter(r => r.pathname.endsWith('/search')).length, 1, '3 valid Tier 1 songs should not burn an extra Tier 2 search call');
});

test('a YouTube timeout with no cache returns unavailable without caching an outage', async () => {
  const { getYouTubeSongs } = await loadModule('src/lib/youtube.js', {
    '@/lib/mongodb': { default: async () => {} },
    '@/models/SongCache': { default: {
      findOne: () => ({ lean: async () => null }),
      findOneAndUpdate: async () => { assert.fail('should not write cache on timeout'); },
    } },
  }, {
    process: { env: { YOUTUBE_API_KEY: 'test-key' } },
    fetch: async () => {
      const err = new Error('The operation was aborted');
      err.name = 'TimeoutError';
      throw err;
    },
  });
  const result = await getYouTubeSongs('music');
  assert.equal(result.items.length, 0);
  assert.equal(result.unavailable, true);
});
