import { getRequestUserId } from '@/lib/request-user';
import dbConnect from '@/lib/mongodb';
import {
  isLikelySoundCloudPlaylistOrShortUrl,
  resolveSoundCloudPlaylist,
  resolveSoundCloudUrl,
} from '@/lib/soundcloud';
import { LIMITS, boundedText, optionalText, readJsonBody } from '@/lib/input';
import { cleanTrackUrls, safeHttpsUrl, safeSourceUrl } from '@/lib/url-policy';
import Playlist from '@/models/Playlist';
import SoundCloudTrack from '@/models/SoundCloudTrack';
import { NextResponse } from 'next/server';

const isSoundCloudPage = (value) => {
  const safe = safeSourceUrl(value);
  return Boolean(safe) && /(^|\.)soundcloud\.com$/.test(new URL(safe).hostname);
};

/**
 * POST /api/soundcloud/import
 * Body: { url: string }
 *
 * Resolves a SoundCloud URL via oEmbed, saves the track metadata to MongoDB.
 */
export async function POST(request) {
  try {
    const userId = await getRequestUserId({ allowGuest: true });
    if (!userId) {
      return NextResponse.json({ success: false, message: 'Chưa đăng nhập.' }, { status: 401 });
    }
    const body = await readJsonBody(request);
    if (body === undefined) {
      return NextResponse.json({ success: false, message: 'Unsupported content type.' }, { status: 415 });
    }

    if (typeof body?.url !== 'string' || !body.url.trim()) {
      return NextResponse.json(
        { success: false, message: 'Missing SoundCloud URL.' },
        { status: 400 }
      );
    }

    const scUrl = body.url.trim();

    // Only https SoundCloud pages reach oEmbed/API v2; the URL is also used as the saved source link.
    if (!isSoundCloudPage(scUrl)) {
      return NextResponse.json(
        { success: false, message: 'invalid_url' },
        { status: 400 }
      );
    }

    let resolvedTrackUrl = scUrl;
    if (isLikelySoundCloudPlaylistOrShortUrl(scUrl)) {
      const v2 = await resolveSoundCloudPlaylist(scUrl);
      if (v2.kind === 'playlist') {
        if (!v2.tracks.length) {
          return NextResponse.json(
            { success: false, message: 'Playlist SoundCloud này không có bài hát công khai nào.' },
            { status: 422 }
          );
        }
        await dbConnect();
        const playlistSongs = v2.tracks.slice(0, LIMITS.playlistSongs).map((song) => {
          const urls = cleanTrackUrls(song);
          return {
            id: boundedText(song.id, LIMITS.id),
            title: boundedText(song.title, LIMITS.title),
            thumbnail: safeHttpsUrl(song.thumbnail) ?? undefined,
            artist: optionalText(song.artist, LIMITS.text),
            publishedAt: optionalText(song.publishedAt, 64),
            source: 'soundcloud',
            embedUrl: urls.embedUrl,
            sourceUrl: urls.sourceUrl,
          };
        }).filter((song) => song.id && song.title);

        const newPlaylist = await Playlist.create({
          userId,
          name: boundedText(v2.title, LIMITS.name) || 'SoundCloud Playlist',
          songs: playlistSongs,
        });

        return NextResponse.json({
          success: true,
          type: 'playlist',
          importedCount: playlistSongs.length,
          data: {
            id: newPlaylist._id.toString(),
            name: newPlaylist.name,
            songs: playlistSongs,
            isPublic: false,
            createdAt: newPlaylist.createdAt.toISOString(),
          },
        });
      }
      if (v2.canonicalUrl && isSoundCloudPage(v2.canonicalUrl)) {
        resolvedTrackUrl = v2.canonicalUrl;
      }
    }

    // Resolve single-track metadata via oEmbed
    const trackData = await resolveSoundCloudUrl(resolvedTrackUrl);

    await dbConnect();

    // Check if already imported by this user
    const existing = await SoundCloudTrack.findOne({
      userId,
      scId: trackData.id,
    }).lean();

    if (existing) {
      return NextResponse.json(
        { success: false, message: 'already_imported' },
        { status: 409 }
      );
    }

    // Save to MongoDB. A concurrent import of the same track fails on the unique index.
    let newTrack;
    try {
      newTrack = await SoundCloudTrack.create({
        scId: trackData.id,
        scTrackId: trackData.scTrackId,
        title: trackData.title,
        artist: trackData.artist,
        thumbnail: trackData.thumbnail,
        sourceUrl: resolvedTrackUrl,
        embedUrl: trackData.embedUrl,
        userId,
      });
    } catch (error) {
      if (error.code === 11000) {
        return NextResponse.json({ success: false, message: 'already_imported' }, { status: 409 });
      }
      throw error;
    }

    return NextResponse.json({
      success: true,
      data: {
        id: trackData.id,
        title: trackData.title,
        artist: trackData.artist,
        thumbnail: trackData.thumbnail,
        sourceUrl: resolvedTrackUrl,
        embedUrl: trackData.embedUrl,
        source: 'soundcloud',
        importedAt: newTrack.importedAt.toISOString(),
      },
    });
  } catch (error) {
    console.error('SoundCloud import error:', error);

    const statusCode = error.message?.includes('oEmbed failed') ? 422 : 500;
    return NextResponse.json(
      { success: false, message: statusCode === 422 ? 'Không đọc được link SoundCloud.' : 'Không thể nhập bài SoundCloud.' },
      { status: statusCode }
    );
  }
}

/**
 * GET /api/soundcloud/import
 *
 * Returns all SoundCloud tracks imported by a user.
 */
export async function GET(request) {
  try {
    const userId = await getRequestUserId({ allowGuest: true });
    if (!userId) {
      return NextResponse.json({ success: false, message: 'Chưa đăng nhập.' }, { status: 401 });
    }


    await dbConnect();

    const tracks = await SoundCloudTrack.find({ userId })
      .sort({ importedAt: -1 })
      .lean();

    const formatted = tracks.map((t) => ({
      id: t.scId,
      title: t.title,
      artist: t.artist,
      thumbnail: t.thumbnail,
      sourceUrl: t.sourceUrl,
      embedUrl: t.embedUrl,
      source: 'soundcloud',
      importedAt: t.importedAt ? new Date(t.importedAt).toISOString() : null,
    }));

    return NextResponse.json({ success: true, data: formatted });
  } catch (error) {
    console.error('SoundCloud tracks GET error:', error);
    return NextResponse.json(
      { success: false, message: 'Không thể tải danh sách SoundCloud.' },
      { status: 500 }
    );
  }
}

/**
 * DELETE /api/soundcloud/import
 * Body: { scId: string }
 *
 * Removes an imported SoundCloud track.
 */
export async function DELETE(request) {
  try {
    const userId = await getRequestUserId({ allowGuest: true });
    if (!userId) {
      return NextResponse.json({ success: false, message: 'Chưa đăng nhập.' }, { status: 401 });
    }
    const body = await readJsonBody(request);
    if (body === undefined) {
      return NextResponse.json({ success: false, message: 'Unsupported content type.' }, { status: 415 });
    }

    if (typeof body?.scId !== 'string' || !body.scId) {
      return NextResponse.json(
        { success: false, message: 'Missing scId.' },
        { status: 400 }
      );
    }

    await dbConnect();

    const result = await SoundCloudTrack.deleteOne({
      userId,
      scId: body.scId,
    });

    if (result.deletedCount === 0) {
      return NextResponse.json(
        { success: false, message: 'Track not found.' },
        { status: 404 }
      );
    }

    return NextResponse.json({ success: true });
  } catch (error) {
    console.error('SoundCloud track DELETE error:', error);
    return NextResponse.json(
      { success: false, message: 'Không thể xóa bài SoundCloud.' },
      { status: 500 }
    );
  }
}
