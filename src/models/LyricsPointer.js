import mongoose from 'mongoose';

// Lightweight pointer cache: never stores lyric text, only verified track pointers with TTL.
const LyricsPointerSchema = new mongoose.Schema({
  songId: {
    type: String,
    required: true,
    unique: true,
  },
  lrclibId: {
    type: Number,
    default: null,
  },
  cleanTitle: {
    type: String,
    required: true,
    maxlength: 250,
  },
  cleanArtist: {
    type: String,
    required: true,
    maxlength: 250,
  },
  provider: {
    type: String,
    required: true,
    enum: ['LRCLIB', 'lyrics.ovh'],
  },
  status: {
    type: String,
    required: true,
    enum: ['synced', 'plain', 'instrumental'],
  },
  expiresAt: {
    type: Date,
    required: true,
  },
});

LyricsPointerSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 0 });

export default mongoose.models.LyricsPointer || mongoose.model('LyricsPointer', LyricsPointerSchema);
