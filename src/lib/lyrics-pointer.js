import LyricsPointer from '@/models/LyricsPointer';

const SONG_ID_RE = /^[A-Za-z0-9_-]{1,128}$/;
const SYNCED_TTL_MS = 30 * 86_400_000;
const PLAIN_TTL_MS = 3 * 86_400_000;

export function isValidSongId(value) {
  return typeof value === 'string' && SONG_ID_RE.test(value);
}

async function connectPointerDb() {
  const { default: dbConnect } = await import('@/lib/mongodb');
  await dbConnect();
}

export async function readLyricsPointer(songId) {
  if (!isValidSongId(songId)) return null;
  try {
    await connectPointerDb();
    const doc = await LyricsPointer.findOne({ songId }).lean();
    if (!doc || doc.provider !== 'LRCLIB' || !Number.isInteger(doc.lrclibId) || doc.lrclibId <= 0) return null;
    if (!doc.expiresAt || new Date(doc.expiresAt).getTime() <= Date.now()) return null;
    return doc;
  } catch {
    return null;
  }
}

export async function writeLyricsPointer(songId, metadata, result) {
  if (!isValidSongId(songId)) return;
  if (!result || !['synced', 'plain', 'instrumental'].includes(result.status)) return;
  // Never cache lyrics.ovh fallback pointers so transient LRCLIB hiccups cannot lock out synced lyrics.
  if (result.source !== 'LRCLIB' || !Number.isInteger(result.lrclibId) || result.lrclibId <= 0) return;
  const ttlMs = result.status === 'synced' || result.status === 'instrumental'
    ? SYNCED_TTL_MS
    : PLAIN_TTL_MS;
  try {
    await connectPointerDb();
    await LyricsPointer.findOneAndUpdate(
      { songId },
      {
        songId,
        lrclibId: result.lrclibId,
        cleanTitle: metadata.title.slice(0, 250),
        cleanArtist: metadata.artist.slice(0, 250),
        provider: 'LRCLIB',
        status: result.status,
        expiresAt: new Date(Date.now() + ttlMs),
      },
      { upsert: true },
    );
  } catch {
    // Pointer cache is fail-open; never block serving lyrics.
  }
}
