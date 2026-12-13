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
import kotlin.concurrent.thread
import kotlin.math.max
import kotlin.math.roundToInt

/*
 * The widgets for the phone's home screen. They only show what the app wrote
 * (see home_widgets_writer.dart) and never ask Metron for anything.
 */

internal const val DAYS_PER_WEEK = 7

/** A color for when the phone is light and one for when it is dark. */
internal data class Shade(val day: Int, val night: Int)

internal data class Comic(
    val id: Int,
    val series: String,
    val number: String,
    val cover: String?
) {
    val title get() = if (number.isEmpty()) series else "$series #$number"
}

/** The files of the app. They can be missing, or from another version. */
internal class WidgetContent(private val context: Context) {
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

    val density = context.resources.displayMetrics.density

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

internal fun RemoteViews.paint(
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

internal fun RemoteViews.textColor(content: WidgetContent, view: Int, shade: Shade) =
    paint(content, view, "setTextColor", shade)

internal fun RemoteViews.tint(content: WidgetContent, view: Int, shade: Shade) =
    paint(content, view, "setColorFilter", shade)

private fun pageIntent(context: Context) =
    Intent(context, MainActivity::class.java).setAction(Intent.ACTION_VIEW)

private fun pageUri(page: String) = Uri.parse("takion://shortcut/$page")

/** A tap on [view] opens a page of the app, see shortcut_handler.dart. */
internal fun RemoteViews.opens(context: Context, view: Int, page: String) =
    setOnClickPendingIntent(
        view,
        PendingIntent.getActivity(
            context,
            0,
            pageIntent(context).setData(pageUri(page)),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    )

/** The same for the rows of [list], which fill in their page with [opensInList]. */
internal fun RemoteViews.rowsOpenPages(context: Context, list: Int) =
    setPendingIntentTemplate(
        list,
        PendingIntent.getActivity(
            context,
            1,
            pageIntent(context),
            PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        )
    )

internal fun RemoteViews.opensInList(view: Int, page: String) =
    setOnClickFillInIntent(view, Intent().setData(pageUri(page)))

/** A tap on [view] comes back to [widget] as a broadcast. [data] tells taps apart. */
internal fun RemoteViews.sends(
    context: Context,
    view: Int,
    widget: Class<out TakionWidget>,
    action: String,
    data: String
) = setOnClickPendingIntent(
    view,
    PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, widget).setAction(action).setData(Uri.parse("takion://widget/$data")),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
)

internal fun RemoteViews.show(view: Int, isShown: Boolean) =
    setViewVisibility(view, if (isShown) View.VISIBLE else View.GONE)

/** The size of a widget in dp while the phone is upright. */
internal class WidgetSize(options: Bundle, defaultWidth: Int, defaultHeight: Int) {
    val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        .takeIf { it > 0 } ?: defaultWidth
    val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        .takeIf { it > 0 } ?: defaultHeight
}

/**
 * The cover with round corners, or its number where there is none. It is drawn
 * [widthDp] wide, as views cannot be given a size before Android 12.
 */
internal fun coverOf(comic: Comic, content: WidgetContent, widthDp: Int): Bitmap =
    roundedCover(comic, content, (widthDp * content.density).roundToInt().coerceAtLeast(1))

private fun roundedCover(comic: Comic, content: WidgetContent, width: Int): Bitmap {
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
            } catch (error: Exception) {
                Log.w("TakionWidget", "Widgets not updated", error)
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
                manager.updateAppWidget(id, build(context, id, manager.getAppWidgetOptions(id)))
                onShown(manager, id)
            } catch (error: Exception) {
                Log.w("TakionWidget", "Widget not updated", error)
            }
        }
    }

    internal abstract fun build(context: Context, id: Int, options: Bundle): RemoteViews

    /** For what a widget loads by itself. */
    internal open fun onShown(manager: AppWidgetManager, id: Int) = Unit

    companion object {
        fun updateAll(context: Context) {
            thread { updateAllNow(context) }
        }

        fun updateAllNow(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            for (widget in listOf(PullsWidget(), PullsListWidget(), NextWidget(), StreakWidget())) {
                val ids = manager.getAppWidgetIds(ComponentName(context, widget.javaClass))
                widget.update(context, manager, ids)
            }
        }
    }
}
