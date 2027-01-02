package com.atomic0717.qingjizhang.ui

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import com.atomic0717.qingjizhang.data.AppearanceMode
import com.atomic0717.qingjizhang.data.ThemeColorOption
import com.atomic0717.qingjizhang.data.ThemeStyle

val PositiveGreen = Color(0xFF10B981)
val DangerRed = Color(0xFFEF4444)
val WarnOrange = Color(0xFFF97316)
val HeroWarmHighlight = Color(0xFFFDE68A)
val HeroOverBudgetTint = Color(0xFFFCA5A5)
val HeroDarkInk = Color(0xFF1C1917)

@Immutable
data class QingThemeTokens(
    val accent: Color,
    val buttonColor: Color,
    val onButtonColor: Color,
    val heroGradient: Brush,
    val heroPrimaryText: Color,
    val heroSecondaryText: Color,
    val heroSubtleSurface: Color,
    val heroActiveSurface: Color,
    val heroDivider: Color,
    val heroAlertText: Color,
    val heroOverBudgetColor: Color,
    val heroProgressTrack: Color,
    val heroProgressFill: Color,
    val pageBackground: Color,
    val isDark: Boolean,
    val isImmersive: Boolean
)

val LocalQingTheme = staticCompositionLocalOf {
    QingThemeTokens(
        accent = Color(0xFF2563EB),
        buttonColor = Color(0xFF2563EB),
        onButtonColor = Color.White,
        heroGradient = Brush.linearGradient(listOf(Color(0xFF2563EB), Color(0xFF1E40AF))),
        heroPrimaryText = Color.White,
        heroSecondaryText = Color.White.copy(alpha = 0.78f),
        heroSubtleSurface = Color.White.copy(alpha = 0.20f),
        heroActiveSurface = Color.White.copy(alpha = 0.30f),
        heroDivider = Color.White.copy(alpha = 0.22f),
        heroAlertText = HeroWarmHighlight,
        heroOverBudgetColor = HeroOverBudgetTint,
        heroProgressTrack = Color.White.copy(alpha = 0.24f),
        heroProgressFill = Color.White,
        pageBackground = Color(0xFFEEF3FC),
        isDark = false,
        isImmersive = true
    )
}

@Composable
fun QingJiZhangTheme(
    appearanceMode: AppearanceMode,
    themeColor: ThemeColorOption,
    themeStyle: ThemeStyle = ThemeStyle.IMMERSIVE,
    content: @Composable () -> Unit
) {
    val isDark = when (appearanceMode) {
        AppearanceMode.SYSTEM -> isSystemInDarkTheme()
        AppearanceMode.LIGHT -> false
        AppearanceMode.DARK -> true
    }

    val isImmersive = themeStyle == ThemeStyle.IMMERSIVE
    val resolvedColor = ThemeColorOption.resolved(themeColor, themeStyle)
    val darkFg = resolvedColor.usesDarkForeground
    val animSpec = tween<Color>(durationMillis = 360)

    val accent by animateColorAsState(resolvedColor.color(isDark), animSpec, label = "accent")
    val btnColor by animateColorAsState(resolvedColor.buttonColor(isDark), animSpec, label = "btnColor")
    val onBtn by animateColorAsState(resolvedColor.onButtonColor, animSpec, label = "onBtn")

    val targetPageBg = if (isImmersive) {
        resolvedColor.pageBackground(isDark)
    } else {
        if (isDark) Color(0xFF000000) else Color(0xFFF2F2F7)
    }
    val pageBg by animateColorAsState(targetPageBg, animSpec, label = "pageBg")

    val heroPair = resolvedColor.heroColors(isDark)
    val heroStart by animateColorAsState(heroPair[0], animSpec, label = "heroStart")
    val heroEnd by animateColorAsState(heroPair[1], animSpec, label = "heroEnd")
    val heroBrush = Brush.linearGradient(listOf(heroStart, heroEnd))

    val heroPrimary by animateColorAsState(if (darkFg) HeroDarkInk else Color.White, animSpec, label = "heroPrimary")
    val heroSecondary by animateColorAsState(
        if (darkFg) HeroDarkInk.copy(alpha = 0.72f) else Color.White.copy(alpha = 0.78f),
        animSpec,
        label = "heroSecondary"
    )
    val surfaceColor by animateColorAsState(if (isDark) Color(0xFF1C1C1E) else Color(0xFFFFFFFF), animSpec, label = "surface")
    val onSurfaceColor by animateColorAsState(if (isDark) Color(0xFFF9FAFB) else Color(0xFF111827), animSpec, label = "onSurface")
    val surfaceVarColor by animateColorAsState(if (isDark) Color(0xFF2C2C2E) else Color(0xFFEFEFF4), animSpec, label = "surfaceVar")

    val tokens = QingThemeTokens(
        accent = accent,
        buttonColor = btnColor,
        onButtonColor = onBtn,
        heroGradient = heroBrush,
        heroPrimaryText = heroPrimary,
        heroSecondaryText = heroSecondary,
        heroSubtleSurface = if (darkFg) HeroDarkInk.copy(alpha = 0.11f) else Color.White.copy(alpha = 0.20f),
        heroActiveSurface = if (darkFg) HeroDarkInk.copy(alpha = 0.18f) else Color.White.copy(alpha = 0.30f),
        heroDivider = if (darkFg) HeroDarkInk.copy(alpha = 0.16f) else Color.White.copy(alpha = 0.22f),
        heroAlertText = if (darkFg) Color(0xFFB91C1C) else HeroWarmHighlight,
        heroOverBudgetColor = if (darkFg) Color(0xFFDC2626) else HeroOverBudgetTint,
        heroProgressTrack = if (darkFg) HeroDarkInk.copy(alpha = 0.16f) else Color.White.copy(alpha = 0.24f),
        heroProgressFill = heroPrimary,
        pageBackground = pageBg,
        isDark = isDark,
        isImmersive = isImmersive
    )

    val colors = if (isDark) {
        darkColorScheme(
            primary = accent,
            onPrimary = onBtn,
            primaryContainer = btnColor,
            onPrimaryContainer = onBtn,
            secondary = accent,
            background = pageBg,
            onBackground = onSurfaceColor,
            surface = surfaceColor,
            onSurface = onSurfaceColor,
            surfaceVariant = surfaceVarColor,
            onSurfaceVariant = Color(0xFF9CA3AF),
            outlineVariant = Color(0xFF38383A)
        )
    } else {
        lightColorScheme(
            primary = accent,
            onPrimary = onBtn,
            primaryContainer = btnColor,
            onPrimaryContainer = onBtn,
            secondary = accent,
            background = pageBg,
            onBackground = onSurfaceColor,
            surface = surfaceColor,
            onSurface = onSurfaceColor,
            surfaceVariant = surfaceVarColor,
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
