"use client";

import { Home, Library, Search, CloudDownload, ListMusic, Sparkles } from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { getDictionary } from '@/lib/i18n';
import { useSettingsStore } from '@/lib/store';
import AuthModal from '@/components/AuthModal';

const sidebarItems = [
  { key: 'home', href: '/', icon: Home },
  { key: 'forYou', href: '/for-you', icon: Sparkles },
  { key: 'search', href: '/search', icon: Search },
  { key: 'library', href: '/history', icon: Library },
  { key: 'playlist', href: '/playlist', icon: ListMusic },
  { key: 'soundcloud', href: '/soundcloud', icon: CloudDownload },
];

export default function Sidebar({ expanded = false }) {
  const pathname = usePathname();
  const language = useSettingsStore((state) => state.language);
  const t = getDictionary(language);

  const isActive = (href) => {
    if (href === '/') return pathname === '/' || pathname === '';
    return pathname === href;
  };

  return (
    <nav className={`sidebar${expanded ? ' is-expanded' : ''}`} aria-label="Main navigation">
      {/* Nav Items */}
      <div className="sidebar-nav-items">
        {sidebarItems.map((item) => {
          const Icon = item.icon;
          const active = isActive(item.href);

          return (
            <Link
              key={item.key}
              href={item.href}
              className={`sidebar-nav-item ${active ? 'is-active' : ''}`}
              aria-current={active ? 'page' : undefined}
              aria-label={t.sidebar[item.key]}
              title={t.sidebar[item.key]}
            >
              <Icon size={20} strokeWidth={active ? 2.1 : 1.65} />
              <span className="sidebar-nav-label">{t.sidebar[item.key]}</span>
            </Link>
          );
        })}
      </div>

      {/* Auth */}
      <div className="sidebar-auth">
        <AuthModal />
      </div>
    </nav>
  );
}

