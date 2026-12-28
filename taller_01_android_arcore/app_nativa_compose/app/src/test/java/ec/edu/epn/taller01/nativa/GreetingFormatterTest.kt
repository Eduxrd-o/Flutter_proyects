package ec.edu.epn.taller01.nativa

import ec.edu.epn.taller01.nativa.ui.screens.formatActionMessage
import org.junit.Assert.assertTrue
import org.junit.Test

class GreetingFormatterTest {

    @Test
    fun formatActionMessage_usesDefaultTextWhenBlank() {
        val result = formatActionMessage("Eduardo Ganchala", "   ", 1)
        assertTrue(result.contains("Acción #1"))
        assertTrue(result.contains("Eduardo Ganchala"))
        assertTrue(result.contains("¡Hola Android Nativo!"))
    }

    @Test
    fun formatActionMessage_includesCustomInput() {
        val result = formatActionMessage("Eduardo Ganchala", "Fase 2 lista", 3)
        assertTrue(result.contains("Acción #3"))
        assertTrue(result.contains("Fase 2 lista"))
    }
}
