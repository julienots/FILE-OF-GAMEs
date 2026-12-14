package fr.aube.reveil

import android.os.Build
import android.view.HapticFeedbackConstants

object Haptics {
    val confirm: Int
        get() = if (Build.VERSION.SDK_INT >= 30) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.LONG_PRESS
}
