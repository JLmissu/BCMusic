import mongoose from 'mongoose';

const CachedSongSchema = new mongoose.Schema(
  {
    id: { type: String, required: true },
    title: { type: String, required: true },
    rawTitle: { type: String },
    artist: { type: String },
    channelTitle: { type: String },
    thumbnail: { type: String },
    publishedAt: { type: String },
    viewCount: { type: String },
    durationSeconds: { type: Number },
  },
  { _id: false }
);

const SongCacheSchema = new mongoose.Schema({
  // Unique key for this cache entry, e.g. "tiktok remix ncs__viewCount__5"
  cacheKey: {
    type: String,
    required: true,
    unique: true,
  },
  query: {
    type: String,
    required: true,
  },
  order: {
    type: String,
    required: true,
    enum: ['relevance', 'viewCount', 'date'],
  },
  maxResults: {
    type: Number,
    default: 5,
  },
  songs: {
    type: [CachedSongSchema],
    default: [],
  },
  // Only derived YouTube cache data; old entries are verified on their next read.
  shortsFiltered: { type: Boolean, default: false },
  shortsFilterVersion: { type: Number, default: 0 },
  nextPageToken: {
    type: String,
    default: null,
  },
  prevPageToken: {
    type: String,
    default: null,
  },
  // Cache expiry: entries older than this are considered stale
  cachedAt: {
    type: Date,
    default: Date.now,
  },
});

// Keep cached entries for 7 days in MongoDB so stale fallback survives temporary YouTube quota/outage windows.
export const SONG_CACHE_STALE_TTL_SECONDS = 7 * 24 * 60 * 60;
SongCacheSchema.index({ cachedAt: 1 }, { expireAfterSeconds: SONG_CACHE_STALE_TTL_SECONDS });

export default mongoose.models.SongCache || mongoose.model('SongCache', SongCacheSchema);
