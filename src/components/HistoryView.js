"use client";

import MotionList from '@/components/MotionList';

import { decodeSongTitle } from '@/lib/song-title';

import { Clock, Music, Sparkles } from 'lucide-react';
import Image from 'next/image';
import SongCard from '@/components/SongCard';
import { formatDateTime, getDictionary } from '@/lib/i18n';
import { useSettingsStore } from '@/lib/store';

export default function HistoryView({ songs }) {
  const language = useSettingsStore((state) => state.language);
  const t = getDictionary(language);
  const latestListen = songs[0]?.listenedAt ? formatDateTime(songs[0].listenedAt, language) : t.common.unknownDate;

  return (
    <main className="app-shell relative pb-8">
      <header className="px-4 pt-8 sm:px-8 sm:pt-10">
        <div className="mx-auto max-w-screen-xl">
          <div className="relative flex flex-col items-center text-center">
            <div className="mb-4 flex flex-col items-center gap-4 sm:flex-row">
              <div className="h-14 w-14 overflow-hidden rounded-full border border-[var(--border-strong)]">
                <Image src="/logo.jpg" alt="BCMusic Logo" width={56} height={56} className="h-full w-full object-cover" />
              </div>
              <div>
                <p className="mb-1 text-xs font-medium text-[var(--muted-text)]">
                  {t.common.brand}
                </p>
                <h1 className="flex items-center justify-center gap-3 text-3xl font-bold tracking-tight text-[var(--app-text)] sm:text-4xl">
                  <Clock size={32} className="text-[var(--app-text)]" />
                  {t.history.title}
                </h1>
              </div>
            </div>

            <p className="muted-text max-w-2xl text-sm sm:text-base">{t.history.subtitle}</p>
          </div>
        </div>
      </header>

      <section className="mx-auto mt-8 max-w-5xl px-4 sm:px-8">
        <div className="grid gap-4 md:grid-cols-3">
          <div className="surface-card rounded-3xl p-5">
            <div className="mb-3 flex h-10 w-10 items-center justify-center rounded-2xl border border-[var(--border)] bg-[var(--surface-strong)] text-[var(--app-text)]">
              <Music size={20} />
            </div>
            <p className="text-3xl font-extrabold tabular-nums">{songs.length}</p>
            <p className="muted-text text-sm">{t.history.totalTracks}</p>
          </div>
          <div className="surface-card rounded-3xl p-5 md:col-span-2">
            <div className="mb-3 flex items-center gap-2 text-xs font-medium text-[var(--muted-text)]">
              <Clock size={16} />
              {t.history.latestListen}
            </div>
            <p className="text-xl font-bold">{latestListen}</p>
            <p className="muted-text mt-2 line-clamp-1 text-sm">{decodeSongTitle(songs[0]?.title || t.history.emptyTitle)}</p>
          </div>
        </div>

        <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <p className="text-xs font-medium text-[var(--muted-text)]">
              {t.history.recentlyPlayed}
            </p>
            <h2 className="mt-1 text-2xl font-bold">{t.history.title}</h2>
          </div>
          <div className="surface-card rounded-2xl px-4 py-3 text-sm">
            <div className="flex items-center gap-2 font-semibold">
              <Sparkles size={16} className="text-[var(--app-text)]" />
              {t.history.tipTitle}
            </div>
            <p className="muted-text mt-1">{t.history.tipDescription}</p>
          </div>
        </div>

        {songs.length === 0 ? (
          <div className="surface-card mt-6 rounded-3xl p-10 text-center">
            <p className="mb-2 text-xl font-bold text-[var(--app-text)]">{t.history.emptyTitle}</p>
            <p className="muted-text">{t.history.emptyDescription}</p>
          </div>
        ) : (
          <MotionList animationKey={songs.map((item) => item.id).join('|')} className="mt-6 flex flex-col gap-4">
            {songs.map((song, index) => (
              <SongCard key={`${song.id}-${song.listenedAt}-${index}`} song={song} playlist={songs} />
            ))}
          </MotionList>
        )}
      </section>
    </main>
  );
}
