"use client";

import { useEffect, useState } from 'react';
import CategoryScroller from '@/components/CategoryScroller';
import { useSettingsStore } from '@/lib/store';

function getGreeting(language, hour = 9) {
  if (language === 'vi') {
    if (hour < 12) return 'Chào buổi sáng';
    if (hour < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }
  if (hour < 12) return 'Good Morning';
  if (hour < 18) return 'Good Afternoon';
  return 'Good Evening';
}

export default function HomeHeader({ categories, currentQuery, currentSearch, children = null }) {
  const [clientHour, setClientHour] = useState(null);
  const storeLanguage = useSettingsStore((state) => state.language);
  const greeting = clientHour === null ? getGreeting('vi', 9) : getGreeting(storeLanguage, clientHour);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- preserve SSR greeting on first client render before reading local clock/language
    setClientHour(new Date().getHours());
  }, [storeLanguage]);

  return (
    <header className="home-header">
      {!currentSearch && (
        <div className="mx-auto mb-4 px-4 sm:px-8" style={{ maxWidth: '80rem' }}>
          <p data-motion-intro className="home-header-greeting">{greeting}</p>
        </div>
      )}

      {!currentSearch && children}

      {/* Category Pills */}
      {!currentSearch && (
        <div id="music-discovery" data-motion-intro className="home-header-categories mx-auto mb-6 px-4 sm:px-8" style={{ maxWidth: '80rem' }}>
          <CategoryScroller categories={categories} currentQuery={currentQuery} />
        </div>
      )}
    </header>
  );
}
