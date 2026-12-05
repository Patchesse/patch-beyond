# Puertas

`facility_door.gd` es un componente manual reutilizable. Closed y Locked bloquean el paso. Opening retrae las hojas en 0,32 s sin retirar la capa sólida antes de que termine la apertura. Open conserva la detección de interacción. Closing comprueba si hay cuerpos en el umbral cada paso de física. Si alguien entra, la puerta vuelve a abrirse. La colisión se restablece al cerrar por completo.

COM se desbloquea cuando MCC confirma Start Mission. TLM, NAV e Ingeniería tienen puertas manuales. La de Ingeniería usa el mismo componente con el umbral girado 90°. El HUD usa la tecla de interacción actualmente configurada. Las puertas mantienen el estado mientras se explora. En un reinicio científico la guía vuelve al briefing y reconoce una puerta que ya se encuentre abierta al llegar a su umbral.
