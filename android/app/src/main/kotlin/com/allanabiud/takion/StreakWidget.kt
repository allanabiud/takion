package com.allanabiud.takion

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.TypedValue
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.time.temporal.ChronoUnit
import java.util.Locale

/**
 * The streak with the last seven days, or with a calendar where there is room.
 * A day on which something was read opens what it was.
 */
class StreakWidget : TakionWidget() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != SHOW_MONTH) return super.onReceive(context, intent)
        // takion://widget/month/<widget>/<months ago>
        val path = intent.data?.pathSegments ?: return
        val id = path.getOrNull(1)?.toIntOrNull() ?: return
        val monthsAgo = path.getOrNull(2)?.toIntOrNull() ?: return
        ShownMonth(context, id).save(monthsAgo)
        onUpdate(context, AppWidgetManager.getInstance(context), intArrayOf(id))
    }

    override fun onDeleted(context: Context, ids: IntArray) =
        ids.forEach { ShownMonth(context, it).forget() }

    override fun build(context: Context, id: Int, options: Bundle): RemoteViews {
        val content = WidgetContent(context)
        val size = WidgetSize(options, 300, 130)
        val isCalendar = size.width >= 230 && size.height >= 230
        val views = RemoteViews(
            context.packageName,
            if (isCalendar) R.layout.widget_calendar else R.layout.widget_streak
        )
        bindStreak(context, views, content)
        val reads = content.data?.optJSONObject("reads")
        if (isCalendar) bindCalendar(context, views, content, reads, id, size)
        else bindWeek(context, views, content, reads)
        return views
    }

    private fun bindStreak(context: Context, views: RemoteViews, content: WidgetContent) {
        val data = content.data
        // The streak lasts until the end of the day after the last read.
        val lastRead = data?.optString("lastRead") ?: ""
        val isRunning = data?.isNull("lastRead") == false &&
            lastRead >= LocalDate.now().minusDays(1).toString()
        val streak = if (isRunning) data.optInt("streak") else 0

        views.tint(content, R.id.surface, content.surface)
        views.tint(content, R.id.flame, if (streak > 0) content.accent else content.quietText)
        views.textColor(content, R.id.streak, content.text)
        views.textColor(content, R.id.title, content.quietText)
        views.setTextViewText(R.id.streak, "$streak")
        views.setTextViewText(
            R.id.title,
            context.resources.getQuantityString(R.plurals.widget_streak_days, streak)
        )
        views.opens(context, R.id.root, "stats")
    }

    private fun bindWeek(
        context: Context,
        views: RemoteViews,
        content: WidgetContent,
        reads: JSONObject?
    ) {
        val today = LocalDate.now()
        views.removeAllViews(R.id.days)
        for (daysAgo in DAYS_PER_WEEK - 1 downTo 0) {
            val date = today.minusDays(daysAgo.toLong())
            val count = reads?.optInt(date.toString()) ?: 0
            val day = RemoteViews(context.packageName, R.layout.widget_day)
            day.setImageViewResource(
                R.id.mark,
                if (count > 0) R.drawable.widget_seal else R.drawable.widget_dot
            )
            day.tint(content, R.id.mark, if (count > 0) content.accent else content.empty)
            day.setTextViewText(R.id.count, if (count > 0) "$count" else "")
            day.textColor(content, R.id.count, content.onAccent)
            day.setTextViewText(R.id.name, nameOf(date))
            day.textColor(content, R.id.name, if (daysAgo == 0) content.accent else content.quietText)
            if (count > 0) day.opens(context, R.id.day, "stats/$date")
            views.addView(R.id.days, day)
        }
    }

    private fun bindCalendar(
        context: Context,
        views: RemoteViews,
        content: WidgetContent,
        reads: JSONObject?,
        id: Int,
        size: WidgetSize
    ) {
        val today = LocalDate.now()
        val monthsAgo = ShownMonth(context, id).monthsAgo
        val month = YearMonth.from(today).minusMonths(monthsAgo.toLong())
        val isWide = size.width >= 330
        views.show(R.id.title, isWide)
        views.setTextViewText(
            R.id.month,
            month.format(
                DateTimeFormatter.ofPattern(if (isWide) "LLLL yyyy" else "LLL yyyy", Locale.getDefault())
            )
        )
        views.textColor(content, R.id.month, content.text)
        bindArrow(context, views, content, R.id.previous, id, monthsAgo + 1)
        bindArrow(context, views, content, R.id.next, id, monthsAgo - 1)

        // Weeks start on Sunday, as they do in the app and for comics.
        val first = month.atDay(1)
        val start = first.minusDays((first.dayOfWeek.value % DAYS_PER_WEEK).toLong())
        views.removeAllViews(R.id.names)
        for (i in 0 until DAYS_PER_WEEK) {
            val name = RemoteViews(context.packageName, R.layout.widget_weekday)
            name.setTextViewText(R.id.name, nameOf(start.plusDays(i.toLong())))
            name.textColor(content, R.id.name, content.quietText)
            views.addView(R.id.names, name)
        }

        // The room for a date, without the header and the names of the days.
        val weeks = (start.until(month.atEndOfMonth(), ChronoUnit.DAYS) / DAYS_PER_WEEK + 1).toInt()
        val room = minOf((size.width - 24) / DAYS_PER_WEEK, (size.height - 80) / weeks)
        val textSize = (room * 0.4f).coerceIn(13f, 20f)
        views.removeAllViews(R.id.weeks)
        var week = start
        while (!week.isAfter(month.atEndOfMonth())) {
            val row = RemoteViews(context.packageName, R.layout.widget_week)
            for (i in 0 until DAYS_PER_WEEK) {
                row.addView(
                    R.id.row,
                    dateView(context, content, reads, week.plusDays(i.toLong()), month, today, textSize)
                )
            }
            views.addView(R.id.weeks, row)
            week = week.plusDays(DAYS_PER_WEEK.toLong())
        }
    }

    private fun dateView(
        context: Context,
        content: WidgetContent,
        reads: JSONObject?,
        date: LocalDate,
        month: YearMonth,
        today: LocalDate,
        textSize: Float
    ): RemoteViews {
        val view = RemoteViews(context.packageName, R.layout.widget_date)
        // The days before and after the month keep their place, but are empty.
        if (YearMonth.from(date) != month) return view
        val hasReads = (reads?.optInt(date.toString()) ?: 0) > 0
        view.setTextViewText(R.id.number, "${date.dayOfMonth}")
        view.setTextViewTextSize(R.id.number, TypedValue.COMPLEX_UNIT_SP, textSize)
        view.textColor(
            content,
            R.id.number,
            when {
                hasReads -> content.onAccent
                date == today -> content.accent
                date.isAfter(today) -> content.quietText
                else -> content.text
            }
        )
        if (hasReads) {
            view.setImageViewResource(R.id.mark, R.drawable.widget_seal)
            view.tint(content, R.id.mark, content.accent)
            view.opens(context, R.id.day, "stats/$date")
        } else if (date == today) {
            view.setImageViewResource(R.id.mark, R.drawable.widget_dot)
            view.tint(content, R.id.mark, content.empty)
        }
        return view
    }

    private fun bindArrow(
        context: Context,
        views: RemoteViews,
        content: WidgetContent,
        arrow: Int,
        id: Int,
        monthsAgo: Int
    ) {
        val isEnabled = monthsAgo in 0..ShownMonth.OLDEST
        views.tint(content, arrow, if (isEnabled) content.text else content.empty)
        // At the end of the calendar it stays where it is.
        views.sends(
            context,
            arrow,
            StreakWidget::class.java,
            SHOW_MONTH,
            "month/$id/${monthsAgo.coerceIn(0, ShownMonth.OLDEST)}"
        )
    }

    private fun nameOf(date: LocalDate) =
        date.dayOfWeek.getDisplayName(TextStyle.NARROW_STANDALONE, Locale.getDefault())

    private companion object {
        const val SHOW_MONTH = "com.allanabiud.takion.SHOW_MONTH"
    }
}

/** The month a widget was turned to. After a while it is the current one again. */
private class ShownMonth(context: Context, private val id: Int) {
    private val store = context.getSharedPreferences("home_widgets", Context.MODE_PRIVATE)

    val monthsAgo: Int
        get() {
            val age = System.currentTimeMillis() - store.getLong("month_time_$id", 0)
            return if (age in 0..LASTS) store.getInt("month_$id", 0).coerceIn(0, OLDEST) else 0
        }

    fun save(monthsAgo: Int) = store.edit()
        .putInt("month_$id", monthsAgo)
        .putLong("month_time_$id", System.currentTimeMillis())
        .apply()

    fun forget() = store.edit().remove("month_$id").remove("month_time_$id").apply()

    companion object {
        /** As far as the reads in data.json go. */
        const val OLDEST = 12
        private const val LASTS = 20 * 60 * 1000L
    }
}
