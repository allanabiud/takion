package com.allanabiud.takion

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.TypedValue
import android.widget.RemoteViews
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import dev.fluttercommunity.workmanager.BackgroundWorker
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

/** The next comic of the series that was read last. */
class NextWidget : TakionWidget() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != MARK_READ) return super.onReceive(context, intent)
        val comic = intent.data?.lastPathSegment?.toIntOrNull() ?: return
        // An answer to the tap right away. The next comic follows in a moment.
        val pending = goAsync()
        thread {
            try {
                val manager = AppWidgetManager.getInstance(context)
                val widgets = ComponentName(context, NextWidget::class.java)
                for (id in manager.getAppWidgetIds(widgets)) {
                    val options = manager.getAppWidgetOptions(id)
                    manager.updateAppWidget(id, build(context, options, marking = comic))
                }
            } finally {
                pending.finish()
            }
        }
        markRead(context.applicationContext, comic)
    }

    override fun build(context: Context, id: Int, options: Bundle) =
        build(context, options, marking = null)

    private fun build(context: Context, options: Bundle, marking: Int?): RemoteViews {
        val content = WidgetContent(context)
        val comic = content.data?.optJSONObject("next")?.let { content.comic(it) }
        val layout = NextLayout.of(WidgetSize(options, 220, 130))
        val views = RemoteViews(
            context.packageName,
            if (layout.isStacked) R.layout.widget_next_tall else R.layout.widget_next
        )
        views.tint(content, R.id.surface, content.surface)
        views.textColor(content, R.id.title, content.quietText)
        views.textColor(content, R.id.series, content.text)
        views.textColor(content, R.id.number, content.accent)
        views.show(R.id.cover, comic != null)
        views.show(R.id.number, comic != null)
        views.show(R.id.read, comic != null && layout.hasWideButton)
        views.show(R.id.read_small, comic != null && !layout.hasWideButton)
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

        views.show(R.id.title, layout.hasTitle)
        views.setInt(R.id.series, "setMaxLines", layout.seriesLines)
        views.setTextViewTextSize(
            R.id.series, TypedValue.COMPLEX_UNIT_SP, if (layout.isLarge) 20f else 16f
        )
        views.setTextViewTextSize(
            R.id.number, TypedValue.COMPLEX_UNIT_SP, if (layout.isLarge) 34f else 26f
        )
        views.setImageViewBitmap(R.id.cover, coverOf(comic, content, layout.coverWidth))
        views.setTextViewText(R.id.series, comic.series)
        views.setTextViewText(R.id.number, if (comic.number.isEmpty()) "" else "#${comic.number}")
        views.opens(context, R.id.root, "issue/${comic.id}")

        val isMarking = marking == comic.id
        val button = if (isMarking) content.empty else content.accent
        val onButton = if (isMarking) content.quietText else content.onAccent
        views.tint(content, R.id.read_shape, button)
        views.tint(content, R.id.read_small_shape, button)
        views.tint(content, R.id.read_small_icon, onButton)
        views.textColor(content, R.id.read_label, onButton)
        views.setTextViewText(
            R.id.read_label,
            context.getString(if (isMarking) R.string.widget_next_marking else R.string.widget_next_read)
        )
        // While it is being marked, another tap on the button does nothing new.
        for (view in listOf(R.id.read, R.id.read_small)) {
            views.sends(context, view, NextWidget::class.java, MARK_READ, "read/${comic.id}")
        }
        return views
    }

    private companion object {
        const val MARK_READ = "com.allanabiud.takion.MARK_READ"
    }
}

/** Where the cover goes and how much fits beside or below it. */
internal class NextLayout private constructor(
    val isStacked: Boolean,
    val coverWidth: Int,
    textWidth: Int,
    textHeight: Int
) {
    val hasWideButton = isStacked || textHeight >= 150 && textWidth >= 130
    val hasTitle = isStacked || textHeight >= 78
    val isLarge = !isStacked && textHeight >= 200 && textWidth >= 150
    val seriesLines = when {
        isStacked -> 2
        textHeight < 100 -> 1
        textHeight < 200 -> 2
        else -> 4
    }

    companion object {
        private const val PADDING = 14
        private const val GAP = 14

        /** The texts and the button below the cover, in widget_next_tall.xml. */
        private const val TEXTS = 156

        fun of(size: WidgetSize): NextLayout {
            val width = size.width - 2 * PADDING
            val height = size.height - 2 * PADDING
            // Beside the cover, the text always keeps enough room to be read.
            val forText = maxOf(100, width * 42 / 100)
            val beside = minOf(height * 2 / 3, width - GAP - forText).coerceAtLeast(32)
            val above = minOf((height - TEXTS) * 2 / 3, width)
            return if (above > beside) NextLayout(true, above, width, TEXTS)
            else NextLayout(false, beside, width - GAP - beside, height)
        }
    }
}

/**
 * Marks a comic as read in the app's own code, see home_widget_actions.dart: in
 * the app while it runs, so that its pages change too, otherwise in the
 * background.
 */
private fun markRead(context: Context, comic: Int) {
    val inBackground = { markReadInBackground(context, comic) }
    val app = MainActivity.homeWidgets ?: return inBackground()
    app.invokeMethod("markRead", comic, object : MethodChannel.Result {
        override fun success(result: Any?) = Unit
        override fun error(code: String, message: String?, details: Any?) = inBackground()
        override fun notImplemented() = inBackground()
    })
}

private fun markReadInBackground(context: Context, comic: Int) {
    val read = OneTimeWorkRequestBuilder<BackgroundWorker>()
        .setInputData(
            Data.Builder()
                .putString(BackgroundWorker.DART_TASK_KEY, "com.takion.app.widget_read")
                .putInt("payload_issueId", comic)
                .build()
        )
        .apply {
            // Before Android 12 this would need a notification.
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
            }
        }
        .build()
    WorkManager.getInstance(context)
        .beginUniqueWork("widget_read", ExistingWorkPolicy.APPEND_OR_REPLACE, read)
        .then(OneTimeWorkRequestBuilder<UpdateWidgetsWorker>().build())
        .enqueue()
}

/** Draws the widgets again after the background isolate wrote their content. */
class UpdateWidgetsWorker(context: Context, parameters: WorkerParameters) :
    Worker(context, parameters) {
    override fun doWork(): Result {
        TakionWidget.updateAllNow(applicationContext)
        return Result.success()
    }
}
