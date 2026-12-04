# Arquitectura de estaciones

La escena identifica las estaciones por `station_id`. El controlador de Patchesse verifica un cuerpo interactivo al alcance. `MissionControl` delega la apertura a `TrainingDirector`, que selecciona la vista. Terminal, telemetría y paneles consultan el estado compartido de la sesión.

COM y TLM conceden evidencia de visita cuando la pantalla se abre desde su estación. El acceso rápido global sigue disponible para operar la simulación. El resultado de un comando se vincula al ID aceptado por Python y la interpretación se vincula a su paquete.

La API expone enlace, reloj, historial de eventos y respuestas. NAV muestra la separación escalar y un esquema educativo. ENG limita el diagnóstico al estado y los comandos registrados. Los subsistemas CCS, FDS, AACS, potencia, térmica e instrumentos están identificados como áreas futuras.
