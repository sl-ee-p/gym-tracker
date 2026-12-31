package com.slp.platelog

/** The weekly goal and the workout heatmap. */
class HeatmapWidgetProvider : PictureWidgetProvider(
    name = "hw_heatmap",
    colors = "hw",
    link = "gymtracker://heatmap",
    label = R.string.hw_heatmap_label,
    placeholder = R.string.hw_heatmap_placeholder,
)
