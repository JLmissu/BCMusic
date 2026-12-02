const LETTERBOXED_YOUTUBE_HOSTS = new Set([
  'i.ytimg.com',
  'i1.ytimg.com',
  'i2.ytimg.com',
  'i3.ytimg.com',
  'i4.ytimg.com',
  'img.youtube.com',
]);

const LETTERBOXED_YOUTUBE_PATH = /\/(?:hqdefault|sddefault|default)\.(?:jpg|webp)$/i;
const UPGRADEABLE_YOUTUBE_PATH = /^(\/vi\/[A-Za-z0-9_-]{11}\/)(?:hqdefault|mqdefault|sddefault|default)\.(jpg|webp)$/i;

/**
 * Returns true when a YouTube thumbnail URL uses legacy 4:3 framing with baked-in top/bottom black bars.
 */
export function isLetterboxedYouTubeThumbnail(url) {
  if (typeof url !== 'string' || !url.startsWith('http')) return false;
  try {
    const parsed = new URL(url);
    return LETTERBOXED_YOUTUBE_HOSTS.has(parsed.hostname) && LETTERBOXED_YOUTUBE_PATH.test(parsed.pathname);
  } catch {
    return false;
  }
}

/**
 * Builds an ordered HD fallback chain (`maxresdefault` -> `sddefault` -> original) for YouTube video thumbnails
 * so legacy/cached `hqdefault.jpg` records render sharply on large covers without breaking videos that lack maxres.
 */
export function highResYouTubeCandidates(url) {
  if (typeof url !== 'string' || !url.trim()) return [];
  if (!url.startsWith('http')) return [url];
  try {
    const parsed = new URL(url);
    if (!LETTERBOXED_YOUTUBE_HOSTS.has(parsed.hostname)) return [url];
    const match = parsed.pathname.match(UPGRADEABLE_YOUTUBE_PATH);
    if (!match) return [url];
    const [, prefix, ext] = match;
    return [...new Set([
      `${parsed.origin}${prefix}maxresdefault.${ext}`,
      `${parsed.origin}${prefix}sddefault.${ext}`,
      url,
    ])];
  } catch {
    return [url];
  }
}

/**
 * Appends `yt-thumb-fill` when a cover uses letterboxed 4:3 YouTube thumbnails so square containers fill edge-to-edge.
 */
export function artworkImageClass(url, baseClass = 'object-cover') {
  return isLetterboxedYouTubeThumbnail(url) ? `${baseClass} yt-thumb-fill` : baseClass;
}
