"use client";

import { Settings } from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { getDictionary } from '@/lib/i18n';
import { useSettingsStore } from '@/lib/store';

export default function SettingsPanel() {
  const pathname = usePathname();
  const language = useSettingsStore((state) => state.language);
  const t = getDictionary(language);
  const active = pathname === '/settings';

  return (
    <Link
      href="/settings"
      aria-label={t.common.settings}
      aria-current={active ? 'page' : undefined}
      title={t.common.settings}
      className={`settings-trigger${active ? ' is-active' : ''}`}
    >
      <Settings size={20} />
    </Link>
  );
}
