"use client";

import { artworkImageClass } from '@/lib/artwork';
import { decodeSongTitle } from '@/lib/song-title';

import Image from 'next/image';
import { formatDate, formatDateTime, formatViewCount, getDictionary } from '@/lib/i18n';
import { useMusicStore, useSettingsStore } from '@/lib/store';

export default function SongCard({ song, playlist }) {
  const { startPlayback, setViewingSong } = useMusicStore();
  const language = useSettingsStore((state) => state.language);
  const t = getDictionary(language);
  const hasHistoryMeta = Boolean(song.listenedAt);
  const viewText = formatViewCount(song.viewCount, language);
  const decodedArtist = decodeSongTitle(song.artist);
  const artistName = decodedArtist || t.common.unknownArtist;
  const primaryMeta = hasHistoryMeta
    ? `${t.history.listenedAt}: ${formatDateTime(song.listenedAt, language)}`
    : viewText
      ? `${viewText} · ${artistName}`
      : artistName;
  const secondaryMeta = hasHistoryMeta && decodedArtist
    ? (viewText ? `${viewText} · ${decodedArtist}` : decodedArtist)
    : song.publishedAt
      ? `${t.modal.releaseDate}: ${formatDate(song.publishedAt, language)}`
      : '';

  const activateSong = () => {
    setViewingSong(song, playlist);
  };

  const playSong = () => {
    startPlayback(song, playlist);
  };

  return (
    <article
      onClick={activateSong}
      onDoubleClick={playSong}
      className="surface-card surface-card-hover group relative cursor-pointer select-none overflow-hidden rounded-3xl p-4 sm:p-5"
    >
      <div className="relative z-10 flex items-center gap-5 sm:gap-6">
        <div className="relative h-24 w-40 flex-shrink-0 overflow-hidden rounded-2xl bg-[var(--surface-strong)] shadow-lg sm:h-32 sm:w-56">
          {song.thumbnail && (
            <Image
              src={song.thumbnail}
              alt=""
              fill
              sizes="(max-width: 640px) 160px, 224px"
              className={artworkImageClass(song.thumbnail, 'object-cover')}
            />
          )}
          <div className="absolute inset-0 bg-black/45 opacity-0 transition-opacity group-hover:opacity-100" />
        </div>

        <div className="flex min-w-0 flex-1 flex-col justify-center">
          <h3
            className="line-clamp-2 text-lg font-bold text-[var(--app-text)] transition-colors sm:text-xl">{decodeSongTitle(song.title)}</h3>
          <p className="muted-text mt-2 text-sm sm:text-base">{primaryMeta}</p>
          {secondaryMeta && (
            <p className="muted-text mt-1 truncate text-xs font-medium sm:text-sm">{secondaryMeta}</p>
          )}
        </div>
      </div>
    </article>
  );
}
