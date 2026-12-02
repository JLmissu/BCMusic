'use client';

import { History, ListMusic, Music2, Play } from 'lucide-react';
import Image from 'next/image';
import { useEffect, useState } from 'react';
import { artworkImageClass } from '@/lib/artwork';
import { getDictionary } from '@/lib/i18n';
import { decodeSongTitle } from '@/lib/song-title';
import { useMusicStore, useSettingsStore } from '@/lib/store';

function orderPlaylistsByRecent(playlists, recentIds) {
  const rank = new Map((recentIds || []).map((id, idx) => [id, idx]));
  return [...playlists].sort((a, b) => {
    const aRank = rank.has(a.id) ? rank.get(a.id) : Number.POSITIVE_INFINITY;
    const bRank = rank.has(b.id) ? rank.get(b.id) : Number.POSITIVE_INFINITY;
    if (aRank !== bRank) return aRank - bRank;
    return 0;
  });
}

export default function ListenAgainSection() {
  const favorites = useMusicStore((state) => state.favorites) || [];
  const currentId = useMusicStore((state) => state.currentSong?.id);
  const startPlayback = useMusicStore((state) => state.startPlayback);
  const language = useSettingsStore((state) => state.language);
  const recentPlaylistIds = useSettingsStore((state) => state.recentPlaylistIds) || [];
  const recordRecentPlaylist = useSettingsStore((state) => state.recordRecentPlaylist);

  const [history, setHistory] = useState([]);
  const [playlists, setPlaylists] = useState([]);
  const [tab, setTab] = useState('all');

  useEffect(() => {
    if (typeof fetch !== 'function') return undefined;
    const controller = new AbortController();
    Promise.allSettled([
      fetch('/api/history?limit=12', { signal: controller.signal }).then((r) => (r.ok ? r.json() : null)),
      fetch('/api/playlist', { signal: controller.signal }).then((r) => (r.ok ? r.json() : null)),
    ])
      .then(([histRes, plRes]) => {
        if (controller.signal.aborted) return;
        if (histRes.status === 'fulfilled' && histRes.value?.success && Array.isArray(histRes.value.data)) {
          setHistory(histRes.value.data);
        }
        if (plRes.status === 'fulfilled' && plRes.value?.success && Array.isArray(plRes.value.data)) {
          setPlaylists(plRes.value.data);
        }
      })
      .catch(() => {});
    return () => controller.abort();
  }, []);

  const orderedPlaylists = orderPlaylistsByRecent(playlists, recentPlaylistIds).filter((pl) => pl?.songs?.length > 0);
  if (!history.length && !favorites.length && !orderedPlaylists.length) return null;

  const t = getDictionary(language);
  const copy = t.listenAgain || {
    title: language === 'vi' ? 'Nghe lại' : 'Listen again',
    subtitle: language === 'vi' ? 'Bài vừa nghe, bài đã thích và playlist của bạn' : 'Recently played tracks, favorites, and playlists',
    tabs: { all: 'Tất cả', history: 'Đã nghe', favorites: 'Đã tim', playlists: 'Playlist' },
    playlistLabel: 'Playlist',
    favoriteLabel: language === 'vi' ? 'Đã thích' : 'Liked',
    historyLabel: language === 'vi' ? 'Vừa nghe' : 'Recent',
  };

  const historyItems = history.map((song) => ({ kind: 'history', key: `h:${song.id}`, song, list: history }));
  const favoriteItems = favorites.map((song) => ({ kind: 'favorite', key: `f:${song.id}`, song, list: favorites }));
  const playlistItems = orderedPlaylists.map((playlist) => ({ kind: 'playlist', key: `p:${playlist.id}`, playlist }));

  let items = [];
  if (tab === 'history') {
    items = historyItems;
  } else if (tab === 'favorites') {
    items = favoriteItems;
  } else if (tab === 'playlists') {
    items = playlistItems;
  } else {
    const seenSongIds = new Set();
    const combined = [...playlistItems, ...historyItems, ...favoriteItems];
    for (const entry of combined) {
      if (entry.kind === 'playlist') {
        items.push(entry);
      } else if (entry.song?.id && !seenSongIds.has(entry.song.id)) {
        seenSongIds.add(entry.song.id);
        items.push(entry);
      }
    }
  }
  items = items.slice(0, 16);

  const playPlaylist = (playlist) => {
    if (!playlist?.songs?.length) return;
    recordRecentPlaylist?.(playlist.id);
    startPlayback(playlist.songs[0], playlist.songs);
  };

  const tabs = [
    ['all', copy.tabs.all],
    ['history', copy.tabs.history],
    ['favorites', copy.tabs.favorites],
    ['playlists', copy.tabs.playlists],
  ];

  return (
    <section className="listen-again-box mx-auto mb-8 px-4 sm:px-8" style={{ maxWidth: '80rem' }} aria-label={copy.title}>
      <div className="listen-again-surface">
        <div className="listen-again-header">
          <div className="listen-again-heading">
            <span className="listen-again-icon" aria-hidden="true">
              <History size={20} strokeWidth={1.75} />
            </span>
            <div>
              <h2>{copy.title}</h2>
              <p>{copy.subtitle}</p>
            </div>
          </div>

          <div className="listen-again-tabs" role="tablist" aria-label={copy.title}>
            {tabs.map(([id, label]) => (
              <button
                key={id}
                type="button"
                role="tab"
                aria-selected={tab === id}
                onClick={() => setTab(id)}
                className={`listen-again-tab${tab === id ? ' is-active' : ''}`}
              >
                {label}
              </button>
            ))}
          </div>
        </div>

        <div className="listen-again-grid">
          {items.map((item) => {
            if (item.kind === 'playlist') {
              const { playlist } = item;
              const cover = playlist.songs.at(-1)?.thumbnail || playlist.songs[0]?.thumbnail || '';
              return (
                <article key={item.key} className="listen-again-card">
                  <button
                    type="button"
                    aria-label={`${copy.playlistLabel}: ${playlist.name}`}
                    onClick={() => playPlaylist(playlist)}
                    className="listen-again-card-btn"
                  >
                    <span className="listen-again-thumb">
                      {cover ? (
                        <Image
                          src={cover}
                          alt=""
                          fill
                          sizes="64px"
                          className={artworkImageClass(cover, 'listen-again-thumb-img object-cover')}
                        />
                      ) : (
                        <ListMusic size={22} aria-hidden="true" />
                      )}
                      <span className="listen-again-play-overlay" aria-hidden="true">
                        <Play size={16} fill="currentColor" />
                      </span>
                    </span>
                    <span className="listen-again-meta">
                      <span className="listen-again-title">{playlist.name}</span>
                      <span className="listen-again-sub">
                        {copy.playlistLabel} · {playlist.songs.length} {t.playlist.songCount}
                      </span>
                    </span>
                  </button>
                </article>
              );
            }

            const { song, list, kind } = item;
            const title = decodeSongTitle(song.title);
            const artist = decodeSongTitle(song.artist) || t.common.unknownArtist;
            const active = currentId === song.id;
            return (
              <article key={item.key} className={`listen-again-card${active ? ' is-current' : ''}`}>
                <button
                  type="button"
                  aria-label={`${kind === 'favorite' ? copy.favoriteLabel : copy.historyLabel}: ${title}`}
                  onClick={() => startPlayback(song, list)}
                  className="listen-again-card-btn"
                >
                  <span className="listen-again-thumb">
                    {song.thumbnail ? (
                      <Image
                        src={song.thumbnail}
                        alt=""
                        fill
                        sizes="64px"
                        className={artworkImageClass(song.thumbnail, 'listen-again-thumb-img object-cover')}
                      />
                    ) : (
                      <Music2 size={22} aria-hidden="true" />
                    )}
                    <span className="listen-again-play-overlay" aria-hidden="true">
                      <Play size={16} fill="currentColor" />
                    </span>
                  </span>
                  <span className="listen-again-meta">
                    <span className="listen-again-title">{title}</span>
                    <span className="listen-again-sub">{artist}</span>
                  </span>
                </button>
              </article>
            );
          })}
        </div>
      </div>
    </section>
  );
}
