package com.twintipsolutions.aclrehabtracker.util

import android.text.format.DateFormat
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.TimeUnit

object DateHelpers {
    /** Languages the app is translated into. Their dates follow the language's own order. */
    private val translatedLanguages = setOf("es", "pt", "vi", "ru", "hi")

    /**
     * True when the app shows this locale in its own language. Chinese is translated in Simplified
     * script only; a Traditional Chinese phone sees the English app, so it keeps the English patterns.
     */
    private fun isTranslated(locale: Locale): Boolean = when (locale.language) {
        in translatedLanguages -> true
        "zh" -> runCatching {
            android.icu.util.ULocale.addLikelySubtags(android.icu.util.ULocale.forLocale(locale)).script == "Hans"
        }.getOrDefault(false)
        else -> false
    }

    /**
     * Formats a date for display. English (and any language the app has no translation for) keeps
     * the fixed pattern the app has always used, so its output does not change. A translated
     * language gets the same fields in that language's natural order ("30 de noviembre de 2026").
     */
    fun format(date: Date, englishPattern: String, skeleton: String): String {
        val locale = Locale.getDefault()
        val pattern = if (isTranslated(locale)) {
            runCatching { DateFormat.getBestDateTimePattern(locale, skeleton) }.getOrDefault(englishPattern)
        } else englishPattern
        return SimpleDateFormat(pattern, locale).format(date)
    }

    fun calculateWeekPostOp(surgeryDate: Date?): Int {
        if (surgeryDate == null) return 0
        val diffMillis = Date().time - surgeryDate.time
        val days = TimeUnit.MILLISECONDS.toDays(diffMillis)
        return (days / 7).toInt().coerceAtLeast(0)
    }

    fun daysUntilSurgery(surgeryDate: Date?): Int {
        if (surgeryDate == null) return 0
        val today = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.time
        val surgery = Calendar.getInstance().apply {
            time = surgeryDate
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.time
        val diffMillis = surgery.time - today.time
        return TimeUnit.MILLISECONDS.toDays(diffMillis).toInt()
    }

    fun formatDate(date: Date): String {
        return format(date, "MMMM d, yyyy", "yMMMMd")
    }

    fun formatShortDate(date: Date): String {
        return format(date, "MMM d", "MMMd")
    }

    fun formatTime(date: Date): String {
        return format(date, "h:mm a", "jm")
    }

    fun formatFullDate(date: Date): String {
        return format(date, "EEEE, MMMM d, yyyy", "yMMMMEEEEd")
    }

    fun todayFormatted(): String {
        return format(Date(), "MMMM d", "MMMMd")
    }

    /** Short date and time, as under the Home cards ("Nov 3, 4:05 PM" in English). */
    fun formatShortDateTime(date: Date): String {
        return format(date, "MMM d, h:mm a", "MMMdjm")
    }

    fun dateKey(date: Date): String {
        return SimpleDateFormat("yyyy-MM-dd", Locale.getDefault()).format(date)
    }

    fun <T> groupByDate(
        items: List<T>,
        dateExtractor: (T) -> Date
    ): List<Pair<String, List<T>>> {
        return items
            .groupBy { dateKey(dateExtractor(it)) }
            .toSortedMap(compareByDescending { it })
            .map { (key, values) ->
                val displayDate = formatDate(dateExtractor(values.first()))
                displayDate to values
            }
    }
}
