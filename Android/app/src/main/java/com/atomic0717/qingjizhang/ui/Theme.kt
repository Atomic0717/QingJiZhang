package com.atomic0717.qingjizhang.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import com.atomic0717.qingjizhang.data.AppearanceMode
import com.atomic0717.qingjizhang.data.ThemeColorOption

val PositiveGreen = Color(0xFF10B981)
val DangerRed = Color(0xFFEF4444)
val WarnOrange = Color(0xFFF97316)

@Composable
fun QingJiZhangTheme(
    appearanceMode: AppearanceMode,
    themeColor: ThemeColorOption,
    content: @Composable () -> Unit
) {
    val isDark = when (appearanceMode) {
        AppearanceMode.SYSTEM -> isSystemInDarkTheme()
        AppearanceMode.LIGHT -> false
        AppearanceMode.DARK -> true
    }

    val accent = themeColor.color(isDark)

    val colors = if (isDark) {
        darkColorScheme(
            primary = accent,
            onPrimary = Color.White,
            secondary = accent,
            background = Color(0xFF000000),
            onBackground = Color(0xFFF9FAFB),
            surface = Color(0xFF1C1C1E),
            onSurface = Color(0xFFF9FAFB),
            surfaceVariant = Color(0xFF2C2C2E),
            onSurfaceVariant = Color(0xFF9CA3AF),
            outlineVariant = Color(0xFF38383A)
        )
    } else {
        lightColorScheme(
            primary = accent,
            onPrimary = Color.White,
            secondary = accent,
            background = Color(0xFFF2F2F7),
            onBackground = Color(0xFF111827),
            surface = Color(0xFFFFFFFF),
            onSurface = Color(0xFF111827),
            surfaceVariant = Color(0xFFEFEFF4),
            onSurfaceVariant = Color(0xFF6B7280),
            outlineVariant = Color(0xFFE5E5EA)
        )
    }

    MaterialTheme(
        colorScheme = colors,
        content = content
    )
}
