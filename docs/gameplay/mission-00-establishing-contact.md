# Mission 00 — Establishing Contact

1. Desde Reception, selecciona **Connect to API** y usa **REC-01** para leer y aceptar el briefing.
2. Ve al acceso COM. Usa la tecla configurada para abrir la puerta, crúzala y sube a **COM-01**.
3. Lee el monitor del enlace, selecciona **Acknowledge link** y envía `get_state`. Usa **Next Event** hasta recibir la respuesta.
4. Envía `request_telemetry`. Pulsa **Next Event** para observar llegada, procesamiento y respuesta. La escala solo cambia el avance respecto al tiempo real.
5. Sal del terminal, sigue el pasillo este, abre el acceso y usa **TLM-01**. Lee el valor del paquete entregado y elige el estado correspondiente.
6. Vuelve a **MCC-01**, revisa los resultados y confírmalos. Puedes volver a MCC para releerlos antes de reiniciar.

El caso de práctica usa 299792.458 km, 1 s de ida, 0.25 s de procesamiento y 2.25 s de ida y vuelta. Son datos de entrenamiento. Puedes insertar el comando sugerido y enviarlo de forma explícita con Enter.
