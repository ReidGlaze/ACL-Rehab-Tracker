package com.twintipsolutions.aclrehabtracker.util

import android.content.Context
import androidx.annotation.StringRes
import com.twintipsolutions.aclrehabtracker.R

/**
 * An error whose text is a string resource, so the screen can show it in the phone's language.
 * Thrown by code that has no Context (services); resolved with [errorText].
 */
class LocalizedException(@StringRes val messageRes: Int) : Exception()

/**
 * The language the UI is showing, as the backend wants it ("es", "pt", "vi", "ru", "hi", "zh"), or null when
 * the UI is English. It comes from the string resources themselves, so it always matches the text
 * on screen, whatever the phone's language list looks like.
 */
fun Context.aiLanguageCode(): String? = getString(R.string.ai_language_code).takeIf { it.isNotEmpty() }

/**
 * What to show for a failure. A [LocalizedException] shows its own text. For anything else the
 * English UI shows the exception's message as it always has; the translated UIs show [fallback]
 * instead of raw English system text.
 */
fun Context.errorText(e: Throwable, @StringRes fallback: Int): String {
    if (e is LocalizedException) return getString(e.messageRes)
    val raw = e.message
    return if (raw != null && aiLanguageCode() == null) raw else getString(fallback)
}
