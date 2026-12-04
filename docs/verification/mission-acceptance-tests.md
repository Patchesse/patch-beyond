# Aceptación de Mission 00

`guided_mission_test.gd` recorre desde Reception hasta MCC con acciones de movimiento. Conecta a una instancia nueva de la API, emite `get_state` y `request_telemetry` a través del terminal y utiliza tres eventos por comando. Comprueba el RTT del comando que realmente produjo el paquete, rechaza una interpretación incorrecta y vuelve al briefing después del reinicio.

La prueba Python de idempotencia y latencia comprueba que Godot no puede leer la respuesta ni el paquete por sus rutas antes de la llegada. La prueba funcional cubre escalas y pausas. La revisión física con teclado, ratón y lector de pantalla queda pendiente.
