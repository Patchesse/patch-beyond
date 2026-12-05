# Mission 00 — Establishing Contact

Mission 00 tiene ocho objetivos obligatorios con un contador fijo `completados/8`; la visita opcional a NAV usa un contador separado. El jugador aparece junto al briefing MCC-01. Conectar Python prepara la misión, pero no la inicia. Abre MCC con E y pulsa **Start Mission**. Cuando ya esté activa, MCC ofrece **Resume Mission** sin crear otra sesión ni perder progreso.

1. En **MCC-01**, revisa el objetivo y selecciona **Start Mission**. Este inicio explícito cuenta como el primer objetivo.
2. Sigue el marcador hacia la puerta COM, ábrela con la tecla indicada y acércate a **COM-01**.
3. Abre COM-01, revisa Link Status y selecciona **Acknowledge link**.
4. Envía `request_telemetry`. Python confirma el comando y la hora de llegada programada.
5. En COM-01, usa **Next Event** para observar salida, llegada y procesamiento. Los tres eventos corresponden a un solo objetivo.
6. Avanza hasta que Python confirme la respuesta; abre **TLM-01** y revisa el paquete recibido.
7. Elige el estado que coincide con la medición y su procedencia.
8. Vuelve a **MCC-01**, revisa el resultado y selecciona **Acknowledge results**. La misión conserva `8/8` hasta reiniciarla explícitamente.

La simulación usa valores de entrenamiento definidos en la configuración Python: en el escenario predeterminado son 1 s de propagación de ida, 0.25 s de procesamiento y 2.25 s de ida y vuelta. No son mediciones de una nave real. Mission Details muestra el objetivo actual y la lista completa. Busca una descripción en la referencia de comandos, escribe `request_telemetry` a mano y selecciona **Send** o Enter; no hay inserción automática.
