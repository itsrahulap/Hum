package com.rahul.hum

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.KeyEvent
import android.widget.RemoteViews

private const val STORE = "widget"

class HumWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context)

    companion object {
        private var alive = false

        fun update(context: Context, title: String, artist: String, playing: Boolean) {
            alive = true
            context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
                .putString("title", title)
                .putString("artist", artist)
                .putBoolean("playing", playing)
                .apply()
            render(context)
        }

        fun closed(context: Context) {
            alive = false
            context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit().putBoolean("playing", false).commit()
            render(context)
        }

        private fun render(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, HumWidget::class.java)
            if (manager.getAppWidgetIds(component).isEmpty()) return
            val store = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
            val playing = alive && store.getBoolean("playing", false)
            val open = PendingIntent.getActivity(
                context,
                0,
                context.packageManager.getLaunchIntentForPackage(context.packageName)!!,
                PendingIntent.FLAG_IMMUTABLE,
            )
            fun press(key: Int) = if (!alive) {
                open
            } else {
                PendingIntent.getBroadcast(
                    context,
                    key,
                    Intent(Intent.ACTION_MEDIA_BUTTON)
                        .setClassName(context, "com.ryanheise.audioservice.MediaButtonReceiver")
                        .putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, key)),
                    PendingIntent.FLAG_IMMUTABLE,
                )
            }
            val views = RemoteViews(context.packageName, R.layout.hum_widget)
            views.setTextViewText(R.id.widget_title, store.getString("title", "Hum"))
            views.setTextViewText(R.id.widget_artist, store.getString("artist", "Nothing playing"))
            views.setImageViewResource(
                R.id.widget_play,
                if (playing) com.ryanheise.audioservice.R.drawable.audio_service_pause
                else com.ryanheise.audioservice.R.drawable.audio_service_play_arrow,
            )
            views.setContentDescription(R.id.widget_play, if (playing) "Pause" else "Play")
            views.setOnClickPendingIntent(R.id.widget_root, open)
            views.setOnClickPendingIntent(R.id.widget_previous, press(KeyEvent.KEYCODE_MEDIA_PREVIOUS))
            views.setOnClickPendingIntent(R.id.widget_play, press(KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE))
            views.setOnClickPendingIntent(R.id.widget_next, press(KeyEvent.KEYCODE_MEDIA_NEXT))
            manager.updateAppWidget(component, views)
        }
    }
}
