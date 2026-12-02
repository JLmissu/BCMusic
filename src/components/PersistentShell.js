"use client";

import { Suspense, useEffect, useState } from 'react';
import { useSession } from 'next-auth/react';
import { useMusicStore } from '@/lib/store';
import AutoHideScrollbar from '@/components/AutoHideScrollbar';
import BottomNav from '@/components/BottomNav';
import DynamicBackground from '@/components/DynamicBackground';
import NowPlayingPanel from '@/components/NowPlayingPanel';
import Player from '@/components/Player';
import Sidebar from '@/components/Sidebar';
import SongModal from '@/components/SongModal';
import PageMotion from '@/components/PageMotion';
import Topbar from '@/components/Topbar';

export default function PersistentShell({ children }) {
  const { data: session } = useSession();
  const setFavorites = useMusicStore((state) => state.setFavorites);
  const [sidebarExpanded, setSidebarExpanded] = useState(false);
  const userId = session?.user?.id;

  useEffect(() => {
    const controller = new AbortController();
    setFavorites([]);
    if (userId) {
      fetch('/api/favorites', { signal: controller.signal })
        .then((res) => res.json())
        .then((data) => {
          if (!controller.signal.aborted && data.success) {
            setFavorites(data.data || []);
          }
        })
        .catch((err) => {
          if (!controller.signal.aborted) console.error('Error fetching favorites:', err);
        });
    }
    return () => controller.abort();
  }, [userId, setFavorites]);

  return (
    <>
      <DynamicBackground />
      <Topbar
        sidebarExpanded={sidebarExpanded}
        onToggleSidebar={() => setSidebarExpanded((value) => !value)}
      />
      <Sidebar expanded={sidebarExpanded} />
      <div className={`app-layout-main${sidebarExpanded ? ' app-layout-main--sidebar-expanded' : ''}`}>
        <PageMotion>{children}</PageMotion>
      </div>
      <AutoHideScrollbar />
      <NowPlayingPanel />
      <Player />
      <SongModal />
      <Suspense fallback={null}>
        <BottomNav />
      </Suspense>
    </>
  );
}
