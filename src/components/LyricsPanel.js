"use client";

import { useEffect, useMemo, useRef, useState } from 'react';
import { AudioLines, Loader2, RefreshCw, RotateCcw, Search } from 'lucide-react';
import { activeLineAt, lyricsMetadata } from '@/lib/lyrics';

const OVERRIDES_KEY = 'bcmusic-lyrics-overrides';
const SONG_ID_RE = /^[A-Za-z0-9_-]{1,128}$/;
// Slight visual lead compensates for smooth-scroll and render latency so active lines land on beat.
const LYRIC_SYNC_LEAD_SECONDS = 0.35;
const MANUAL_SCROLL_RESUME_MS = 4000;
const EMPTY_LINES = [];

const messages = {
  vi: {
    title: 'Lời bài hát', loading: 'Đang tìm lời bài hát…', unavailable: 'Chưa tìm thấy lời phù hợp',
    hint: 'Lời sẽ xuất hiện ở đây khi có bản khớp với bài đang phát.', error: 'Chưa kết nối được nguồn lời',
    retry: 'Thử lại', instrumental: 'Thả mình vào giai điệu.', instrumentalHint: 'Bản nhạc này không có lời.',
    synced: 'Đồng bộ theo dòng', plain: 'Lời chưa có thời gian đồng bộ', follow: 'Theo dõi lời',
    interlude: 'Nhạc dạo', seek: 'Phát từ câu này', searchOther: 'Tìm theo tên khác',
    titlePlaceholder: 'Tên bài hát', artistPlaceholder: 'Nghệ sĩ', submitSearch: 'Tìm lời', resetSearch: 'Đặt lại',
  },
  en: {
    title: 'Lyrics', loading: 'Finding the lyrics…', unavailable: 'No matching lyrics yet',
    hint: 'Lyrics will appear here when a matching recording is available.', error: 'Lyrics are temporarily unavailable',
    retry: 'Try again', instrumental: 'Just you and the music.', instrumentalHint: 'This recording is instrumental.',
    synced: 'Line-synced lyrics', plain: 'Lyrics without timing', follow: 'Follow lyrics',
    interlude: 'Instrumental', seek: 'Play from this line', searchOther: 'Search another title',
    titlePlaceholder: 'Song title', artistPlaceholder: 'Artist', submitSearch: 'Search', resetSearch: 'Reset',
  },
};
const providerLinks = new Map([['LRCLIB', 'https://lrclib.net'], ['lyrics.ovh', 'https://lyrics.ovh']]);

function readOverrides() {
  if (typeof localStorage === 'undefined') return {};
  try {
    const raw = JSON.parse(localStorage.getItem(OVERRIDES_KEY) || '{}');
    return raw && typeof raw === 'object' && !Array.isArray(raw) ? raw : {};
  } catch {
    return {};
  }
}

function persistOverrides(map) {
  if (typeof localStorage === 'undefined') return;
  try {
    const entries = Object.entries(map).slice(-100);
    localStorage.setItem(OVERRIDES_KEY, JSON.stringify(Object.fromEntries(entries)));
  } catch {
    // Ignore private-mode or quota storage errors.
  }
}

export default function LyricsPanel({ song, duration, currentTime, language, compact = false }) {
  const copy = messages[language] || messages.en;
  const songId = song?.id;
  const metadata = useMemo(() => lyricsMetadata(song, duration), [song, duration]);
  const [overrides, setOverrides] = useState(readOverrides);
  const override = songId ? overrides[songId] : null;
  const lookupTitle = override?.title || metadata.title;
  const lookupArtist = override?.artist || metadata.artist;
  const [editingSongId, setEditingSongId] = useState(null);
  const [draft, setDraft] = useState({ title: '', artist: '' });
  const [response, setResponse] = useState(null);
  const [retry, setRetry] = useState(0);
  const [follow, setFollow] = useState(true);
  const active = useRef(null);
  const scroll = useRef(null);
  const resumeTimer = useRef(null);
  const pinnedOff = useRef(false);
  const editing = Boolean(songId && editingSongId === songId);
  const usePointer = Boolean(!override && songId && SONG_ID_RE.test(songId));
  const key = JSON.stringify([songId, lookupTitle, lookupArtist, metadata.duration, usePointer, retry]);
  const canLookup = Boolean(lookupTitle && lookupArtist);
  const result = response?.key === key ? response.data : null;
  const fallback = typeof song?.lyrics === 'string' && song.lyrics.trim()
    ? { status: 'plain', plainLyrics: song.lyrics, lines: [], source: null } : null;
  const data = result?.status === 'synced' || result?.status === 'instrumental' || result?.plainLyrics
    ? result : fallback || result;
  const syncedLines = data?.status === 'synced' ? data.lines : null;
  const lines = syncedLines || EMPTY_LINES;
  const effectiveTime = currentTime > 0 ? currentTime + LYRIC_SYNC_LEAD_SECONDS : currentTime;
  const activeIndex = compact ? -1 : activeLineAt(lines, effectiveTime);
  const loading = canLookup && !result;
  const sourceUrl = providerLinks.get(data?.source);

  const clearResumeTimer = () => {
    if (resumeTimer.current) {
      clearTimeout(resumeTimer.current);
      resumeTimer.current = null;
    }
  };

  const pauseTemporarily = () => {
    setFollow(false);
    clearResumeTimer();
    if (!pinnedOff.current) {
      resumeTimer.current = setTimeout(() => {
        resumeTimer.current = null;
        if (!pinnedOff.current) setFollow(true);
      }, MANUAL_SCROLL_RESUME_MS);
    }
  };

  const resumeFollow = () => {
    pinnedOff.current = false;
    clearResumeTimer();
    setFollow(true);
  };

  const toggleFollowButton = () => {
    clearResumeTimer();
    const next = !follow;
    pinnedOff.current = !next;
    setFollow(next);
  };

  useEffect(() => () => {
    if (resumeTimer.current) clearTimeout(resumeTimer.current);
  }, []);

  useEffect(() => {
    if (!canLookup || typeof fetch !== 'function') return;
    const controller = new AbortController();
    const parameters = new URLSearchParams({
      title: lookupTitle,
      artist: lookupArtist,
      duration: String(metadata.duration),
      ...(usePointer ? { songId } : {}),
    });
    fetch(`/api/lyrics?${parameters}`, { signal: controller.signal })
      .then(async res => {
        if (!res.ok) throw new Error('lyrics_unavailable');
        return res.json();
      })
      .then(value => {
        if (!controller.signal.aborted) setResponse({ key, data: value });
      })
      .catch(() => {
        if (!controller.signal.aborted) setResponse({ key, data: { status: 'error', lines: [] } });
      });
    return () => controller.abort();
  }, [key, canLookup, lookupTitle, lookupArtist, metadata.duration, usePointer, songId]);

  useEffect(() => {
    if (compact || !follow || !active.current || !scroll.current || activeIndex < 0) return;
    const container = scroll.current.getBoundingClientRect();
    if (container.height <= 0) return;
    const reduced = typeof window !== 'undefined' && typeof window.matchMedia === 'function'
      && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const line = active.current.getBoundingClientRect();
    scroll.current.scrollTo?.({
      top: scroll.current.scrollTop + line.top - container.top - (container.height - line.height) / 2,
      behavior: reduced ? 'instant' : 'smooth',
    });
  }, [activeIndex, follow, compact, syncedLines]);

  const toggleSearch = () => {
    if (editing) {
      setEditingSongId(null);
    } else if (songId) {
      setDraft({ title: lookupTitle, artist: lookupArtist });
      setEditingSongId(songId);
    }
  };

  const applyOverride = event => {
    event.preventDefault();
    const nextTitle = draft.title.trim();
    const nextArtist = draft.artist.trim();
    if (!songId || !nextTitle || !nextArtist) return;
    const next = { ...overrides, [songId]: { title: nextTitle.slice(0, 250), artist: nextArtist.slice(0, 250) } };
    setOverrides(next);
    persistOverrides(next);
    setEditingSongId(null);
    resumeFollow();
  };

  const resetOverride = () => {
    if (!songId) return;
    const next = { ...overrides };
    delete next[songId];
    setOverrides(next);
    persistOverrides(next);
    setEditingSongId(null);
    resumeFollow();
  };

  return (
    <section className={`focus-lyrics${compact ? ' focus-lyrics--compact' : ''}`} aria-label={copy.title}>
      <header className="focus-lyrics-heading">
        <div>
          <h2>{copy.title}</h2>
          {sourceUrl && <a href={sourceUrl} target="_blank" rel="noopener noreferrer">{data.source}</a>}
        </div>
        <div className="focus-lyrics-actions">
          {songId && (
            <button type="button" className="focus-pill" aria-expanded={editing} onClick={toggleSearch}>
              <Search size={12} />{copy.searchOther}
            </button>
          )}
          {override && (
            <button type="button" className="focus-pill" onClick={resetOverride}>
              <RotateCcw size={12} />{copy.resetSearch}
            </button>
          )}
          {!compact && lines.length > 0 && (
            <button type="button" className="focus-pill" aria-pressed={follow} onClick={toggleFollowButton}>{copy.follow}</button>
          )}
        </div>
      </header>

      {editing && (
        <form className="focus-lyrics-search" onSubmit={applyOverride}>
          <input
            type="text"
            value={draft.title}
            maxLength={250}
            placeholder={copy.titlePlaceholder}
            aria-label={copy.titlePlaceholder}
            onChange={event => setDraft(prev => ({ ...prev, title: event.target.value }))}
          />
          <input
            type="text"
            value={draft.artist}
            maxLength={250}
            placeholder={copy.artistPlaceholder}
            aria-label={copy.artistPlaceholder}
            onChange={event => setDraft(prev => ({ ...prev, artist: event.target.value }))}
          />
          <button type="submit" className="focus-pill">{copy.submitSearch}</button>
        </form>
      )}

      <div ref={scroll} className="focus-lyrics-scroll" tabIndex={0} aria-label={copy.title} onWheel={pauseTemporarily} onTouchStart={pauseTemporarily}>
        {lines.length > 0 ? (
          <div className="focus-lyrics-lines">
            {lines.map((line, index) => (
              compact ? (
                <p key={`${line.time}-${index}`} className="focus-lyric-line focus-lyric-line--static">
                  {line.text || <span className="focus-interlude">{copy.interlude}</span>}
                </p>
              ) : (
                <button key={`${line.time}-${index}`} type="button"
                  ref={index === activeIndex ? active : null}
                  className={`focus-lyric-line${index === activeIndex ? ' focus-lyric-line--active' : ''}`}
                  aria-current={index === activeIndex ? 'true' : undefined}
                  title={copy.seek}
                  onFocus={event => { if (event?.currentTarget?.matches?.(':focus-visible')) pauseTemporarily(); }}
                  onClick={() => {
                    resumeFollow();
                    window.dispatchEvent(new CustomEvent('bcmusic:seekto', { detail: { time: line.time } }));
                  }}>
                  {line.text || <span className="focus-interlude">{copy.interlude}</span>}
                </button>
              )
            ))}
          </div>
        ) : data?.plainLyrics ? (
          <div className="focus-plain-lyrics">{data.plainLyrics}</div>
        ) : (
          <div className="focus-lyrics-empty" role="status">
            {loading ? <Loader2 size={compact ? 22 : 30} className="focus-loading-icon" /> : <AudioLines size={compact ? 24 : 34} strokeWidth={1.3} />}
            <h3>{loading ? copy.loading : data?.status === 'instrumental' ? copy.instrumental : data?.status === 'error' ? copy.error : copy.unavailable}</h3>
            <p>{data?.status === 'instrumental' ? copy.instrumentalHint : copy.hint}</p>
            {data?.status === 'error' && (
              <div className="focus-lyrics-empty-actions">
                <button type="button" className="focus-pill" onClick={() => setRetry(value => value + 1)}><RefreshCw size={14} />{copy.retry}</button>
                {songId && <button type="button" className="focus-pill" onClick={toggleSearch}><Search size={14} />{copy.searchOther}</button>}
              </div>
            )}
            {data?.status === 'unavailable' && songId && (
              <div className="focus-lyrics-empty-actions">
                <button type="button" className="focus-pill" onClick={toggleSearch}><Search size={14} />{copy.searchOther}</button>
              </div>
            )}
          </div>
        )}
      </div>
      <p className="focus-lyrics-caption">{lines.length ? copy.synced : data?.plainLyrics ? copy.plain : ''}</p>
    </section>
  );
}
