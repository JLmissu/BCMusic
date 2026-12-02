const LETTERBOXED_YOUTUBE_HOSTS = new Set([
  'i.ytimg.com',
  'i1.ytimg.com',
  'i2.ytimg.com',
  'i3.ytimg.com',
  'i4.ytimg.com',
  'img.youtube.com',
]);

const LETTERBOXED_YOUTUBE_PATH = /\/(?:hqdefault|sddefault|default)\.(?:jpg|webp)$/i;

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
 * Appends `yt-thumb-fill` when a cover uses letterboxed 4:3 YouTube thumbnails so square containers fill edge-to-edge.
 */
export function artworkImageClass(url, baseClass = 'object-cover') {
  return isLetterboxedYouTubeThumbnail(url) ? `${baseClass} yt-thumb-fill` : baseClass;
}
