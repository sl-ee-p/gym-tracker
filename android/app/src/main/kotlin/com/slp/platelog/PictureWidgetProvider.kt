package com.slp.platelog

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * A home-screen widget that shows a picture on a card.
 *
 * The content is drawn in Dart — HomeWidgetService renders the app's own
 * canvas to a PNG and stores its path under "<name>_image". This class blits
 * that file and draws the card around it. Rebuilding the heatmap natively
 * would mean up to 364 nested RemoteViews and a Kotlin reimplementation of the
 * Material 3 tonal palette the empty cells are coloured from.
 *
 * The card *is* native, though, and that split is deliberate: the PNG has one
 * fixed aspect ratio while a resizable launcher cell has many, so a card
 * baked into the image could only ever be letterboxed inside the box. Drawing
 * it here means it fills the box at every size, tinted to match the theme the
 * image was rendered with.
 *
 * With the app's theme on "System" there are two pictures, the dark one's keys
 * ending in "_dark", and hw_widget_pair shows the one for the phone's theme
 * by a -night resource: the launcher turns with the phone while the app is
 * closed. (The RemoteViews calls that take one per mode need Android 12.)
 *
 * [name] and [colors] must match HomeWidgetService's _Picture.
 */
abstract class PictureWidgetProvider(
    private val name: String,
    private val colors: String,
    private val link: String,
    private val label: Int,
    private val placeholder: Int,
) : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        // Once for every copy of the widget on the home screen.
        val picture = widgetData.picture("")
        val followsPhone = widgetData.text("${name}_pair") == "1"
        val dark = if (followsPhone) widgetData.picture("_dark") else null
        val spoken = widgetData.text("${name}_text")?.ifEmpty { null }

        appWidgetIds.forEach { appWidgetId ->
            // A fresh RemoteViews per id — reusing one instance across
            // updateAppWidget calls is not safe on every API level.
            //
            // The pair only with both pictures there: without the dark one the
            // widget would be empty half of the day. Two layouts rather than
            // one with a hidden half, as what is hidden here by hand would stay
            // hidden in the launcher after a change back to "System".
            val isPair = picture != null && dark != null
            val views = RemoteViews(
                context.packageName,
                if (isPair) R.layout.hw_widget_pair else R.layout.hw_heatmap_widget,
            )
            // With no picture on it and the phone's theme to follow, the card
            // keeps the colours of its resources, which have a -night version.
            if (picture != null || !followsPhone) {
                views.tint(widgetData, "", R.id.hw_background, R.id.hw_border)
            }
            if (isPair) {
                views.tint(widgetData, "_dark", R.id.hw_background_dark, R.id.hw_border_dark)
                views.setImageViewBitmap(R.id.hw_image, picture)
                views.setImageViewBitmap(R.id.hw_image_dark, dark)
            } else {
                // The placeholder sits on the tinted card, so it has to follow
                // the *app's* theme, not the system's. Its @color fallback is
                // -night-qualified, which is only right until Dart has saved
                // one.
                if (!followsPhone) {
                    widgetData.color("text", "")?.let {
                        views.setInt(R.id.hw_placeholder, "setTextColor", it)
                    }
                }
                views.setTextViewText(R.id.hw_placeholder, context.getText(placeholder))
                if (picture != null) {
                    views.setImageViewBitmap(R.id.hw_image, picture)
                    views.setViewVisibility(R.id.hw_image, View.VISIBLE)
                    views.setViewVisibility(R.id.hw_placeholder, View.GONE)
                } else {
                    views.setViewVisibility(R.id.hw_image, View.GONE)
                    views.setViewVisibility(R.id.hw_placeholder, View.VISIBLE)
                }
            }
            views.setContentDescription(R.id.hw_root, spoken ?: context.getText(label))

            views.setOnClickPendingIntent(
                R.id.hw_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse(link),
                ),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    /**
     * The picture for one theme, or null. decodeFile returns null rather than
     * throwing when the file is gone — after "Clear app data", or before the
     * app has ever been opened — but a file cut short or a phone out of memory
     * can still throw, and the launcher shows that as "Problem loading
     * widget". All of them fall back to the placeholder, otherwise the widget
     * is a silent blank rectangle.
     */
    private fun SharedPreferences.picture(suffix: String): Bitmap? =
        text("${name}_image$suffix")?.let { path ->
            runCatching { BitmapFactory.decodeFile(path) }.getOrNull()
        }

    /**
     * ImageView.setColorFilter(int) is @RemotableViewMethod and tints SRC_ATOP,
     * so the shape's alpha survives — which is what lets the 1dp stroke layer
     * be transparent everywhere but the stroke. Left untinted when absent: the
     * drawables carry light/-night fallbacks for the cold start before Dart
     * has saved a theme.
     */
    private fun RemoteViews.tint(
        data: SharedPreferences,
        suffix: String,
        background: Int,
        border: Int,
    ) {
        data.color("background", suffix)?.let { setInt(background, "setColorFilter", it) }
        data.color("border", suffix)?.let { setInt(border, "setColorFilter", it) }
    }

    /**
     * A colour of the card, or null when the app has not written one yet.
     *
     * Stored as decimal *strings*: an ARGB value with a full alpha byte
     * overflows 32-bit signed, so an int would cross the platform channel as an
     * Int for some colours and a Long for others and then throw a
     * ClassCastException here on whichever one this didn't expect. Anything
     * missing, unparseable, or stored under a different type is treated the
     * same way — a card in its fallback colour beats an exception.
     */
    private fun SharedPreferences.color(part: String, suffix: String): Int? =
        text("${colors}_${part}_color$suffix")?.toLongOrNull()?.toInt()

    private fun SharedPreferences.text(key: String): String? =
        runCatching { getString(key, null) }.getOrNull()
}
