"use client";

import { decodeSongTitle } from '@/lib/song-title';
import { artworkImageClass } from '@/lib/artwork';

import { FileText, Heart, Pause, Play, Repeat, Repeat1, Shuffle, SkipBack, SkipForward, Timer, Volume2, X } from 'lucide-react';
import Image from 'next/image';
import { useEffect, useRef, useState, useCallback } from 'react';
import YouTube from 'react-youtube';
import { getDictionary } from '@/lib/i18n';
import { useSession } from 'next-auth/react';
import { useMusicStore, useSettingsStore } from '@/lib/store';
import { safeEmbedUrl } from '@/lib/url-policy';

// Module-level so react-youtube does not see a new options object on every render.
const YOUTUBE_OPTS = {
  width: '200',
  height: '200',
  playerVars: { autoplay: 1, controls: 0, rel: 0 },
};
// Off-screen non-zero box prevents Chromium from freezing display:none media iframes in background tabs.
const OFFSCREEN_MEDIA_STYLE = {
  position: 'fixed',
  left: -9999,
  top: 0,
  width: 200,
  height: 200,
  opacity: 0.001,
  pointerEvents: 'none',
  overflow: 'hidden',
};
// Sleep timer choices in minutes. 0 means off.
const SLEEP_OPTIONS = [0, 15, 30, 60];

function extractSoundCloudTrackUrl(embedUrl, fallbackUrl) {
  try {
    const target = new URL(embedUrl).searchParams.get('url');
    if (target) return target;
  } catch {}
  return fallbackUrl || embedUrl;
}

export default function Player() {
  const { data: session } = useSession();
  const [isPlaying, setIsPlaying] = useState(false);
  const [currentTime, setCurrentTime] = useState(0);
  const [duration, setDuration] = useState(0);
  const ytPlayerRef = useRef(null);
  const ytLoadedVideoIdRef = useRef(null);
  const scWidgetRef = useRef(null);
  const scIframeRef = useRef(null);
  const scLoadedSongIdRef = useRef(null);
  const scReadyRef = useRef(false);
  const currentSongRef = useRef(null);
  const volumeRef = useRef(80);
  const playbackRateRef = useRef(1);
  const lastSongIdRef = useRef(null);
  const scApiLoadedRef = useRef(false);
  const handleTrackEndRef = useRef(null);
  const trackStartedRef = useRef(false);
  const playNextRef = useRef(null);
  const playPrevRef = useRef(null);
  const togglePlayRef = useRef(null);
  const historySavedForRef = useRef(null);
  const consecutiveErrorsRef = useRef(0);
  const shuffleRoundRef = useRef(new Set());
  const fadeTimerRef = useRef(null);
  const isFadingOutRef = useRef(false);
  const isFadingInRef = useRef(false);
  const isAutoTransitionRef = useRef(false);
  const [sleepMinutes, setSleepMinutes] = useState(0);
  const [sleepEndsAt, setSleepEndsAt] = useState(null);
  const {
    currentSong,
    playlist,
    setCurrentSong,
    repeatMode,
    cycleRepeatMode,
    nowPlayingOpen,
    toggleNowPlaying,
    setNowPlayingOpen,
    favorites,
    addFavorite,
    removeFavorite,
    shuffle,
    toggleShuffle,
    shiftQueue,
  } = useMusicStore();
  const language = useSettingsStore((state) => state.language);
  const volume = useSettingsStore((state) => state.volume);
  const playbackRate = useSettingsStore((state) => state.playbackRate);
  const crossfade = useSettingsStore((state) => state.crossfade);
  const t = getDictionary(language);

  const isFavorited = currentSong && favorites?.some((s) => s.id === currentSong.id);

  const handleFavoriteToggle = async () => {
    if (!currentSong) return;
    if (!session?.user?.id) {
      alert(t.player.loginToFavorite);
      return;
    }

    if (isFavorited) {
      try {
        const res = await fetch(`/api/favorites?songId=${encodeURIComponent(currentSong.id)}`, {
          method: 'DELETE',
        });
        if (res.ok) {
          removeFavorite(currentSong.id);
        }
      } catch (err) {
        console.error('Error removing favorite:', err);
      }
    } else {
      try {
        const res = await fetch('/api/favorites', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            song: currentSong,
          }),
        });
        if (res.ok) {
          addFavorite(currentSong);
        }
      } catch (err) {
        console.error('Error adding favorite:', err);
      }
    }
  };


  const isSoundCloud = currentSong?.source === 'soundcloud';
  const safeScEmbedUrl = isSoundCloud ? safeEmbedUrl(currentSong?.embedUrl) : null;

  // Pin initial iframe sources in state so react-youtube / SoundCloud keep one live iframe across track changes.
  const [ytInitialVideoId, setYtInitialVideoId] = useState(
    () => (currentSong && currentSong.source !== 'soundcloud' ? currentSong.id : null)
  );
  const [scInitialEmbedUrl, setScInitialEmbedUrl] = useState(
    () => (currentSong?.source === 'soundcloud' ? safeEmbedUrl(currentSong.embedUrl) : null)
  );

  if ((!currentSong || isSoundCloud) && ytInitialVideoId !== null) {
    setYtInitialVideoId(null);
  } else if (currentSong && !isSoundCloud && ytInitialVideoId === null) {
    setYtInitialVideoId(currentSong.id);
  }

  if ((!currentSong || !isSoundCloud || !safeScEmbedUrl) && scInitialEmbedUrl !== null) {
    setScInitialEmbedUrl(null);
  } else if (currentSong && isSoundCloud && safeScEmbedUrl && scInitialEmbedUrl === null) {
    setScInitialEmbedUrl(safeScEmbedUrl);
  }

  // Keep refs in sync after commit so long-lived iframe callbacks never read stale closures.
  useEffect(() => {
    currentSongRef.current = currentSong;
    volumeRef.current = volume;
    playbackRateRef.current = playbackRate;
  }, [currentSong, volume, playbackRate]);

  // Clear YouTube refs only when the YouTube iframe unmounts (closing player or switching to SoundCloud).
  useEffect(() => {
    if (!currentSong || isSoundCloud) {
      ytLoadedVideoIdRef.current = null;
      ytPlayerRef.current = null;
    }
  }, [isSoundCloud, currentSong]);

  // Clear SoundCloud refs only when the SoundCloud iframe unmounts.
  useEffect(() => {
    if (!currentSong || !isSoundCloud || !safeScEmbedUrl) {
      scLoadedSongIdRef.current = null;
      scReadyRef.current = false;
      scWidgetRef.current = null;
    }
  }, [isSoundCloud, safeScEmbedUrl, currentSong]);

  // Record history once a track actually starts (player reports playback), so tracks that never play are not logged.
  const recordPlayback = (song) => {
    if (!song || historySavedForRef.current === song.id) return;
    historySavedForRef.current = song.id;
    fetch('/api/history', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        id: song.id,
        title: song.title,
        thumbnail: song.thumbnail,
        artist: song.artist,
        publishedAt: song.publishedAt,
        lyrics: song.lyrics,
        embedUrl: song.embedUrl,
        sourceUrl: song.sourceUrl,
        source: song.source || 'youtube',
      }),
    }).catch((error) => console.error('Unable to save listening history', error));
  };

  useEffect(() => {
    if (!currentSong) historySavedForRef.current = null;
  }, [currentSong]);

  // Broadcast play-state to NowPlayingPanel
  useEffect(() => {
    const broadcast = () => window.dispatchEvent(
      new CustomEvent('bcmusic:playstate', { detail: { songId: currentSong?.id, isPlaying } })
    );
    broadcast();
    window.addEventListener('bcmusic:requestplaystate', broadcast);
    return () => window.removeEventListener('bcmusic:requestplaystate', broadcast);
  }, [isPlaying, currentSong?.id]);

  // Broadcast time updates to NowPlayingPanel (including immediate sync when overlay opens)
  useEffect(() => {
    const broadcastTime = () => window.dispatchEvent(
      new CustomEvent('bcmusic:timeupdate', { detail: { songId: lastSongIdRef.current, currentTime, duration } })
    );
    broadcastTime();
    window.addEventListener('bcmusic:requestplaystate', broadcastTime);
    return () => window.removeEventListener('bcmusic:requestplaystate', broadcastTime);
  }, [currentTime, duration, currentSong?.id]);

  // Listen for seek commands from NowPlayingPanel
  useEffect(() => {
    const handleSeekTo = (e) => {
      cancelCrossfade();
      const time = e.detail?.time;
      if (time === undefined) return;
      if (isSoundCloud && scWidgetRef.current) {
        scWidgetRef.current.seekTo(time * 1000);
      } else if (ytPlayerRef.current?.seekTo) {
        ytPlayerRef.current.seekTo(time, true);
      }
      setCurrentTime(time);
    };
    // Same behavior as the play button: the ref always holds the latest togglePlay.
    const handleTogglePlay = () => togglePlayRef.current?.();
    window.addEventListener('bcmusic:seekto', handleSeekTo);
    window.addEventListener('bcmusic:toggleplay', handleTogglePlay);
    return () => {
      window.removeEventListener('bcmusic:seekto', handleSeekTo);
      window.removeEventListener('bcmusic:toggleplay', handleTogglePlay);
    };
  }, [isSoundCloud, isPlaying]);


  const applyPlayerVolume = useCallback((val) => {
    const clamped = Math.max(0, Math.min(100, Math.round(val)));
    if (!isSoundCloud) {
      try { ytPlayerRef.current?.setVolume?.(clamped); } catch {}
    } else {
      try { scWidgetRef.current?.setVolume?.(clamped); } catch {}
    }
  }, [isSoundCloud]);

  // ─── Crossfade & Volume Controls ─────────────────────
  // NOTE: Web playback plays through a single iframe/widget (YouTube or SoundCloud) at a time,
  // so smooth transitions are executed sequentially (fade out current track in the final 5s,
  // then fade in the new track over 5s) rather than simultaneous dual-stream mixing.
  const cancelCrossfade = useCallback(() => {
    if (fadeTimerRef.current) {
      clearInterval(fadeTimerRef.current);
      fadeTimerRef.current = null;
    }
    isFadingOutRef.current = false;
    isFadingInRef.current = false;
    applyPlayerVolume(volume);
  }, [applyPlayerVolume, volume]);

  // When crossfade setting is toggled off, immediately cancel active ramp and restore volume
  useEffect(() => {
    if (!crossfade) {
      cancelCrossfade();
    }
  }, [crossfade, cancelCrossfade]);

  // ─── Volume sync ───────────────────────────────────────
  // If user adjusts the volume slider while a fade ramp is running, cancel the ramp and apply new volume immediately
  useEffect(() => {
    if (isFadingOutRef.current || isFadingInRef.current) {
      cancelCrossfade();
    } else {
      applyPlayerVolume(volume);
    }
  }, [volume, applyPlayerVolume, cancelCrossfade]);

  // ─── YouTube: Playback rate sync ───────────────────────
  useEffect(() => {
    if (isSoundCloud) return;
    if (ytPlayerRef.current?.setPlaybackRate) {
      try {
        ytPlayerRef.current.setPlaybackRate(playbackRate);
      } catch {
        setTimeout(() => ytPlayerRef.current?.setPlaybackRate?.(playbackRate), 500);
      }
    }
  }, [playbackRate, currentSong, isSoundCloud]);

  // ─── YouTube: Time tracking ────────────────────────────
  useEffect(() => {
    if (isSoundCloud || !isPlaying) return undefined;
    let cancelled = false;

    const syncTime = async () => {
      if (ytPlayerRef.current && typeof ytPlayerRef.current.getCurrentTime === 'function') {
        try {
          const time = await ytPlayerRef.current.getCurrentTime();
          const videoDuration = typeof ytPlayerRef.current.getDuration === 'function'
            ? await ytPlayerRef.current.getDuration()
            : undefined;
          if (cancelled) return;
          if (typeof time === 'number' && Number.isFinite(time)) setCurrentTime(time);
          if (typeof videoDuration === 'number' && videoDuration > 0) setDuration(videoDuration);
        } catch {
        }
      }
    };

    syncTime();
    const interval = setInterval(syncTime, 150);

    return () => {
      cancelled = true;
      clearInterval(interval);
    };
  }, [isPlaying, isSoundCloud]);

  // ─── SoundCloud: Load Widget API script ────────────────
  useEffect(() => {
    if (scApiLoadedRef.current) return;
    if (typeof window === 'undefined') return;

    // Check if already loaded
    if (window.SC?.Widget) {
      scApiLoadedRef.current = true;
      return;
    }

    // Another mount may already be loading the same script.
    if (document.querySelector('script[data-sc-widget-api]')) return;

    const script = document.createElement('script');
    script.src = 'https://w.soundcloud.com/player/api.js';
    script.async = true;
    script.dataset.scWidgetApi = 'true';
    script.onload = () => {
      scApiLoadedRef.current = true;
    };
    script.onerror = () => {
      script.remove();
      console.error('SoundCloud Widget API failed to load.');
    };
    document.head.appendChild(script);
  }, []);

  // ─── YouTube: Reuse the mounted iframe on track changes ─
  useEffect(() => {
    if (!currentSong || isSoundCloud) return;
    if (!ytPlayerRef.current || typeof ytPlayerRef.current.loadVideoById !== 'function') return;
    if (ytLoadedVideoIdRef.current === currentSong.id) return;

    ytLoadedVideoIdRef.current = currentSong.id;
    trackStartedRef.current = false;
    lastSongIdRef.current = currentSong.id;
    setCurrentTime(0);
    setDuration(0);
    window.dispatchEvent(new CustomEvent('bcmusic:playerror', { detail: { songId: currentSong.id, code: null } }));
    try {
      ytPlayerRef.current.loadVideoById(currentSong.id);
      ytPlayerRef.current.setPlaybackRate?.(playbackRateRef.current);
    } catch {
      // Fallback if iframe is mid-transition
    }
  }, [currentSong?.id, isSoundCloud]);

  // ─── SoundCloud: Initialize widget once and load new tracks in-place ─
  useEffect(() => {
    if (!isSoundCloud || !safeScEmbedUrl || !scIframeRef.current) return;

    const loadCurrentTrack = (widget) => {
      const song = currentSongRef.current;
      if (!song || song.source !== 'soundcloud') return;
      const trackUrl = extractSoundCloudTrackUrl(song.embedUrl, song.sourceUrl);
      scLoadedSongIdRef.current = song.id;
      trackStartedRef.current = false;
      lastSongIdRef.current = song.id;
      setCurrentTime(0);
      setDuration(0);
      if (typeof widget.load === 'function') {
        widget.load(trackUrl, {
          auto_play: true,
          hide_related: true,
          show_comments: false,
          show_user: true,
          show_reposts: false,
          visual: false,
          callback: () => {
            widget.setVolume?.(volumeRef.current);
            widget.getDuration?.((dur) => {
              if (dur) setDuration(dur / 1000);
            });
            widget.play?.();
          },
        });
      } else {
        widget.play?.();
      }
    };

    // If the widget is already mounted and ready, load the new track on the existing iframe.
    if (scWidgetRef.current && scReadyRef.current) {
      if (scLoadedSongIdRef.current !== currentSong.id) {
        loadCurrentTrack(scWidgetRef.current);
      }
      return;
    }

    if (scWidgetRef.current) return;

    const initWidget = () => {
      if (!window.SC?.Widget || !scIframeRef.current || scWidgetRef.current) return;

      const widget = window.SC.Widget(scIframeRef.current);
      scWidgetRef.current = widget;
      const initialId = currentSongRef.current?.id;

      widget.bind(window.SC.Widget.Events.READY, () => {
        scReadyRef.current = true;
        const active = currentSongRef.current;
        if (!active || active.source !== 'soundcloud') return;

        widget.setVolume(volumeRef.current);

        if (active.id !== initialId) {
          loadCurrentTrack(widget);
          return;
        }

        scLoadedSongIdRef.current = active.id;
        if (lastSongIdRef.current !== active.id) {
          lastSongIdRef.current = active.id;
          setCurrentTime(0);
          setDuration(0);
        }

        widget.play();
        widget.getDuration((dur) => {
          if (dur) setDuration(dur / 1000); // ms → seconds
        });
      });

      widget.bind(window.SC.Widget.Events.PLAY, () => {
        trackStartedRef.current = true;
        setIsPlaying(true);
        recordPlayback(currentSongRef.current);
      });

      widget.bind(window.SC.Widget.Events.PAUSE, () => {
        setIsPlaying(false);
      });

      widget.bind(window.SC.Widget.Events.FINISH, () => {
        handleTrackEndRef.current?.();
      });

      widget.bind(window.SC.Widget.Events.PLAY_PROGRESS, (data) => {
        if (data?.currentPosition !== undefined) {
          setCurrentTime(data.currentPosition / 1000); // ms → seconds
        }
      });
    };

    // Wait for SC API to be available
    if (window.SC?.Widget) {
      initWidget();
    } else {
      // Give up after 15 seconds instead of polling for the rest of the track.
      const startedAt = Date.now();
      const checkInterval = setInterval(() => {
        if (window.SC?.Widget) {
          clearInterval(checkInterval);
          initWidget();
        } else if (Date.now() - startedAt > 15_000) {
          clearInterval(checkInterval);
          console.error('SoundCloud Widget API did not become available.');
        }
      }, 200);

      return () => clearInterval(checkInterval);
    }
  }, [currentSong?.id, safeScEmbedUrl, isSoundCloud]);

  // ─── Crossfade: Fade-in when new track starts ──────────
  useEffect(() => {
    if (!currentSong?.id) return;
    isFadingOutRef.current = false;
    if (!crossfade || repeatMode === 'one' || !isAutoTransitionRef.current) {
      isAutoTransitionRef.current = false;
      cancelCrossfade();
      return;
    }
    isAutoTransitionRef.current = false;
    isFadingInRef.current = true;
    applyPlayerVolume(0);
    const startTime = Date.now();
    if (fadeTimerRef.current) clearInterval(fadeTimerRef.current);
    fadeTimerRef.current = setInterval(() => {
      const elapsed = Date.now() - startTime;
      const progress = Math.min(1, elapsed / 5000);
      applyPlayerVolume(volume * progress);
      if (progress >= 1) {
        clearInterval(fadeTimerRef.current);
        fadeTimerRef.current = null;
        isFadingInRef.current = false;
      }
    }, 100);
    return () => {
      if (fadeTimerRef.current) {
        clearInterval(fadeTimerRef.current);
        fadeTimerRef.current = null;
      }
    };
  }, [currentSong?.id, crossfade, repeatMode, volume, applyPlayerVolume, cancelCrossfade]);

  // ─── Crossfade: Fade-out in last 5 seconds ─────────────
  useEffect(() => {
    if (!isPlaying || !duration || duration <= 10 || !crossfade || repeatMode === 'one') return;
    const remaining = duration - currentTime;
    if (remaining <= 5 && remaining > 0 && !isFadingOutRef.current && !isFadingInRef.current) {
      isFadingOutRef.current = true;
      const startTime = Date.now();
      const startVol = volume;
      if (fadeTimerRef.current) clearInterval(fadeTimerRef.current);
      fadeTimerRef.current = setInterval(() => {
        const elapsed = Date.now() - startTime;
        const progress = Math.min(1, elapsed / 5000);
        applyPlayerVolume(Math.max(0, startVol * (1 - progress)));
        if (progress >= 1) {
          clearInterval(fadeTimerRef.current);
          fadeTimerRef.current = null;
        }
      }, 100);
    }
  }, [currentTime, duration, isPlaying, crossfade, repeatMode, volume, applyPlayerVolume]);

  // ─── Navigation ────────────────────────────────────────
  const stopPlayback = useCallback(() => {
    cancelCrossfade();
    if (isSoundCloud) scWidgetRef.current?.pause();
    else ytPlayerRef.current?.pauseVideo?.();
    setIsPlaying(false);
  }, [isSoundCloud, cancelCrossfade]);

  const replayTrack = useCallback(() => {
    cancelCrossfade();
    if (isSoundCloud && scWidgetRef.current) {
      scWidgetRef.current.seekTo(0);
      scWidgetRef.current.play();
    } else if (ytPlayerRef.current) {
      ytPlayerRef.current.seekTo(0, true);
      ytPlayerRef.current.playVideo();
    }
    setCurrentTime(0);
  }, [isSoundCloud, cancelCrossfade]);

  const playNext = useCallback(() => {
    if (!isAutoTransitionRef.current) {
      cancelCrossfade();
    }
    // A queued track plays before the list continues.
    const queued = shiftQueue();
    if (queued) {
      setCurrentSong(queued);
      return;
    }
    if (!playlist.length || !currentSong) return;

    if (shuffle) {
      // Each round plays every track once. Repeat off stops at the end of a round; repeat on starts another.
      const played = shuffleRoundRef.current;
      played.add(currentSong.id);
      let pool = playlist.filter((song) => !played.has(song.id));
      if (!pool.length) {
        if (repeatMode === 'off') {
          stopPlayback();
          return;
        }
        played.clear();
        played.add(currentSong.id);
        pool = playlist.filter((song) => song.id !== currentSong.id);
      }
      if (!pool.length) {
        replayTrack();
        return;
      }
      setCurrentSong(pool[Math.floor(Math.random() * pool.length)]);
      return;
    }

    const currentIndex = playlist.findIndex((song) => song.id === currentSong.id);
    if (repeatMode === 'off') {
      // Stop at end of playlist
      const nextIndex = currentIndex + 1;
      if (nextIndex >= playlist.length) {
        stopPlayback();
        return;
      }
      const next = playlist[nextIndex];
      if (next.id === currentSong.id) replayTrack();
      else setCurrentSong(next);
    } else {
      // repeat 'all': wrap around
      const nextIndex = currentIndex === -1 ? 0 : (currentIndex + 1) % playlist.length;
      const next = playlist[nextIndex];
      if (next.id === currentSong.id) replayTrack();
      else setCurrentSong(next);
    }
  }, [playlist, currentSong, setCurrentSong, repeatMode, shuffle, shiftQueue, stopPlayback, replayTrack]);

  useEffect(() => {
    playNextRef.current = playNext;
  }, [playNext]);

  // Keep Media Session & background-tab visibility recovery wired to the active player.
  useEffect(() => {
    if (typeof navigator === 'undefined' || !navigator.mediaSession) return;
    const ms = navigator.mediaSession;
    if (currentSong && typeof window !== 'undefined' && typeof window.MediaMetadata === 'function') {
      try {
        ms.metadata = new window.MediaMetadata({
          title: decodeSongTitle(currentSong.title) || '',
          artist: decodeSongTitle(currentSong.artist) || '',
          artwork: currentSong.thumbnail ? [{ src: currentSong.thumbnail }] : [],
        });
      } catch {}
    }
    try {
      ms.playbackState = currentSong ? (isPlaying ? 'playing' : 'paused') : 'none';
      ms.setActionHandler('play', () => togglePlayRef.current?.());
      ms.setActionHandler('pause', () => togglePlayRef.current?.());
      ms.setActionHandler('nexttrack', () => playNextRef.current?.());
      ms.setActionHandler('previoustrack', () => playPrevRef.current?.());
    } catch {}
  }, [currentSong, isPlaying]);

  useEffect(() => {
    if (typeof document === 'undefined' || typeof document.addEventListener !== 'function') return;
    const onVisibility = () => {
      if (document.hidden || !currentSongRef.current) return;
      if (currentSongRef.current.source !== 'soundcloud' && ytPlayerRef.current?.getPlayerState) {
        try {
          const state = ytPlayerRef.current.getPlayerState();
          // Recover if ENDED (0) or CUED (5) got deferred while the tab was hidden.
          if (state === 0) handleTrackEndRef.current?.();
          else if (state === 5) ytPlayerRef.current.playVideo?.();
        } catch {}
      }
    };
    document.addEventListener('visibilitychange', onVisibility);
    return () => document.removeEventListener('visibilitychange', onVisibility);
  }, []);

  // Sleep timer: stop playback when the chosen time has passed.
  const cycleSleepTimer = () => {
    const next = SLEEP_OPTIONS[(SLEEP_OPTIONS.indexOf(sleepMinutes) + 1) % SLEEP_OPTIONS.length];
    setSleepMinutes(next);
    setSleepEndsAt(next ? Date.now() + next * 60_000 : null);
  };

  useEffect(() => {
    if (!sleepEndsAt) return undefined;
    const timer = setTimeout(() => {
      stopPlayback();
      setSleepEndsAt(null);
      setSleepMinutes(0);
    }, Math.max(0, sleepEndsAt - Date.now()));
    return () => clearTimeout(timer);
  }, [sleepEndsAt, stopPlayback]);

  const playPrev = useCallback(() => {
    cancelCrossfade();
    if (!playlist.length || !currentSong) return;
    // Past the first few seconds, Previous restarts the current track, as most players do.
    if (currentTime > 3) {
      replayTrack();
      return;
    }
    const currentIndex = playlist.findIndex((song) => song.id === currentSong.id);
    const prevIndex = currentIndex === -1 ? 0 : (currentIndex - 1 + playlist.length) % playlist.length;
    const previous = playlist[prevIndex];
    if (previous.id === currentSong.id) replayTrack();
    else setCurrentSong(previous);
  }, [playlist, currentSong, currentTime, setCurrentSong, replayTrack]);

  // Both control surfaces use this player as the single media controller.
  useEffect(() => {
    playPrevRef.current = playPrev;
    window.addEventListener('bcmusic:next', playNext);
    window.addEventListener('bcmusic:previous', playPrev);
    return () => {
      window.removeEventListener('bcmusic:next', playNext);
      window.removeEventListener('bcmusic:previous', playPrev);
    };
  }, [playNext, playPrev]);

  // Handle end-of-track (called by both YouTube and SoundCloud)
  const handleTrackEnd = useCallback(() => {
    if (!trackStartedRef.current) return;
    trackStartedRef.current = false;
    if (repeatMode === 'one') {
      cancelCrossfade();
      replayTrack();
    } else {
      isAutoTransitionRef.current = true;
      setIsPlaying(false);
      playNext();
    }
  }, [repeatMode, replayTrack, playNext, cancelCrossfade]);

  // Keep ref in sync so event-listener closures always call the latest version
  useEffect(() => {
    handleTrackEndRef.current = handleTrackEnd;
  }, [handleTrackEnd]);

  // ─── YouTube: Player ready ─────────────────────────────
  const onPlayerReady = (event) => {
    ytPlayerRef.current = event.target;
    const active = currentSongRef.current;
    window.dispatchEvent(new CustomEvent('bcmusic:playerror', { detail: { songId: active?.id, code: null } }));
    event.target.setVolume(volumeRef.current);
    event.target.setPlaybackRate?.(playbackRateRef.current);
    if (!active || active.source === 'soundcloud') return;
    ytLoadedVideoIdRef.current = active.id;
    if (active.id !== ytInitialVideoId && typeof event.target.loadVideoById === 'function') {
      event.target.loadVideoById(active.id);
    } else {
      event.target.playVideo();
    }
  };

  // ─── Toggle play/pause (dual source) ──────────────────
  const togglePlay = () => {
    cancelCrossfade();
    if (isSoundCloud) {
      if (!scWidgetRef.current) return;
      try {
        scWidgetRef.current.isPaused((paused) => {
          if (paused) {
            scWidgetRef.current.play();
          } else {
            scWidgetRef.current.pause();
          }
        });
      } catch {
        // If isPaused fails, try toggle
        if (isPlaying) {
          scWidgetRef.current.pause();
        } else {
          scWidgetRef.current.play();
        }
        setIsPlaying(!isPlaying);
      }
    } else {
      if (!ytPlayerRef.current || typeof ytPlayerRef.current.playVideo !== 'function') return;

      if (isPlaying) {
        ytPlayerRef.current.pauseVideo();
      } else {
        ytPlayerRef.current.playVideo();
      }

      setIsPlaying(!isPlaying);
    }
  };

  // The media-key/event handler reads the latest togglePlay through this ref.
  useEffect(() => {
    togglePlayRef.current = togglePlay;
  });

  const formatTime = (time) => {
    if (!time) return "0:00";
    const minutes = Math.floor(time / 60);
    const seconds = Math.floor(time % 60);
    return `${minutes}:${seconds < 10 ? '0' : ''}${seconds}`;
  };

  const handleCloseSong = () => {
    // Stop playback
    if (isSoundCloud && scWidgetRef.current) {
      try { scWidgetRef.current.pause(); } catch { /* ignore */ }
    } else if (ytPlayerRef.current?.pauseVideo) {
      ytPlayerRef.current.pauseVideo();
    }
    setIsPlaying(false);
    setNowPlayingOpen(false);
    setCurrentSong(null);
  };

  if (!currentSong) return null;

  return (
    <div className="player-shell">
      {/* ─── Hidden Players ──────────────────────────────── */}

      {/* YouTube Player (kept mounted across YouTube tracks so background-tab transitions never recreate the iframe) */}
      {!isSoundCloud && (
        <div aria-hidden="true" style={OFFSCREEN_MEDIA_STYLE}>
          <YouTube
            videoId={ytInitialVideoId || currentSong.id}
            opts={YOUTUBE_OPTS}
            onReady={onPlayerReady}
            onError={(event) => {
              const active = currentSongRef.current;
              setIsPlaying(false);
              window.dispatchEvent(new CustomEvent('bcmusic:playerror', { detail: { songId: active?.id, code: event.data } }));
              // Skip an unplayable video so the queue keeps going. Stop after one failure per track in the list,
              // and never skip while repeating one track.
              consecutiveErrorsRef.current += 1;
              if (repeatMode !== 'one' && consecutiveErrorsRef.current < Math.max(1, playlist.length)) {
                playNextRef.current?.();
              }
            }}
            onStateChange={(event) => {
              const active = currentSongRef.current;
              if (event.data === 1) {
                trackStartedRef.current = true;
                if (active && lastSongIdRef.current !== active.id) {
                  lastSongIdRef.current = active.id;
                  setCurrentTime(0);
                  setDuration(0);
                }
                consecutiveErrorsRef.current = 0;
                setIsPlaying(true);
                recordPlayback(active);
              }
              if (event.data === 2) setIsPlaying(false);
              if (event.data === 0) handleTrackEndRef.current?.();
            }}
          />
        </div>
      )}

      {/* SoundCloud Widget (single mounted iframe reused via widget.load across tracks) */}
      {isSoundCloud && safeScEmbedUrl && (
        <div aria-hidden="true" style={OFFSCREEN_MEDIA_STYLE}>
          <iframe
            ref={scIframeRef}
            id="sc-widget"
            title="SoundCloud Player"
            width="200"
            height="200"
            allow="autoplay"
            src={scInitialEmbedUrl || safeScEmbedUrl}
          />
        </div>
      )}

      {/* YTM-style full-width top progress track */}
      <div className="player-progress-top">
        <input
          type="range"
          min={0}
          max={duration || 100}
          value={currentTime}
          aria-label={language === 'vi' ? 'Vị trí phát' : 'Playback position'}
          style={{ '--player-pct': `${duration > 0 ? Math.min(100, (currentTime / duration) * 100) : 0}%` }}
          onChange={(event) => {
            cancelCrossfade();
            const value = Number(event.target.value);
            setCurrentTime(value);

            if (isSoundCloud && scWidgetRef.current) {
              scWidgetRef.current.seekTo(value * 1000); // seconds -> ms
            } else {
              ytPlayerRef.current?.seekTo?.(value, true);
            }
          }}
          className="music-range player-range-top"
        />
      </div>

      {/* ─── Visible Player UI (track left, controls center, actions right) ──────────── */}
      <div className="player-inner">
        {/* Left: Song info + quick favorite */}
        <div className="player-center-track">
          <button
            type="button"
            aria-label={t.player.showDetails}
            onClick={toggleNowPlaying}
            className="player-song-info"
          >
            <div className="player-thumb">
              {currentSong.thumbnail && (
                <Image
                  src={currentSong.thumbnail}
                  alt={t.player.coverAlt}
                  width={48}
                  height={48}
                  className={artworkImageClass(currentSong.thumbnail, 'h-full w-full object-cover')}
                />
              )}
            </div>
            <div className="player-song-text">
              <p className="truncate text-sm font-semibold text-[var(--app-text)]">
                {decodeSongTitle(currentSong.title)}
              </p>
              <p className="muted-text truncate text-xs">
                {decodeSongTitle(currentSong.artist)}
                {isSoundCloud && (
                  <span className="ml-2 inline-flex items-center rounded border border-[var(--border)] bg-[var(--surface-strong)] px-1.5 py-0.5 text-[10px] font-semibold text-[var(--app-text)]">
                    SC
                  </span>
                )}
              </p>
            </div>
          </button>

          <button
            type="button"
            aria-label={t.player.favorite}
            aria-pressed={Boolean(isFavorited)}
            onClick={handleFavoriteToggle}
            className={`player-control-btn player-center-favorite ${isFavorited ? 'is-active' : 'muted-text'}`}
          >
            <Heart size={18} fill={isFavorited ? 'currentColor' : 'none'} />
          </button>
        </div>

        {/* Center: Playback controls */}
        <div className="player-controls-left">
          <div className="player-controls-buttons">
            <button
              type="button"
              aria-label={t.player.shuffle}
              aria-pressed={shuffle}
              onClick={toggleShuffle}
              className={`player-control-btn player-control-btn--secondary ${shuffle ? 'is-active' : 'muted-text'}`}
            >
              <Shuffle size={16} />
            </button>
            <button
              type="button"
              aria-label={t.player.previous}
              onClick={playPrev}
              className="player-control-btn muted-text"
            >
              <SkipBack size={18} fill="currentColor" />
            </button>
            <button
              type="button"
              aria-label={isPlaying ? t.player.pause : t.player.play}
              onClick={togglePlay}
              className="player-play-btn"
            >
              {isPlaying ? <Pause size={18} fill="currentColor" /> : <Play size={18} fill="currentColor" className="ml-0.5" />}
            </button>
            <button
              type="button"
              aria-label={t.player.next}
              onClick={() => {
                cancelCrossfade();
                playNext();
              }}
              className="player-control-btn muted-text"
            >
              <SkipForward size={18} fill="currentColor" />
            </button>
            <button
              type="button"
              aria-label={
                repeatMode === 'off' ? t.player.repeatOff
                : repeatMode === 'all' ? t.player.repeatAll
                : t.player.repeatOne
              }
              aria-pressed={repeatMode !== 'off'}
              onClick={cycleRepeatMode}
              className={`player-control-btn player-control-btn--secondary relative ${
                repeatMode === 'off' ? 'muted-text' : 'is-active'
              }`}
            >
              {repeatMode === 'one' ? <Repeat1 size={16} /> : <Repeat size={16} />}
              {repeatMode !== 'off' && <span className="player-active-dot" aria-hidden="true" />}
            </button>
          </div>
        </div>

        {/* Right: Timestamp + extra actions */}
        <div className="player-right-actions">
          <span className="player-time-readout">
            {formatTime(currentTime)} / {formatTime(duration)}
          </span>
          <button
            type="button"
            aria-label={t.player.sleepTimer}
            title={t.player.sleepTimer}
            onClick={cycleSleepTimer}
            className={`player-control-btn flex items-center ${sleepMinutes ? 'is-active' : 'muted-text'}`}
          >
            <Timer size={18} />
            {sleepMinutes > 0 && <span className="ml-1 text-[10px] font-bold">{sleepMinutes}m</span>}
          </button>
          <div className="player-volume-group">
            <Volume2 size={16} className="muted-text flex-shrink-0" />
            <input
              type="range"
              min={0}
              max={100}
              value={volume}
              aria-label={t.settings.volume}
              onChange={(event) => useSettingsStore.getState().setVolume(event.target.value)}
              className="music-range player-volume-range"
            />
          </div>
          <button
            type="button"
            aria-label={t.lyrics.open}
            aria-pressed={Boolean(nowPlayingOpen)}
            onClick={toggleNowPlaying}
            className={`player-control-btn ${nowPlayingOpen ? 'is-active' : 'muted-text'}`}
          >
            <FileText size={18} />
          </button>
          <button
            type="button"
            aria-label={t.player.closePlayer}
            onClick={handleCloseSong}
            className="player-control-btn muted-text"
          >
            <X size={18} />
          </button>
        </div>
      </div>
    </div>
  );
}
