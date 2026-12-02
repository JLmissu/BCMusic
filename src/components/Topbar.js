"use client";

import { Clock, Menu, Search, X } from 'lucide-react';
import Image from 'next/image';
import Link from 'next/link';
import { useRouter, useSearchParams } from 'next/navigation';
import { Suspense, useState } from 'react';
import AuthModal from '@/components/AuthModal';
import SettingsPanel from '@/components/SettingsPanel';
import { getDictionary } from '@/lib/i18n';
import { useSettingsStore } from '@/lib/store';

function TopbarSearchForm({ language }) {
  const router = useRouter();
  const searchParams = useSearchParams();
  const initialQuery = searchParams?.get('q') || searchParams?.get('search') || '';
  return <TopbarSearchInput key={initialQuery} initialQuery={initialQuery} language={language} router={router} />;
}

function TopbarSearchInput({ initialQuery, language, router }) {
  const [query, setQuery] = useState(initialQuery);
  const t = getDictionary(language);

  const handleSubmit = (event) => {
    event.preventDefault();
    const trimmed = query.trim();
    router.push(trimmed ? `/search?q=${encodeURIComponent(trimmed)}` : '/search');
  };

  return (
    <form onSubmit={handleSubmit} className="ytm-topbar-search" role="search">
      <Search size={17} strokeWidth={1.75} className="ytm-topbar-search-icon" aria-hidden="true" />
      <input
        type="text"
        inputMode="search"
        value={query}
        onChange={(event) => setQuery(event.target.value)}
        placeholder={t.home.searchPlaceholder}
        aria-label={t.home.searchPlaceholder}
        className="ytm-topbar-search-input"
      />
      {query && (
        <button
          type="button"
          onClick={() => setQuery('')}
          aria-label={t.home.clearSearch}
          className="ytm-topbar-search-clear"
        >
          <X size={15} />
        </button>
      )}
    </form>
  );
}

export default function Topbar({ sidebarExpanded = false, onToggleSidebar }) {
  const language = useSettingsStore((state) => state.language);
  const t = getDictionary(language);

  return (
    <header className="ytm-topbar">
      <div className="ytm-topbar-left">
        <button
          type="button"
          onClick={onToggleSidebar}
          aria-label={t.sidebar.toggleSidebar}
          aria-expanded={Boolean(sidebarExpanded)}
          className="ytm-topbar-menu"
        >
          <Menu size={20} strokeWidth={1.75} />
        </button>
        <Link href="/" className="ytm-topbar-brand">
          <span className="ytm-topbar-logo">
            <Image
              src="/logo.jpg"
              alt="BCMusic Logo"
              width={28}
              height={28}
              className="h-full w-full object-cover"
            />
          </span>
          <span className="ytm-topbar-brand-name">{t.common.brand}</span>
        </Link>
      </div>

      <div className="ytm-topbar-center">
        <Suspense
          fallback={
            <div className="ytm-topbar-search">
              <Search size={17} strokeWidth={1.75} className="ytm-topbar-search-icon" aria-hidden="true" />
              <span className="ytm-topbar-search-placeholder">{t.home.searchPlaceholder}</span>
            </div>
          }
        >
          <TopbarSearchForm language={language} />
        </Suspense>
      </div>

      <div className="ytm-topbar-actions">
        <Link
          href="/history"
          className="ytm-topbar-icon-btn"
          aria-label={t.common.history}
          title={t.common.history}
        >
          <Clock size={19} strokeWidth={1.75} />
        </Link>
        <SettingsPanel />
        <div className="md:hidden header-auth-wrapper">
          <AuthModal />
        </div>
      </div>
    </header>
  );
}
