'use client';

import { useEffect, useState } from 'react';
import { useMusicStore, useSettingsStore } from '@/lib/store';

export default function DynamicBackground() {
  const currentThumb = useMusicStore((state) => state.currentSong?.thumbnail || null);
  const ambientThumb = useMusicStore((state) => state.ambientThumbnail || null);
  const songId = useMusicStore((state) => state.currentSong?.id || null);
  const dynamicBackground = useSettingsStore((state) => state.dynamicBackground);
  const [playing, setPlaying] = useState(false);
  const [eventThumb, setEventThumb] = useState(null);
  const [hidden, setHidden] = useState(() => (typeof document !== 'undefined' ? Boolean(document.hidden) : false));
  const thumbnail = currentThumb || ambientThumb || eventThumb || null;
  const [layers, setLayers] = useState(() => ({ active: thumbnail, previous: null }));

  if (thumbnail !== layers.active) {
    setLayers({ active: thumbnail, previous: layers.active });
  }

  useEffect(() => {
    const onPlayState = (event) => {
      const detail = event?.detail;
      if (!detail || (songId && detail.songId && detail.songId !== songId)) return;
      setPlaying(Boolean(detail.isPlaying));
    };
    const onAmbient = (event) => {
      const url = event?.detail?.thumbnail;
      if (url) setEventThumb(url);
    };
    const onVisibility = () => setHidden(Boolean(document.hidden));
    window?.addEventListener?.('bcmusic:playstate', onPlayState);
    window?.addEventListener?.('bcmusic:ambient', onAmbient);
    document?.addEventListener?.('visibilitychange', onVisibility);
    if (window?.dispatchEvent && typeof CustomEvent === 'function') {
      window.dispatchEvent(new CustomEvent('bcmusic:requestplaystate'));
    }
    return () => {
      window?.removeEventListener?.('bcmusic:playstate', onPlayState);
      window?.removeEventListener?.('bcmusic:ambient', onAmbient);
      document?.removeEventListener?.('visibilitychange', onVisibility);
    };
  }, [songId]);

  useEffect(() => {
    if (!layers.previous) return undefined;
    const timer = setTimeout(() => {
      setLayers((prev) => (prev.previous ? { ...prev, previous: null } : prev));
    }, 850);
    return () => clearTimeout(timer);
  }, [layers.previous, layers.active]);

  if (dynamicBackground === false || !thumbnail) return null;

  const isAnimating = playing && !hidden;

  return (
    <div className="dynamic-bg-root" data-active={String(isAnimating)} aria-hidden="true">
      {layers.previous && (
        // eslint-disable-next-line @next/next/no-img-element
        <img
          key={`prev-${layers.previous}`}
          src={layers.previous}
          alt=""
          decoding="async"
          draggable={false}
          className="dynamic-bg-layer dynamic-bg-layer--previous"
        />
      )}
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        key={`curr-${layers.active}`}
        src={layers.active}
        alt=""
        decoding="async"
        draggable={false}
        className="dynamic-bg-layer dynamic-bg-layer--current"
      />
      <div className="dynamic-bg-scrim" />
    </div>
  );
}
