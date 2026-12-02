"use client";

import { ExternalLink, ImagePlus, Search, Trash2, Upload, User, X } from 'lucide-react';
import Link from 'next/link';
import { useSession } from 'next-auth/react';
import { useRef, useState } from 'react';
import { getDictionary } from '@/lib/i18n';
import { useSettingsStore } from '@/lib/store';
import { safeBackgroundImageUrl } from '@/lib/url-policy';

const PLAYBACK_RATES = [0.75, 1, 1.25, 1.5];
const SECTION_IDS = ['appearance', 'playback', 'general', 'account', 'about'];

function compressImageFile(file) {
  return new Promise((resolve, reject) => {
    if (!file || !/^image\/(jpeg|jpg|png|webp|gif)$/i.test(file.type || '')) {
      reject(new Error('invalid_image'));
      return;
    }
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('read_failed'));
    reader.onload = () => {
      const img = new window.Image();
      img.onerror = () => reject(new Error('decode_failed'));
      img.onload = () => {
        const maxDim = 1600;
        const scale = Math.min(1, maxDim / Math.max(img.width || 1, img.height || 1));
        const width = Math.max(1, Math.round(img.width * scale));
        const height = Math.max(1, Math.round(img.height * scale));
        const canvas = document.createElement('canvas');
        canvas.width = width;
        canvas.height = height;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          reject(new Error('canvas_unavailable'));
          return;
        }
        ctx.drawImage(img, 0, 0, width, height);
        resolve(canvas.toDataURL('image/jpeg', 0.82));
      };
      img.src = String(reader.result || '');
    };
    reader.readAsDataURL(file);
  });
}

function SettingsSwitch({ checked, onChange, label }) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={Boolean(checked)}
      aria-label={label}
      onClick={() => onChange(!checked)}
      className={`settings-toggle${checked ? ' is-on' : ''}`}
    >
      <span className="settings-toggle-knob" aria-hidden="true" />
    </button>
  );
}

export default function SettingsPageView() {
  const { data: session } = useSession();
  const {
    theme,
    language,
    volume,
    playbackRate,
    crossfade,
    dynamicBackground,
    backgroundMode,
    customBackgroundImage,
    customBackgroundBlur,
    customBackgroundDim,
    searchHistory,
    setTheme,
    setLanguage,
    setVolume,
    setPlaybackRate,
    setCrossfade,
    setDynamicBackground,
    setBackgroundMode,
    setCustomBackgroundImage,
    clearCustomBackgroundImage,
    setCustomBackgroundBlur,
    setCustomBackgroundDim,
    clearSearchHistory,
  } = useSettingsStore();

  const [activeSection, setActiveSection] = useState('appearance');
  const [filterQuery, setFilterQuery] = useState('');
  const [urlDraft, setUrlDraft] = useState(() => (
    customBackgroundImage && !customBackgroundImage.startsWith('data:') ? customBackgroundImage : ''
  ));
  const [imageError, setImageError] = useState('');
  const [uploading, setUploading] = useState(false);
  const fileInputRef = useRef(null);

  const t = getDictionary(language);
  const s = t.settings;
  const vi = language === 'vi';
  const effectiveMode = backgroundMode || (dynamicBackground === false ? 'off' : 'dynamic');
  const blurValue = Number.isFinite(Number(customBackgroundBlur)) ? Number(customBackgroundBlur) : 18;
  const dimValue = Number.isFinite(Number(customBackgroundDim)) ? Number(customBackgroundDim) : 48;
  const safePreview = safeBackgroundImageUrl(customBackgroundImage);
  const normalizedFilter = filterQuery.trim().toLowerCase();

  const handleFileChange = async (event) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (!file) return;
    setImageError('');
    setUploading(true);
    try {
      const dataUrl = await compressImageFile(file);
      const valid = safeBackgroundImageUrl(dataUrl);
      if (!valid) {
        setImageError(s.invalidImage);
      } else {
        setCustomBackgroundImage(valid);
        setUrlDraft('');
      }
    } catch {
      setImageError(s.invalidImage);
    } finally {
      setUploading(false);
    }
  };

  const handleApplyUrl = (event) => {
    event.preventDefault();
    const valid = safeBackgroundImageUrl(urlDraft);
    if (!valid) {
      setImageError(s.invalidImage);
      return;
    }
    setImageError('');
    setCustomBackgroundImage(valid);
  };

  const handleClearImage = () => {
    setImageError('');
    setUrlDraft('');
    clearCustomBackgroundImage();
  };

  const groups = [
    {
      section: 'appearance',
      id: 'wallpaper',
      heading: s.backgroundSection,
      rows: [
        {
          id: 'background-mode',
          title: s.backgroundMode,
          desc: s.backgroundModeDesc,
          keywords: 'dynamic background wallpaper nền động ảnh tùy chỉnh tắt mode',
          control: (
            <div className="settings-segmented" role="group" aria-label={s.backgroundMode}>
              {[
                ['dynamic', s.modeDynamic],
                ['custom', s.modeCustom],
                ['off', s.modeOff],
              ].map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  aria-pressed={effectiveMode === id}
                  onClick={() => setBackgroundMode(id)}
                  className={`settings-seg-btn${effectiveMode === id ? ' is-active' : ''}`}
                >
                  {label}
                </button>
              ))}
            </div>
          ),
        },
        {
          id: 'dynamic-toggle',
          title: s.dynamicBackground,
          desc: s.dynamicBackgroundDesc,
          keywords: 'dynamic background nền động ảnh bìa',
          control: (
            <SettingsSwitch
              checked={dynamicBackground !== false && effectiveMode !== 'off'}
              onChange={(checked) => setDynamicBackground(checked)}
              label={s.dynamicBackground}
            />
          ),
        },
        {
          id: 'custom-wallpaper',
          title: s.customWallpaper,
          desc: s.customWallpaperDesc,
          keywords: 'custom wallpaper image photo upload url ảnh nền tùy chỉnh tải ảnh',
          fullWidth: true,
          control: (
            <div className="settings-wallpaper-panel">
              <div className="settings-wallpaper-actions">
                <input
                  ref={fileInputRef}
                  type="file"
                  accept="image/png,image/jpeg,image/webp,image/gif"
                  onChange={handleFileChange}
                  className="hidden"
                  aria-label={s.uploadImage}
                />
                <button
                  type="button"
                  onClick={() => fileInputRef.current?.click()}
                  disabled={uploading}
                  className="settings-btn-primary"
                >
                  <Upload size={15} aria-hidden="true" />
                  <span>{uploading ? (vi ? 'Đang xử lý...' : 'Processing...') : s.uploadImage}</span>
                </button>
                {safePreview && (
                  <button
                    type="button"
                    onClick={handleClearImage}
                    className="settings-btn-ghost"
                  >
                    <Trash2 size={15} aria-hidden="true" />
                    <span>{s.removeImage}</span>
                  </button>
                )}
              </div>

              <form onSubmit={handleApplyUrl} className="settings-wallpaper-url-form">
                <input
                  type="text"
                  inputMode="url"
                  value={urlDraft}
                  onChange={(event) => {
                    setUrlDraft(event.target.value);
                    if (imageError) setImageError('');
                  }}
                  placeholder={s.imageUrlPlaceholder}
                  aria-label={s.imageUrlPlaceholder}
                  className="settings-url-input"
                />
                <button type="submit" className="settings-btn-secondary">
                  {s.applyUrl}
                </button>
              </form>

              {imageError && (
                <p role="alert" className="settings-error-text">
                  {imageError}
                </p>
              )}

              {safePreview ? (
                <div className="settings-wallpaper-preview">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={safePreview}
                    alt={s.customWallpaper}
                    className="settings-wallpaper-preview-img"
                    style={{
                      filter: `blur(${Math.round(blurValue * 0.45)}px)`,
                      transform: `scale(${(1 + blurValue * 0.0025).toFixed(3)})`,
                    }}
                  />
                  <div
                    className="settings-wallpaper-preview-scrim"
                    style={{ background: `rgba(9, 10, 14, ${(dimValue / 100).toFixed(2)})` }}
                  />
                  <span className="settings-wallpaper-preview-label">
                    {effectiveMode === 'custom'
                      ? (vi ? 'Đang áp dụng làm ảnh nền' : 'Active custom wallpaper')
                      : (vi ? 'Ảnh đã lưu (chọn chế độ Ảnh tùy chỉnh để bật)' : 'Saved (switch mode to Custom image to apply)')}
                  </span>
                </div>
              ) : (
                <div className="settings-wallpaper-empty">
                  <ImagePlus size={18} aria-hidden="true" />
                  <span>{vi ? 'Chưa chọn ảnh nền riêng' : 'No custom wallpaper selected'}</span>
                </div>
              )}
            </div>
          ),
        },
        {
          id: 'wallpaper-blur',
          title: s.wallpaperBlur,
          desc: s.wallpaperBlurDesc,
          keywords: 'blur độ mờ ảnh nền',
          control: (
            <div className="settings-slider-group">
              <input
                type="range"
                min={0}
                max={80}
                value={blurValue}
                aria-label={s.wallpaperBlur}
                onChange={(event) => setCustomBackgroundBlur(event.target.value)}
                className="music-range settings-range"
              />
              <span className="settings-slider-value">{blurValue} px</span>
            </div>
          ),
        },
        {
          id: 'wallpaper-dim',
          title: s.wallpaperDim,
          desc: s.wallpaperDimDesc,
          keywords: 'dim overlay opacity độ tối lớp phủ',
          control: (
            <div className="settings-slider-group">
              <input
                type="range"
                min={15}
                max={85}
                value={dimValue}
                aria-label={s.wallpaperDim}
                onChange={(event) => setCustomBackgroundDim(event.target.value)}
                className="music-range settings-range"
              />
              <span className="settings-slider-value">{dimValue}%</span>
            </div>
          ),
        },
      ],
    },
    {
      section: 'appearance',
      id: 'theme-group',
      heading: s.theme,
      rows: [
        {
          id: 'color-theme',
          title: s.theme,
          desc: s.themeDesc,
          keywords: 'dark light theme tối sáng giao diện màu',
          control: (
            <div className="settings-segmented" role="group" aria-label={s.theme}>
              <button
                type="button"
                aria-pressed={theme === 'dark'}
                onClick={() => setTheme('dark')}
                className={`settings-seg-btn${theme === 'dark' ? ' is-active' : ''}`}
              >
                {s.dark}
              </button>
              <button
                type="button"
                aria-pressed={theme === 'light'}
                onClick={() => setTheme('light')}
                className={`settings-seg-btn${theme === 'light' ? ' is-active' : ''}`}
              >
                {s.light}
              </button>
            </div>
          ),
        },
      ],
    },
    {
      section: 'playback',
      id: 'audio-group',
      heading: s.audio,
      rows: [
        {
          id: 'volume',
          title: s.volume,
          desc: s.volumeDesc,
          keywords: 'volume audio âm lượng loa',
          control: (
            <div className="settings-slider-group">
              <input
                type="range"
                min={0}
                max={100}
                value={volume}
                aria-label={s.volume}
                onChange={(event) => setVolume(event.target.value)}
                className="music-range settings-range"
              />
              <span className="settings-slider-value">{volume}%</span>
            </div>
          ),
        },
        {
          id: 'playback-speed',
          title: s.playbackSpeed,
          desc: s.playbackSpeedDesc,
          keywords: 'speed rate tốc độ phát',
          control: (
            <div className="settings-segmented" role="group" aria-label={s.playbackSpeed}>
              {PLAYBACK_RATES.map((rate) => (
                <button
                  key={rate}
                  type="button"
                  aria-pressed={playbackRate === rate}
                  onClick={() => setPlaybackRate(rate)}
                  className={`settings-seg-btn${playbackRate === rate ? ' is-active' : ''}`}
                >
                  {rate === 1 ? '1x' : `${rate}x`}
                </button>
              ))}
            </div>
          ),
        },
        {
          id: 'crossfade',
          title: s.crossfade,
          desc: s.crossfadeDesc,
          keywords: 'crossfade chuyển bài mượt mà',
          control: (
            <SettingsSwitch
              checked={Boolean(crossfade)}
              onChange={(checked) => setCrossfade(checked)}
              label={s.crossfade}
            />
          ),
        },
      ],
    },
    {
      section: 'general',
      id: 'general-group',
      heading: s.sections.general,
      rows: [
        {
          id: 'language',
          title: s.language,
          desc: s.languageDesc,
          keywords: 'language tiếng việt english ngôn ngữ',
          control: (
            <div className="settings-segmented" role="group" aria-label={s.language}>
              <button
                type="button"
                aria-pressed={language === 'vi'}
                onClick={() => setLanguage('vi')}
                className={`settings-seg-btn${language === 'vi' ? ' is-active' : ''}`}
              >
                {s.vietnamese}
              </button>
              <button
                type="button"
                aria-pressed={language === 'en'}
                onClick={() => setLanguage('en')}
                className={`settings-seg-btn${language === 'en' ? ' is-active' : ''}`}
              >
                {s.english}
              </button>
            </div>
          ),
        },
        {
          id: 'search-history',
          title: s.searchHistory,
          desc: searchHistory?.length
            ? `${searchHistory.length} ${vi ? 'từ khóa đã lưu' : 'saved searches'}`
            : s.noSearchHistory,
          keywords: 'search history lịch sử tìm kiếm xóa',
          control: (
            <button
              type="button"
              onClick={clearSearchHistory}
              disabled={!searchHistory?.length}
              className="settings-btn-secondary"
            >
              {s.clearSearchHistory}
            </button>
          ),
        },
      ],
    },
    {
      section: 'account',
      id: 'account-group',
      heading: s.sections.account,
      rows: [
        {
          id: 'account-status',
          title: session?.user ? (session.user.name || session.user.username) : (vi ? 'Chế độ khách' : 'Guest mode'),
          desc: session?.user
            ? (vi ? 'Đã đăng nhập — đồng bộ yêu thích, lịch sử và YouTube Music trong trang hồ sơ' : 'Signed in — manage profile and YouTube Music sync')
            : (vi ? 'Đăng nhập từ thanh bên trái để đồng bộ thư viện trên nhiều thiết bị' : 'Sign in from the left sidebar to sync your library across devices'),
          keywords: 'account profile tài khoản hồ sơ đăng nhập youtube',
          control: (
            <Link href="/profile" className="settings-btn-secondary">
              <User size={15} aria-hidden="true" />
              <span>{vi ? 'Mở hồ sơ' : 'Open profile'}</span>
            </Link>
          ),
        },
        {
          id: 'library-link',
          title: vi ? 'Thư viện & lịch sử nghe' : 'Library & listening history',
          desc: vi ? 'Xem lại bài hát đã nghe và danh sách yêu thích' : 'Browse recently played tracks and favorites',
          keywords: 'library history thư viện lịch sử nghe',
          control: (
            <Link href="/history" className="settings-btn-secondary">
              <ExternalLink size={15} aria-hidden="true" />
              <span>{vi ? 'Mở thư viện' : 'Open library'}</span>
            </Link>
          ),
        },
      ],
    },
    {
      section: 'about',
      id: 'about-group',
      heading: s.sections.about,
      rows: [
        {
          id: 'about-app',
          title: 'BCMusic Web',
          desc: s.saved,
          keywords: 'about version giới thiệu bcmusic',
          control: <span className="settings-slider-value">Web Client</span>,
        },
        {
          id: 'shortcuts-info',
          title: vi ? 'Phím tắt nhanh' : 'Keyboard shortcuts',
          desc: vi ? 'Nhấn Esc để đóng màn hình Đang phát; dùng mũi tên Lên/Xuống để chọn gợi ý tìm kiếm' : 'Press Esc to close Now Playing; use Up/Down arrows in search suggestions',
          keywords: 'shortcuts phím tắt esc',
          control: <span className="settings-slider-value">Esc · ↑↓</span>,
        },
      ],
    },
  ];

  const visibleGroups = groups
    .filter((group) => normalizedFilter || group.section === activeSection)
    .map((group) => {
      if (!normalizedFilter) return group;
      const matchedRows = group.rows.filter((row) =>
        `${group.heading} ${row.title} ${row.desc} ${row.keywords || ''}`.toLowerCase().includes(normalizedFilter)
      );
      return { ...group, rows: matchedRows };
    })
    .filter((group) => group.rows.length > 0);

  return (
    <main className="app-shell relative pb-12">
      <div className="settings-page mx-auto px-4 sm:px-8" style={{ maxWidth: '74rem' }}>
        <aside className="settings-page-nav" aria-label={s.title}>
          <h1 className="settings-page-title">{s.title}</h1>

          <div className="settings-page-search">
            <Search size={15} className="settings-page-search-icon" aria-hidden="true" />
            <input
              type="text"
              value={filterQuery}
              onChange={(event) => setFilterQuery(event.target.value)}
              placeholder={s.searchPlaceholder}
              aria-label={s.searchPlaceholder}
              className="settings-page-search-input"
            />
            {filterQuery && (
              <button
                type="button"
                onClick={() => setFilterQuery('')}
                aria-label={t.home.clearSearch}
                className="settings-page-search-clear"
              >
                <X size={14} />
              </button>
            )}
          </div>

          <nav className="settings-page-tabs" aria-label={s.title}>
            {SECTION_IDS.map((sectionId) => {
              const active = !normalizedFilter && activeSection === sectionId;
              return (
                <button
                  key={sectionId}
                  type="button"
                  aria-current={active ? 'page' : undefined}
                  onClick={() => {
                    setFilterQuery('');
                    setActiveSection(sectionId);
                  }}
                  className={`settings-page-tab${active ? ' is-active' : ''}`}
                >
                  {s.sections[sectionId]}
                </button>
              );
            })}
          </nav>
        </aside>

        <section className="settings-page-content" aria-live="polite">
          {visibleGroups.length === 0 ? (
            <div className="settings-group-card settings-empty-card">
              <p className="muted-text text-sm">{s.noResults}</p>
            </div>
          ) : (
            visibleGroups.map((group) => (
              <div key={group.id} className="settings-group">
                <h2 className="settings-group-heading">{group.heading}</h2>
                <div className="settings-group-card">
                  {group.rows.map((row) => (
                    <div
                      key={row.id}
                      className={`settings-row${row.fullWidth ? ' settings-row--stacked' : ''}`}
                    >
                      <div className="settings-row-copy">
                        <div className="settings-row-title">{row.title}</div>
                        <p className="settings-row-desc">{row.desc}</p>
                      </div>
                      <div className="settings-row-control">{row.control}</div>
                    </div>
                  ))}
                </div>
              </div>
            ))
          )}
        </section>
      </div>
    </main>
  );
}
