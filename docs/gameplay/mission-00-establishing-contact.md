# Mission 00 — Establishing Contact

Mission 00 tiene ocho objetivos obligatorios, fijados al iniciar la misión. El contador principal es `completados/8`; la visita opcional a NAV usa un contador separado y no cambia el 8/8.

1. Conecta la API local y acepta el briefing en **REC-01**.
2. Sigue las señales hacia el acceso COM, abre la puerta con la tecla indicada y acércate a **COM-01**.
3. Abre COM-01, revisa Link Status y selecciona **Acknowledge link**.
4. Envía `request_telemetry`. Python confirma el comando y la hora de llegada programada.
5. En COM-01, usa **Next Event** para observar salida, llegada y procesamiento. Los tres eventos corresponden a un solo objetivo.
6. Avanza hasta que Python confirme la respuesta; abre **TLM-01** y revisa el paquete recibido.
7. Elige el estado que coincide con la medición y su procedencia.
8. Vuelve a **MCC-01**, revisa el resultado y selecciona **Acknowledge results**. La misión conserva `8/8` hasta reiniciarla explícitamente.

La simulación usa una distancia de entrenamiento configurada para 1 s de propagación de ida, 0.25 s de procesamiento y 2.25 s de ida y vuelta. Son datos del modelo, no mediciones de una nave real. La barra de Mission Details muestra el objetivo actual; la lista completa aparece al abrir los detalles. Puedes insertar el comando sugerido y enviarlo de forma explícita con **Send** o Enter.
