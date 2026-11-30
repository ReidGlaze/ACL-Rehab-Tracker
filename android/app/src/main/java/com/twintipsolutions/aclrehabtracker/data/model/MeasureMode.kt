package com.twintipsolutions.aclrehabtracker.data.model

import android.content.Context
import androidx.annotation.StringRes
import com.twintipsolutions.aclrehabtracker.R

/**
 * How the Measure tab turns a photo into an angle. Stored on the device only. The default is the
 * original method, so nothing changes for anyone who never opens the chooser.
 *
 * Users see ACCURATE as "Whole-body mode" with a Beta tag. The internal name and the stored key
 * match iOS (`MeasureMode.accurate`, preference "measureMode").
 *
 * `title` is the English name, kept for code and tests; the screen shows `titleRes` and
 * `summaryRes` in the phone's language.
 */
enum class MeasureMode(val key: String, val title: String, @StringRes val titleRes: Int, @StringRes val summaryRes: Int) {
    STANDARD("standard", "Standard photo", R.string.mode_standard, R.string.mode_standard_summary),
    ACCURATE("accurate", "Whole-body mode", R.string.mode_whole_body, R.string.mode_whole_body_summary);

    val isBeta: Boolean get() = this == ACCURATE

    /** The name as a screen reader should say it. */
    fun spokenTitle(context: Context): String =
        if (isBeta) context.getString(R.string.mode_spoken_beta, context.getString(titleRes)) else context.getString(titleRes)

    @StringRes
    fun instructionRes(type: MeasurementType): Int = when (this) {
        STANDARD -> if (type == MeasurementType.EXTENSION) R.string.instruction_standard_extension
        else R.string.instruction_standard_flexion
        ACCURATE -> if (type == MeasurementType.EXTENSION) R.string.instruction_whole_body_extension
        else R.string.instruction_whole_body_flexion
    }

    companion object {
        const val PREFS = "acl_rehab_prefs"
        const val KEY = "measureMode"
        const val KEY_POSE_GUIDE_SEEN = "accuratePoseGuideSeen"
        const val KEY_SELF_TIMER = "accurateSelfTimerSeconds"

        /** A missing or unknown value means Standard photo. */
        fun fromKey(key: String?): MeasureMode = entries.firstOrNull { it.key == key } ?: STANDARD

        fun load(context: Context): MeasureMode =
            fromKey(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null))

        fun save(context: Context, mode: MeasureMode) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, mode.key).apply()
        }
    }
}
