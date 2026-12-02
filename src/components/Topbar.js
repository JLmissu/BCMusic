"use client";

import { Menu, Search, X } from 'lucide-react';
import Image from 'next/image';
import Link from 'next/link';
import { useRouter, useSearchParams } from 'next/navigation';
import { Suspense, useState } from 'react';
import AuthModal from '@/components/AuthModal';
import SearchSuggestionList from '@/components/SearchSuggestionList';
import SettingsPanel from '@/components/SettingsPanel';
import useSearchSuggestions from '@/components/useSearchSuggestions';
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
  const searchHistory = useSettingsStore((state) => state.searchHistory) || [];
  const t = getDictionary(language);
  const suggestionListId = 'topbar-search-suggestions';

  const navigateToSearch = (term) => {
    const trimmed = term.trim();
    setQuery(trimmed);
    router.push(trimmed ? `/search?q=${encodeURIComponent(trimmed)}` : '/search');
  };

  const suggestions = useSearchSuggestions({
    query,
    history: searchHistory,
    language,
    onSelect: navigateToSearch,
  });

  const handleSubmit = (event) => {
    event.preventDefault();
    suggestions.close();
    navigateToSearch(query);
  };

  return (
    <div className="ytm-topbar-search-wrap" onFocus={suggestions.open} onBlur={suggestions.onBlur}>
      <form onSubmit={handleSubmit} className="ytm-topbar-search" role="search">
        <Search size={17} strokeWidth={1.75} className="ytm-topbar-search-icon" aria-hidden="true" />
        <input
          type="text"
          inputMode="search"
          role="combobox"
          autoComplete="off"
          aria-autocomplete="list"
          aria-expanded={Boolean(suggestions.show)}
          aria-controls={suggestions.show ? suggestionListId : undefined}
          aria-activedescendant={suggestions.show && suggestions.activeIndex >= 0 ? `${suggestionListId}-${suggestions.activeIndex}` : undefined}
          value={query}
          onChange={(event) => {
            setQuery(event.target.value);
            suggestions.open();
          }}
          onKeyDown={suggestions.onKeyDown}
          placeholder={t.home.searchPlaceholder}
          aria-label={t.home.searchPlaceholder}
          className="ytm-topbar-search-input"
        />
        {query && (
          <button
            type="button"
            onClick={() => {
              suggestions.close();
              setQuery('');
            }}
            aria-label={t.home.clearSearch}
            className="ytm-topbar-search-clear"
          >
            <X size={15} />
          </button>
        )}
      </form>
      <SearchSuggestionList menu={suggestions} listId={suggestionListId} copy={t.searchPage} />
    </div>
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
            <div className="ytm-topbar-search-wrap">
              <div className="ytm-topbar-search">
                <Search size={17} strokeWidth={1.75} className="ytm-topbar-search-icon" aria-hidden="true" />
                <span className="ytm-topbar-search-placeholder">{t.home.searchPlaceholder}</span>
              </div>
            </div>
          }
        >
          <TopbarSearchForm language={language} />
        </Suspense>
      </div>

      <div className="ytm-topbar-actions">
        <SettingsPanel />
        <div className="md:hidden header-auth-wrapper">
          <AuthModal />
        </div>
      </div>
    </header>
  );
}
