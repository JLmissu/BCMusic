import { getYouTubeSongs } from '@/lib/youtube';
import { clientKey, consumeRateLimit } from '@/lib/rate-limit';
import { LIMITS } from '@/lib/input';
import { NextResponse } from 'next/server';

const ORDERS = ['relevance', 'viewCount', 'date'];
const PAGE_TOKEN_RE = /^[A-Za-z0-9_-]{1,100}$/;

export async function GET(request) {
  const { searchParams } = new URL(request.url);
  const query = (searchParams.get('q') || '').trim();
  const order = searchParams.get('order') || 'viewCount';
  const pageToken = (searchParams.get('pageToken') || '').trim();
  const rawMax = searchParams.get('maxResults');
  const parsedMax = rawMax === null || rawMax === '' ? 8 : Number.parseInt(rawMax, 10);
  const maxResults = Number.isFinite(parsedMax) ? Math.min(10, Math.max(1, parsedMax)) : 8;

  if (!query) {
    return NextResponse.json({ items: [] }, { status: 400 });
  }
  if (query.length > LIMITS.query || !ORDERS.includes(order)) {
    return NextResponse.json({ items: [] }, { status: 400 });
  }
  if (pageToken && !PAGE_TOKEN_RE.test(pageToken)) {
    return NextResponse.json({ items: [] }, { status: 400 });
  }
  if (!(await consumeRateLimit(`explore:${clientKey(request)}`, { limit: 60, windowMs: 60_000 }))) {
    return NextResponse.json({ items: [] }, { status: 429, headers: { 'Retry-After': '60' } });
  }

  try {
    const result = await getYouTubeSongs(query, pageToken, order, maxResults, 'all', { cacheScope: 'feed' });
    if (result.unavailable) {
      return NextResponse.json({ items: [] }, { status: 503, headers: { 'Retry-After': '30' } });
    }
    return NextResponse.json({
      items: result.items,
      nextPageToken: result.nextPageToken ?? null,
      prevPageToken: result.prevPageToken ?? null,
    });
  } catch {
    return NextResponse.json({ items: [] }, { status: 500 });
  }
}
