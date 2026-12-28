package ec.edu.epn.taller01.nativa.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val LightColors = lightColorScheme(
    primary = EpnNavy,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFD6E6F7),
    onPrimaryContainer = EpnNavy,
    secondary = AndroidGreen,
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFD7F4E2),
    onSecondaryContainer = Color(0xFF0A381D),
    tertiary = EpnBlue,
    background = SurfaceLight,
    surface = SurfaceLight
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFF9AC7F5),
    onPrimary = EpnNavy,
    primaryContainer = EpnBlue,
    onPrimaryContainer = Color.White,
    secondary = Color(0xFF6CE59A),
    onSecondary = Color(0xFF062914),
    secondaryContainer = Color(0xFF1A4F30),
    onSecondaryContainer = Color(0xFFD7F4E2),
    tertiary = EpnGold,
    background = SurfaceDark,
    surface = CardDark
)

@Composable
fun AppNativaComposeTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = if (darkTheme) DarkColors else LightColors,
        typography = AppTypography,
        content = content
    )
}
