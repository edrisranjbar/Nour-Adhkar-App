package com.example.ui.screens

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.text.TextLayoutResult

/** Reposition the already shaped text, keeping its annotations and the original page line breaks. */
internal class QuranLastLine private constructor(
    private val top: Float,
    private val left: Float,
    private val right: Float,
    private val width: Float,
    private val breaks: List<Float>
) {
    private val stretch = width / (right - left)
    private val gap = if (breaks.isEmpty()) 0f else (width - (right - left)) / breaks.size

    fun originalPosition(position: Offset): Offset {
        if (position.y < top) return position
        if (breaks.isEmpty()) return position.copy(x = left + position.x / stretch)
        var shift = -left
        for (split in breaks) {
            val edge = split + shift
            if (position.x < edge) break
            if (position.x < edge + gap) return position.copy(x = split)
            shift += gap
        }
        return position.copy(x = position.x - shift)
    }

    fun draw(scope: ContentDrawScope) = with(scope) {
        clipRect(bottom = top) { scope.drawContent() }
        clipRect(top = top) {
            if (breaks.isEmpty()) {
                scale(stretch, 1f, pivot = Offset.Zero) { translate(left = -left) { scope.drawContent() } }
            } else {
                var previous = 0f
                var shift = -left
                for (split in breaks) {
                    clipRect(left = previous + shift, right = split + shift) {
                        translate(left = shift) { scope.drawContent() }
                    }
                    previous = split
                    shift += gap
                }
                clipRect(left = previous + shift) {
                    translate(left = shift) { scope.drawContent() }
                }
            }
        }
    }

    companion object {
        fun from(layout: TextLayoutResult): QuranLastLine? {
            val line = layout.lineCount - 1
            if (line < 0) return null
            val left = layout.getLineLeft(line)
            val right = layout.getLineRight(line)
            val width = layout.size.width.toFloat()
            if (right <= left || width - (right - left) < 1f) return null

            val start = layout.getLineStart(line)
            val end = layout.getLineEnd(line, visibleEnd = true)
            val text = layout.layoutInput.text
            val breaks = (start + 1 until end - 1)
                .filter { text[it] == ' ' }
                .map { layout.getBoundingBox(it).center.x }
                .filter { it > left && it < right }
                .distinct()
                .sorted()
            return QuranLastLine(layout.getLineTop(line), left, right, width, breaks)
        }
    }
}
