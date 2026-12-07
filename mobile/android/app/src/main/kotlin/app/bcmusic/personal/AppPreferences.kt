package app.bcmusic.personal

import android.content.Context
import org.json.JSONObject

data class AppPreferences(
    val light: Boolean = false,
    val volume: Int = 100,
    val speed: Float = 1f,
    val motion: Boolean = true,
    val repeatMode: String = "off",
    val shuffle: Boolean = false,
    val downloadQuality: String = "standard",
    val crossfade: Boolean = false,
    val backgroundMode: String = "dynamic",
    val wallpaperPath: String = "",
    val wallpaperBlur: Int = 16,
    val wallpaperDim: Int = 46,
    val uiScale: Int = 100,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "light" to light,
        "volume" to volume,
        "speed" to speed.toDouble(),
        "motion" to motion,
        "repeatMode" to repeatMode,
        "shuffle" to shuffle,
        "downloadQuality" to downloadQuality,
        "crossfade" to crossfade,
        "backgroundMode" to backgroundMode,
        "wallpaperPath" to wallpaperPath,
        "wallpaperBlur" to wallpaperBlur,
        "wallpaperDim" to wallpaperDim,
        "uiScale" to uiScale,
    )

    companion object {
        val speeds = setOf(.75f, 1f, 1.25f, 1.5f, 2f)
        val repeatModes = setOf("off", "all", "one")
        val downloadQualities = setOf("economy", "standard", "high")
        val backgroundModes = setOf("dynamic", "custom", "off")

        fun fromMap(values: Map<*, *>, defaults: AppPreferences = AppPreferences()): AppPreferences {
            val rate = (values["speed"] as? Number)?.toDouble()
            val repeat = values["repeatMode"] as? String
            val quality = values["downloadQuality"] as? String
            val bgMode = values["backgroundMode"] as? String
            val nextWallpaperPath = if (values.containsKey("wallpaperPath")) {
                (values["wallpaperPath"] as? String ?: "").trim().take(512)
            } else {
                defaults.wallpaperPath
            }
            return AppPreferences(
                values["light"] as? Boolean ?: defaults.light,
                (values["volume"] as? Number)?.toInt()?.coerceIn(0, 100) ?: defaults.volume,
                speeds.find { it.toDouble() == rate } ?: defaults.speed,
                values["motion"] as? Boolean ?: defaults.motion,
                if (repeat in repeatModes) repeat!! else defaults.repeatMode,
                values["shuffle"] as? Boolean ?: defaults.shuffle,
                if (quality in downloadQualities) quality!! else defaults.downloadQuality,
                values["crossfade"] as? Boolean ?: defaults.crossfade,
                if (bgMode in backgroundModes) bgMode!! else defaults.backgroundMode,
                nextWallpaperPath,
                (values["wallpaperBlur"] as? Number)?.toInt()?.coerceIn(0, 40) ?: defaults.wallpaperBlur,
                (values["wallpaperDim"] as? Number)?.toInt()?.coerceIn(0, 80) ?: defaults.wallpaperDim,
                (values["uiScale"] as? Number)?.toInt()?.coerceIn(75, 125) ?: defaults.uiScale,
            )
        }
    }
}

class PreferenceStore(context: Context) {
    private val prefs = context.getSharedPreferences("bcmusic-preferences", Context.MODE_PRIVATE)

    @Volatile
    var current = runCatching {
        val json = JSONObject(prefs.getString("settings", "{}") ?: "{}")
        AppPreferences.fromMap(json.keys().asSequence().associateWith(json::get))
    }.getOrDefault(AppPreferences())
        private set

    @Synchronized
    fun update(changes: Map<*, *>) {
        val next = AppPreferences.fromMap(changes, current)
        if (!prefs.edit().putString("settings", JSONObject(next.toMap()).toString()).commit()) {
            throw SourceFailure("STORAGE", "Không lưu được cài đặt.")
        }
        current = next
    }
}
