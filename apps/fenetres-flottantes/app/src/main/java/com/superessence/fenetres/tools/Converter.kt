package com.superessence.fenetres.tools

/** Unités : facteur vers l'unité de base de la catégorie (sauf températures, traitées à part). */
data class Unit(val id: String, val label: String, val toBase: Double)

data class Category(val id: String, val label: String, val units: List<Unit>)

object Converter {
    val categories = listOf(
        Category("longueur", "Longueur", listOf(
            Unit("mm", "mm", 0.001), Unit("cm", "cm", 0.01), Unit("m", "m", 1.0), Unit("km", "km", 1000.0),
            Unit("in", "pouce", 0.0254), Unit("ft", "pied", 0.3048), Unit("mi", "mile", 1609.344),
        )),
        Category("masse", "Masse", listOf(
            Unit("g", "g", 0.001), Unit("kg", "kg", 1.0), Unit("t", "tonne", 1000.0),
            Unit("oz", "once", 0.028349523125), Unit("lb", "livre (lb)", 0.45359237),
        )),
        Category("temperature", "Température", listOf(
            Unit("C", "°C", 1.0), Unit("F", "°F", 1.0), Unit("K", "K", 1.0),
        )),
        Category("volume", "Volume", listOf(
            Unit("ml", "ml", 0.001), Unit("cl", "cl", 0.01), Unit("l", "litre", 1.0),
            Unit("m3", "m³", 1000.0), Unit("tasse", "tasse US", 0.2365882365), Unit("gal", "gallon US", 3.785411784),
        )),
        Category("vitesse", "Vitesse", listOf(
            Unit("kmh", "km/h", 1 / 3.6), Unit("ms", "m/s", 1.0), Unit("mph", "mph", 0.44704), Unit("nd", "nœud", 1852.0 / 3600.0),
        )),
        Category("surface", "Surface", listOf(
            Unit("cm2", "cm²", 0.0001), Unit("m2", "m²", 1.0), Unit("ha", "hectare", 10_000.0),
            Unit("km2", "km²", 1_000_000.0), Unit("ft2", "pied²", 0.09290304),
        )),
        Category("donnees", "Données", listOf(
            Unit("o", "octet", 1.0), Unit("ko", "Ko", 1e3), Unit("mo", "Mo", 1e6), Unit("go", "Go", 1e9), Unit("to", "To", 1e12),
            Unit("kio", "Kio", 1024.0), Unit("mio", "Mio", 1048576.0), Unit("gio", "Gio", 1073741824.0),
        )),
        Category("temps", "Durée", listOf(
            Unit("s", "seconde", 1.0), Unit("min", "minute", 60.0), Unit("h", "heure", 3600.0),
            Unit("j", "jour", 86400.0), Unit("sem", "semaine", 604800.0),
        )),
    )

    fun category(id: String) = categories.firstOrNull { it.id == id } ?: categories[0]

    fun convert(value: Double, cat: Category, from: Unit, to: Unit): Double {
        if (cat.id == "temperature") {
            val c = when (from.id) { "F" -> (value - 32) * 5 / 9; "K" -> value - 273.15; else -> value }
            return when (to.id) { "F" -> c * 9 / 5 + 32; "K" -> c + 273.15; else -> c }
        }
        return value * from.toBase / to.toBase
    }

    /** Lecture d'une saisie (virgule ou point, signe moins). Null si invalide. */
    fun parse(s: String): Double? {
        val t = s.trim().replace(',', '.').replace('−', '-')
        if (t.isEmpty() || t == "-" || t == ".") return null
        return t.toDoubleOrNull()
    }
}
