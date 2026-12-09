/**
 * SoundCloud integration via oEmbed API (FREE — no API key required).
 *
 * This module resolves public SoundCloud URLs into metadata objects
 * that BCMusic can display and play using the SoundCloud Widget API.
 */

const SC_UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
let cachedClientId = null;

export function extractSoundCloudClientId(jsBody) {
  if (typeof jsBody !== 'string') return null;
  const match = jsBody.match(/client_id[=:]"?([A-Za-z0-9]{24,40})"?/);
  return match ? match[1] : null;
}

async function getSoundCloudClientId(forceRefresh = false) {
  if (!forceRefresh && cachedClientId) return cachedClientId;

  const homeRes = await fetch('https://soundcloud.com', {
    cache: 'no-store',
    headers: { 'User-Agent': SC_UA },
  });
  if (!homeRes.ok) throw new Error(`SoundCloud home failed (${homeRes.status})`);
  const html = await homeRes.text();
  const scriptUrls = [...html.matchAll(/https:\/\/a-v2\.sndcdn\.com\/assets\/[^"' >]+\.js/g)].map((m) => m[0]);

  for (const scriptUrl of scriptUrls.reverse().slice(0, 10)) {
    try {
      const res = await fetch(scriptUrl, { cache: 'no-store', headers: { 'User-Agent': SC_UA } });
      if (!res.ok) continue;
      const body = await res.text();
      const cid = extractSoundCloudClientId(body);
      if (cid) {
        cachedClientId = cid;
        return cid;
      }
    } catch {
      // Try next bundle
    }
  }
  throw new Error('Could not resolve SoundCloud client_id');
}

function formatSoundCloudV2Track(item, fallbackArtist = 'Unknown Artist', fallbackArt = null) {
  const idNum = Number(item?.id);
  const title = typeof item?.title === 'string' ? item.title.trim() : '';
  const permalink = typeof item?.permalink_url === 'string' ? item.permalink_url.trim() : '';
  if (!Number.isFinite(idNum) || idNum <= 0 || !title || !permalink) return null;

  const artist = (typeof item?.user?.username === 'string' && item.user.username.trim()) || fallbackArtist;
  const rawArt = item?.artwork_url || item?.user?.avatar_url || fallbackArt || null;
  const thumbnail = typeof rawArt === 'string' ? rawArt.replace('-large.', '-t500x500.') : null;
  const resourcePath = encodeURIComponent(`https://api.soundcloud.com/tracks/${idNum}`);

  return {
    id: `sc_${idNum}`,
    scTrackId: String(idNum),
    title: title.slice(0, 300),
    artist: artist.slice(0, 200),
    thumbnail,
    publishedAt: typeof item?.created_at === 'string' ? item.created_at : undefined,
    sourceUrl: permalink,
    embedUrl: `https://w.soundcloud.com/player/?url=${resourcePath}&auto_play=false&hide_related=true&show_comments=false&show_user=true&show_reposts=false&visual=false`,
    source: 'soundcloud',
  };
}

export function isLikelySoundCloudPlaylistOrShortUrl(scUrl) {
  try {
    const parsed = new URL(scUrl);
    const host = parsed.hostname.toLowerCase();
    return host === 'on.soundcloud.com' || parsed.pathname.toLowerCase().includes('/sets/');
  } catch {
    return false;
  }
}

/**
 * Resolves a SoundCloud URL via SoundCloud API v2.
 * If it is a playlist, batch-fetches `/tracks?ids=...` (50 IDs/request) so all tracks beyond #5
 * have complete title, artist, artwork, and permalink metadata.
 */
export async function resolveSoundCloudPlaylist(scUrl) {
  let canonicalUrl = scUrl.trim();
  const parsed = new URL(canonicalUrl);
  if (parsed.hostname.toLowerCase() === 'on.soundcloud.com' || parsed.hostname.toLowerCase() === 'm.soundcloud.com') {
    const redir = await fetch(canonicalUrl, { cache: 'no-store', redirect: 'follow', headers: { 'User-Agent': SC_UA } });
    if (redir.url) canonicalUrl = redir.url.replace('://m.soundcloud.com/', '://soundcloud.com/');
  }

  let clientId = await getSoundCloudClientId(false);
  let res = await fetch(
    `https://api-v2.soundcloud.com/resolve?url=${encodeURIComponent(canonicalUrl)}&client_id=${encodeURIComponent(clientId)}`,
    { cache: 'no-store', headers: { 'User-Agent': SC_UA } }
  );
  if (res.status === 401 || res.status === 403) {
    clientId = await getSoundCloudClientId(true);
    res = await fetch(
      `https://api-v2.soundcloud.com/resolve?url=${encodeURIComponent(canonicalUrl)}&client_id=${encodeURIComponent(clientId)}`,
      { cache: 'no-store', headers: { 'User-Agent': SC_UA } }
    );
  }
  if (!res.ok) throw new Error(`SoundCloud API v2 resolve failed (${res.status})`);

  const data = await res.json();
  if (data?.kind !== 'playlist') {
    return { kind: 'track', canonicalUrl: data?.permalink_url || canonicalUrl };
  }

  const rawTracks = Array.isArray(data.tracks) ? data.tracks : [];
  const stubIds = rawTracks
    .filter((t) => Number(t?.id) > 0 && (!t?.title || !t?.permalink_url))
    .map((t) => Number(t.id));

  const hydratedMap = new Map();
  for (let i = 0; i < stubIds.length; i += 50) {
    const chunk = stubIds.slice(i, i + 50);
    const batchRes = await fetch(
      `https://api-v2.soundcloud.com/tracks?ids=${chunk.join(',')}&client_id=${encodeURIComponent(clientId)}`,
      { cache: 'no-store', headers: { 'User-Agent': SC_UA } }
    );
    if (batchRes.ok) {
      const arr = await batchRes.json().catch(() => []);
      if (Array.isArray(arr)) {
        for (const item of arr) {
          if (Number(item?.id) > 0) hydratedMap.set(Number(item.id), item);
        }
      }
    }
  }

  const uploader = data?.user?.username || 'Unknown Artist';
  const fallbackArt = data?.artwork_url || data?.user?.avatar_url || null;
  const tracks = [];
  const seen = new Set();
  for (const raw of rawTracks) {
    const idNum = Number(raw?.id);
    if (!Number.isFinite(idNum) || idNum <= 0) continue;
    const full = hydratedMap.get(idNum) || raw;
    const formatted = formatSoundCloudV2Track(full, uploader, fallbackArt);
    if (formatted && !seen.has(formatted.id)) {
      seen.add(formatted.id);
      tracks.push(formatted);
    }
  }

  return {
    kind: 'playlist',
    id: `sc_pl_${data.id}`,
    title: (typeof data?.title === 'string' && data.title.trim() ? data.title.trim() : 'SoundCloud Playlist').slice(0, 100),
    uploader,
    sourceUrl: data?.permalink_url || canonicalUrl,
    tracks,
  };
}

/**
 * Resolve a SoundCloud track/playlist URL into metadata via oEmbed.
 * @param {string} scUrl - A public SoundCloud URL (e.g. https://soundcloud.com/artist/track)
 * @returns {Promise<object>} Resolved track metadata
 */
export async function resolveSoundCloudUrl(scUrl) {
  const oembedEndpoint = `https://soundcloud.com/oembed?format=json&url=${encodeURIComponent(scUrl)}`;

  const res = await fetch(oembedEndpoint, { cache: 'no-store' });

  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(`SoundCloud oEmbed failed (${res.status}): ${text}`);
  }

  const data = await res.json();

  // Extract the track/playlist ID from the embed HTML
  // The iframe src contains: api.soundcloud.com/tracks/<ID> or api.soundcloud.com/playlists/<ID>
  const trackIdMatch = data.html?.match(/tracks%2F(\d+)/);
  const playlistIdMatch = data.html?.match(/playlists%2F(\d+)/);

  // Extract the widget embed URL from the iframe src
  const iframeSrcMatch = data.html?.match(/src="([^"]+)"/);
  const widgetUrl = iframeSrcMatch ? iframeSrcMatch[1] : null;

  const trackId = trackIdMatch ? trackIdMatch[1] : null;
  const playlistId = playlistIdMatch ? playlistIdMatch[1] : null;

  if (!trackId && !playlistId) {
    throw new Error('Could not extract SoundCloud track/playlist ID from oEmbed response.');
  }

  // Build the widget URL for embedding
  // If we got the src from the HTML, use that; otherwise build it manually
  const resourcePath = trackId
    ? `https%3A//api.soundcloud.com/tracks/${trackId}`
    : `https%3A//api.soundcloud.com/playlists/${playlistId}`;

  const embedUrl = widgetUrl || `https://w.soundcloud.com/player/?url=${resourcePath}&auto_play=false&hide_related=true&show_comments=false&show_user=true&show_reposts=false&visual=false`;

  return {
    id: `sc_${trackId || playlistId}`,
    scTrackId: trackId,
    scPlaylistId: playlistId,
    title: data.title || 'Unknown Track',
    artist: data.author_name || 'Unknown Artist',
    thumbnail: data.thumbnail_url ? data.thumbnail_url.replace('-large', '-t500x500') : null,
    sourceUrl: scUrl,
    embedUrl,
    source: 'soundcloud',
  };
}
