package com.allanabiud.takion

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.time.LocalDate
import java.time.format.TextStyle
import java.util.Locale
import kotlin.concurrent.thread
import kotlin.math.max
import kotlin.math.roundToInt

/*
 * The widgets for the phone's home screen. They only show what the app wrote
 * (see home_widgets_writer.dart) and never ask Metron for anything.
 */

private const val DAYS_PER_WEEK = 7

/** A color for when the phone is light and one for when it is dark. */
private data class Shade(val day: Int, val night: Int)

private data class Comic(
    val id: Int,
    val series: String,
    val number: String,
    val cover: String?
) {
    val title get() = if (number.isEmpty()) series else "$series #$number"
}

/** The files of the app. They can be missing, or from another version. */
private class WidgetContent(private val context: Context) {
    private val folder = File(context.filesDir, "widgets")
    val data = read("data.json")
    private val colors = read("colors.json")

    val surface = shade("surface", 0xFFEAEFE3, 0xFF222622)
    val text = shade("text", 0xFF181D17, 0xFFDFE4DA)
    val quietText = shade("quietText", 0xFF424940, 0xFFC1C9BD)
    val accent = shade("accent", 0xFF0B651D, 0xFF88D982)
    val onAccent = shade("onAccent", 0xFFFFFFFF, 0xFF002D08)
    val empty = shade("empty", 0xFFDEE4D9, 0xFF353A34)
    val blank = shade("blank", 0xFFBFDFD6, 0xFF2B4640)
    val onBlank = shade("onBlank", 0xFF1A332E, 0xFFC3E5DC)

    val isNight =
        context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES

    fun now(shade: Shade) = if (isNight) shade.night else shade.day

    private fun read(name: String): JSONObject? = try {
        JSONObject(File(folder, name).readText())
    } catch (_: Exception) {
        null
    }

    private fun shade(name: String, day: Long, night: Long) = Shade(
        colors?.optJSONObject("day")?.optLong(name, day)?.toInt() ?: day.toInt(),
        colors?.optJSONObject("night")?.optLong(name, night)?.toInt() ?: night.toInt()
    )

    fun comic(json: JSONObject) = Comic(
        json.getInt("id"),
        json.optString("series"),
        json.optString("number"),
        if (json.isNull("cover")) null else json.optString("cover")
    )
}

private fun RemoteViews.paint(
    content: WidgetContent,
    view: Int,
    method: String,
    shade: Shade
) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        // Follows the phone right away when it turns light or dark.
        setColorInt(view, method, shade.day, shade.night)
    } else {
        setInt(view, method, content.now(shade))
    }
}

private fun RemoteViews.textColor(content: WidgetContent, view: Int, shade: Shade) =
    paint(content, view, "setTextColor", shade)

private fun RemoteViews.tint(content: WidgetContent, view: Int, shade: Shade) =
    paint(content, view, "setColorFilter", shade)

private fun RemoteViews.opens(context: Context, view: Int, page: String) {
    val intent = Intent(context, MainActivity::class.java)
        .setAction(Intent.ACTION_VIEW)
        .setData(Uri.parse("takion://shortcut/$page"))
    setOnClickPendingIntent(
        view,
        PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    )
}

/** The cover with round corners, or its number where there is none. */
private fun coverOf(comic: Comic, content: WidgetContent, width: Int = 200): Bitmap {
    val height = width * 3 / 2
    val result = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(result)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    val corner = width * 0.1f
    paint.color = content.now(content.blank)
    canvas.drawRoundRect(RectF(0f, 0f, width.toFloat(), height.toFloat()), corner, corner, paint)

    val picture = comic.cover?.let { decode(it, width, height) }
    if (picture == null) {
        paint.color = content.now(content.onBlank)
        paint.textAlign = Paint.Align.CENTER
        paint.typeface = Typeface.DEFAULT_BOLD
        paint.textSize = width * 0.28f
        canvas.drawText(
            "#${comic.number}",
            width / 2f,
            height / 2f - (paint.ascent() + paint.descent()) / 2,
            paint
        )
        return result
    }
    // Cut to 2:3 from the middle.
    val scale = max(width / picture.width.toFloat(), height / picture.height.toFloat())
    val cutWidth = (width / scale).roundToInt()
    val cutHeight = (height / scale).roundToInt()
    val left = (picture.width - cutWidth) / 2
    val top = (picture.height - cutHeight) / 2
    paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
    canvas.drawBitmap(
        picture,
        Rect(left, top, left + cutWidth, top + cutHeight),
        Rect(0, 0, width, height),
        paint
    )
    picture.recycle()
    return result
}

private fun decode(path: String, width: Int, height: Int): Bitmap? {
    val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(path, options)
    if (options.outWidth <= 0) return null
    var sample = 1
    while (options.outWidth / (sample * 2) >= width && options.outHeight / (sample * 2) >= height) {
        sample *= 2
    }
    return BitmapFactory.decodeFile(
        path,
        BitmapFactory.Options().apply { inSampleSize = sample }
    )
}

abstract class TakionWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val pending = goAsync()
        thread {
            try {
                update(context, manager, ids)
            } finally {
                pending.finish()
            }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle
    ) = onUpdate(context, manager, intArrayOf(id))

    private fun update(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) {
            try {
                manager.updateAppWidget(id, build(context, manager.getAppWidgetOptions(id)))
            } catch (error: Exception) {
                Log.w("TakionWidget", "Widget not updated", error)
            }
        }
    }

    internal abstract fun build(context: Context, options: Bundle): RemoteViews

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            thread {
                for (widget in listOf(PullsWidget(), NextWidget(), StreakWidget())) {
                    val ids = manager.getAppWidgetIds(ComponentName(context, widget.javaClass))
                    widget.update(context, manager, ids)
                }
            }
        }
    }
}

/** The comics of this week that are on the pull list. */
class PullsWidget : TakionWidget() {
    override fun build(context: Context, options: Bundle): RemoteViews {
        val content = WidgetContent(context)
        val views = RemoteViews(context.packageName, R.layout.widget_pulls)
        views.tint(content, R.id.surface, content.surface)
        views.textColor(content, R.id.title, content.text)
        views.textColor(content, R.id.count, content.accent)
        views.textColor(content, R.id.message, content.quietText)
        views.opens(context, R.id.root, "my-pulls")

        val today = LocalDate.now()
        val sunday = today.minusDays((today.dayOfWeek.value % DAYS_PER_WEEK).toLong())
        val weeks = content.data?.optJSONArray("weeks")
        val week = (0 until (weeks?.length() ?: 0))
            .map { weeks!!.getJSONObject(it) }
            .firstOrNull { it.optString("from") == sunday.toString() }
        val count = week?.optInt("count") ?: 0

        views.setTextViewText(R.id.count, if (count == 0) "" else "$count")
        views.setViewVisibility(R.id.covers, if (count == 0) View.GONE else View.VISIBLE)
        views.setViewVisibility(R.id.message, if (count == 0) View.VISIBLE else View.GONE)
        views.setTextViewText(
            R.id.message,
            context.getString(
                if (week == null) R.string.widget_open_app else R.string.widget_pulls_none
            )
        )

        views.removeAllViews(R.id.covers)
        val pulls = week?.optJSONArray("pulls") ?: return views
        for (i in 0 until minOf(pulls.length(), placesFor(options))) {
            val comic = content.comic(pulls.getJSONObject(i))
            val cover = RemoteViews(context.packageName, R.layout.widget_cover)
            cover.setImageViewBitmap(R.id.cover, coverOf(comic, content))
            cover.setContentDescription(R.id.cover, comic.title)
            cover.opens(context, R.id.cover, "issue/${comic.id}")
            views.addView(R.id.covers, cover)
        }
        return views
    }

    /** How many covers fit beside each other without being cut off. */
    private fun placesFor(options: Bundle): Int {
        // These two belong together: the size while the phone is upright.
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            .takeIf { it > 0 } ?: 300
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            .takeIf { it > 0 } ?: 140
        val coverHeight = max(40, height - 2 * PADDING - HEADER)
        val place = coverHeight * 2 / 3 + GAP
        return ((width - 2 * PADDING + GAP) / place).coerceIn(1, 8)
    }

    private companion object {
        // As in widget_pulls.xml and widget_cover.xml.
        const val PADDING = 16
        const val HEADER = 36
        const val GAP = 8
    }
}

/** The next comic of the series that was read last. */
class NextWidget : TakionWidget() {
    override fun build(context: Context, options: Bundle): RemoteViews {
        val content = WidgetContent(context)
        val views = RemoteViews(context.packageName, R.layout.widget_next)
        views.tint(content, R.id.surface, content.surface)
        views.textColor(content, R.id.title, content.quietText)
        views.textColor(content, R.id.series, content.text)
        views.textColor(content, R.id.number, content.accent)

        val comic = content.data?.optJSONObject("next")?.let { content.comic(it) }
        views.setViewVisibility(R.id.cover, if (comic == null) View.GONE else View.VISIBLE)
        views.setViewVisibility(R.id.number, if (comic == null) View.GONE else View.VISIBLE)
        if (comic == null) {
            views.setTextViewText(
                R.id.series,
                context.getString(
                    if (content.data == null) R.string.widget_open_app
                    else R.string.widget_next_none
                )
            )
            views.opens(context, R.id.root, "library")
            return views
        }
        views.setImageViewBitmap(R.id.cover, coverOf(comic, content, width = 300))
        views.setTextViewText(R.id.series, comic.series)
        views.setTextViewText(R.id.number, "#${comic.number}")
        views.opens(context, R.id.root, "issue/${comic.id}")
        return views
    }
}

/** The streak, and the last seven days with how many comics were read. */
class StreakWidget : TakionWidget() {
    override fun build(context: Context, options: Bundle): RemoteViews {
        val content = WidgetContent(context)
        val views = RemoteViews(context.packageName, R.layout.widget_streak)
        val today = LocalDate.now()
        val data = content.data
        // The streak lasts until the end of the day after the last read.
        val lastRead = data?.optString("lastRead") ?: ""
        val isRunning = lastRead >= today.minusDays(1).toString() &&
            data?.isNull("lastRead") == false
        val streak = if (isRunning) data!!.optInt("streak") else 0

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

        val reads = data?.optJSONObject("reads")
        val locale = Locale.getDefault()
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
            day.setTextViewText(
                R.id.name,
                date.dayOfWeek.getDisplayName(TextStyle.NARROW_STANDALONE, locale)
            )
            day.textColor(content, R.id.name, if (daysAgo == 0) content.accent else content.quietText)
            views.addView(R.id.days, day)
        }
        return views
    }
}
