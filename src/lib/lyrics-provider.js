import { lyricsSearchParameters, selectLyrics } from './lyrics';
import { requestLyricsJson } from './lyrics-request';
import { lookupOvhLyrics } from './lyrics-ovh';

async function requestLyrics(path, parameters, signal) {
  const url = new URL(path, 'https://lrclib.net');
  url.search = new URLSearchParams(parameters).toString();
  return requestLyricsJson(url, {
    headers: { 'Lrclib-Client': 'BCMusic/0.1.0' },
    signal,
  });
}

async function lookupLrclib(metadata) {
  const parameters = { track_name: metadata.title, artist_name: metadata.artist };
  let exact = null;
  try {
    exact = await requestLyrics('/api/get', {
      ...parameters, ...(metadata.duration > 0 ? { duration: String(metadata.duration) } : {}),
    }, AbortSignal.timeout(3000));
  } catch (error) {
    // A failed direct lookup must not suppress a usable search result. Do not
    // fan out when the provider explicitly rejects or rate-limits the request.
    if (error.status && error.status < 500) throw error;
  }
  const result = selectLyrics(exact ? [exact] : [], metadata);
  if (result.status === 'instrumental' || (result.status === 'synced' && result.lines.length > 1)) return result;
  try {
    const candidates = await requestLyrics('/api/search', lyricsSearchParameters(metadata), AbortSignal.timeout(3500));
    return selectLyrics([...(exact ? [exact] : []), ...(Array.isArray(candidates) ? candidates : [])], metadata);
  } catch (error) {
    if (result.status !== 'unavailable') return result;
    throw error;
  }
}

export async function lookupLyricsByPointer(pointer, metadata) {
  if (pointer?.provider === 'LRCLIB' && Number.isInteger(pointer?.lrclibId) && pointer.lrclibId > 0) {
    try {
      const record = await requestLyrics(`/api/get/${pointer.lrclibId}`, {}, AbortSignal.timeout(2500));
      const matched = selectLyrics(record ? [record] : [], {
        title: pointer.cleanTitle || metadata.title,
        artist: pointer.cleanArtist || metadata.artist,
        duration: metadata.duration,
      });
      if (matched.status !== 'unavailable') return matched;
    } catch {
      // Stale or transient pointer lookup falls back to full search.
    }
  }
  return lookupLyrics(metadata);
}

export async function lookupLyrics(metadata, pointer = null) {
  if (pointer) return lookupLyricsByPointer(pointer, metadata);
  let primary;
  let primaryError;
  try { primary = await lookupLrclib(metadata); }
  catch (error) { primaryError = error; }
  if (primary && primary.status !== 'unavailable') return primary;
  let backup = null;
  try {
    backup = await lookupOvhLyrics(metadata);
  } catch (error) {
    // When LRCLIB cleanly found nothing, a backup timeout should not fail the response with 503.
    if (primaryError || (error?.name !== 'TimeoutError' && error?.name !== 'AbortError')) throw error;
  }
  if (backup) return backup;
  if (primaryError) throw primaryError;
  return primary;
}
