import { decodeSongTitle } from './song-title';

const MAX_TEXT = 80000;
const normalize = value => value.normalize('NFKC').toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
const foldAscii = value => normalize(value.normalize('NFD').replace(/\p{M}+/gu, '').replace(/đ/gi, 'd'));
const PRESENTATION_LABEL = String.raw`official(?:\s+(?:music|lyric))?(?:\s+video)?|official\s+mv|official\s+audio|lyrics?(?:\s+video)?|music\s+video|m\/?v|(?:full\s+)?audio|vietsub(?:\s*\+\s*lyrics?)?|karaoke|performance\s+video|special\s+clip|dance\s+practice|(?:hd|4k)(?:\s+remaster(?:ed)?)?|visualizer|prod\.?\s+by\s+[^()[\]|]+`;
const BRACKET_LABEL_RE = new RegExp(`\\s*[[(](?:${PRESENTATION_LABEL})[\\])]\\s*`, 'gi');
const TRAILING_LABEL_RE = new RegExp(`\\s*(?:\\||[-–—])\\s*(?:${PRESENTATION_LABEL})\\s*$`, 'i');
const UNBRACKETED_MV_RE = /\s+(?:official(?:\s+(?:music|lyric))?(?:\s+video)?|official\s+mv|official\s+audio|m\/v)\s*$/i;
const QUOTED_MV_RE = /^(.+?)\s+['"‘“「『]([^'"’”」』]{2,})['"’”」』]$/;

function splitFeaturedTitle(title) {
  const match = title.match(/\s+(?:[[(](?:feat(?:uring)?|ft)\.?\s+([^()[\]]+)[\])]|(?:feat(?:uring)?|ft)\.?\s+([^()[\]]+))$/i);
  return match ? { title: title.slice(0, match.index).trim(), featured: (match[1] || match[2]).trim() } : { title, featured: '' };
}

function artistCredits(artist) {
  return artist.split(/\s*(?:,|&|\bfeat(?:uring)?\.?\s+|\bft\.?\s+)\s*/i).map(value => value.trim()).filter(Boolean);
}

function recordingIdentity(title, artist) {
  const recording = splitFeaturedTitle(title);
  const credits = [...artistCredits(artist), ...artistCredits(recording.featured)];
  return {
    title: normalize(recording.title),
    foldedTitle: foldAscii(recording.title),
    artists: [...new Set(credits.map(normalize))].sort().join('|'),
    foldedCredits: [...new Set(credits.map(foldAscii))].sort(),
  };
}

export function lyricsSearchParameters(metadata) {
  return { track_name: splitFeaturedTitle(metadata.title).title, artist_name: artistCredits(metadata.artist)[0] || metadata.artist };
}

export function lyricsMetadata(song, duration = 0) {
  let title = decodeSongTitle(song?.title || '')
    .replace(/(?:\s+#[\p{L}\p{N}_-]+)+\s*$/gu, '')
    .replace(BRACKET_LABEL_RE, ' ')
    .replace(TRAILING_LABEL_RE, '')
    .replace(UNBRACKETED_MV_RE, '')
    .replace(/\s+/g, ' ')
    .trim();
  let artist = (song?.artist || '')
    .replace(/\s*-\s*Topic$/i, '')
    .replace(/VEVO$/i, '')
    .replace(/\s+Official$/i, '')
    .trim();
  const split = title.match(/^(.+?)\s[-–—]\s(.+)$/);
  if (split) {
    artist = split[1].replace(/\s+Official$/i, '').trim();
    title = split[2].trim();
  } else {
    const quoted = title.match(QUOTED_MV_RE);
    const extractedArtist = quoted ? quoted[1].replace(/\s*\([^)]*\)\s*/g, ' ').replace(/\s+/g, ' ').trim() : '';
    if (quoted && extractedArtist) {
      artist = extractedArtist;
      title = quoted[2].trim();
    } else {
      artist = artist.replace(/\s+\/\s+.+$/, '').trim();
    }
  }
  const recording = splitFeaturedTitle(title);
  if (recording.featured) artist = [...artistCredits(artist), ...artistCredits(recording.featured)].join(', ');
  return { title: recording.title, artist, duration: Number.isFinite(duration) && duration > 0 ? Math.round(duration) : 0 };
}

export function parseLrc(value) {
  if (typeof value !== 'string' || value.length > MAX_TEXT) return [];
  const lines = [];
  for (const raw of value.split(/\r?\n/).slice(0, 2000)) {
    const stamps = [];
    let remaining = raw.trim();
    let match;
    while ((match = remaining.match(/^\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]/))) {
      const time = Number(match[1]) * 60 + Number(match[2]) + Number(`0.${match[3] || 0}`);
      if (Number(match[2]) < 60 && time < 86400) stamps.push(time);
      remaining = remaining.slice(match[0].length);
    }
    for (const time of stamps) lines.push({ time, text: remaining.trim() });
  }
  return lines.sort((a, b) => a.time - b.time);
}

export function activeLineAt(lines, time) {
  if (!Number.isFinite(time)) return -1;
  let low = 0;
  let high = lines.length - 1;
  while (low <= high) {
    const mid = Math.floor((low + high) / 2);
    if (lines[mid].time <= time) low = mid + 1;
    else high = mid - 1;
  }
  return high;
}

export function selectLyrics(records, metadata) {
  const empty = { status: 'unavailable', source: null, plainLyrics: '', lines: [] };
  if (!Array.isArray(records)) return empty;
  const expected = recordingIdentity(metadata.title, metadata.artist);
  const expectedFolded = expected.foldedCredits.join('|');
  const durationMatches = track => metadata.duration > 0 && typeof track.duration === 'number'
    && Math.abs(track.duration - metadata.duration) <= 3;
  const usableSyncDuration = (track, parsed) => durationMatches(track)
    || (metadata.duration > 0 && parsed.length > 1 && typeof track.duration === 'number'
      && Math.abs(track.duration - metadata.duration) <= 90);
  const durationDistance = track => (metadata.duration > 0 && typeof track.duration === 'number'
    ? Math.abs(track.duration - metadata.duration)
    : Number.POSITIVE_INFINITY);
  const matches = records.slice(0, 100).filter(track => {
    if (!track || typeof track.trackName !== 'string' || typeof track.artistName !== 'string') return false;
    if (![track.plainLyrics, track.syncedLyrics].every(value => value == null || (typeof value === 'string' && value.length <= MAX_TEXT))) return false;
    const candidate = recordingIdentity(track.trackName, track.artistName);
    if (candidate.title !== expected.title && candidate.foldedTitle !== expected.foldedTitle) return false;
    if (candidate.artists === expected.artists || candidate.foldedCredits.join('|') === expectedFolded) return true;
    // Allow single-artist channel uploads (e.g. "ROSÉ") to match full collaboration credits when duration aligns.
    return expected.foldedCredits.length === 1
      && candidate.foldedCredits.length > 1
      && candidate.foldedCredits.includes(expected.foldedCredits[0])
      && durationMatches(track);
  }).map(track => ({ track, parsed: parseLrc(track.syncedLyrics), exactCredits: recordingIdentity(track.trackName, track.artistName).foldedCredits.length === expected.foldedCredits.length }));
  matches.sort((a, b) => Number(b.exactCredits) - Number(a.exactCredits)
    || Number(durationMatches(b.track)) - Number(durationMatches(a.track))
    || Number(usableSyncDuration(b.track, b.parsed)) - Number(usableSyncDuration(a.track, a.parsed))
    || durationDistance(a.track) - durationDistance(b.track)
    || b.parsed.length - a.parsed.length
    || (b.track.plainLyrics?.length || 0) - (a.track.plainLyrics?.length || 0));
  const selected = matches[0];
  const track = selected?.track;
  if (!track) return empty;
  const lrclibId = Number.isInteger(track.id) && track.id > 0 ? track.id : null;
  if (track.instrumental === true) return { ...empty, status: 'instrumental', source: 'LRCLIB', lrclibId };
  const parsed = selected.parsed;
  const plainLyrics = track.plainLyrics?.trim() || parsed.map(line => line.text).join('\n').trim();
  const lines = usableSyncDuration(track, parsed) ? parsed : [];
  return { status: lines.length ? 'synced' : plainLyrics ? 'plain' : 'unavailable', source: 'LRCLIB', plainLyrics, lines, lrclibId };
}
