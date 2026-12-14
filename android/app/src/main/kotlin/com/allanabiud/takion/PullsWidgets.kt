package com.allanabiud.takion

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import java.time.LocalDate

/** The week's comics that are on the pull list, or null when not known. */
private class WeekOfPulls(content: WidgetContent) {
    private val week = run {
        val today = LocalDate.now()
        val sunday = today.minusDays((today.dayOfWeek.value % DAYS_PER_WEEK).toLong())
        val weeks = content.data?.optJSONArray("weeks")
        (0 until (weeks?.length() ?: 0))
            .map { weeks!!.getJSONObject(it) }
            .firstOrNull { it.optString("from") == sunday.toString() }
    }
    val isKnown = week != null
    val count = week?.optInt("count") ?: 0
    val comics = week?.optJSONArray("pulls")?.let { pulls ->
        (0 until pulls.length()).map { content.comic(pulls.getJSONObject(it)) }
    } ?: emptyList()
}

private fun RemoteViews.bindWeek(
    context: Context,
    content: WidgetContent,
    week: WeekOfPulls,
    comics: Int
) {
    tint(content, R.id.surface, content.surface)
    textColor(content, R.id.title, content.text)
    textColor(content, R.id.count, content.accent)
    textColor(content, R.id.message, content.quietText)
    opens(context, R.id.root, "my-pulls")
    setTextViewText(R.id.count, if (week.count == 0) "" else "${week.count}")
    show(comics, week.count > 0)
    show(R.id.message, week.count == 0)
    setTextViewText(
        R.id.message,
        context.getString(
            if (week.isKnown) R.string.widget_pulls_none else R.string.widget_open_app
        )
    )
}

/** How covers are laid out: as large as they can be with all of them shown. */
internal data class CoverGrid(val columns: Int, val rows: Int, val coverWidth: Int) {
    companion object {
        const val GAP = 8
        private const val SMALLEST = 36

        private fun coverWidth(width: Int, height: Int, columns: Int, rows: Int) = minOf(
            (width + GAP) / columns - GAP,
            ((height + GAP) / rows - GAP) * 2 / 3
        )

        fun of(count: Int, width: Int, height: Int): CoverGrid {
            val best = (1..maxOf(1, count)).map { columns ->
                val rows = (count + columns - 1) / columns
                CoverGrid(columns, maxOf(1, rows), coverWidth(width, height, columns, maxOf(1, rows)))
            }.maxBy { it.coverWidth }
            if (best.coverWidth >= SMALLEST) return best

            // Too many to show. The last place says how many are left.
            val columns = maxOf(1, (width + GAP) / (SMALLEST + GAP))
            val rows = maxOf(1, (height + GAP) / (SMALLEST * 3 / 2 + GAP))
            return CoverGrid(
                columns,
                rows,
                coverWidth(width, height, columns, rows).coerceAtLeast(24)
            )
        }
    }
}

/** The covers of this week's pulls. */
class PullsWidget : TakionWidget() {
    override fun build(context: Context, id: Int, options: Bundle): RemoteViews {
        val content = WidgetContent(context)
        val week = WeekOfPulls(content)
        val views = RemoteViews(context.packageName, R.layout.widget_pulls)
        views.bindWeek(context, content, week, R.id.frame)
        views.removeAllViews(R.id.covers)
        if (week.comics.isEmpty()) return views

        val size = WidgetSize(options, 300, 140)
        if (size.width < 170) {
            views.setTextViewText(R.id.title, context.getString(R.string.widget_pulls_title_short))
        }
        if (size.height >= 200) views.setInt(R.id.frame, "setGravity", Gravity.CENTER)
        val grid = CoverGrid.of(
            week.comics.size,
            size.width - 2 * PADDING,
            size.height - 2 * PADDING - HEADER
        )
        val places = grid.columns * grid.rows
        val shown = if (week.comics.size > places) places - 1 else week.comics.size
        val covers = week.comics.take(shown).map { comic ->
            RemoteViews(context.packageName, R.layout.widget_cover).apply {
                setImageViewBitmap(R.id.cover, coverOf(comic, content, grid.coverWidth))
                setContentDescription(R.id.cover, comic.title)
                opens(context, R.id.cover, "issue/${comic.id}")
            }
        }.toMutableList()
        if (week.count > shown && shown < places) {
            covers += RemoteViews(context.packageName, R.layout.widget_more).apply {
                setTextViewText(R.id.more, "+${week.count - shown}")
                textColor(content, R.id.more, content.accent)
            }
        }
        for (line in covers.chunked(grid.columns)) {
            val row = RemoteViews(context.packageName, R.layout.widget_cover_row)
            line.forEach { row.addView(R.id.row, it) }
            views.addView(R.id.covers, row)
        }
        return views
    }

    private companion object {
        // As in widget_pulls.xml. The header is followed by a gap.
        const val PADDING = 16
        const val HEADER = 36
    }
}

/** This week's pulls with their names, in a list that scrolls. */
class PullsListWidget : TakionWidget() {
    override fun build(context: Context, id: Int, options: Bundle): RemoteViews {
        val content = WidgetContent(context)
        val views = RemoteViews(context.packageName, R.layout.widget_pulls_list)
        views.bindWeek(context, content, WeekOfPulls(content), R.id.list)
        views.setRemoteAdapter(
            R.id.list,
            Intent(context, PullsListService::class.java)
                .setData(Uri.parse("takion://widget/pulls/$id"))
        )
        views.rowsOpenPages(context, R.id.list)
        return views
    }

    @Suppress("DEPRECATION")
    override fun onShown(manager: AppWidgetManager, id: Int) =
        manager.notifyAppWidgetViewDataChanged(id, R.id.list)
}

class PullsListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = Rows(applicationContext)

    private class Rows(private val context: Context) : RemoteViewsFactory {
        private var content = WidgetContent(context)
        private var comics = emptyList<Comic>()

        override fun onCreate() = Unit
        override fun onDestroy() = Unit

        override fun onDataSetChanged() {
            content = WidgetContent(context)
            comics = WeekOfPulls(content).comics
        }

        override fun getCount() = comics.size
        override fun getViewTypeCount() = 1
        override fun getItemId(position: Int) = comics.getOrNull(position)?.id?.toLong() ?: -1L
        override fun hasStableIds() = true
        override fun getLoadingView(): RemoteViews? = null

        override fun getViewAt(position: Int): RemoteViews {
            val row = RemoteViews(context.packageName, R.layout.widget_pull)
            // The list can have changed since it was counted.
            val comic = comics.getOrNull(position) ?: return row
            row.setImageViewBitmap(R.id.cover, coverOf(comic, content, COVER_WIDTH))
            row.setTextViewText(R.id.series, comic.series)
            row.textColor(content, R.id.series, content.text)
            row.setTextViewText(R.id.number, if (comic.number.isEmpty()) "" else "#${comic.number}")
            row.textColor(content, R.id.number, content.accent)
            row.opensInList(R.id.pull, "issue/${comic.id}")
            return row
        }
    }

    private companion object {
        const val COVER_WIDTH = 44
    }
}
