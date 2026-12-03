"use client";

import { artworkImageClass } from '@/lib/artwork';
import { decodeSongTitle } from '@/lib/song-title';
import MotionList from '@/components/MotionList';

import { Eye, Loader2, Music2, Sparkles } from 'lucide-react';
import Image from 'next/image';
import { useState, useCallback, useRef, useEffect } from 'react';
import { formatViewCount } from '@/lib/i18n';
import { useMusicStore } from '@/lib/store';

/* ── Data ─────────────────────────────────────────────── */
const MOODS = [
  { key: 'chill',    label: 'Chill',     query: 'chill music relaxing',     color: '#d4d4d8' },
  { key: 'feelgood', label: 'Feel good', query: 'feel good happy music',    color: '#d4d4d8' },
  { key: 'party',    label: 'Party',     query: 'party music dance hits',   color: '#f59e0b' },
  { key: 'sleep',    label: 'Sleep',     query: 'sleep music calm ambient', color: '#a1a1aa' },
  { key: 'commute',  label: 'Commute',   query: 'commute music energy',     color: '#f87171' },
  { key: 'focus',    label: 'Focus',     query: 'focus study music lofi',   color: '#34d399' },
  { key: 'romance',  label: 'Romance',   query: 'romantic love songs',      color: '#e4e4e7' },
  { key: 'workout',  label: 'Workout',   query: 'workout gym music',        color: '#fb923c' },
  { key: 'energize', label: 'Energize',  query: 'energizing upbeat music',  color: '#facc15' },
  { key: 'gaming',   label: 'Gaming',    query: 'gaming music epic',        color: '#4ade80' },
  { key: 'sad',      label: 'Sad',       query: 'sad emotional music',      color: '#94a3b8' },
];

const GENRES = [
  { key: 'african',    label: 'African',              query: 'african music hits',           color: '#f59e0b' },
  { key: 'bollywood',  label: 'Bollywood & Indian',   query: 'bollywood hindi songs',        color: '#f87171' },
  { key: 'dance',      label: 'Dance & Electronic',   query: 'dance electronic edm',         color: '#d4d4d8' },
  { key: 'folk',       label: 'Folk & Acoustic',      query: 'folk acoustic guitar music',   color: '#a3e635' },
  { key: 'indonesian', label: 'Indonesian',           query: 'lagu indonesia hits',          color: '#4ade80' },
  { key: 'kpop',       label: 'K-Pop',                query: 'kpop hit songs',               color: '#e4e4e7' },
  { key: 'metal',      label: 'Metal',                query: 'heavy metal rock music',       color: '#94a3b8' },
  { key: 'reggae',     label: 'Reggae & Caribbean',   query: 'reggae caribbean music',       color: '#fbbf24' },
  { key: 'soundtrack', label: 'Soundtrack & Musical', query: 'movie soundtrack music',       color: '#d4d4d8' },
  { key: 'arabic',     label: 'Arabic',               query: 'arabic music hits',            color: '#34d399' },
  { key: 'classical',  label: 'Classical',            query: 'classical music orchestra',    color: '#a1a1aa' },
  { key: 'decades',    label: 'Decades',              query: '80s 90s 2000s hits music',    color: '#fb923c' },
  { key: 'hiphop',     label: 'Hip-hop',              query: 'hip hop rap music',            color: '#facc15' },
  { key: 'jpop',       label: 'J-Pop',                query: 'jpop japanese music',          color: '#e4e4e7' },
  { key: 'latin',      label: 'Latin',                query: 'latin music salsa reggaeton',  color: '#f87171' },
  { key: 'pop',        label: 'Pop',                  query: 'pop music hits 2024',          color: '#d4d4d8' },
  { key: 'rock',       label: 'Rock',                 query: 'rock music classic hits',      color: '#e2e8f0' },
  { key: 'thai',       label: 'Thai',                 query: 'thai music hits',              color: '#4ade80' },
  { key: 'blues',      label: 'Blues',                query: 'blues music soul',             color: '#a1a1aa' },
  { key: 'country',    label: 'Country & Americana',  query: 'country music americana',      color: '#f59e0b' },
  { key: 'family',     label: 'Family',               query: 'family kids music fun',        color: '#86efac' },
  { key: 'indie',      label: 'Indie & Alternative',  query: 'indie alternative music',      color: '#d4d4d8' },
  { key: 'jazz',       label: 'Jazz',                 query: 'jazz music smooth',            color: '#fcd34d' },
  { key: 'mandopop',   label: 'Mandopop & Cantopop',  query: 'mandopop cantopop hits',       color: '#e4e4e7' },
  { key: 'rnb',        label: 'R&B & Soul',           query: 'rnb soul music hits',          color: '#d4d4d8' },
  { key: 'seasonal',   label: 'Seasonal',             query: 'seasonal holiday music',       color: '#6ee7b7' },
];

/* ── Pill button — box style with left colour bar ──────── */
function GenrePill({ item, isActive, onClick }) {
  const [hovered, setHovered] = useState(false);

  const base = {
    display: 'flex',
    alignItems: 'center',
    gap: '10px',
    padding: '10px 14px',
    borderRadius: '8px',
    border: `1px solid ${isActive ? 'var(--border-strong)' : 'var(--border)'}`,
    background: isActive
      ? 'var(--surface-hover)'
      : hovered
        ? 'var(--surface-hover)'
        : 'var(--surface)',
    color: 'var(--app-text)',
    minHeight: 44,
    fontSize: '0.82rem',
    fontWeight: 600,
    cursor: 'pointer',
    transition: 'background 150ms ease, border-color 150ms ease',
    textAlign: 'left',
    minWidth: 0,
  };

  const bar = {
    width: '3px',
    height: '18px',
    borderRadius: '2px',
    flexShrink: 0,
    background: item.color,
    opacity: isActive || hovered ? 1 : 0.7,
  };

  return (
    <button
      type="button"
      aria-pressed={isActive}
      onClick={() => onClick(item)}
      onMouseEnter={() => setHovered(true)}
      onMouseLeave={() => setHovered(false)}
      style={base}
    >
      <span style={bar} />
      <span style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
        {item.label}
      </span>
    </button>
  );
}

/* ── Song card inside results ─────────────────────────── */
function ExploreSongCard({ song, playlist }) {
  const { startPlayback, setViewingSong } = useMusicStore();
  const [hovered, setHovered] = useState(false);

  return (
    <article
      onClick={() => { setViewingSong(song, playlist); }}
      onDoubleClick={() => { startPlayback(song, playlist); }}
      onMouseEnter={() => setHovered(true)}
      onMouseLeave={() => setHovered(false)}
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: '10px',
        padding: '6px 8px',
        borderRadius: '10px',
        cursor: 'pointer',
        background: hovered ? 'var(--surface-hover)' : 'transparent',
        transform: hovered ? 'translateX(3px)' : 'translateX(0)',
        transition: 'background 150ms ease, transform 150ms ease',
      }}
    >
      {/* Thumbnail */}
      <div style={{
        position: 'relative', width: 48, height: 48,
        borderRadius: 8, overflow: 'hidden', flexShrink: 0,
        background: 'var(--surface-strong)',
      }}>
        {song.thumbnail && (
          <Image src={song.thumbnail} alt="" fill sizes="48px" className={artworkImageClass(song.thumbnail, 'object-cover')} />
        )}
      </div>
      {/* Info */}
      <div style={{ minWidth: 0, flex: 1 }}>
        <p
          style={{
            fontSize: '0.78rem', fontWeight: 600, color: 'var(--app-text)',
            display: '-webkit-box', WebkitLineClamp: 2, WebkitBoxOrient: 'vertical',
            overflow: 'hidden', lineHeight: 1.3, transition: 'color 150ms ease',
            margin: 0,
          }}>{decodeSongTitle(song.title)}</p>
        <p style={{ fontSize: '0.68rem', color: '#94a3b8', marginTop: 2, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
          {song.artist}{song.viewCount ? ` · ${formatViewCount(song.viewCount, 'vi')}` : ''}
        </p>
      </div>
    </article>
  );
}

/* ── Results panel ────────────────────────────────────── */
function ExploreResults({ selected, songs, newestSongs, loading, unavailable }) {
  if (!selected) return null;
  const unavailableText = 'Nguồn nhạc tạm thời quá tải hoặc đã hết hạn mức trong ngày. Vui lòng thử lại sau.';

  return (
    <div style={{
      marginTop: '1rem',
      background: 'var(--surface)',
      border: '1px solid var(--border)',
      borderRadius: '16px',
      overflow: 'hidden',
      animation: 'ge-fadein 250ms ease',
    }}>
      {/* Header */}
      <div style={{
        display: 'flex', alignItems: 'center', gap: 8,
        padding: '14px 20px 12px',
        borderBottom: '1px solid var(--border)',
      }}>
        <Music2 size={16} style={{ color: 'var(--app-text)', flexShrink: 0 }} />
        <span style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--app-text)' }}>
          Nhạc theo thể loại:{' '}
          <strong style={{ color: 'var(--app-text)' }}>{selected.label}</strong>
        </span>
      </div>

      {loading ? (
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 10, padding: '2.5rem', color: 'var(--muted-text)', fontSize: '0.875rem' }}>
          <Loader2 size={24} style={{ animation: 'spin 1s linear infinite', color: 'var(--app-text)' }} />
          Đang tải nhạc...
        </div>
      ) : (
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr' }}>
          {/* Most viewed */}
          <div style={{ padding: '14px 16px 18px', borderRight: '1px solid var(--border)' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 12, fontSize: '0.78rem', fontWeight: 700, color: 'var(--app-text)' }}>
              <Eye size={14} />Xem nhiều nhất
            </div>
            {unavailable?.mostViewed ? (
              <p role="alert" style={{ fontSize: '0.8rem', color: 'var(--muted-text)' }}>{unavailableText}</p>
            ) : songs.length === 0
              ? <p style={{ fontSize: '0.8rem', color: 'var(--muted-text)' }}>Không có kết quả</p>
              : <MotionList animationKey={songs.map((song) => song.id).join('|')}>
                  {songs.map(s => <ExploreSongCard key={s.id} song={s} playlist={songs} />)}
                </MotionList>
            }
          </div>
          {/* Newest */}
          <div style={{ padding: '14px 16px 18px' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 12, fontSize: '0.78rem', fontWeight: 700, color: 'var(--app-text)' }}>
              <Sparkles size={14} />Mới nhất
            </div>
            {unavailable?.newest ? (
              <p role="alert" style={{ fontSize: '0.8rem', color: 'var(--muted-text)' }}>{unavailableText}</p>
            ) : newestSongs.length === 0
              ? <p style={{ fontSize: '0.8rem', color: 'var(--muted-text)' }}>Không có kết quả</p>
              : <MotionList animationKey={newestSongs.map((song) => song.id).join('|')}>
                  {newestSongs.map(s => <ExploreSongCard key={s.id} song={s} playlist={newestSongs} />)}
                </MotionList>
            }
          </div>
        </div>
      )}
    </div>
  );
}

/* ── Main component ───────────────────────────────────── */
export default function GenreExplorer() {
  const [selected, setSelected] = useState(null);
  const [songs, setSongs] = useState([]);
  const [newestSongs, setNewestSongs] = useState([]);
  const [unavailable, setUnavailable] = useState({ mostViewed: false, newest: false });
  const [loading, setLoading] = useState(false);
  const [mounted, setMounted] = useState(false);
  const requestRef = useRef(null);
  useEffect(() => {
    setMounted(true);
    return () => requestRef.current?.abort();
  }, []);

  const handleSelect = useCallback(async (item) => {
    requestRef.current?.abort();
    if (selected?.key === item.key) {
      setSelected(null); setSongs([]); setNewestSongs([]);
      setUnavailable({ mostViewed: false, newest: false });
      setLoading(false);
      return;
    }
    const controller = new AbortController();
    requestRef.current = controller;
    setSelected(item); setSongs([]); setNewestSongs([]);
    setUnavailable({ mostViewed: false, newest: false });
    setLoading(true);
    try {
      const [vRes, nRes] = await Promise.all([
        fetch(`/api/explore?q=${encodeURIComponent(item.query)}&order=viewCount`, { signal: controller.signal }),
        fetch(`/api/explore?q=${encodeURIComponent(item.query)}&order=date`, { signal: controller.signal }),
      ]);
      const [vData, nData] = await Promise.all([
        vRes.ok ? vRes.json() : Promise.resolve(null),
        nRes.ok ? nRes.json() : Promise.resolve(null),
      ]);
      if (controller.signal.aborted) return;
      setSongs(vData?.items || []);
      setNewestSongs(nData?.items || []);
      setUnavailable({ mostViewed: !vRes.ok, newest: !nRes.ok });
    } catch {
      if (controller.signal.aborted) return;
      setSongs([]); setNewestSongs([]);
      setUnavailable({ mostViewed: true, newest: true });
    } finally {
      if (!controller.signal.aborted) setLoading(false);
    }
  }, [selected]);

  const divider = {
    height: 1, background: 'rgba(148,163,184,0.16)',
    margin: '2rem 0',
  };
  const eyebrow = {
    fontSize: '0.65rem', fontWeight: 700,
    letterSpacing: '0.18em', textTransform: 'uppercase',
    color: '#64748b', marginBottom: '1rem',
  };
  const groupTitle = {
    fontSize: '1.1rem', fontWeight: 800,
    color: 'var(--app-text)', marginBottom: '0.85rem', lineHeight: 1.2,
  };
  const grid = {
    display: 'grid',
    gridTemplateColumns: 'repeat(auto-fill, minmax(140px, 1fr))',
    gap: '8px',
  };

  return (
    <>
      <style>{`
        @keyframes ge-fadein {
          from { opacity: 0; transform: translateY(8px); }
          to   { opacity: 1; transform: translateY(0); }
        }
        @keyframes spin {
          from { transform: rotate(0deg); }
          to   { transform: rotate(360deg); }
        }
      `}</style>

      <section
        {...(mounted ? { 'data-motion-section': '' } : {})}
        className="genre-explorer mx-auto max-w-[80rem] px-6 pb-10"
        style={{ maxWidth: '80rem' }}
      >
        <div style={divider} />

        {/* Eyebrow */}
        <p style={eyebrow}>LET&apos;S PICK A PLAYLIST FOR YOU</p>

        {/* Moods */}
        <div style={{ marginBottom: '1.75rem' }}>
          <h2 style={groupTitle}>Moods &amp; Moment</h2>
          <div style={grid}>
            {MOODS.map(item => (
              <GenrePill
                key={item.key}
                item={item}
                isActive={selected?.key === item.key}
                onClick={handleSelect}
              />
            ))}
          </div>
        </div>

        {/* Genre */}
        <div style={{ marginBottom: '1.25rem' }}>
          <h2 style={groupTitle}>Genre</h2>
          <div style={grid}>
            {GENRES.map(item => (
              <GenrePill
                key={item.key}
                item={item}
                isActive={selected?.key === item.key}
                onClick={handleSelect}
              />
            ))}
          </div>
        </div>

        {/* Results */}
        <ExploreResults
          selected={selected}
          songs={songs}
          newestSongs={newestSongs}
          loading={loading}
          unavailable={unavailable}
        />

        {/* Footer */}
        <footer style={{
          marginTop: '2rem',
          paddingTop: '1.25rem',
          borderTop: '1px solid var(--border)',
          textAlign: 'center',
        }}>
          <span style={{
            fontSize: '0.75rem', fontWeight: 500,
            color: 'var(--muted-text)',
            letterSpacing: '0.03em',
          }}>
            @2026 BCMusic · Made by ThanhDat
          </span>
        </footer>
      </section>
    </>
  );
}
