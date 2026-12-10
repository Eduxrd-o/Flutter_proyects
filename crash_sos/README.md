# Crash SOS — Aplicativo Móvil Multi-Sensor (Flutter & Dart)

---

## Proyecto inicial

**Crash SOS** corresponde a la etapa inicial de desarrollo de una aplicación móvil en **Flutter y Dart** para la materia de **Desarrollo de Aplicaciones Móviles** de la **Escuela Politécnica Nacional**.

Actualmente el proyecto cuenta con la estructura base generada en Flutter (`crash_sos/`), sobre la cual se diseñará e implementará una solución enfocada en la detección temprana de impactos o posibles accidentes y la asistencia rápida mediante alertas de emergencia.

---

## Problema

Ante un accidente de tránsito (en automóvil, motocicleta o bicicleta) o una caída severa, la persona afectada puede quedar herida, desorientada o incapacitada para desbloquear su teléfono y pedir ayuda de forma manual.

- **Tiempo crítico de respuesta:** Los primeros minutos posteriores a un impacto son determinantes para recibir auxilio; demorar el aviso a familiares o contactos de emergencia aumenta el riesgo para la integridad del usuario.
- **Falta de ubicación precisa:** En situaciones de estrés o emergencia, comunicar la ubicación exacta resulta difícil o imposible si la víctima no puede interactuar con el dispositivo.
- **Acceso limitado a soluciones nativas:** Las funciones integradas de detección de choques suelen estar restringidas a teléfonos de gama alta o vehículos modernos, dejando sin esta herramienta preventiva a la mayoría de usuarios con dispositivos convencionales.

---

## Integrantes

- **Eduardo Ganchala** ([@Eduxrd-o](https://github.com/Eduxrd-o))
- **Josué Órtiz** ([@NW08](https://github.com/NW08))

*Escuela Politécnica Nacional · Desarrollo de Aplicaciones Móviles · Periodo 2026B*

---

## Propuesta preliminar

Se propone desarrollar una aplicación móvil multi-sensor capaz de monitorear eventos de impacto y gestionar alertas de emergencia con los siguientes componentes principales:

- **Detección multi-sensor de impactos:** Lectura y análisis en tiempo real de los sensores inerciales del dispositivo (**acelerómetro** y **giroscopio**) para identificar picos bruscos de aceleración/desaceleración y cambios abruptos de orientación asociados a un choque o caída.
- **Cuenta regresiva y control de falsos positivos:** Al detectar un posible evento, desplegar una alarma sonora, visual y háptica con una ventana de tiempo que permita al usuario cancelar el envío si se encuentra bien o si se trató de una caída accidental del teléfono.
- **Alerta SOS con geolocalización:** En caso de no cancelarse la alerta dentro del tiempo límite, generar y enviar un aviso de emergencia a los contactos registrados incluyendo las coordenadas de ubicación del incidente.
- **Configuración básica y botón SOS manual:** Pantalla para administrar contactos de emergencia, ajustar la sensibilidad de detección y activar una alerta SOS manual inmediata cuando el usuario requiera asistencia.
