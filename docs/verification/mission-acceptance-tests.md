# Aceptación de Mission 00

Mission 00 (`mission_00_establishing_contact`, versión 2) empieza con ocho
objetivos obligatorios. `required_completed / required_total` se deriva de IDs
únicos; el total no cambia durante la misión. La visita a NAV está registrada
como tarea opcional por separado.

`mission_progress_test.gd` comprueba el total y las IDs, duplicados, evidencia
fuera de orden, rechazo de comandos, respuestas de sesiones antiguas, tareas
opcionales, finalización, reinicio, cambio de misión y separación del progreso
del tutorial.

`guided_mission_test.gd` realiza el recorrido integrado desde Reception hasta
MCC contra una API Python recién iniciada. Usa una petición real
`request_telemetry`, verifica sus eventos y el RTT de 2.25 s, rechaza una
interpretación incorrecta, abre NAV con su tarea opcional, revisa MCC y
comprueba que la misión continúa en `8/8` hasta el reinicio confirmado. En modo
gráfico guarda las capturas del recorrido; también verifica que el estado COM
quepa en una línea legible y que la procedencia TLM sea visible sin scroll.

Desde la raíz del repositorio, inicia un proceso Python nuevo en una terminal
para cada prueba integrada:

```powershell
.\.venv\Scripts\python.exe -m patch_beyond.api --port 8765
```

En otra terminal, ejecuta cada regresión usando una sesión nueva:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path ".\client\godot" --script "res://tests/guided_mission_test.gd"
```

La prueba de progreso no requiere API. La suite Python verifica aparte el
modelo de eventos y sus cinco escalas de reloj. El recorrido automatizado no
sustituye la comprobación manual con teclado y ratón físicos.
