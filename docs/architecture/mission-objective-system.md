# Modelo de objetivos

`client/godot/missions/deep_space_001.json` declara la versión, identidad, contexto, objetivo general y lista ordenada de pasos. Cada entrada tiene ID, evento, fuente de evidencia, objetivo, destino, acción, comando opcional y resultado esperado. Las entradas anteriores al cursor se completaron, la actual está activa y las siguientes esperan su turno.

`guided_mission.gd` consume exclusivamente el evento esperado y deduplica por progreso y por ID de comando. `training_director.gd` conecta los eventos de proximidad, puerta y estaciones con el HUD. El estado de Python valida la sesión y el ciclo de un comando. Un rechazo devuelve la guía al paso de envío pertinente. Acelerar el reloj puede producir varias etapas entre lecturas y una respuesta posterior confirma etapas anteriores del mismo comando.

Las misiones nuevas pueden reutilizar los eventos existentes con otra configuración. Si requieren un hecho nuevo, se añade el adaptador que verifica ese hecho. El motor científico no depende del JSON. Las preferencias se guardan por separado.
