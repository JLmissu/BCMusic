'use client';

import { useEffect, useState } from 'react';
import { safeBackgroundImageUrl } from './url-policy.js';

const DB_NAME = 'bcmusic-wallpapers';
const STORE_NAME = 'wallpapers';
const WALLPAPER_KEY = 'custom';
const ALLOWED_MIME = /^image\/(jpeg|jpg|png|webp|gif)$/i;
const MAX_UPLOAD_BYTES = 50 * 1024 * 1024;
const DIRECT_MAX_EDGE = 4096;
const GPU_MAX_EDGE = 7680;
const TARGET_COVER_WIDTH = 2560;
const TARGET_COVER_HEIGHT = 2160;

// Cover-aware dimension helper: preserves full original pixels up to 4K, and keeps ultra-wide
// panoramas (e.g. 10240x2880 -> 7680x2160) sharp on the vertical/cover axis instead of crushing them.
export function computeWallpaperDimensions(width, height, options = {}) {
  const w = Math.max(1, Math.round(Number(width) || 0));
  const h = Math.max(1, Math.round(Number(height) || 0));
  const directMax = options.directMaxEdge ?? DIRECT_MAX_EDGE;
  const maxEdge = options.maxEdge ?? GPU_MAX_EDGE;
  const minCoverW = options.minCoverWidth ?? TARGET_COVER_WIDTH;
  const minCoverH = options.minCoverHeight ?? TARGET_COVER_HEIGHT;

  if (w <= directMax && h <= directMax) {
    return { width: w, height: h, needsResize: false };
  }

  const coverScale = Math.min(1, Math.max(minCoverW / w, minCoverH / h));
  const gpuCapScale = Math.min(1, maxEdge / Math.max(w, h));
  const scale = Math.min(coverScale, gpuCapScale);
  return {
    width: Math.max(1, Math.round(w * scale)),
    height: Math.max(1, Math.round(h * scale)),
    needsResize: scale < 0.999,
  };
}

export function isIndexedDbWallpaper(value) {
  return typeof value === 'string' && value.startsWith('idb:custom-wallpaper');
}

function openWallpaperDb() {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('indexeddb_unavailable'));
      return;
    }
    const req = indexedDB.open(DB_NAME, 1);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_NAME)) {
        db.createObjectStore(STORE_NAME);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error('indexeddb_open_failed'));
  });
}

let cachedObjectUrl = null;
let cachedVersionKey = null;

function setCachedBlobUrl(versionKey, blob) {
  if (cachedObjectUrl && cachedVersionKey !== versionKey) {
    try { URL.revokeObjectURL(cachedObjectUrl); } catch { /* ignore */ }
    cachedObjectUrl = null;
  }
  if (!blob) {
    cachedVersionKey = null;
    return null;
  }
  if (cachedObjectUrl && cachedVersionKey === versionKey) {
    return cachedObjectUrl;
  }
  cachedObjectUrl = URL.createObjectURL(blob);
  cachedVersionKey = versionKey;
  return cachedObjectUrl;
}

export async function saveCustomWallpaperBlob(blob, meta = null) {
  const db = await openWallpaperDb();
  const versionKey = `idb:custom-wallpaper?v=${Date.now()}`;
  await new Promise((resolve, reject) => {
    const tx = db.transaction(STORE_NAME, 'readwrite');
    tx.objectStore(STORE_NAME).put({ blob, meta, savedAt: Date.now() }, WALLPAPER_KEY);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error || new Error('indexeddb_write_failed'));
  });
  db.close();
  setCachedBlobUrl(versionKey, blob);
  return versionKey;
}

export async function loadCustomWallpaperRecord() {
  const db = await openWallpaperDb();
  const record = await new Promise((resolve, reject) => {
    const tx = db.transaction(STORE_NAME, 'readonly');
    const req = tx.objectStore(STORE_NAME).get(WALLPAPER_KEY);
    req.onsuccess = () => resolve(req.result || null);
    req.onerror = () => reject(req.error || new Error('indexeddb_read_failed'));
  });
  db.close();
  return record;
}

export async function deleteCustomWallpaperBlob() {
  if (cachedObjectUrl) {
    try { URL.revokeObjectURL(cachedObjectUrl); } catch { /* ignore */ }
    cachedObjectUrl = null;
    cachedVersionKey = null;
  }
  try {
    const db = await openWallpaperDb();
    await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      tx.objectStore(STORE_NAME).delete(WALLPAPER_KEY);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
    db.close();
  } catch {
    // Ignore cleanup errors when IndexedDB is unavailable.
  }
}

function loadImageDimensions(file) {
  return new Promise((resolve, reject) => {
    const objectUrl = URL.createObjectURL(file);
    const img = new window.Image();
    img.onload = () => {
      URL.revokeObjectURL(objectUrl);
      resolve({ width: img.naturalWidth || img.width, height: img.naturalHeight || img.height, img });
    };
    img.onerror = () => {
      URL.revokeObjectURL(objectUrl);
      reject(new Error('decode_failed'));
    };
    img.src = objectUrl;
  });
}

function encodeCanvasBlob(canvas, mime, quality) {
  return new Promise((resolve) => {
    canvas.toBlob((blob) => resolve(blob), mime, quality);
  });
}

export async function processWallpaperFile(file) {
  if (!file || !ALLOWED_MIME.test(file.type || '') || file.size > MAX_UPLOAD_BYTES) {
    throw new Error('invalid_image');
  }
  const { width, height } = await loadImageDimensions(file);
  const target = computeWallpaperDimensions(width, height);

  if (!target.needsResize) {
    return {
      blob: file,
      width,
      height,
      originalWidth: width,
      originalHeight: height,
    };
  }

  const objectUrl = URL.createObjectURL(file);
  try {
    const img = await new Promise((resolve, reject) => {
      const el = new window.Image();
      el.onload = () => resolve(el);
      el.onerror = () => reject(new Error('decode_failed'));
      el.src = objectUrl;
    });
    const canvas = document.createElement('canvas');
    canvas.width = target.width;
    canvas.height = target.height;
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('canvas_unavailable');
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(img, 0, 0, target.width, target.height);

    // Prefer high-quality WebP for crisp edges & compact Blob; fall back to high-quality JPEG.
    let blob = await encodeCanvasBlob(canvas, 'image/webp', 0.94);
    if (!blob || blob.type !== 'image/webp') {
      blob = await encodeCanvasBlob(canvas, 'image/jpeg', 0.94);
    }
    if (!blob) throw new Error('encode_failed');

    return {
      blob,
      width: target.width,
      height: target.height,
      originalWidth: width,
      originalHeight: height,
    };
  } finally {
    URL.revokeObjectURL(objectUrl);
  }
}

export function useResolvedBackgroundUrl(rawSource) {
  const safe = safeBackgroundImageUrl(rawSource);
  const isIdb = isIndexedDbWallpaper(safe);
  const [resolved, setResolved] = useState(() => ({
    key: isIdb && cachedVersionKey === safe ? safe : null,
    url: isIdb && cachedVersionKey === safe ? cachedObjectUrl : null,
  }));

  useEffect(() => {
    if (!isIdb || !safe) return undefined;
    if (cachedVersionKey === safe && cachedObjectUrl) {
      return undefined;
    }
    let cancelled = false;
    loadCustomWallpaperRecord()
      .then((record) => {
        if (cancelled) return;
        const blob = record?.blob;
        if (blob instanceof Blob) {
          const url = setCachedBlobUrl(safe, blob);
          setResolved({ key: safe, url });
        } else {
          setResolved({ key: safe, url: null });
        }
      })
      .catch(() => {
        if (!cancelled) setResolved({ key: safe, url: null });
      });
    return () => { cancelled = true; };
  }, [isIdb, safe]);

  if (!safe) return null;
  if (!isIdb) return safe;
  if (cachedVersionKey === safe && cachedObjectUrl) return cachedObjectUrl;
  return resolved.key === safe ? resolved.url : null;
}
