import { decodeSongTitle } from '@/lib/song-title';

export const SEARCH_FILTERS = Object.freeze(['all', 'official', 'remix', 'instrumental']);

const PRESENTATION_KEYWORD_PATTERN = [
  'official(?:\\s+(?:music\\s+video|video|audio|mv|m\\/v|lyric(?:s)?(?:\\s+video)?|visualizer|channel|music))?',
  'music\\s+video',
  'lyric(?:s)?\\s+video',
  'video\\s+lyric(?:s)?',
  'official\\s+lyric(?:s)?',
  'lyric(?:s)?',
  'full\\s+mv',
  'm\\/v',
  'mv',
  'audio',
  'visualizer',
  'teaser',
  'vietsub',
  'engsub',
  'full\\s+hd',
  '4k',
  'uhd',
  '1080p',
  'hd',
  'hq',
].join('|');

const VARIANT_GUARD_REGEX = /(?<![\p{L}\p{N}])(?:remix|lofi|lo-fi|acoustic|live|cover|instrumental|karaoke|sped[\s-]+up|slowed|reverb|nightcore|mashup|vinahouse|non[\s-]?stop|edm|house|piano|guitar|violin|beat|8d|unplugged|demo|session)(?![\p{L}\p{N}])/iu;
const PURE_VARIANT_KEYWORD_STICKY =
  /(?:lofi|lo-fi|acoustic|live|cover|instrumental|karaoke|sped[\s-]+up|slowed|reverb|nightcore|mashup|vinahouse|non[\s-]?stop|edm|house|piano|guitar|violin|beat|8d(?:\s+audio)?|remix|unplugged|demo|explicit|clean|version|ver\.?)/iyu;
const VARIANT_SEPARATOR_STICKY = /(?:\s+(?:[-+&/,]\s*)?|[-+&/,]\s*)/yu;

const BRACKETED_PRESENTATION_REGEX = new RegExp(
  `\\s*(?:\\(([^()]*)\\)|\\[([^\\[\\]]*)\\]|【([^【】]*)】)`,
  'gu'
);
const PRESENTATION_KEYWORD_STICKY = new RegExp(`(?:${PRESENTATION_KEYWORD_PATTERN})`, 'iyu');
const PRESENTATION_SEPARATOR_STICKY = /(?:\s+(?:[-–—|•·+&/,]\s*)?|[-–—|•·+&/,]\s*)/yu;
const PIPED_PRESENTATION_SEPARATOR_STICKY = /(?:\s+(?:[-–—+&/,]\s*)?|[-–—+&/,]\s*)/yu;
const PROD_BRACKET_CONTENT_REGEX = /^prod(?:\.|\s+by)\s+.+$/iu;

const TRAILING_HASHTAG_REGEX = /(?:\s+#(?!\d+(?:\s|$))[\p{L}\p{N}_-]+)+$/iu;
const TRAILING_PROD_REGEX = /(?:\s*[|•·\-–—]\s*|\s+)prod(?:\.|\s+by)\s+[^()[\]|]+$/iu;
const TRAILING_UNBRACKETED_PRESENTATION_REGEX = /(?:\s*[•·]\s*|\s+)(?:official\s+(?:music\s+video|video|audio|mv|m\/v|lyric(?:s)?(?:\s+video)?|visualizer)|music\s+video|lyric(?:s)?\s+video|video\s+lyric(?:s)?|full\s+mv|m\/v)\s*$/iu;

const KPOP_QUOTED_REGEX = /^(.+?)\s+['‘“"]([^'’”"]+)['’”"]$/u;
const KPOP_PREFIX_HINT_REGEX = /(?:\([^)]+\)\s*$|[\u1100-\u11FF\u3130-\u318F\uAC00-\uD7AF\u3040-\u30FF\u4E00-\u9FFF])/u;

const OFFICIAL_SOURCE_CHANNEL_REGEX = /(?:[-–—]\s*topic(?![\p{L}\p{N}])|vevo(?=$|[\s,&|/()[\]-])|(?<![\p{L}\p{N}])official(?![\p{L}\p{N}]))/iu;
const OFFICIAL_OVERRIDE_REGEX = /(?<![\p{L}\p{N}])official\s+(?:audio|music\s+video|video|mv|m\/v|lyric(?:s)?\s+video)(?![\p{L}\p{N}])/iu;
const OFFICIAL_EXCLUDED_REMIX_REGEX = /(?<![\p{L}\p{N}])(?:remix|lofi|lo-fi|mashup|vinahouse|non[\s-]?stop|edm|house)(?![\p{L}\p{N}])/iu;
const REMIX_FILTER_REGEX = /(?<![\p{L}\p{N}])(?:remix|lofi|lo-fi|chill|mashup|vinahouse|non[\s-]?stop|edm|house|sped[\s-]+up|slowed)(?![\p{L}\p{N}])/iu;
const INSTRUMENTAL_FILTER_REGEX = /(?<![\p{L}\p{N}])(?:instrumental|piano|guitar|violin|nhac\s+khong\s+loi|khong\s+loi|acoustic|beat)(?![\p{L}\p{N}])/iu;
const LONG_FORM_QUERY_REGEX = /(?<![\p{L}\p{N}])(concert|live\s*session|full\s*album|album|playlist|mix|nonstop|non\s*stop|lien\s*khuc|tuyen\s*tap|tong\s*hop|lofi|chill|relax|study|sleep|ambient|hours?|gio)(?![\p{L}\p{N}])/iu;

const VARIANT_RULES = [
  { key: 'karaoke', queryRegex: /(?<![\p{L}\p{N}])karaoke(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])karaoke(?![\p{L}\p{N}])/iu, penalty: 80, exempts: ['beat'] },
  { key: 'beat', queryRegex: /(?<![\p{L}\p{N}])(?:beat(?:\s+chuan)?|nhac\s+nen)(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])(?:beat(?:\s+chuan)?|nhac\s+nen)(?![\p{L}\p{N}])/iu, penalty: 80, exempts: ['karaoke'] },
  { key: 'instrumental', queryRegex: /(?<![\p{L}\p{N}])(?:instrumental|nhac\s+khong\s+loi|khong\s+loi)(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])instrumental(?![\p{L}\p{N}])/iu, boostRegex: /(?<![\p{L}\p{N}])(?:instrumental|nhac\s+khong\s+loi|khong\s+loi)(?![\p{L}\p{N}])/iu, penalty: 80, exempts: ['beat'] },
  { key: 'sped_up', queryRegex: /(?<![\p{L}\p{N}])sped[\s-]+up(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])sped[\s-]+up(?![\p{L}\p{N}])/iu, penalty: 80 },
  { key: 'slowed', queryRegex: /(?<![\p{L}\p{N}])slowed(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])slowed(?![\p{L}\p{N}])/iu, penalty: 80, exempts: ['reverb'] },
  { key: 'reverb', queryRegex: /(?<![\p{L}\p{N}])reverb(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])reverb(?![\p{L}\p{N}])/iu, penalty: 80, exempts: ['slowed'] },
  { key: 'nightcore', queryRegex: /(?<![\p{L}\p{N}])nightcore(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])nightcore(?![\p{L}\p{N}])/iu, penalty: 80 },
  { key: '8d', queryRegex: /(?<![\p{L}\p{N}])8d(?:\s+audio)?(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])8d(?:\s+audio)?(?![\p{L}\p{N}])/iu, penalty: 80 },
  { key: 'reaction', queryRegex: /(?<![\p{L}\p{N}])reaction(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])reaction(?![\p{L}\p{N}])/iu, penalty: 80 },
  { key: 'parody', queryRegex: /(?<![\p{L}\p{N}])parody(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])parody(?![\p{L}\p{N}])/iu, penalty: 80 },
  { key: 'cover', queryRegex: /(?<![\p{L}\p{N}])cover(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])cover(?![\p{L}\p{N}])/iu, penalty: 30 },
  { key: 'mashup', queryRegex: /(?<![\p{L}\p{N}])mashup(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])mashup(?![\p{L}\p{N}])/iu, penalty: 30 },
  { key: 'remix', queryRegex: /(?<![\p{L}\p{N}])remix(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])remix(?![\p{L}\p{N}])/iu, penalty: 0, exempts: ['mashup'] },
  { key: 'lofi', queryRegex: /(?<![\p{L}\p{N}])(?:lofi|lo-fi)(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])(?:lofi|lo-fi)(?![\p{L}\p{N}])/iu, penalty: 0 },
  { key: 'acoustic', queryRegex: /(?<![\p{L}\p{N}])acoustic(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])acoustic(?![\p{L}\p{N}])/iu, penalty: 0, exempts: ['cover'] },
  { key: 'piano', queryRegex: /(?<![\p{L}\p{N}])piano(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])piano(?![\p{L}\p{N}])/iu, penalty: 0, exempts: ['instrumental'] },
  { key: 'guitar', queryRegex: /(?<![\p{L}\p{N}])guitar(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])guitar(?![\p{L}\p{N}])/iu, penalty: 0, exempts: ['instrumental'] },
  { key: 'violin', queryRegex: /(?<![\p{L}\p{N}])violin(?![\p{L}\p{N}])/iu, trackRegex: /(?<![\p{L}\p{N}])violin(?![\p{L}\p{N}])/iu, penalty: 0, exempts: ['instrumental'] },
];

function foldText(value) {
  if (typeof value !== 'string') return '';
  return value
    .replace(/[đĐ]/g, 'd')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

function tokenize(text) {
  const folded = foldText(text);
  return folded ? folded.split(/[^\p{L}\p{N}]+/u).filter(Boolean) : [];
}

function escapeRegExp(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function containsPhrase(foldedHaystack, foldedNeedle) {
  if (!foldedHaystack || !foldedNeedle) return false;
  const regex = new RegExp(`(?<![\\p{L}\\p{N}])${escapeRegExp(foldedNeedle)}(?![\\p{L}\\p{N}])`, 'u');
  return regex.test(foldedHaystack);
}

function collapseSpaces(value) {
  return value.replace(/\s+/g, ' ').trim();
}

function stripChannelSuffixes(value) {
  let result = collapseSpaces(value);
  let previous;
  do {
    previous = result;
    result = result
      .replace(/(?:\s*[-–—]?\s*)VEVO(?=$|[\s,&|/()[\]-])/g, '')
      .replace(/(?<=[a-z0-9])Vevo(?=$|[\s,&|/()[\]-])/g, '')
      .replace(/(?:\s*[-–—]\s*|(?<![\p{L}\p{N}]))vevo(?=$|[\s,&|/()[\]-])/giu, '')
      .replace(/\s*[-–—]\s*topic$/i, '')
      .replace(/\s*[\(\[]\s*(?:official(?:\s+(?:channel|music|artist))?|topic)\s*[\)\]]$/i, '')
      .replace(/\s*[-–—|]?\s*(?<![\p{L}\p{N}])(?:official(?:\s+(?:music|channel))?|channel|records)(?![\p{L}\p{N}])$/iu, '')
      .replace(/^[-–—|,\s]+|[-–—|,\s]+$/g, '');
    result = collapseSpaces(result);
  } while (result !== previous);
  return result;
}

/**
 * Strip channel suffixes (- Topic, VEVO, Official, Channel, Records) and duplicate aliases.
 */
export function cleanChannelName(channel) {
  const decoded = decodeSongTitle(typeof channel === 'string' ? channel : '').trim();
  if (!decoded) return '';
  const primaryAlias = decoded.split(/\s+\/\s+/)[0];
  return stripChannelSuffixes(primaryAlias);
}

function getChannelAliases(channelTitle) {
  if (!channelTitle) return [];
  const aliases = channelTitle
    .split(/\s+\/\s+/)
    .map(part => stripChannelSuffixes(part))
    .filter(Boolean);
  return [...new Set(aliases)];
}

function splitArtistCredits(text) {
  if (!text) return [];
  return text
    .replace(/[()[\]]/g, ' ')
    .split(/\s*(?:,|&|\+|\/|\bx\b|\bfeat\.?|\bft\.?|\bfeaturing\b|\bwith\b)\s*/i)
    .map(part => foldText(part))
    .filter(Boolean);
}

function creditsMatch(a, b) {
  if (!a || !b) return false;
  if (a === b) return true;
  const compactA = a.replace(/[^\p{L}\p{N}]/gu, '');
  const compactB = b.replace(/[^\p{L}\p{N}]/gu, '');
  if (compactA.length >= 4 && compactA === compactB) return true;
  if (a.length >= 4 && b.startsWith(`${a} `)) return true;
  if (b.length >= 4 && a.startsWith(`${b} `)) return true;
  return false;
}

function matchesChannel(side, channelAliases) {
  const foldedSide = foldText(side);
  if (!foldedSide || channelAliases.length === 0) return false;
  const sideCredits = splitArtistCredits(side);

  for (const alias of channelAliases) {
    const foldedAlias = foldText(alias);
    if (creditsMatch(foldedSide, foldedAlias)) return true;
    const aliasCredits = splitArtistCredits(alias);
    for (const sc of sideCredits) {
      if (creditsMatch(sc, foldedAlias)) return true;
      for (const ac of aliasCredits) {
        if (creditsMatch(sc, ac)) return true;
      }
    }
  }
  return false;
}

// Sticky token+separator scanning avoids catastrophic backtracking on repeated tokens.
function matchesSeparatedSequence(text, keywordRegex, separatorRegex) {
  if (!text) return false;
  keywordRegex.lastIndex = 0;
  const first = keywordRegex.exec(text);
  if (!first) return false;

  let pos = keywordRegex.lastIndex;
  while (pos < text.length) {
    separatorRegex.lastIndex = pos;
    const sep = separatorRegex.exec(text);
    if (!sep || sep[0].length === 0) return false;

    keywordRegex.lastIndex = separatorRegex.lastIndex;
    const next = keywordRegex.exec(text);
    if (!next) return false;
    pos = keywordRegex.lastIndex;
  }
  return pos === text.length;
}

function isPureVariant(foldedTextValue) {
  return matchesSeparatedSequence(foldedTextValue, PURE_VARIANT_KEYWORD_STICKY, VARIANT_SEPARATOR_STICKY);
}

function stripTrailingPipedPresentation(text) {
  const pipeIndex = text.lastIndexOf('|');
  if (pipeIndex < 0) return text;
  const tail = text.slice(pipeIndex + 1).trim();
  if (!matchesSeparatedSequence(tail, PRESENTATION_KEYWORD_STICKY, PIPED_PRESENTATION_SEPARATOR_STICKY)) {
    return text;
  }
  return text.slice(0, pipeIndex).replace(/\s+$/, '');
}

function isPresentationLabel(text) {
  const folded = foldText(text);
  if (!folded || VARIANT_GUARD_REGEX.test(folded)) return false;
  return (
    matchesSeparatedSequence(folded, PRESENTATION_KEYWORD_STICKY, PRESENTATION_SEPARATOR_STICKY) ||
    PROD_BRACKET_CONTENT_REGEX.test(folded)
  );
}

function stripPresentationNoise(text) {
  let result = collapseSpaces(text);
  let previous;
  do {
    previous = result;
    result = stripTrailingPipedPresentation(result.replace(TRAILING_HASHTAG_REGEX, ''))
      .replace(TRAILING_PROD_REGEX, '')
      .replace(TRAILING_UNBRACKETED_PRESENTATION_REGEX, '')
      .replace(BRACKETED_PRESENTATION_REGEX, (match, p1, p2, p3) => {
        const inner = p1 ?? p2 ?? p3 ?? '';
        return isPresentationLabel(inner) ? '' : match;
      })
      .replace(/\s*[|•·\-–—]\s*$/g, '');
    result = collapseSpaces(result);
  } while (result !== previous);
  return result;
}

function extractFeaturedArtists(title) {
  const featured = [];
  let cleanTitle = title.replace(
    /\s*[\(\[]\s*(?:feat\.?|ft\.?|featuring)\s+([^)\]]+?)\s*[\)\]]/gi,
    (_, names) => {
      if (names.trim()) featured.push(names.trim());
      return '';
    }
  );
  cleanTitle = cleanTitle.replace(
    /\s+(?:feat\.?|ft\.?|featuring)\s+([^\(\[\)\]]+?)(?=\s*[\(\[]|$)/gi,
    (_, names) => {
      if (names.trim()) featured.push(names.trim());
      return '';
    }
  );
  return { title: collapseSpaces(cleanTitle), featured };
}

function mergeArtists(baseArtist, featured) {
  let result = collapseSpaces(
    baseArtist.replace(/\s+(?:feat\.?|ft\.?|featuring)\s+/gi, ', ')
  );
  for (const name of featured) {
    const foldedExisting = foldText(result);
    const foldedGuest = foldText(name);
    if (!foldedGuest) continue;
    if (!foldedExisting) {
      result = name;
    } else if (!containsPhrase(foldedExisting, foldedGuest)) {
      result = `${result}, ${name}`;
    }
  }
  return result;
}

function splitTitleAndArtist(workingTitle, cleanedChannel, channelAliases) {
  const kpopMatch = workingTitle.match(KPOP_QUOTED_REGEX);
  if (kpopMatch) {
    const [, prefix, quoted] = kpopMatch;
    const cleanPrefix = prefix.trim();
    const cleanQuoted = quoted.trim();
    const hasDashOrPipe = /\s+[-–—]\s+|\|/.test(cleanPrefix);
    const isVariantQuote = isPureVariant(foldText(cleanQuoted));
    const hasKpopHint = KPOP_PREFIX_HINT_REGEX.test(cleanPrefix) || matchesChannel(cleanPrefix, channelAliases);
    if (!hasDashOrPipe && !isVariantQuote && hasKpopHint) {
      return { title: cleanQuoted, artist: cleanPrefix };
    }
  }

  const dashParts = workingTitle.split(/\s+[-–—]\s+/);
  if (dashParts.length >= 2) {
    const lastPart = dashParts[dashParts.length - 1];
    let left;
    let right;
    if (dashParts.length > 2 && isPureVariant(foldText(lastPart))) {
      left = dashParts[0];
      right = dashParts.slice(1).join(' - ');
    } else if (dashParts.length > 2 && matchesChannel(lastPart, channelAliases) && !matchesChannel(dashParts[0], channelAliases)) {
      left = dashParts.slice(0, -1).join(' - ');
      right = lastPart;
    } else {
      left = dashParts[0];
      right = dashParts.slice(1).join(' - ');
    }

    if (!isPureVariant(foldText(right))) {
      const leftMatches = matchesChannel(left, channelAliases);
      const rightMatches = matchesChannel(right, channelAliases);
      if (leftMatches) return { artist: left, title: right };
      if (rightMatches) return { artist: right, title: left };
      return { artist: left, title: right };
    }
  }

  if (workingTitle.includes('|')) {
    const pipeParts = workingTitle.split(/\s*\|\s*/).filter(Boolean);
    if (pipeParts.length === 2) {
      const [left, right] = pipeParts;
      const rightFolded = foldText(right);
      if (!left.includes('-') && !isPresentationLabel(right) && !isPureVariant(rightFolded)) {
        if (matchesChannel(left, channelAliases) && !matchesChannel(right, channelAliases)) {
          return { artist: left, title: right };
        }
        return { title: left, artist: right };
      }
    }
  }

  return { title: workingTitle, artist: cleanedChannel };
}

function pickDecodedText(primary, fallback) {
  if (typeof primary === 'string' && primary.trim().length > 0) {
    const decoded = decodeSongTitle(primary).trim();
    if (decoded.length > 0) return decoded;
  }
  return decodeSongTitle(fallback).trim();
}

/**
 * Normalize a raw YouTube track into clean title/artist while preserving rawTitle/channelTitle.
 */
export function normalizeSearchTrack(rawSong) {
  if (!rawSong || typeof rawSong !== 'object') {
    return { title: '', artist: '', rawTitle: '', channelTitle: '' };
  }

  const rawTitle = pickDecodedText(rawSong.rawTitle, rawSong.title);
  const channelTitle = pickDecodedText(rawSong.channelTitle, rawSong.artist);
  const cleanedChannel = cleanChannelName(channelTitle);
  const channelAliases = getChannelAliases(channelTitle);

  const workingTitle = stripPresentationNoise(rawTitle);
  const split = splitTitleAndArtist(workingTitle, cleanedChannel, channelAliases);

  const cleanedTitle = stripPresentationNoise(split.title);
  const extractedTitle = extractFeaturedArtists(cleanedTitle);
  const cleanedArtist = stripPresentationNoise(split.artist);
  const extractedArtist = extractFeaturedArtists(cleanedArtist);

  let title = extractedTitle.title;
  let artist = mergeArtists(extractedArtist.title, [...extractedArtist.featured, ...extractedTitle.featured]);

  if (!title) title = rawTitle;
  if (!artist) artist = cleanedChannel || channelTitle;

  return {
    ...rawSong,
    title,
    artist,
    rawTitle,
    channelTitle,
  };
}

/**
 * Detect non-original or altered music variants (karaoke, beat, cover, sped up, etc.).
 */
export function isNoiseVariantTitle(text) {
  const folded = foldText(text);
  if (!folded) return false;
  return VARIANT_RULES.some(rule => rule.penalty > 0 && rule.trackRegex.test(folded));
}

/**
 * Match a normalized or raw track against a search filter pill ('all', 'official', 'remix', 'instrumental').
 */
export function matchesSearchFilter(song, filter = 'all') {
  if (!song || typeof song !== 'object') return false;
  if (!filter || filter === 'all') return true;

  const text = foldText(song.rawTitle || song.title || '');
  if (filter === 'official') {
    if (OFFICIAL_EXCLUDED_REMIX_REGEX.test(text)) return false;
    return !isNoiseVariantTitle(text) || OFFICIAL_OVERRIDE_REGEX.test(text);
  }
  if (filter === 'remix') {
    return REMIX_FILTER_REGEX.test(text);
  }
  if (filter === 'instrumental') {
    return INSTRUMENTAL_FILTER_REGEX.test(text);
  }
  return true;
}

function getQueryVariantState(foldedQuery) {
  const requested = new Set();
  const exempted = new Set();
  for (const rule of VARIANT_RULES) {
    if (rule.queryRegex.test(foldedQuery)) {
      requested.add(rule.key);
      exempted.add(rule.key);
      for (const extra of rule.exempts || []) exempted.add(extra);
    }
  }
  return { requested, exempted };
}

function scoreTrackRelevance(song, foldedQuery, queryTokens, queryVariants) {
  const foldedTitle = foldText(song.title || '');
  const foldedArtist = foldText(song.artist || '');
  const foldedRaw = foldText(song.rawTitle || song.title || '');
  const trackTokens = new Set([...tokenize(foldedTitle), ...tokenize(foldedArtist)]);

  let score = 0;
  let matchedTokens = 0;
  for (const token of queryTokens) {
    if (trackTokens.has(token)) {
      matchedTokens += 1;
      score += 15;
    }
  }

  let unrequestedPenalty = 0;
  let explicitBoost = 0;
  for (const rule of VARIANT_RULES) {
    if (rule.penalty > 0 && !queryVariants.exempted.has(rule.key) && rule.trackRegex.test(foldedRaw)) {
      if (rule.penalty > unrequestedPenalty) unrequestedPenalty = rule.penalty;
    }
    if (queryVariants.requested.has(rule.key) && (rule.boostRegex || rule.trackRegex).test(foldedRaw)) {
      explicitBoost = 45;
    }
  }

  const hasExactMatch =
    unrequestedPenalty === 0 &&
    Boolean(foldedQuery) &&
    ((foldedTitle && foldedTitle === foldedQuery) ||
      (foldedArtist && foldedArtist === foldedQuery) ||
      (foldedTitle && foldedArtist && containsPhrase(foldedQuery, foldedTitle) && containsPhrase(foldedQuery, foldedArtist)));

  if (hasExactMatch) score += 40;
  score += explicitBoost;
  score -= unrequestedPenalty;

  const isOfficialSource =
    OFFICIAL_SOURCE_CHANNEL_REGEX.test(song.channelTitle || '') ||
    OFFICIAL_OVERRIDE_REGEX.test(foldedRaw);
  if (isOfficialSource && (matchedTokens > 0 || queryTokens.length === 0)) score += 12;

  if (Number.isFinite(song.durationSeconds) && song.durationSeconds > 900 && !LONG_FORM_QUERY_REGEX.test(foldedQuery)) {
    score -= 15;
  }

  return score;
}

/**
 * Filter and deterministically rank tracks by relevance, viewCount, or date.
 */
export function rankSearchSongs(songs, query = '', { order = 'relevance', filter = 'all' } = {}) {
  if (!Array.isArray(songs)) return [];
  const filtered = songs.filter(song => matchesSearchFilter(song, filter));

  if (order === 'viewCount') {
    return filtered
      .map((song, index) => ({ song, index, key: Number(song.viewCount) || 0 }))
      .sort((a, b) => (b.key - a.key) || (a.index - b.index))
      .map(entry => entry.song);
  }

  if (order === 'date') {
    return filtered
      .map((song, index) => ({ song, index, key: Date.parse(song.publishedAt) || 0 }))
      .sort((a, b) => (b.key - a.key) || (a.index - b.index))
      .map(entry => entry.song);
  }

  const foldedQuery = foldText(query || '');
  const queryTokens = [...new Set(tokenize(foldedQuery))];
  const queryVariants = getQueryVariantState(foldedQuery);

  return filtered
    .map((song, index) => ({
      song,
      index,
      score: scoreTrackRelevance(song, foldedQuery, queryTokens, queryVariants),
    }))
    .sort((a, b) => (b.score - a.score) || (a.index - b.index))
    .map(entry => entry.song);
}
