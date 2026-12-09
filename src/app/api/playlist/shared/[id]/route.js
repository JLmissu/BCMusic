import { NextResponse } from 'next/server';
import dbConnect from '@/lib/mongodb';
import { isObjectIdString } from '@/lib/input';
import { clientKey, consumeRateLimit } from '@/lib/rate-limit';
import Playlist from '@/models/Playlist';

// Public, read-only JSON view of a playlist its owner made public. Owner identity is omitted.
export async function GET(request, { params }) {
  const { id } = await params;
  if (!isObjectIdString(id)) {
    return NextResponse.json({ success: false, message: 'Invalid playlist id.' }, { status: 400 });
  }
  if (!(await consumeRateLimit(`shared-playlist:${clientKey(request)}`, { limit: 60, windowMs: 60_000 }))) {
    return NextResponse.json({ success: false, message: 'Too many requests.' }, { status: 429, headers: { 'Retry-After': '60' } });
  }

  try {
    await dbConnect();
    const playlist = await Playlist.findOne({ _id: id, isPublic: true }).select('name songs').lean();
    if (!playlist) {
      return NextResponse.json({ success: false, message: 'Playlist not found.' }, { status: 404 });
    }
    return NextResponse.json({
      success: true,
      data: {
        id: String(playlist._id),
        name: playlist.name,
        songs: Array.isArray(playlist.songs) ? playlist.songs : [],
      },
    });
  } catch {
    return NextResponse.json({ success: false, message: 'Server error.' }, { status: 500 });
  }
}
