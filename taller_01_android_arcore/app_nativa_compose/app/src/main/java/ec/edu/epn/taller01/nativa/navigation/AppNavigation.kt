package ec.edu.epn.taller01.nativa.navigation

import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import ec.edu.epn.taller01.nativa.ui.screens.DetailScreen
import ec.edu.epn.taller01.nativa.ui.screens.HomeScreen

object AppRoutes {
    const val HOME = "home"
    const val DETAIL = "detail/{message}/{count}"

    fun detailRoute(message: String, count: Int): String {
        val safeMessage = message.ifBlank { "Sin mensaje ingresado" }
        return "detail/${Uri.encode(safeMessage)}/$count"
    }
}

@Composable
fun AppNavigation() {
    val navController = rememberNavController()

    NavHost(
        navController = navController,
        startDestination = AppRoutes.HOME
    ) {
        composable(route = AppRoutes.HOME) {
            HomeScreen(
                onNavigateToDetail = { message, count ->
                    navController.navigate(AppRoutes.detailRoute(message, count))
                }
            )
        }

        composable(
            route = AppRoutes.DETAIL,
            arguments = listOf(
                navArgument("message") { type = NavType.StringType },
                navArgument("count") { type = NavType.IntType }
            )
        ) { backStackEntry ->
            val encodedMessage = backStackEntry.arguments?.getString("message").orEmpty()
            val message = Uri.decode(encodedMessage)
            val count = backStackEntry.arguments?.getInt("count") ?: 0

            DetailScreen(
                receivedMessage = message,
                actionCount = count,
                onBackClick = { navController.popBackStack() }
            )
        }
    }
}
