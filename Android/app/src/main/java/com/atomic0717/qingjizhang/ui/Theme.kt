package com.atomic0717.qingjizhang.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import com.atomic0717.qingjizhang.data.AppearanceMode
import com.atomic0717.qingjizhang.data.ThemeColorOption

val PositiveGreen = Color(0xFF10B981)
val DangerRed = Color(0xFFEF4444)
val WarnOrange = Color(0xFFF97316)
val HeroWarmHighlight = Color(0xFFFDE68A)
val HeroOverBudgetTint = Color(0xFFFCA5A5)

@Immutable
data class QingThemeTokens(
    val accent: Color,
    val buttonColor: Color,
    val heroGradient: Brush,
    val pageBackground: Color,
    val isDark: Boolean
)

val LocalQingTheme = staticCompositionLocalOf {
    QingThemeTokens(
        accent = Color(0xFF2563EB),
        buttonColor = Color(0xFF2563EB),
        heroGradient = Brush.linearGradient(listOf(Color(0xFF2563EB), Color(0xFF1E40AF))),
        pageBackground = Color(0xFFEEF3FC),
        isDark = false
    )
}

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
    val btnColor = themeColor.buttonColor(isDark)
    val pageBg = themeColor.pageBackground(isDark)
    val heroBrush = Brush.linearGradient(themeColor.heroColors(isDark))

    val tokens = QingThemeTokens(
        accent = accent,
        buttonColor = btnColor,
        heroGradient = heroBrush,
        pageBackground = pageBg,
        isDark = isDark
    )

    val colors = if (isDark) {
        darkColorScheme(
            primary = accent,
            onPrimary = Color.White,
            primaryContainer = btnColor,
            onPrimaryContainer = Color.White,
            secondary = accent,
            background = pageBg,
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
            primaryContainer = btnColor,
            onPrimaryContainer = Color.White,
            secondary = accent,
            background = pageBg,
            onBackground = Color(0xFF111827),
            surface = Color(0xFFFFFFFF),
            onSurface = Color(0xFF111827),
            surfaceVariant = Color(0xFFEFEFF4),
            onSurfaceVariant = Color(0xFF6B7280),
            outlineVariant = Color(0xFFE5E5EA)
        )
    }

    CompositionLocalProvider(LocalQingTheme provides tokens) {
        MaterialTheme(
            colorScheme = colors,
            content = content
        )
    }
}
