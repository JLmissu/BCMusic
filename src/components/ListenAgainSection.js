'use client';

import { History, ListMusic, Music2, Play } from 'lucide-react';
import Image from 'next/image';
import { useEffect, useState } from 'react';
import SongCarousel from '@/components/SongCarousel';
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
  const setViewingSong = useMusicStore((state) => state.setViewingSong);
  const setAmbientThumbnail = useMusicStore((state) => state.setAmbientThumbnail);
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
  const firstPlaylistCover = orderedPlaylists[0]?.songs?.at(-1)?.thumbnail || orderedPlaylists[0]?.songs?.[0]?.thumbnail || null;
  const firstThumb = history[0]?.thumbnail || favorites[0]?.thumbnail || firstPlaylistCover || null;

  useEffect(() => {
    if (firstThumb) setAmbientThumbnail?.(firstThumb);
  }, [firstThumb, setAmbientThumbnail]);

  if (!history.length && !favorites.length && !orderedPlaylists.length) return null;

  const t = getDictionary(language);
  const vi = language === 'vi';
  const copy = t.listenAgain || {
    title: vi ? 'Nghe lại' : 'Listen again',
    subtitle: vi ? 'Bài vừa nghe, bài đã thích và playlist của bạn' : 'Recently played tracks, favorites, and playlists',
    tabs: { all: 'Tất cả', history: 'Đã nghe', favorites: 'Đã tim', playlists: 'Playlist' },
    playlistLabel: 'Playlist',
    favoriteLabel: vi ? 'Đã thích' : 'Liked',
    historyLabel: vi ? 'Vừa nghe' : 'Recent',
  };

  const playPlaylist = (playlist) => {
    if (!playlist?.songs?.length) return;
    recordRecentPlaylist?.(playlist.id);
    startPlayback(playlist.songs[0], playlist.songs);
  };

  const playlistEntries = orderedPlaylists.map((playlist) => ({
    key: `p:${playlist.id}`,
    kind: 'playlist',
    cover: playlist.songs.at(-1)?.thumbnail || playlist.songs[0]?.thumbnail || '',
    title: playlist.name,
    subtitle: `${copy.playlistLabel} · ${playlist.songs.length} ${t.playlist.songCount}`,
    badge: copy.playlistLabel,
    mainLabel: `${copy.playlistLabel}: ${playlist.name}`,
    playLabel: `${vi ? 'Phát' : 'Play'}: ${playlist.name}`,
    active: false,
    onMain: () => playPlaylist(playlist),
    onDouble: undefined,
    onPlay: () => playPlaylist(playlist),
  }));

  const songEntry = (song, list, kind, badge) => {
    const title = decodeSongTitle(song.title);
    const artist = decodeSongTitle(song.artist) || t.common.unknownArtist;
    return {
      key: `${kind === 'favorite' ? 'f' : 'h'}:${song.id}`,
      kind,
      songId: song.id,
      cover: song.thumbnail || '',
      title,
      subtitle: artist,
      badge,
      mainLabel: `${badge}: ${title}`,
      playLabel: `${vi ? 'Phát' : 'Play'}: ${title}`,
      active: currentId === song.id,
      onMain: () => (setViewingSong ? setViewingSong(song, list) : startPlayback(song, list)),
      onDouble: () => startPlayback(song, list),
      onPlay: () => startPlayback(song, list),
    };
  };

  const historyEntries = history.map((song) => songEntry(song, history, 'history', copy.historyLabel));
  const favoriteEntries = favorites.map((song) => songEntry(song, favorites, 'favorite', copy.favoriteLabel));

  let cards = [];
  if (tab === 'history') {
    cards = historyEntries;
  } else if (tab === 'favorites') {
    cards = favoriteEntries;
  } else if (tab === 'playlists') {
    cards = playlistEntries;
  } else {
    const seen = new Set();
    for (const entry of [...playlistEntries, ...historyEntries, ...favoriteEntries]) {
      if (entry.kind === 'playlist') {
        cards.push(entry);
      } else if (entry.songId && !seen.has(entry.songId)) {
        seen.add(entry.songId);
        cards.push(entry);
      }
    }
  }
  cards = cards.slice(0, 16);

  const tabs = [
    ['all', copy.tabs.all],
    ['history', copy.tabs.history],
    ['favorites', copy.tabs.favorites],
    ['playlists', copy.tabs.playlists],
  ];

  const tabsBar = (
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
  );

  return (
    <section
      className="discovery-ranking mx-auto mb-6 px-4 sm:px-8 max-w-[80rem]"
      style={{ maxWidth: '80rem' }}
      aria-label={copy.title}
    >
      <SongCarousel
        title={copy.title}
        subtitle={copy.subtitle}
        icon={<History size={20} strokeWidth={1.75} />}
        language={language}
        animationKey={`${tab}:${cards.map((c) => c.key).join('|')}`}
        headerExtra={tabsBar}
      >
        {cards.length ? (
          cards.map((card) => (
            <article key={card.key} className={`discovery-card${card.active ? ' is-current' : ''}`}>
              <button
                type="button"
                className="discovery-card-main"
                aria-label={card.mainLabel}
                onClick={card.onMain}
                onDoubleClick={card.onDouble}
              >
                <span className="discovery-artwork">
                  {card.cover ? (
                    <Image
                      src={card.cover}
                      alt=""
                      fill
                      sizes="(max-width: 640px) 152px, 192px"
                      draggable={false}
                      className={artworkImageClass(card.cover, 'discovery-artwork-image')}
                    />
                  ) : card.kind === 'playlist' ? (
                    <ListMusic size={40} aria-hidden="true" />
                  ) : (
                    <Music2 size={40} aria-hidden="true" />
                  )}
                  <span className="discovery-rank discovery-badge-label">{card.badge}</span>
                  {card.active && <span className="discovery-current-label">{vi ? 'Đã chọn' : 'Selected'}</span>}
                </span>
                <span className="discovery-card-title">{card.title}</span>
                <span className="discovery-card-artist">{card.subtitle}</span>
              </button>
              <button
                type="button"
                className="discovery-card-play"
                aria-label={card.playLabel}
                onClick={card.onPlay}
              >
                <Play size={19} fill="currentColor" aria-hidden="true" />
              </button>
            </article>
          ))
        ) : (
          <p className="discovery-empty">
            {vi ? 'Chưa có mục nào trong mục lọc này.' : 'Nothing here yet.'}
          </p>
        )}
      </SongCarousel>
    </section>
  );
}
