import { NextResponse } from 'next/server';
import { lookupLyrics } from '@/lib/lyrics-provider';
import { isValidSongId, readLyricsPointer, writeLyricsPointer } from '@/lib/lyrics-pointer';
import { clientKey, consumeRateLimit } from '@/lib/rate-limit';

export async function GET(request) {
  const parameters = new URL(request.url).searchParams;
  const title = parameters.get('title')?.trim();
  const artist = parameters.get('artist')?.trim();
  const duration = Number(parameters.get('duration') || 0);
  const rawSongId = parameters.get('songId');
  const songId = rawSongId?.trim() || null;
  if (!title || !artist || title.length > 250 || artist.length > 250
    || !Number.isFinite(duration) || duration < 0 || duration > 86400
    || (rawSongId !== null && !isValidSongId(songId))) {
    return NextResponse.json({ status: 'error', message: 'Invalid track metadata.' }, { status: 400 });
  }
  if (!(await consumeRateLimit(`lyrics:${clientKey(request)}`, { limit: 120, windowMs: 60_000 }))) {
    return NextResponse.json({ status: 'error', message: 'Too many requests.' }, { status: 429, headers: { 'Retry-After': '60' } });
  }
  try {
    const metadata = { title, artist, duration };
    const pointer = songId ? await readLyricsPointer(songId) : null;
    const result = await lookupLyrics(metadata, pointer);
    if (songId && !pointer && result.status !== 'unavailable') {
      await writeLyricsPointer(songId, metadata, result);
    }
    const payload = {
      status: result.status,
      source: result.source,
      plainLyrics: result.plainLyrics,
      lines: result.lines,
    };
    const cacheControl = result.status === 'unavailable'
      ? 'public, max-age=120, stale-while-revalidate=600'
      : 'public, max-age=300, s-maxage=86400, stale-while-revalidate=3600';
    return NextResponse.json(payload, { headers: { 'Cache-Control': cacheControl } });
  } catch {
    return NextResponse.json({ status: 'error', message: 'Lyrics are temporarily unavailable.' }, {
      status: 503, headers: { 'Retry-After': '30' },
    });
  }
}
