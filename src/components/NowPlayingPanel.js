"use client";

import { ChevronDown, Heart, ListMusic, Music2 } from 'lucide-react';
import Image from 'next/image';
import { useSession } from 'next-auth/react';
import { useEffect, useRef, useState } from 'react';
import { artworkImageClass, highResYouTubeCandidates } from '@/lib/artwork';
import { getDictionary } from '@/lib/i18n';
import { decodeSongTitle } from '@/lib/song-title';
import { useMusicStore, useSettingsStore } from '@/lib/store';
import { safeBackgroundImageUrl } from '@/lib/url-policy';
import { useResolvedBackgroundUrl } from '@/lib/wallpaper-storage';
import LyricsPanel from '@/components/LyricsPanel';
import NowPlayingDetails from '@/components/NowPlayingDetails';

export default function NowPlayingPanel() {
  const { data: session } = useSession();
  const {
    currentSong, playlist, startPlayback, nowPlayingOpen, setNowPlayingOpen,
    favorites, addFavorite, removeFavorite,
  } = useMusicStore();
  const language = useSettingsStore(state => state.language);
  const dynamicBackground = useSettingsStore(state => state.dynamicBackground);
  const backgroundMode = useSettingsStore(state => state.backgroundMode);
  const customBackgroundImage = useSettingsStore(state => state.customBackgroundImage);
  const customBackgroundBlur = useSettingsStore(state => state.customBackgroundBlur);
  const bgMode = backgroundMode || (dynamicBackground === false ? 'off' : 'dynamic');
  const hasCustomBg = bgMode === 'custom' && Boolean(safeBackgroundImageUrl(customBackgroundImage));
  const customBgSrc = useResolvedBackgroundUrl(hasCustomBg ? customBackgroundImage : null);
  const t = getDictionary(language);
  const vi = language === 'vi';
  const [view, setView] = useState('lyrics');
  const [playState, setPlayState] = useState(null);
  const [timing, setTiming] = useState(null);
  const [playbackError, setPlaybackError] = useState(null);
  const [bgLayers, setBgLayers] = useState(() => ({ active: currentSong?.thumbnail || null, previous: null }));
  const [coverState, setCoverState] = useState({ source: null, index: 0 });
  const [tabHidden, setTabHidden] = useState(() => (typeof document !== 'undefined' ? Boolean(document.hidden) : false));
  const dialog = useRef(null);
  const hasSong = Boolean(currentSong);
  const currentThumb = currentSong?.thumbnail || null;
  if (currentThumb !== bgLayers.active) {
    setBgLayers({ active: currentThumb, previous: bgLayers.active });
  }
  const coverCandidates = highResYouTubeCandidates(currentThumb);
  const coverIndex = coverState.source === currentThumb ? coverState.index : 0;
  const coverSrc = coverCandidates[Math.min(coverIndex, coverCandidates.length - 1)] || null;
  const advanceCover = () => {
    setCoverState(prev => {
      const idx = prev.source === currentThumb ? prev.index : 0;
      if (idx >= coverCandidates.length - 1) return prev;
      return { source: currentThumb, index: idx + 1 };
    });
  };
  const handleCoverLoad = (event) => {
    // YouTube serves a 120x90 grey stub when maxresdefault/sddefault is unavailable.
    const width = event?.currentTarget?.naturalWidth;
    if (width > 0 && width <= 120) advanceCover();
  };
  const isPlaying = playState?.songId === currentSong?.id && Boolean(playState?.isPlaying);
  const currentTime = timing && timing.songId === currentSong?.id ? timing.currentTime : 0;
  const duration = timing && timing.songId === currentSong?.id && timing.duration > 0
    ? timing.duration
    : Number(currentSong?.durationSeconds) || 0;
  const lyricsDuration = Number(currentSong?.durationSeconds) || Math.round(duration);

  useEffect(() => {
    const doc = typeof document !== 'undefined' ? document : null;
    const onPlayState = event => setPlayState(event.detail);
    const onTimeUpdate = event => setTiming(event.detail);
    const onError = event => setPlaybackError(event.detail);
    const onVisibility = () => { if (doc) setTabHidden(Boolean(doc.hidden)); };
    window.addEventListener('bcmusic:playstate', onPlayState);
    window.addEventListener('bcmusic:timeupdate', onTimeUpdate);
    window.addEventListener('bcmusic:playerror', onError);
    doc?.addEventListener?.('visibilitychange', onVisibility);
    if (window.dispatchEvent && typeof CustomEvent === 'function') {
      window.dispatchEvent(new CustomEvent('bcmusic:requestplaystate'));
    }
    return () => {
      window.removeEventListener('bcmusic:playstate', onPlayState);
      window.removeEventListener('bcmusic:timeupdate', onTimeUpdate);
      window.removeEventListener('bcmusic:playerror', onError);
      doc?.removeEventListener?.('visibilitychange', onVisibility);
    };
  }, []);

  useEffect(() => {
    if (!bgLayers.previous) return undefined;
    const timer = setTimeout(() => {
      setBgLayers(prev => (prev.previous ? { ...prev, previous: null } : prev));
    }, 850);
    return () => clearTimeout(timer);
  }, [bgLayers.previous, bgLayers.active]);

  useEffect(() => {
    if (!nowPlayingOpen || !hasSong || !dialog.current) return;
    const element = dialog.current;
    const previousFocus = document.activeElement;
    const previousOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    // Non-modal dialog keeps the persistent bottom Player bar visible and interactive above z-index 72.
    if (!element.open) {
      if (typeof element.show === 'function') element.show();
      else element.open = true;
    }
    const onKeyDown = (event) => {
      if (event.key === 'Escape') setNowPlayingOpen(false);
    };
    window.addEventListener('keydown', onKeyDown);
    return () => {
      window.removeEventListener('keydown', onKeyDown);
      if (element.open) element.close();
      document.body.style.overflow = previousOverflow;
      if (previousFocus?.isConnected) previousFocus.focus({ preventScroll: true });
    };
  }, [nowPlayingOpen, hasSong, setNowPlayingOpen]);

  const isFavorited = favorites?.some(song => song.id === currentSong?.id);
  const favorite = async () => {
    if (!session?.user?.id) {
      alert(vi ? 'Vui lòng đăng nhập để lưu bài hát yêu thích!' : 'Please sign in to favorite songs!');
      return;
    }
    try {
      const result = await fetch(isFavorited ? `/api/favorites?songId=${encodeURIComponent(currentSong.id)}` : '/api/favorites', {
        method: isFavorited ? 'DELETE' : 'POST',
        ...(isFavorited ? {} : { headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ song: currentSong }) }),
      });
      if (result.ok) {
        if (isFavorited) removeFavorite(currentSong.id);
        else addFavorite(currentSong);
      }
    } catch (error) { console.error('Unable to update favorite', error); }
  };

  if (!currentSong || !nowPlayingOpen) return null;
  const title = decodeSongTitle(currentSong.title);
  const artist = decodeSongTitle(currentSong.artist);
  const tabs = [
    ['lyrics', vi ? 'Lời bài hát' : 'Lyrics'],
    ['queue', vi ? 'Tiếp theo' : 'Up next'],
    ['info', vi ? 'Thông tin' : 'Details'],
  ];
  const close = () => setNowPlayingOpen(false);

  const customBlur = Number.isFinite(Number(customBackgroundBlur))
    ? Math.min(80, Math.max(0, Number(customBackgroundBlur)))
    : 18;

  return (
    <dialog ref={dialog} className="focus-player" aria-label={vi ? 'Trình phát nhạc' : 'Music player'}
      data-playing={String(isPlaying && !tabHidden)}
      onCancel={event => { event.preventDefault(); close(); }}>
      {bgMode !== 'off' && dynamicBackground !== false && (
        <div className="focus-player-background" aria-hidden="true">
          {hasCustomBg ? (
            customBgSrc && (
              // eslint-disable-next-line @next/next/no-img-element
              <img
                src={customBgSrc}
                alt=""
                decoding="async"
                draggable={false}
                className="dynamic-bg-custom-img"
                style={
                  customBlur > 0
                    ? { filter: `blur(${customBlur}px) saturate(1.08)`, transform: `scale(${(1 + customBlur * 0.0028).toFixed(3)})` }
                    : { filter: 'none', transform: 'none' }
                }
              />
            )
          ) : (
            <>
              {bgLayers.previous && <Image key={`prev-${bgLayers.previous}`} src={bgLayers.previous} alt="" fill sizes="640px" className="focus-background-image focus-background-image--previous" />}
              {bgLayers.active && <Image key={`curr-${bgLayers.active}`} src={bgLayers.active} alt="" fill sizes="640px" className="focus-background-image focus-background-image--current" />}
            </>
          )}
        </div>
      )}
      <div className="focus-player-shade" aria-hidden="true" />
      <header className="focus-player-header">
        <button type="button" className="focus-icon-button" aria-label={t.nowPlaying.close} onClick={close} autoFocus><ChevronDown size={23} /></button>
        <div className="focus-player-brand"><span>BCMusic</span><span>{t.nowPlaying.title}</span></div>
        <span className="focus-player-source">{currentSong.source === 'soundcloud' ? 'SoundCloud' : 'YouTube'}</span>
      </header>

      <div className="focus-player-stage">
        <section className="focus-player-record" aria-label={vi ? 'Thông tin bài đang phát' : 'Now playing track'}>
          <div className="focus-player-artwork">
            {coverSrc
              ? <Image key={coverSrc} src={coverSrc} alt={title} fill sizes="(max-width: 767px) 80vw, 440px" unoptimized className={artworkImageClass(coverSrc, 'focus-cover-image')} onError={advanceCover} onLoad={handleCoverLoad} priority />
              : <Music2 size={72} strokeWidth={1} />}
            <button type="button" className={`focus-artwork-favorite${isFavorited ? ' focus-artwork-favorite--active' : ''}`}
              aria-label={vi ? 'Yêu thích' : 'Favourite'} aria-pressed={isFavorited} onClick={favorite}>
              <Heart size={17} fill={isFavorited ? 'currentColor' : 'none'} />
            </button>
          </div>
          <div className="focus-player-track">
            <h1>{title}</h1>
            <p>{artist}</p>
            {playbackError?.songId === currentSong.id && playbackError.code && <p className="focus-player-error" role="status">{vi ? 'YouTube không phát được video này. Hãy thử bài khác.' : 'YouTube cannot play this recording. Try another track.'}</p>}
          </div>
        </section>

        <section className="focus-player-reading">
          <nav className="focus-player-tabs" aria-label={vi ? 'Nội dung trình phát' : 'Player view'}>
            {tabs.map(([id, label]) => <button type="button" key={id} aria-pressed={view === id} onClick={() => setView(id)}>{label}</button>)}
          </nav>
          {view === 'lyrics' ? <LyricsPanel key={currentSong.id} song={currentSong} duration={lyricsDuration} currentTime={currentTime || 0} language={language} />
            : view === 'info' ? <div className="focus-secondary-scroll"><NowPlayingDetails song={currentSong} language={language} /></div>
            : <div className="focus-secondary-scroll focus-queue"><h2><ListMusic size={21} />{vi ? 'Danh sách đang phát' : 'Play queue'}</h2>
              {(playlist?.length ? playlist : [currentSong]).map((song, index, queue) => (
                <button type="button" key={`${song.id}-${index}`} className="focus-queue-item" aria-current={song.id === currentSong.id ? 'true' : undefined} onClick={() => startPlayback(song, queue)}>
                  <span>{String(index + 1).padStart(2, '0')}</span><div><strong>{decodeSongTitle(song.title)}</strong><small>{decodeSongTitle(song.artist)}</small></div>
                  {song.id === currentSong.id && <Music2 size={18} />}
                </button>
              ))}
            </div>}
        </section>
      </div>
    </dialog>
  );
}
