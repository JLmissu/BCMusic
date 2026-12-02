import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import { safeBackgroundImageUrl } from './url-policy.js';

export const useMusicStore = create((set, get) => ({
  currentSong: null,
  playlist: [],
  favorites: [],
  ambientThumbnail: null,
  setAmbientThumbnail: (url) => set({ ambientThumbnail: url || null }),
  setCurrentSong: (song) => set({ currentSong: song }),
  startPlayback: (song, list) => set({ currentSong: song, playlist: list?.length ? list : [song] }),
  setPlaylist: (list) => set({ playlist: list }),
  setFavorites: (list) => set({ favorites: list }),
  addFavorite: (song) => set((state) => ({ favorites: [song, ...state.favorites] })),
  removeFavorite: (songId) => set((state) => ({ favorites: state.favorites.filter((s) => s.id !== songId) })),

  viewingSong: null,
  viewingPlaylist: [],
  setViewingSong: (song, list = []) => set({ viewingSong: song, viewingPlaylist: song ? list : [] }),

  // Now Playing panel
  nowPlayingOpen: false,
  setNowPlayingOpen: (open) => set({ nowPlayingOpen: open }),
  toggleNowPlaying: () => set((state) => ({ nowPlayingOpen: !state.nowPlayingOpen })),

  // Repeat mode: 'off' | 'all' | 'one'
  repeatMode: 'off',
  setRepeatMode: (mode) => set({ repeatMode: mode }),
  cycleRepeatMode: () => {
    const current = get().repeatMode;
    const next = current === 'off' ? 'all' : current === 'all' ? 'one' : 'off';
    set({ repeatMode: next });
  },

  // Shuffle: when on, Next picks a random track from the current list that has not played yet.
  shuffle: false,
  toggleShuffle: () => set((state) => ({ shuffle: !state.shuffle })),

  // Manual queue: Next plays these tracks before the current list continues.
  queue: [],
  enqueueSong: (song) => set((state) => ({ queue: [...state.queue.filter((s) => s.id !== song.id), song] })),
  playNextSong: (song) => set((state) => ({ queue: [song, ...state.queue.filter((s) => s.id !== song.id)] })),
  shiftQueue: () => {
    const [next, ...rest] = get().queue;
    if (!next) return null;
    set({ queue: rest });
    return next;
  },
  clearQueue: () => set({ queue: [] }),
}));

export const useSettingsStore = create(
  persist(
    (set, get) => ({
      theme: 'dark',
      language: 'vi',
      volume: 80,
      playbackRate: 1,
      crossfade: false,
      dynamicBackground: true,
      backgroundMode: 'dynamic',
      customBackgroundImage: '',
      customBackgroundMeta: null,
      customBackgroundBlur: 18,
      customBackgroundDim: 48,
      recentPlaylistIds: [],
      searchHistory: [],
      setTheme: (theme) => set({ theme }),
      toggleTheme: () => set({ theme: get().theme === 'dark' ? 'light' : 'dark' }),
      setLanguage: (language) => set({ language }),
      setVolume: (volume) => set({ volume: Math.min(100, Math.max(0, Number(volume))) }),
      setPlaybackRate: (playbackRate) => set({ playbackRate: Number(playbackRate) }),
      setCrossfade: (crossfade) => set({ crossfade: Boolean(crossfade) }),
      setDynamicBackground: (dynamicBackground) => set((state) => ({
        dynamicBackground: Boolean(dynamicBackground),
        backgroundMode: dynamicBackground ? (state.backgroundMode === 'off' ? 'dynamic' : state.backgroundMode) : 'off',
      })),
      setBackgroundMode: (mode) => {
        const next = ['dynamic', 'custom', 'off'].includes(mode) ? mode : 'dynamic';
        set({ backgroundMode: next, dynamicBackground: next !== 'off' });
      },
      setCustomBackgroundImage: (url, meta = null) => {
        const clean = safeBackgroundImageUrl(url) || '';
        set((state) => ({
          customBackgroundImage: clean,
          customBackgroundMeta: clean ? meta : null,
          ...(clean
            ? { backgroundMode: 'custom', dynamicBackground: true }
            : state.backgroundMode === 'custom'
              ? { backgroundMode: 'dynamic', dynamicBackground: true }
              : {}),
        }));
      },
      clearCustomBackgroundImage: () => set((state) => ({
        customBackgroundImage: '',
        customBackgroundMeta: null,
        backgroundMode: state.backgroundMode === 'custom' ? 'dynamic' : state.backgroundMode,
      })),
      setCustomBackgroundBlur: (blur) => set({
        customBackgroundBlur: Math.min(80, Math.max(0, Math.round(Number(blur) || 0))),
      }),
      setCustomBackgroundDim: (dim) => set({
        customBackgroundDim: Math.min(85, Math.max(15, Math.round(Number(dim) || 48))),
      }),
      recordRecentPlaylist: (id) => {
        const value = typeof id === 'string' ? id.trim() : '';
        if (!value) return;
        const prev = (get().recentPlaylistIds || []).filter((item) => item !== value);
        set({ recentPlaylistIds: [value, ...prev].slice(0, 20) });
      },
      addSearchHistory: (term) => {
        const trimmed = term.trim();
        if (!trimmed) return;
        const prev = get().searchHistory.filter((t) => t !== trimmed);
        set({ searchHistory: [trimmed, ...prev].slice(0, 20) });
      },
      removeSearchHistory: (term) => {
        set({ searchHistory: get().searchHistory.filter((t) => t !== term) });
      },
      clearSearchHistory: () => set({ searchHistory: [] }),
    }),
    {
      name: 'bcmusic-settings',
      partialize: (state) => ({
        theme: state.theme,
        language: state.language,
        volume: state.volume,
        playbackRate: state.playbackRate,
        crossfade: state.crossfade,
        dynamicBackground: state.dynamicBackground,
        backgroundMode: state.backgroundMode,
        customBackgroundImage: state.customBackgroundImage,
        customBackgroundMeta: state.customBackgroundMeta,
        customBackgroundBlur: state.customBackgroundBlur,
        customBackgroundDim: state.customBackgroundDim,
        recentPlaylistIds: state.recentPlaylistIds,
        searchHistory: state.searchHistory,
      }),
    }
  )
);

export const useUserStore = create(
  persist(
    (set, get) => ({
      userId: null,
      getUserId: () => {
        const existing = get().userId;
        if (existing) return existing;
        const newId = Date.now().toString(36) + Math.random().toString(36).slice(2, 9);
        set({ userId: newId });
        return newId;
      },
    }),
    {
      name: 'bcmusic-user',
      partialize: (state) => ({ userId: state.userId }),
    }
  )
);
