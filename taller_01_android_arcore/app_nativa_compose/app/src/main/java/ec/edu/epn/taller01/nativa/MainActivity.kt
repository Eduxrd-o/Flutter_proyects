package ec.edu.epn.taller01.nativa

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import ec.edu.epn.taller01.nativa.navigation.AppNavigation
import ec.edu.epn.taller01.nativa.ui.theme.AppNativaComposeTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            AppNativaComposeTheme {
                AppNavigation()
            }
        }
    }
}
