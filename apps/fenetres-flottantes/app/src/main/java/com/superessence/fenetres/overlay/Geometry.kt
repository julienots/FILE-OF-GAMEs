package com.superessence.fenetres.overlay

import kotlin.math.max

data class WinRect(val x: Int, val y: Int, val w: Int, val h: Int)

object Geometry {
    /**
     * Garde une fenêtre entièrement dans la zone disponible, en respectant
     * une taille minimale (réduite si l'écran est plus petit que le minimum).
     */
    fun clamp(r: WinRect, areaW: Int, areaH: Int, minW: Int, minH: Int): WinRect {
        val aw = max(1, areaW)
        val ah = max(1, areaH)
        val w = r.w.coerceIn(minOf(minW, aw), aw)
        val h = r.h.coerceIn(minOf(minH, ah), ah)
        val x = r.x.coerceIn(0, max(0, aw - w))
        val y = r.y.coerceIn(0, max(0, ah - h))
        return WinRect(x, y, w, h)
    }
}
