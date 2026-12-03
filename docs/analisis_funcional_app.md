# Análisis funcional — Cartas Online (Guiñote, Mus, Tute)
## Variante: aplicación nativa de escritorio (Windows/Linux)

**Estado:** borrador vivo — actualizadlo cuando cambie una decisión, no lo dejéis desincronizado del código.
**Variante:** este documento describe la aplicación nativa de escritorio, que es la que se implementa. Partió de un análisis de una variante Web que ya no está en el repositorio; es la única fuente de verdad.
**Cómo usar este documento:** pegadlo entero al principio de la conversación con vuestro asistente de IA antes de pedirle que implemente una parte concreta, indicando qué PBI o fase os toca. El objetivo es que cualquiera de los 4 —con cualquier IA— construya contra los mismos contratos, en vez de que cada uno invente su propio formato de datos o de mensajes.

Este documento complementa al informe de la Práctica 1 (que fija roles, pila del producto y definición de hecho) y a la estructura de carpetas ya acordada. Aquí se detalla el **cómo**: modelo de datos, contratos de API, protocolo de red y reglas de cada juego.

---

## 1. Resumen del sistema

Plataforma para jugar Guiñote, Mus y Tute. Arquitectura de tres piezas:

- **Cliente**: proyecto Godot (GDScript) exportado a ejecutables nativos (Windows/Linux). Solo pinta lo que el servidor le dice; nunca decide el estado del juego.
- **Backend REST** (Node.js + Express + PostgreSQL): todo lo transaccional — cuentas, lobby, historial, ranking.
- **Servidor de partida** (Godot headless, GDScript): autoridad única sobre el estado de una partida en curso. Habla con los clientes por ENet (UDP) y notifica resultados al backend por HTTP interno.

```
Cliente (Godot nativo) ──HTTP REST──▶ Backend (Node+Express) ──SQL──▶ PostgreSQL
        │
        └────────ENet (UDP)────────▶ Servidor de partida (Godot headless)
                                                    │
                                                    └──HTTP interno──▶ Backend (guardar resultado)
```

---

## 2. Convenciones no negociables

Estas decisiones ya están tomadas. Si vuestra IA propone algo distinto, corregidla contra este documento en lugar de aceptarlo:

| Decisión | Se usa | No se usa | Motivo |
|---|---|---|---|
| Lenguaje del motor de juego | GDScript | C# (por convención de equipo, no por límite técnico) | Ya no hay restricción de exportación a Web; se mantiene GDScript por la experiencia ya acumulada en el equipo. Reabrir esta fila si el equipo decide lo contrario. |
| Peer de red multijugador | `ENetMultiplayerPeer` | `WebSocketMultiplayerPeer` | ENet es el peer por defecto de Godot; al no haber cliente Web no hace falta forzar WebSocket |
| Transporte cliente↔servidor de partida | ENet sobre UDP | — | Suficiente para un juego por turnos; no requiere TLS en este canal (a diferencia del backend REST, que sí va cifrado por las credenciales de login) |
| Estilo de código GDScript | `snake_case` (funciones/variables), `PascalCase` (clases), según [guía oficial de Godot](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html) | — | Consistencia entre los módulos de los 3 juegos |
| Estilo de código backend | `camelCase`, formateado con Prettier (`npm run format`; el CI lo comprueba con `npm run format:check`) | — | El equipo simplificó este punto en la Práctica 1 entregada: la Definición de Hecho solo exige formateo con Prettier. El CI además ejecuta ESLint (`npm run lint`) como red de seguridad, aunque no forma parte de la Definición de Hecho |
| Flujo de ramas | rama por PBI/tarea + PR revisada por otra persona antes de `main` | commits directos a `main` | Ya forma parte de la Definición de Hecho |

**Recordatorio de requisitos no funcionales clave** (fuente de verdad: informe de la Práctica 1 entregado, §4 Definición de Hecho — para el detalle completo consultad ese documento, no lo dupliquéis de memoria):
- Tiempo de respuesta de las acciones de juego: < 500 ms.
- Compatibilidad: Windows 10/11 y una distribución Linux común (p. ej. Ubuntu LTS).
- Cobertura de tests de la lógica de juego: ≥ 60%.
- Mínimo de partidas simultáneas soportadas sin degradación: 5.
- Contraseñas cifradas.

---

## 3. Responsabilidades por carpeta (recordatorio)

- `game/server/`: lógica autoritativa pura. **Ningún script de aquí debe heredar de un nodo visual** (`Node2D`, `Control`, etc.). Si necesita hacerlo, esa lógica está en la carpeta equivocada.
- `game/client/`: solo presentación e input. Nunca decide si una jugada es válida — se lo pregunta al servidor y espera respuesta.
- `game/shared/`: lo que ambos necesitan sin duplicar (definición de carta, constantes de mensajes de red, tipos de datos comunes).
- `backend/`: todo lo transaccional, sin ningún conocimiento de las reglas de los juegos.

---

## 4. Modelo de datos (PostgreSQL)

| Tabla | Campos clave | Notas |
|---|---|---|
| `usuarios` | `id`, `email` (único), `password_hash`, `nombre_visible`, `fecha_registro`, `historial_publico` (booleano, `true` por defecto) | Contraseña siempre cifrada (bcrypt o similar). `historial_publico` decide si los demás pueden ver su historial y sus estadísticas (PBI-06, §5) |
| `codigos_recuperacion` | `id`, `usuario_id` → `usuarios.id`, `codigo_hash`, `expira_en`, `usado`, `intentos`, `creado_en` | Código de un solo uso para `/auth/restablecer` (PBI-01); se envía en claro por correo, solo se guarda su SHA-256 |
| `salas` | `id`, `juego` (`guinote`/`mus`/`tute`), `estado` (`esperando`/`en_curso`/`finalizada`), `capacidad` (2 o 4), `creador_id` → `usuarios.id`, `nombre` (1-40 caracteres, por defecto "Sala de Guiñote"), `password_hash` (nullable; bcrypt del SHA-256 que envía el cliente, igual que `usuarios.password_hash`), `fecha_creacion` | |
| `sala_participantes` | `sala_id`, `usuario_id`, `posicion` (0-3 a 4 jugadores, 0-1 a 2), `equipo` (0/1; con pareja a 4, cada jugador el suyo a 2 — `equipo_de(posicion) = posicion % 2`, igual en Guiñote y Mus) | Tabla puente |
| `partidas` | `id`, `sala_id` (único), `juego`, `fecha_inicio`, `fecha_fin`, `resultado_json`, `causa` (`completa` por defecto) | Registro histórico de una partida ya terminada. Una sala aloja una sola partida: el índice único sobre `sala_id` impide registrarla dos veces si el servidor de partida reintenta (§5). `fecha_inicio` y `fecha_fin` son las reales, las que manda el servidor de partida. `causa` es por qué terminó (`completa` o `renuncio`); la lista válida la mantiene el backend, no un CHECK |
| `partida_jugadores` | `partida_id`, `usuario_id`, `posicion` (nullable), `equipo`, `puntos_obtenidos`, `gano` (booleano), `abandono` (booleano) | Base para historial (PBI-06) y ranking (PBI-07). `posicion` es el asiento en la mesa (0-3), para listar compañero y rivales en orden; queda vacía en las partidas registradas antes de PBI-06 `abandono` dice si ese jugador abandonó la partida (PBI-17); lo usa el ranking (PBI-07) y se rellenó para las partidas antiguas a partir de `resultado_json.abandonaron` (`007_ranking_abandonos.sql`) |

Índices de PBI-06 (`backend/migrations/005_historial_estadisticas.sql`): `partidas_sala_unica`, único, sobre `partidas(sala_id)`; `idx_partida_jugadores_usuario` sobre `partida_jugadores(usuario_id)` (las partidas de un usuario), e `idx_partidas_fecha_fin` sobre `partidas(fecha_fin DESC)` (el orden del historial).

El **historial y las estadísticas** (PBI-06) salen de `partidas` + `partida_jugadores` cada vez que se piden: no se guardan en una tabla aparte.

El **ranking** (PBI-07) se calcula agregando `partida_jugadores` — no hace falta tabla propia salvo que el rendimiento lo justifique más adelante. Puntúa partidas (+1 ganada, 0 perdida, −1 abandonada), no tantos: ver §5.

---

## 5. Contrato de la API REST (backend)

Prefijo común: `/api`. Autenticación por JWT en cabecera `Authorization: Bearer <token>` salvo donde se indique.

### Autenticación (PBI-01)
| Método | Ruta | Body | Respuesta |
|---|---|---|---|
| POST | `/auth/registro` | `{ email, password_hash, nombre_visible }` | `201 { id, email, nombre_visible }`, `409` si el correo ya existe |
| POST | `/auth/login` | `{ email, password_hash }` | `200 { token, usuario: { id, email, nombre_visible } }`, `401` si las credenciales no son válidas |
| POST | `/auth/recuperar` | `{ email }` | `200 { mensaje }` — siempre, exista o no el correo; `429` si la IP pasa del límite |
| POST | `/auth/restablecer` | `{ email, codigo, password_hash }` | `200 { mensaje }`, `400` si el código es inválido, ha caducado o no le quedan intentos; `429` si la IP pasa del límite |

`password_hash` es el **SHA-256 de la contraseña en texto plano, en hexadecimal (64 caracteres)**, calculado por el cliente antes de enviarlo: el backend nunca recibe ni ve la contraseña en claro. El backend aplica además `bcrypt` sobre ese hash antes de guardarlo en `usuarios.password_hash` (doble hash), así que ni el valor que viaja por la red ni el que queda en la base de datos sirven por sí solos como contraseña consultable. *(⚠️ Algoritmo de hash del cliente pendiente de confirmar por el equipo si se prefiere otro distinto a SHA-256; si cambia, hay que actualizar esta sección y la validación de formato en `backend/src/services/authService.js`.)*

**Recuperación de contraseña:** `/auth/recuperar` comprueba si el correo existe; si existe, genera un código numérico de 6 cifras, lo guarda hasheado (SHA-256) en `codigos_recuperacion` con una caducidad de `RECOVERY_CODE_TTL_MIN` minutos (15 por defecto) y lo envía por correo (SMTP configurado por variables de entorno, ver `backend/.env.example`). La respuesta es siempre `200` con el mismo mensaje genérico, exista o no esa cuenta, para no filtrar qué correos están registrados. `/auth/restablecer` consume ese código (de un solo uso, se invalida al usarlo o al pedir uno nuevo) junto con el `password_hash` nuevo para fijar la contraseña.

Protecciones (PBI-24): el correo se envía sin esperarlo y, si falla, se registra en el log y se borra el código, de modo que ni el código de estado ni el tiempo de respuesta revelan si la cuenta existe. Cada código admite `RECOVERY_MAX_ATTEMPTS` intentos (5); se crean como mucho `RECOVERY_MAX_PER_HOUR` códigos por cuenta y hora (3), y pasado ese límite la respuesta es la misma pero no se envía nada. Por IP, `RECOVERY_RATE_LIMIT` (5) y `RESET_RATE_LIMIT` (10) peticiones cada 15 minutos; al pasarse, `429 { error }`.

### Lobby y salas (PBI-02, PBI-09)
| Método | Ruta | Body | Respuesta |
|---|---|---|---|
Todas las rutas de lobby exigen `Authorization: Bearer <token>`.

| Método | Ruta | Body | Respuesta |
|---|---|---|---|
| GET | `/salas?juego=guinote` | — | `200 [{ id, juego, estado, nombre, tiene_contrasena, jugadores_actuales, capacidad, creador_id, jugadores }]` — solo salas `esperando` con plazas libres |
| POST | `/salas` | `{ juego, capacidad?, nombre?, password_hash? }` | `201 { id, juego, estado, capacidad, nombre, tiene_contrasena, servidor_direccion }` — `guinote` o `mus` |
| POST | `/salas/:id/unirse` | `{ password_hash? }` (solo si la sala tiene contraseña) | `200 { id, juego, estado, capacidad, creador_id, jugadores_actuales, servidor_direccion }` |
| DELETE | `/salas/:id/unirse` | — | `204` — abandona una sala en espera (PBI-03) |
| POST | `/salas/:id/expulsar` | `{ usuario_id }` | `200 { id, capacidad, jugadores_actuales }` — solo el creador, y solo con la sala `esperando` (PBI-09) |
| POST | `/salas/:id/maquinas` | `{ dificultad?, posicion? }` | `201 { id, capacidad, jugadores_actuales, maquinas: [{ posicion, dificultad }] }` — sienta una máquina; solo el creador, con la sala `esperando` (PBI-20) |
| DELETE | `/salas/:id/maquinas/:posicion` | — | `200` con lo mismo — quita la máquina de esa plaza (PBI-20) |

Errores de lobby: `400` (`juego` no admitido, capacidad no admitida para ese juego, nombre fuera de 1-40 caracteres, `password_hash` que no es un SHA-256 hexadecimal, o `:id` que no es UUID), `401` (sin token o token inválido), `403` (`password_hash` no coincide con el de la sala, o no se manda habiéndola), `404` (la sala no existe, o en `DELETE .../unirse` cuando el usuario no es participante de ella), `409` (la sala no está `esperando`, el usuario ya está sentado en ella, o no quedan plazas). Cuerpo de error siempre `{ error: "mensaje" }`.

Al crear una sala, el creador queda sentado en la posición 0. Al unirse, el backend asigna la primera posición libre (0 a `capacidad`-1). Las plazas se bloquean con `SELECT ... FOR UPDATE`, así que dos uniones simultáneas no pueden ocupar la misma.

`capacidad` es 2 o 4 (tanto en Guiñote como en Mus); si se omite al crear, 4 por defecto, igual que antes de admitir la variante a 2 jugadores. `nombre` es libre (1-40 caracteres); si se omite, "Sala de Guiñote". `password_hash` es opcional: si la sala se crea con él, hace falta mandar el mismo valor al unirse (`POST /salas/:id/unirse`); el backend nunca lo devuelve, solo el booleano `tiene_contrasena`. Es el mismo SHA-256 en hexadecimal que el cliente ya calcula para la contraseña de la cuenta (§5, Autenticación), sobre el que el backend aplica `bcrypt` antes de guardarlo.

`jugadores` (solo en `GET /salas`, para que el lobby muestre quién hay en cada sala antes de unirse) es un array `[{ usuario_id, nombre_visible, posicion }]`, uno por participante actual, ordenado por posición.

**Máquinas (PBI-20):** una plaza la ocupa una persona (`sala_participantes`) o una máquina (`sala_maquinas`: `sala_id`, `posicion`, `dificultad`). `dificultad` es `facil`, `normal` o `dificil` (por defecto `normal`). Las máquinas cuentan como plazas ocupadas al listar salas (`jugadores_actuales`, y `maquinas` con sus plazas), al unirse (nadie se sienta en una plaza de máquina) y en `GET /interno/salas/:id` (campo `maquinas: [{ posicion, equipo, dificultad }]`, para que el servidor de partida las juegue). Errores de añadir y quitar: `400` (dificultad o posición no válidas), `403` (no es el creador), `404` (la sala no existe, o no hay máquina en esa plaza), `409` (sala llena, plaza ocupada o partida ya empezada). El servidor de partida no manda a las máquinas a `POST /interno/partidas`, y marca `resultado.contra_maquina` para que la partida no cuente en el ranking.

**Expulsar (PBI-09):** `POST /salas/:id/expulsar` saca a `usuario_id` de `sala_participantes`, así que su plaza queda libre para que se una otro (el expulsado también puede volver a unirse; no hay lista de vetados). Errores: `400` (`:id` o `usuario_id` no son UUID, o el creador intenta expulsarse a sí mismo), `403` (quien llama no es el creador), `404` (la sala no existe o ese jugador no está en ella), `409` (la partida ya ha empezado: la sala está `en_curso`). El backend no avisa al servidor de partida (nunca le llama, §5 Interno): el cliente del creador, tras el `200`, le envía `actualizar_sala` por ENet (§6) y el servidor relee la sala y desconecta al expulsado.

`DELETE /salas/:id/unirse` saca al usuario autenticado de `sala_participantes`. Solo se puede abandonar una sala `esperando` (`409` si no lo está); `404` si el usuario no es participante. Si al salir no queda nadie en la sala, esta se borra entera, para que abandonar la sala de espera (p. ej. tras un error de conexión al servidor de partida, §6) no deje salas fantasma en el lobby. Si el que sale es el creador y queda alguien, `creador_id` pasa al jugador sentado en la posición más baja, para que siempre haya alguien que pueda expulsar y empezar la partida (PBI-09).

`servidor_direccion` es la IP/host y puerto (`host:puerto`) a la que el cliente debe conectarse por ENet una vez la sala está completa. Se devuelve tanto al crear la sala como al unirse a ella, para que cualquiera de los dos pueda conectar. La decide el backend a partir de la variable de entorno `GAME_SERVER_ADDRESS` (p. ej. `juego.tudominio.com:9000`): de momento hay un único proceso de servidor de partida que aloja todas las salas, suficiente para el mínimo de 5 partidas simultáneas (§2). Si más adelante hay varias instancias, este es el único punto que cambia.

### Historial, estadísticas y privacidad (PBI-06)

Todas exigen `Authorization: Bearer <token>`. En las rutas con `:id`, `me` es un alias del usuario del token; cualquier otro valor tiene que ser un UUID.

| Método | Ruta | Body | Respuesta |
|---|---|---|---|
| GET | `/usuarios/:id/historial?juego=&limite=` | — | `200 [{ partida_id, sala_id, juego, num_jugadores, fecha_inicio, fecha_fin, resultado, gano, causa, motivo, equipo, puntos_equipo, puntos_rival, companeros, rivales }]` — las partidas terminadas del usuario, de la más reciente a la más antigua |
| GET | `/usuarios/:id/estadisticas` | — | `200 { usuario_id, nombre_visible, historial_publico, totales, por_juego, racha_actual, mejor_racha_victorias, ultimos_resultados }` |
| GET | `/usuarios/me/privacidad` | — | `200 { historial_publico }` |
| PUT | `/usuarios/me/privacidad` | `{ historial_publico }` (booleano) | `200 { historial_publico }` |

En el historial, `juego` (opcional: `guinote`, `mus` o `tute`) filtra por juego y `limite` (opcional, entero de 1 a 500, 100 por defecto) es el máximo de partidas que se devuelven.

| Código | Cuándo | `error` |
|---|---|---|
| `400` | `:id` no es `me` ni un UUID | `id de usuario no válido` |
| `400` | `juego` no es uno de los tres | `juego no válido, valores admitidos: guinote, mus, tute` |
| `400` | `limite` no es un entero de 1 a 500 | `limite no válido (entero de 1 a 500)` |
| `400` | `historial_publico` no es un booleano (`PUT`) | `historial_publico tiene que ser true o false` |
| `401` | Sin token o con un token inválido | `no autenticado` / `token inválido` |
| `403` | El historial es privado y quien lo pide no es su titular | `este historial es privado` |
| `404` | El usuario consultado no existe | `el usuario no existe` |

**Quién puede ver qué (privacidad).** El historial es público por defecto (`usuarios.historial_publico = true`). Su titular puede hacerlo privado, o volver a hacerlo público, con `PUT /usuarios/me/privacidad`; la privacidad solo se consulta y se cambia sobre uno mismo. Con el historial privado, solo el titular ve su historial y sus estadísticas: a cualquier otro usuario las dos rutas le responden `403`. El titular siempre ve los suyos. Las dos rutas comprueban el acceso igual (en `historialService.js`): primero que el usuario exista (`404`) y después, si no es quien pregunta, que su historial sea público (`403`).

**Cada partida del historial**, vista desde el usuario consultado:
- Orden: `fecha_fin` descendente; a igual fecha, `partida_id` descendente.
- `num_jugadores` es 2 o 4: junto con `juego` da la modalidad (1 contra 1 o por parejas).
- `fecha_inicio` y `fecha_fin`: ISO 8601 en UTC, las reales de la partida (las manda el servidor de partida al registrarla, ver Interno).
- `resultado`: `"victoria"` si `gano`, si no `"derrota"`.
- `causa`: por qué terminó (`completa` o `renuncio`, ver Interno). `motivo`: cómo se ganó, sacado de `resultado_json.motivo` (Guiñote y Tute: `tute`, `tantos`, `vuelta` o `capote`; Mus: `null`).
- `equipo` es el del usuario (0 o 1). `puntos_equipo` son sus `puntos_obtenidos` y `puntos_rival`, los del otro equipo (0 si no hay). En el Mus son juegos ganados; en Guiñote y Tute, tantos.
- `companeros` y `rivales`: `[{ usuario_id, nombre_visible, posicion }]`, ordenados por posición. `companeros` son los demás de su equipo (vacío a 2 jugadores); `rivales`, los del otro equipo.

**Estadísticas.** Se calculan al pedirlas, a partir de las mismas partidas y en el mismo orden que el historial:
- `totales` y cada entrada de `por_juego`: `{ jugadas, victorias, derrotas, porcentaje_victorias }` (en `por_juego`, además, `juego`). `por_juego` trae siempre los tres juegos, en el orden `guinote`, `mus`, `tute`, aunque sea con ceros.
- `porcentaje_victorias` va redondeado a 1 decimal; 0 si no hay partidas.
- `racha_actual`: `{ tipo, partidas }`, los resultados iguales seguidos contando desde la partida más reciente (`tipo` = `"victoria"` o `"derrota"`); `{ tipo: null, partidas: 0 }` si no hay partidas.
- `mejor_racha_victorias`: la serie más larga de victorias seguidas, en orden cronológico.
- `ultimos_resultados`: hasta 10 `"victoria"`/`"derrota"`, del más reciente al más antiguo.

**De dónde sale este contrato.** Se han unido los criterios de aceptación de PBI-06 en Jira y las historias del backlog del TFG (HU-016, HU-037). Donde una fuente pide algo que la otra no, se suma: las estadísticas solo las pide Jira y la privacidad solo el backlog.

| Fuente | Qué pide | Cómo queda |
|---|---|---|
| Jira CA1 | `GET /users/me/history` con JWT | `GET /usuarios/me/historial`: rutas en español, como el resto de la API, y `me` = el usuario del token |
| Jira CA2 | Fecha y hora, modalidad, victoria/derrota, puntuación, rivales y compañero | `fecha_inicio`, `fecha_fin`, `juego`, `num_jugadores`, `resultado`, `puntos_equipo`, `puntos_rival`, `companeros`, `rivales` |
| Jira CA3 | Guardar en la base de datos lo que manda el servidor de partida | `POST /interno/partidas` idempotente, con `posicion`, `causa` y las fechas reales; el servidor de partida reintenta (ver Interno) |
| Jira CA4 | Pantalla de historial desde el menú principal, en orden cronológico | Botón "Historial" del lobby, que es el menú tras el login → `client/ui/historial/` |
| Jira, título y descripción | Estadísticas de rendimiento, resultados y progresión | `GET /usuarios/:id/estadisticas`: totales, por juego, % de victorias, rachas y últimos 10 resultados |
| HU-037 CA-136 | Juego, fecha de fin, marcador de los dos equipos, causa de fin y victoria/derrota, de la más reciente a la más antigua | Los mismos campos, más `motivo`; orden por `fecha_fin` descendente |
| HU-037 CA-137/138 | Historial público por defecto; su titular puede hacerlo privado, y entonces solo lo ve él | `usuarios.historial_publico`, `/usuarios/me/privacidad` y `403` para los demás |
| HU-016 CA-059/060/061 | Registrar sala, juego, participantes, ganador y marcador; una victoria anticipada conserva el marcador parcial y la causa | `partidas.causa`; la victoria anticipada con marcador parcial llega con el renuncio del chat (PBI-08) |

### Ranking (PBI-07)
| Método | Ruta | Respuesta |
|---|---|---|
| GET | `/ranking` | `200 [{ usuario_id, nombre_visible, puntos_totales, partidas_jugadas, partidas_ganadas, partidas_perdidas, partidas_abandonadas, posicion }]` — ranking global (los tres juegos) |
| GET | `/ranking?juego=guinote` | Lo mismo, solo con las partidas de ese juego (`guinote`, `mus` o `tute`) |

`/ranking` es **público** (no exige token). Se calcula agregando `partida_jugadores` (sin tabla propia), y **puntúa partidas, no tantos**: así el ranking global puede mezclar juegos, que si no el Guiñote, con cientos de tantos por partida, se comería al Mus. Por cada partida, cada jugador suma:

| Situación | Puntos |
|---|---|
| Gana | +1 |
| Pierde | 0 |
| Abandona la partida (PBI-17, `partida_jugadores.abandono`) | −1 |
| Su compañero abandona (a 4), gane o pierda la pareja | 0 |

`puntos_totales` es la suma de esos puntos (puede ser negativa). `partidas_ganadas` cuenta las ganadas aunque no sumen (el compañero que gana con la máquina que sustituye a quien abandonó), `partidas_perdidas` las perdidas sin abandonar y `partidas_abandonadas` las que abandonó. Salen todos los que han jugado, también con 0 o con puntos negativos; las partidas contra la máquina no cuentan (PBI-20). Orden: `puntos_totales` desc, a igualdad más `partidas_ganadas` y luego `nombre_visible`; `posicion` es el `RANK()` solo por puntos, así que los empatados a puntos comparten puesto y el siguiente se salta (1, 1, 3…), como pide la HU-038 del backlog. Parámetro opcional `limite` (1-500, 100 por defecto). `400` si `juego` o `limite` no son válidos. En el cliente se abre desde el botón *Ranking* del lobby (`game/client/ui/ranking/`), con un selector Global / Guiñote / Mus / Tute.

*Corrección (PBI-07):* la primera versión sumaba `partida_jugadores.puntos_obtenidos` (los tantos de cada partida), y se ha cambiado por esta puntuación.

### Interno (solo lo llama el servidor de partida, con secreto compartido servidor-a-servidor, nunca el cliente)
| Método | Ruta | Cabecera | Body |
|---|---|---|---|
| GET | `/interno/salas/:id` | `X-Internal-Secret: <INTERNAL_API_SECRET>` | — |
| POST | `/interno/salas/:id/iniciar` | `X-Internal-Secret: <INTERNAL_API_SECRET>` | — |
| POST | `/interno/partidas` | `X-Internal-Secret: <INTERNAL_API_SECRET>` | `{ sala_id, jugadores: [{ usuario_id, posicion, equipo }], resultado: { equipo_ganador, puntos_por_equipo, causa, ... }, fecha_inicio, fecha_fin }` |

En `POST /interno/partidas`, `resultado` es lo que devuelve `calcular_resultado` del motor (§7) más `causa`, y `equipo` es `posicion % 2`. En una transacción que bloquea la sala (`SELECT ... FOR UPDATE`), el backend rellena `partidas` (`fecha_inicio`, `fecha_fin`, `causa` y el `resultado` entero en `resultado_json`) y `partida_jugadores` (`posicion`, `equipo`, `gano` = el equipo del jugador es `equipo_ganador`, `puntos_obtenidos` = `resultado.puntos_por_equipo[equipo]`), y pasa la sala a `finalizada`. Responde `201 { id }` (id de la partida creada), `400` si el body está mal formado o algún jugador no tiene cuenta, `404` si la sala no existe o `409 { error: "la partida de esta sala ya está registrada" }`.

Validación del body (`400 { error }` antes de tocar la base de datos):
- `sala_id`: UUID.
- `jugadores`: array no vacío, sin `usuario_id` ni posiciones repetidos (`"un jugador aparece más de una vez"` / `"dos jugadores en la misma posicion"`). Cada `usuario_id` es un UUID, `posicion` un entero de 0 a 3 y `equipo` un entero, 0 o 1.
- `resultado`: objeto con `equipo_ganador` 0 o 1. `puntos_por_equipo`, si viene, son 2 enteros ≥ 0. `causa`, si viene, es `completa`, `renuncio` o `abandono`; si no viene, `completa`. `abandonaron`, si viene, es un array de ids de usuario: esos jugadores abandonaron la partida en curso (PBI-17) y siempre cuentan como derrota y sin puntos, gane lo que gane su equipo. `contra_maquina`, si viene y es `true`, excluye la partida del ranking (PBI-20). Ningún texto de `resultado`, ni ninguna clave, puede llevar el carácter nulo (`\u0000`) ni UTF-16 mal formado, porque `resultado_json` es JSONB y PostgreSQL no los admite.
- `fecha_inicio` y `fecha_fin`: opcionales, en ISO 8601 con fecha, hora y zona horaria (`Z` o `±hh:mm`), p. ej. `2026-11-18T10:24:13Z`, y con el año, ya pasado a UTC, entre 1 y 9999; se guardan en UTC. Si vienen las dos, `fecha_inicio` no puede ser posterior a `fecha_fin`. Sin `fecha_fin` se usa la hora del backend al registrar (`now()`), y sin `fecha_inicio`, la misma que `fecha_fin`.

Además, si algún `usuario_id` tiene forma de UUID pero no corresponde a ninguna cuenta, el backend responde `400 { error: "algún jugador no existe" }`. Este 400 no sale de la validación del body, sino de la clave foránea de `partida_jugadores` (código `23503` de PostgreSQL), ya dentro de la transacción, que se deshace entera (`ROLLBACK`). Como es un 4xx, el servidor de partida no lo reintenta (ver "Registro desde el servidor de partida").

**Causa.** `causa` dice por qué terminó la partida: `completa` (se jugó hasta el final), `abandono` (uno de dos jugadores abandonó, PBI-17) o `renuncio` (renuncio admitido en el chat, PBI-08). La lista válida es la constante `CAUSAS` de `internoService.js`, no un CHECK de la base de datos: cuando se implemente la derrota por desconexión (HU-013), añadir `desconexion` será tocar esa constante, sin migración.

**Idempotencia.** Una sala aloja una sola partida: si ya hay una fila en `partidas` con ese `sala_id`, el backend responde `409` sin escribir nada. Así un reintento del servidor de partida no duplica el resultado. Se comprueba dentro de la transacción; si aun así llegan a la vez dos registros de la misma sala, el índice único `partidas(sala_id)` hace fallar al segundo (código `23505` de PostgreSQL), y se responde el mismo `409`.

**Registro desde el servidor de partida.** Al terminar una partida, `RoomManager` añade `causa` al resultado del motor antes de mandar `partida_terminada`, así el cliente y el backend ven lo mismo. Tras avisar a los jugadores, registra `{ sala_id, jugadores, resultado, fecha_inicio, fecha_fin }`, con las fechas en ISO 8601 UTC: `fecha_inicio` es cuando empezó la partida (al conectarse todos) y `fecha_fin`, cuando terminó. Si el backend no contesta (código 0) o devuelve un 5xx, lo reintenta, hasta 3 intentos (`INTENTOS_REGISTRO`) con 2 s entre uno y otro. Un `409` quiere decir que ya estaba registrada y se da por bueno. Cualquier otro 4xx es un body que el backend no acepta: se escribe en el log (`push_error`) y no se reintenta, porque volvería a fallar igual. Si se agotan los intentos, también queda en el log con el código, y esa partida no llega al historial.

`GET /interno/salas/:id` es como el servidor de partida se entera de una sala: lo llama la primera vez que un jugador envía `unirse_partida` para esa sala (§6). Responde `200 { id, juego, estado, capacidad, creador_id, participantes: [{ usuario_id, posicion, equipo, nombre_visible }] }` o `404` si la sala no existe (`nombre_visible` es para que la mesa rotule a cada jugador). El servidor de partida la vuelve a pedir cada vez que la sala de espera puede haber cambiado (alguien nuevo, alguien que se va, `actualizar_sala`, `empezar_partida`).

`POST /interno/salas/:id/iniciar` lo llama el servidor de partida cuando el creador empieza la partida (PBI-09): la sala pasa de `esperando` a `en_curso`, y desde entonces ya no se puede expulsar, unirse ni abandonar. Responde `204` (también si ya estaba `en_curso`), `404` si la sala no existe o `409` si ya está `finalizada`. Si falla, el servidor de partida lo registra en su log y la partida sigue. La comunicación siempre va del servidor de partida al backend; el backend nunca llama al servidor de partida.

El backend rechaza con `401` cualquier petición a `/interno/*` cuya cabecera `X-Internal-Secret` no coincida con la variable de entorno `INTERNAL_API_SECRET` (definida en `backend/.env.example` y en `docker-compose.yml`). El servidor de partida debe leer el mismo valor de su propia configuración — no es JWT de usuario, es un secreto fijo compartido entre los dos procesos.

---

## 6. Protocolo en tiempo real (cliente ↔ servidor de partida)

Mensajes sobre ENet (UDP) con formato `{ tipo, payload }` (`payload` siempre es un diccionario, aunque esté vacío). Todos viajan por el autoload `CanalRed` (`game/shared/canal_red.gd`), que existe con la misma ruta en cliente y servidor: `CanalRed.enviar(peer_id, mensaje)` para enviar y la señal `CanalRed.mensaje_recibido(peer_id, mensaje)` para recibir. Los nombres de los mensajes están en `MensajesRed` (`game/shared/mensajes_red.gd`). El cliente envía siempre al peer `1` (el servidor) y debe ignorar lo que venga de cualquier otro peer.

**Canales de ENet (PBI-08).** Por dentro, `CanalRed` tiene dos RPC fiables, uno por canal de ENet, que acaban en la misma señal `mensaje_recibido`. El chat (`chat_enviar`, `chat_mensaje` y `chat_historial`, la lista `MensajesRed.TIPOS_CHAT`) va por el canal 1 (`CanalRed.CANAL_CHAT`), y todo lo demás por el canal 0; `CanalRed.canal_de(mensaje)` dice cuál le toca a cada mensaje, y quien envía o recibe no tiene que saberlo. El motivo: los mensajes fiables de un mismo canal se entregan en orden, así que si el chat fuera por el de las jugadas, un mensaje largo podría retrasar un `estado_partida`. Las denuncias del chat (`denunciar_chat`, `admitir_denuncia`, `no_admitir_denuncia` y `denuncia_chat`) van por el canal 0, con las jugadas: pausan y reanudan la partida, y así llegan en orden con el `estado_partida` o el `partida_terminada` que las sigue. `ENetMultiplayerPeer` se crea con el número de canales por defecto (`0`, el máximo que admite ENet), así que ni `main_server.gd` ni `cliente_red.gd` tienen que configurar nada para el canal del chat.

**Cliente → Servidor**

| Mensaje | Payload | Cuándo |
|---|---|---|
| `unirse_partida` | `{ usuario_id, token, sala_id }` | Al conectar por ENet |
| `jugar_carta` | `{ carta_id }` | Turno del jugador |
| `cantar` | `{ palo }` (`oros`, `copas`, `espadas` o `bastos`) | Guiñote/Tute: cuando la pareja del jugador acaba de ganar la baza (ver §8) |
| `cantar_tute` | `{ figura }` (`reyes` o `sotas` en Guiñote) | Guiñote/Tute: con las 4 figuras en la mano, en el mismo momento en que se puede cantar |
| `cambiar_siete` | — | Guiñote: cambiar el 7 de triunfo por la pinta cuando la pareja del jugador ganó la última baza, o para decidir tras la 4ª baza (ver §8) |
| `no_cambiar_siete` | — | Guiñote: solo tras la 4ª baza, cuando el servidor espera esa decisión (`esperando_cambio_siete` en `estado_partida`) |
| `mus` / `no_mus` | — | Fase de decisión en Mus |
| `descartar` | `{ cartas }` (de 1 a 4 `carta_id` de la mano, en cualquier orden) | Mus: tras pedir mus todos, cada uno en su turno (ver §9) |
| `pasar` | — | Mus: en un lance, mientras nadie ha envidado |
| `envidar` | `{ cantidad }` (piedras, de 2 a 10) | Mus: envidar o, ante un envite rival, subirlo en `cantidad` |
| `ordago` | — | Mus: envidar el juego entero, o subir a órdago un envite rival |
| `quiero` / `no_quiero` | — | Mus: contestar a un envite u órdago rival |
| `chat_enviar` | `{ mensaje }` | PBI-08: estando en una sala, antes, durante y después de la partida (ver "Chat de la partida") |
| `empezar_partida` | — | PBI-09: solo el creador, en la sala de espera, con todos los asientos ocupados y conectados |
| `actualizar_sala` | — | PBI-09: en la sala de espera, para que el servidor relea la sala del backend (el creador lo envía tras expulsar a alguien por REST) |
| `abandonar_partida` | — | PBI-17: con la partida en curso. Quien la envía pierde. A 2 jugadores gana el rival (`causa: abandono`); a 4, su asiento lo juega una máquina normal y la partida sigue. Cerrar el programa no es abandonar: el servidor lo trata como ausente (PBI-14) |
| `denunciar_chat` | `{ mensaje_id }` | PBI-08: un rival de quien escribió el mensaje, con la partida en juego (ver "Denuncias del chat") |
| `admitir_denuncia` / `no_admitir_denuncia` | — | PBI-08: cualquiera de la parte denunciada, con una denuncia pendiente |

**Servidor → Cliente**

| Mensaje | Payload | Cuándo |
|---|---|---|
| `sala_actualizada` | `{ creador_id, capacidad, jugadores: [{ usuario_id, nombre, posicion, conectado }] }` | PBI-09: antes de empezar, a todos los que esperan, cada vez que cambia la sala (alguien se sienta, se va o es expulsado) |
| `partida_iniciada` | `{ config: { sala_id, juego, tu_posicion, jugadores: [{ usuario_id, posicion, equipo, nombre }] } }` | Cuando el creador envía `empezar_partida`, o al reconectarse uno a una partida ya empezada |
| `estado_partida` | snapshot filtrado (`vista_para_jugador`, §7) + `jugadas_validas` de ese jugador + `ultima_jugada` + `tiempos_para_decidir` | Tras cada acción válida |
| `partida_terminada` | `{ resultado }` — lo que da `calcular_resultado` (§7) más `causa` (`completa` o `renuncio`, §5 Interno) | Al finalizar |
| `chat_mensaje` | `{ id, usuario_id, posicion, equipo, nombre, mensaje, durante_partida }` | PBI-08: a todos los de la sala (también a quien lo escribió) al recibir un `chat_enviar` válido |
| `chat_historial` | `{ mensajes: [chat_mensaje…] }` | PBI-08: a quien se une o se reconecta a la sala |
| `jugador_abandono` | `{ posicion, nombre, sustituido }` | PBI-17: a los que siguen en la partida, cuando alguien la abandona; `sustituido` es `true` si su asiento pasa a una máquina |
| `denuncia_chat` | `{ estado, mensaje_id, mensaje, denunciante, denunciado, equipo_denunciado, segundos, respondido_por }` | PBI-08: a todos los de la sala, cuando una denuncia empieza (`pendiente`) y cuando se resuelve (`admitida`, `no_admitida` o `caducada`) |
| `error` | `{ mensaje }` | Jugada inválida, turno equivocado, etc. El mensaje explica el motivo cuando el motor lo sabe ("Tienes que asistir: echa una carta de oros.") |

**Validación de `unirse_partida`:** el servidor de partida verifica el JWT él mismo, con el mismo `JWT_SECRET` que el backend (sin preguntar al backend en cada conexión). El token lo firma el backend en el login con el `id` del usuario en su payload; si ese `id` no coincide con `usuario_id`, o el token es inválido o ha caducado, responde `error` y cierra la conexión. Después consulta la sala con `GET /interno/salas/:id` (§5) —solo la primera vez; luego la mantiene en memoria— y comprueba que el usuario es participante y que la sala no está `finalizada`. Si el usuario no figura, relee la sala antes de rechazarlo (pudo unirse por REST después).

**Sala de espera y moderación (PBI-09):** la partida ya no empieza sola. Mientras no ha empezado, el servidor manda `sala_actualizada` a todos los conectados cada vez que la sala cambia, y cada vez que la relee del backend sustituye su lista de participantes por la del backend: quien estuviera conectado y ya no figure en su asiento (expulsado) recibe `error { mensaje: "El creador de la sala te ha expulsado" }` y se le cierra la conexión. Al desconectarse alguien en espera también se relee (puede haber abandonado la sala). El creador (`creador_id` de `GET /interno/salas/:id`) envía `empezar_partida`; el servidor relee la sala, comprueba que están todos sentados y conectados, envía `partida_iniciada` a todos y llama a `POST /interno/salas/:id/iniciar`. Si no es el creador, falta alguien o ya había empezado, responde `error` sin cerrar la conexión.

**Jugadas válidas:** cada `estado_partida` incluye `jugadas_validas`, la lista de lo que ese jugador puede enviar en ese momento, con el mismo formato con que se envía (`{ tipo, ...payload }`). El cliente la usa para saber qué cartas o botones activar, sin conocer las reglas. Puede quedarse desfasada si otro jugador actúa a la vez; en ese caso el servidor responde `error` y el siguiente `estado_partida` trae la lista buena.

**Última jugada (PBI-12):** cada `estado_partida` incluye `ultima_jugada`, lo que todos pueden saber de la última jugada aceptada: `{ numero, jugador_id, tipo, ...datos públicos }` (`carta_id`, `palo`, `figura` o `cantidad`), o `{}` si aún no ha jugado nadie. De un descarte del Mus solo va `num_cartas`, nunca qué cartas. `numero` cuenta las jugadas de la partida, para distinguir una jugada nueva de un estado repetido (p. ej. al reconectarse). El cliente lo usa para anunciar lo que dice cada jugador ("¡Las 40!", "Envido 2"), para dejar la baza completa a la vista antes de recogerla y para saber que el servidor ha aceptado su carta.

**Última baza (PBI-19):** en el Guiñote y el Tute (a 2 y a 4), cada `estado_partida` incluye `ultima_baza`: `{ ganador, cartas: [{ jugador_id, carta_id }] }`, con las cartas de la baza anterior en el orden en que se echaron y el asiento de quien la ganó, o `{}` si todavía no se ha cerrado ninguna baza de la mano (al empezar la partida y al empezar la vuelta, que se reparte de nuevo). Solo lleva cartas ya jugadas, que todos han visto en la mesa: nunca las de la mano de nadie. El Mus no tiene bazas: su equivalente es `ultima_mano` (§9, "Lo que se ve al terminar cada mano"), con las cartas de todos, que ya se enseñaron al terminar la mano, y los cobros. La mesa lo enseña con el botón "Última baza" ("Última mano" en el Mus), abajo a la derecha, desactivado mientras el campo viene vacío (`game/client/ui/mesa/panel_ultima_baza.gd`). *(Decisión pendiente de confirmar con el dueño de producto: en el Mus se enseña la última mano en vez de quitar el botón.)*

**Motivo del rechazo (PBI-12):** si el motor tiene un método `explicar_rechazo(estado, jugador_id, jugada)`, `RoomManager` manda su texto en el `error` en vez del genérico "Jugada no válida". Lo tienen el Guiñote, el Tute y el Mus.

**Pantalla de partida (PBI-12):** los tres juegos, a 2 y a 4 jugadores, se juegan en la misma mesa del cliente (`game/client/ui/mesa/`): mismas cartas, etiquetas, letreros y botones. La mesa solo pinta el `estado_partida` y deja hacer lo que viene en `jugadas_validas`.

**Tiempo límite para decidir (PBI-14):** cada `estado_partida` incluye `tiempos_para_decidir`, `[{ posicion, segundos, ausente }]` con lo que le queda a cada jugador del que depende que la partida avance (por defecto 45 s, variable `SEGUNDOS_POR_TURNO` del servidor; `0` lo desactiva). Cantar, cambiar el siete y anunciar capote no ponen cuenta atrás. Si a alguien se le acaba el tiempo, esté o no conectado, el servidor juega por él la jugada que elige el motor (`jugada_por_tiempo`: una carta permitida o no cambiar el siete en el Guiñote y el Tute; cortar mus, pasar o no querer en el Mus) y le avisa con un `error` "Se te ha acabado el tiempo: se ha jugado por ti.". **Modo ausente:** si se le acaba el tiempo 2 veces seguidas, se le da por ausente y el servidor juega por él a los 2 s en vez de a los 45, hasta que vuelva a jugar él (`ausente: true` en su entrada de `tiempos_para_decidir`). Así nadie se queda atascado porque otro se haya ido, y una partida con un ausente no se alarga.

**Chat de la partida (PBI-08).** Cada sala tiene su chat en el servidor de partida (`ChatSala`, `game/server/chat_sala.gd`):
- **Aislado por sala.** Un `chat_mensaje` solo llega a los peers de esa sala, y quién lo dice (`usuario_id`, `nombre`, `posicion`, `equipo`) lo pone el servidor a partir de la conexión, nunca del payload. El cliente lo pinta con la etiqueta del asiento ("J2 · Luis") y el color de su pareja, los mismos de su etiqueta en la mesa.
- **Mensajes válidos.** Un texto de 1 a 500 caracteres una vez limpio (los caracteres de control pasan a ser espacios y se quitan los de los extremos). Si no, `error`: `"El mensaje de chat tiene que ser un texto"`, `"No puedes enviar un mensaje vacío"` o `"El mensaje no puede pasar de 500 caracteres"`. No hay límite de frecuencia. `id` es un entero que crece desde 1 en cada sala, y `durante_partida` dice si se escribió con la partida en juego.
- **No toca la partida.** El servidor lo atiende al momento, sin pasar por el motor ni cambiar el estado ni los relojes, y viaja por su propio canal de ENet (ver "Canales de ENet").
- **Se conserva mientras dura la sala.** Al unirse o reconectarse, cada jugador recibe `chat_historial` con todos los mensajes. Cuando la partida termina, los jugadores siguen en la sala solo para chatear (una jugada responde `"La partida ha terminado"` y nadie más puede unirse); cuando se desconecta el último, la sala y su chat se borran. Por seguridad se guardan como mucho los 500 últimos mensajes, muy por encima de lo que se escribe en una partida.

**Denuncias del chat (PBI-08).** Revelar las cartas propias o hacer señas por el chat, faroles del Mus incluidos, es renuncio (§8). Lo denuncia la parte perjudicada y lo admite, o no, la parte denunciada:
- **Quién denuncia qué.** Un rival de quien escribió el mensaje (en el Mus a 2, el otro jugador) envía `denunciar_chat { mensaje_id }`. Solo vale para mensajes escritos durante la partida, con la partida en juego, sin otra denuncia pendiente, y una sola vez por mensaje. Si no, `error`: `"Solo se pueden denunciar mensajes mientras se juega la partida"`, `"Ya hay una denuncia pendiente: espera a que se resuelva"`, `"Ese mensaje no existe"`, `"Ese mensaje se escribió antes de empezar la partida"`, `"Solo pueden denunciar un mensaje los rivales de quien lo escribió"` o `"Ese mensaje ya se ha denunciado"`. Un rechazo no pausa nada.
- **Pausa.** Admitida la denuncia, todos reciben `denuncia_chat` con `estado: "pendiente"` y `segundos: 60`. Mientras dura, nadie juega (`error` `"La partida está en pausa: hay una denuncia de chat pendiente"`) y los relojes para decidir de PBI-14 no corren: al reanudar, a cada uno le queda lo mismo que cuando empezó la pausa. El chat sigue funcionando. Quien se reconecta en pausa recibe la denuncia con los segundos que quedan.
- **Respuesta.** Cualquiera de la parte denunciada (el autor o su compañero) envía `admitir_denuncia` o `no_admitir_denuncia`; vale la primera respuesta. Nadie más puede responder (`"Solo puede responder la parte denunciada"`; sin denuncia, `"No hay ninguna denuncia pendiente"`).
  - **Admitida:** todos reciben `denuncia_chat` `admitida` y después `partida_terminada`, con `resultado.causa = "renuncio"`, `equipo_ganador` = la parte perjudicada y el marcador que llevaba cada equipo en ese momento (`MotorDeJuego.resultado_anticipado`, §7). Se registra en el backend como cualquier otra partida (§5 Interno).
  - **No admitida** (o sin respuesta en 60 s, `caducada`): todos reciben `denuncia_chat` y un `estado_partida` nuevo, y se sigue jugando donde estaba. El mismo mensaje ya no se puede volver a denunciar.
- **Decisión propia.** El backlog solo dice que, si pasa el minuto sin admitirla, se reanuda; `no_admitir_denuncia` permite contestar que no antes y no tener a todos esperando.

**De dónde sale este contrato.** Se han unido los criterios de PBI-08 en Jira con las historias HU-035 y HU-036 del backlog del TFG:

| Fuente | Qué pide | Cómo queda |
|---|---|---|
| Jira CA1 | Canal aislado por sala | El servidor solo reenvía a los peers de esa sala |
| Jira CA2 | RPC sobre ENet, entrega inmediata sin bloquear la lógica de cartas | Canal de ENet propio para el chat; el servidor lo atiende sin tocar el motor |
| Jira CA3 | Historial desplazable y `LineEdit` con Enter o botón | Caja de chat de la mesa (`game/client/ui/mesa/chat_mesa.gd`) |
| Jira CA4 | Nombre del remitente y su color en la mesa | "J2 · Luis" con el color de su pareja, el de su etiqueta |
| HU-035 CA-129/130/131 | Hasta 500 caracteres, sin límite de frecuencia; los mensajes siguen tras reconectar; se borran cuando todos han vuelto al lobby | Validación en el servidor, `chat_historial`, sala conservada solo para el chat hasta que se va el último |
| HU-035 T-087 | Política de no revelar cartas ni hacer señas | Aviso fijo en la caja de chat |
| HU-036 CA-132..135 | Denunciar, pausa de hasta un minuto, victoria si se admite, sin repetir denuncias | `denunciar_chat`, `admitir_denuncia`, `no_admitir_denuncia`, `denuncia_chat`; `causa: "renuncio"` en el historial (PBI-06) |

**Errores y expulsión:** el servidor responde `error { mensaje }` a cualquier mensaje que no pueda atender, con un texto pensado para mostrarse al jugador. Si el problema impide seguir (token no válido, sala inexistente o terminada, usuario que no es de la sala, juego no disponible), además cierra la conexión un segundo después, para que el cliente llegue a recibir el `error`.

**Desconexión y reconexión:** si un jugador se desconecta, su asiento queda libre pero la partida sigue en memoria. Si vuelve a enviar `unirse_partida` para la misma sala (desde la misma o desde otra conexión), recupera su asiento y recibe `partida_iniciada` y `estado_partida` para ponerse al día. Si el mismo usuario se une desde una segunda conexión mientras la primera sigue abierta, se expulsa la primera. *Pendiente de decidir:* qué pasa si un jugador no vuelve (hoy la partida espera indefinidamente) y cuánto tiempo se espera a que alguien envíe `unirse_partida` tras conectarse.

**Identificador de carta (`carta_id`):** `"<palo>_<valor>"` en minúsculas, con palo `oros|copas|espadas|bastos` y valor `1`–`7`, `10` (sota), `11` (caballo) o `12` (rey). Ejemplos: `"oros_1"`, `"espadas_12"`. Lo genera y valida `Carta` (`game/shared/carta.gd`); un id que no corresponde a ninguna carta se rechaza con `error`.

**Regla importante:** el servidor nunca envía a un cliente las cartas en mano de otro jugador. El snapshot se filtra por destinatario antes de enviarse (ver `vista_para_jugador` en §7).

---

## 7. Interfaz común del motor de reglas

Contrato que debe implementar cada módulo de juego (`guinote/`, `mus/`, `tute/`) dentro de `game/server/game_engine/`. Es el punto más importante de todo el documento: si esto queda mal diseñado pensando solo en Guiñote, Mus y Tute cuestan mucho más de lo necesario.

Implementado en `game/server/game_engine/motor_de_juego.gd` (clase abstracta), junto con `estado_partida.gd` y `resultado_jugada.gd`:

```gdscript
@abstract class_name MotorDeJuego

func _init(p_rng: RandomNumberGenerator = null)  # null = semilla aleatoria; los tests pasan una fija

@abstract func jugadores_admitidos() -> Array[int]  # p. ej. [4], o [2, 4] en Mus

func iniciar(num_jugadores: int) -> EstadoPartida
    # comprueba num_jugadores y llama a _iniciar(): repartir, decidir quién empieza, etc.

@abstract func jugadas_validas(estado: EstadoPartida, jugador_id: int) -> Array[Dictionary]
    # lo que este jugador puede hacer ahora mismo ([] si nada)

func aplicar_jugada(estado: EstadoPartida, jugador_id: int, jugada: Dictionary) -> ResultadoJugada
    # valida y aplica sobre una copia; si no es válida devuelve ok = false con el motivo

@abstract func ha_terminado(estado: EstadoPartida) -> bool

@abstract func calcular_resultado(estado: EstadoPartida) -> Dictionary
    # { equipo_ganador: int, puntos_por_equipo: Array[int] } + lo que cada juego quiera añadir; sirve también a mitad de partida

func resultado_anticipado(estado: EstadoPartida, equipo_ganador: int) -> Dictionary
    # PBI-08: calcular_resultado con el ganador que se decide fuera del motor (renuncio admitido en el chat)

@abstract func vista_para_jugador(estado: EstadoPartida, jugador_id: int) -> Dictionary
    # oculta las cartas de los demás antes de enviar al cliente
```

Cada juego hereda de `MotorDeJuego` e implementa además `_iniciar(num_jugadores)` y `_ejecutar_jugada(estado, jugador_id, jugada)`, y define su propio estado heredando de `EstadoPartida` (p. ej. `EstadoGuinote`).

**Decisiones del contrato:**
- **`jugador_id` es la posición en la mesa** (`0` … `num_jugadores - 1`), la misma que `sala_participantes.posicion`. El motor no sabe nada de usuarios ni de conexiones: `RoomManager` traduce `usuario_id` ↔ posición ↔ peer de ENet.
- **Equipos por posición:** `MotorDeJuego.equipo_de(jugador_id)` = `jugador_id % 2`, así que en las mesas de 4 las parejas son 0-2 contra 1-3 (§8, §10), y en Mus a 2 cada jugador es su propio equipo. En Mus, el sorteo de parejas (§9) lo resuelve quien asigna los asientos, no el motor.
- **Formato de una jugada:** `{ tipo, ...payload }` con los nombres de los mensajes de §6. Por ejemplo, `{ tipo: "jugar_carta", carta_id: "oros_1" }` o `{ tipo: "cantar", palo: "copas" }`. `RoomManager` convierte el mensaje de red a este formato.
- **La validación la hace la clase base, no cada juego:** `aplicar_jugada` rechaza la jugada si la partida ha terminado o si no está exactamente en `jugadas_validas(...)` (un campo de más o de menos también la invalida), así ningún juego puede olvidarse de validar. Un juego con jugadas imposibles de enumerar puede sobrescribir `_validar()`.
- **No hay turno genérico:** hay jugadas fuera de turno (cantes en Guiñote, decisiones de Mus), así que cada juego expresa el turno a través de `jugadas_validas`.
- **Errores sin excepciones:** GDScript no las tiene. Una jugada inválida devuelve `ResultadoJugada` con `ok = false` y un `error` legible, que el servidor reenvía tal cual en el mensaje `error` de §6. El `estado` recibido nunca se modifica: el motor trabaja sobre `estado.duplicar()`.
- **Aleatoriedad inyectada:** el reparto usa el `RandomNumberGenerator` del motor, así una partida con la misma semilla es reproducible en los tests.

`RoomManager` (en `game/server/room_manager.gd`) no conoce las reglas de ningún juego concreto — solo sabe hablar contra esta interfaz. Añadir un juego nuevo no debería tocar ni una línea de `room_manager.gd`.

---

## 8. Reglas funcionales — Guiñote (PBI-03, prioridad alta)

**⚠️ Corrección de reglas (23/09/2026):** esta sección se reescribe por completo. La fuente usada originalmente para redactarla tenía mal el reparto y la primera mitad de la partida, y se ha sustituido por el "Reglamento Oficial del Torneo de Guiñote Cuatro Vs Cuatro" (Alberto Planas Torrea). Si alguna IA o miembro del equipo ya tenía código escrito contra la versión anterior de esta sección — en particular cualquier cosa que asuma que se reparten 10 cartas de golpe y que no hay fase de robo — **hay que revisarlo**, porque el reparto real y la primera mitad de la partida funcionan de otra forma.

**Jugadores y disposición.** 4 jugadores en 2 parejas, sentados en cruz y enfrentados entre sí (0-2 vs 1-3).

**Baraja, orden y valor de las cartas.** Española de 40 cartas (sin comodines). De mayor a menor: **As, Tres, Rey, Sota, Caballo**, Siete, Seis, Cinco, Cuatro, Dos. Las cartas del palo de triunfo ganan siempre a cualquier carta de otro palo, sea cual sea su rango.

| Carta | Valor |
|---|---|
| As | 11 |
| Tres | 10 |
| Rey | 4 |
| Sota | 3 |
| Caballo | 2 |
| Resto (7, 6, 5, 4, 2) | 0 |

As y Tres se llaman conjuntamente "guiñotes"; Rey, Caballo y Sota son las "figuras" (Rey+Sota en concreto son además las cartas de cante, ver más abajo).

⚠️ **Aviso al implementar (sin cambios):** en Guiñote la **Sota vale más que el Caballo** (en orden y en puntos) — al revés que en el Tute (§10). Si el motor de reglas comparte alguna tabla de valores entre los dos juegos, hay que parametrizarla por juego.

**Reparto y corte.** Para la primera partida del encuentro se sortea quién reparte, de forma equitativa. El dador baraja sin dejar ver las cartas y ofrece la baraja a cortar al jugador de su izquierda. Reparte **6 cartas a cada jugador, en dos tandas de 3**, empezando por el jugador a su derecha y en sentido antihorario. La siguiente carta se coloca boca arriba y en cruz bajo el resto del mazo (que queda en el centro): esa carta marca el **palo de triunfo** de la partida. Antes de la primera baza, las parejas acuerdan quién de cada una recoge las bazas ganadas por su pareja. En partidas siguientes del mismo encuentro (nuevas idas o una vuelta), reparte quien ganó la última baza de la fase anterior con la carta de más fuerza; cualquier jugador de la pareja que no reparte puede barajar antes que el dador.

**Turno y fase de robo (bazas 1 a 4 — "bazas con robada").** La fase de idas tiene **10 bazas en total**: las 4 primeras son "con robada" y las 6 últimas son "de arrastre" (ver más abajo). Empieza el jugador a la derecha del dador; el turno avanza en sentido antihorario en todas las bazas. En estas 4 primeras bazas **cada jugador puede jugar cualquier carta de su mano libremente**, sin obligación de asistir al palo de salida. Gana la baza el triunfo más alto jugado; si nadie jugó triunfo, gana la carta más alta **del palo de salida** (las cartas de los otros dos palos no cuentan para ganar la baza aunque tengan más rango, porque solo compite entre sí el palo que abrió esa baza en concreto). Quien gana la baza se la lleva boca abajo.

Después de cada una de estas 4 bazas, todos los jugadores roban una carta del mazo para volver a tener 6 en la mano: primero roba quien jugó la carta ganadora de la baza, y después los demás por turno, en sentido antihorario. Una vez jugada una carta no se puede cambiar; cada jugador debe incorporar su carta robada a la mano antes de que le vuelva a tocar jugar. La carta que marcaba la pinta se roba en último lugar, por quien le corresponda por turno de robo.

**Fase de arrastre (bazas 5 a 10).** Cuando se agota el mazo, cambian las obligaciones: quien abre la baza juega libremente, pero cada uno de los siguientes debe, en este orden:
1. **Asistir** al palo de salida si lo tiene, y si puede, **montar** (superar la carta más alta jugada de ese palo).
2. Si no tiene el palo de salida, **fallar** (jugar triunfo) solo si tiene triunfo y ese triunfo puede superar cualquier triunfo ya jugado en la baza por un rival.
3. Si tiene el palo de salida pero ya hay un triunfo jugado en la baza, la obligación de montar desaparece (puede asistir con cualquier carta de ese palo).
4. En cualquier otro caso, juega libremente.

Una vez jugada una carta no se puede cambiar, salvo renuncio reconocido y que la pareja contraria permita rectificar (ver "Penalizaciones" más abajo).

**Cantes (acuses).** Un jugador que tenga en la mano la Sota y el Rey del mismo palo puede cantarlos ("veinte en [palo]", o "las cuarenta" si es el palo de triunfo), pero **solo si su pareja acaba de ganar la última baza jugada**. Se puede cantar antes, durante o después de robar, e incluso tras haber salido con la primera carta de la baza siguiente — pero nunca después de que un rival haya jugado ya una carta en esa baza. Si se canta antes de robar la última carta de la fase de robo hay que enseñar las dos cartas juntas; si se canta más tarde, enseñarlas es opcional (salvo en vueltas, donde es obligatorio). Vale **40 puntos** en triunfo, **20 puntos** en cualquier otro palo; una misma pareja puede cantar varias veces a lo largo de la partida (un cante por miembro y por baza ganada). Para llevar la cuenta se puede dejar boca arriba, como recordatorio, una carta cualquiera de la pila de bazas ganadas (preferiblemente una "blanca" que no sea de triunfo) — este recordatorio no se usa para las cuarenta.

**Cambiar el siete de triunfo.** Si un jugador tiene en la mano el 7 del palo de triunfo, puede cambiarlo por la carta que marca la pinta, pero **solo si su pareja ganó la última baza jugada**. Puede hacerse antes, durante o después de robar, pero nunca después de que se haya jugado ya otra baza más adelante. Si no se cambia dentro de las 3 primeras robadas del jugador y, por el orden de robo, la pinta le tocaría robar al compañero en vez de a él, se pierde el derecho a cambiarla. En cualquier caso, en cuanto un jugador ha robado su 4ª carta de la fase de robo, ya no puede hacer el cambio.

**Fin de la fase de idas y tanteo.** Se juegan siempre las 10 bazas completas (las 40 cartas se reparten enteras, aunque una pareja ya haya superado los 100 tantos antes de terminar). Puntúan: el valor de las cartas de las bazas ganadas + los cantes + **10 puntos extra** para quien gane la última baza de las idas ("las diez últimas"). Los puntos de cartas de las idas (sin contar cantes) deben sumar siempre 130 entre las dos parejas; si no cuadra y ambas parejas están de acuerdo en que debería, se repite el reparto.

**Formas de ganar la partida:**
1. **Cantar Tute** — reunir en la mano **las 4 sotas** o **los 4 reyes**: gana la partida al instante, sin importar el tanteo. *(En Guiñote el Tute es de sotas o reyes; en el Tute, §10, es de caballos o reyes — no reutilizar la misma constante entre los dos motores de reglas.)*
2. **Superar los 100 tantos.** Si al terminar las idas solo una pareja supera los 100, esa pareja gana la partida. Si **ambas** superan los 100, gana la pareja que hizo la última baza de las idas, **siempre que esa pareja haya sumado al menos 30 tantos solo por valor de cartas (sin contar cantes)**, en caso de que una pareja no alcance los 30 tantos sin cantes dicha pareja pierde directamente la partida. 
3. **Vueltas.** Si nadie supera los 100 en las idas, se juega una vuelta: es la **misma partida** que continúa (no una partida nueva ni un tanteo a cero) — se reparte de nuevo, pero el tanteo de las idas se lleva de memoria y se le suma el de la vuelta. La vuelta sigue la misma estructura de bazas con robada + arrastre que las idas, aunque el número de bazas puede variar según cuántos tantos queden por resolver. La vuelta termina en cuanto una pareja, llevando bien la cuenta, supera los 100 tantos acumulados **y además gana la última baza jugada**.

*(Nota de terminología, informativa: el reglamento agrupa los tantos en "malas" (los primeros 50) y "buenas" (el resto), y se suele hablar de "ganar de buenas" al superar los 50 en la segunda mitad. No afecta a la lógica de `calcular_resultado` descrita arriba, pero puede aparecer en el marcador o los mensajes de la interfaz si el equipo quiere ser fiel a la jerga real del juego.)*

**Fin de partido (encuentro).** El reglamento oficial encadena varias partidas dentro de un mismo encuentro hasta que una pareja gane el número de partidas acordado. **Decisión de equipo (reformulada tras esta corrección): el encuentro implementado consta de una única partida** — ganarla (por Tute o por tantos, con el desempate de arriba) termina el encuentro completo en la aplicación. *(Esto sustituye a la redacción anterior de este documento, "se juega a una sola mano": ese término no corresponde a ningún concepto real del reglamento — la unidad correcta es la partida, no la "mano".)*

**Penalizaciones (renuncio).** Se considera renuncio, entre otros casos: no asistir, montar o fallar en la fase de arrastre pudiendo hacerlo, en ese orden de obligación; cantar o cambiar el siete sin cumplir las condiciones de arriba; jugar fuera de turno; enseñar cartas propias o mirar las ajenas; o cualquier señal (verbal o gestual) entre compañeros más allá de lo que ya es visible en la mesa. *(El reglamento dedica un apartado extenso a catalogar expresiones verbales prohibidas entre compañeros en partida presencial — online se resuelve con el chat de la partida (PBI-08, §6): el chat es común a toda la mesa, no hay canal privado entre compañeros, y revelar cartas o hacer señas por él es renuncio que la pareja rival puede denunciar; si la pareja denunciada lo admite, pierde la partida.)* Un renuncio hace normalmente perder la partida a quien lo comete; si se usó para evitar una derrota segura, se pierde el encuentro completo. La pareja perjudicada puede optar en su lugar por repetir la fase en la que ocurrió el renuncio.

**Notas de implementación (`game/server/game_engine/guinote/`).** Cómo se traduce lo anterior al motor:
- **Asientos y sentido de juego:** los asientos se numeran en el orden en que se juega (antihorario). "A la derecha" de `p` es `(p + 1) % 4` y "a la izquierda", `(p + 3) % 4`; las parejas quedan 0-2 contra 1-3, como en §7.
- **Reparto:** el dador se sortea con el generador aleatorio del motor. No hay corte: con la baraja mezclada al azar no cambia nada.
- **Robo automático:** al cerrarse cada una de las 4 primeras bazas, el servidor reparte la carta de cada jugador en el orden de robo (el ganador primero); nadie tiene que pedirla. La pinta la roba el último al que le toque en la 4ª baza.
- **Arrastre, cómo se interpretan las obligaciones:** el texto de arriba deja dos puntos abiertos, y el motor los resuelve así (⚠️ pendiente de que el equipo lo confirme; si se decide otra cosa, solo cambia `cartas_permitidas_en_arrastre`):
  - La regla 3 ("si ya hay un triunfo jugado, desaparece la obligación de montar") solo se aplica cuando el palo de salida **no** es triunfo, es decir, cuando alguien ha fallado. Si sale triunfo, hay que montar en triunfo como en cualquier otro palo; si no, al haber siempre un triunfo en la mesa (el de salida), nunca habría que montar en triunfo.
  - No hay excepción por ir ganando el compañero. Hay que montar aunque la carta más alta sea suya, y para fallar solo cuentan los triunfos de los **rivales**: si solo ha fallado el compañero, hay que fallar igualmente, con cualquier triunfo.
- **Cantes:** se pueden hacer fuera de turno y no cambian el turno. El momento para cantar va desde que la pareja gana la baza hasta que un rival juega carta en la siguiente, así que quien sale puede cantar antes o después de echar su carta. Cantar ya revela que se tienen la Sota y el Rey, así que "enseñar las cartas" no requiere nada más. Dos puntos que el texto no dice y el motor decide (⚠️ pendiente de confirmar): un palo ya cantado no se puede volver a cantar en la misma partida, y el **Tute** se canta en el mismo momento que los cantes (tras ganar baza su pareja), no en cualquier momento.
- **Cambio del siete:** como el robo es automático, el momento "antes de robar" se resuelve así:
  - Tras las bazas 1 a 3, quien tenga el 7 de triunfo en la pareja que ganó la baza puede enviar `cambiar_siete` cuando quiera, aunque no sea su turno, hasta que se cierre la baza siguiente. La partida no se para.
  - Tras la 4ª baza, en el último robo, la pinta se la lleva un rival del ganador. Si alguien de la pareja ganadora tiene el 7 de triunfo, el robo **espera** a que decida (`cambiar_siete` o `no_cambiar_siete`); mientras tanto no se juega carta, aunque sí se puede cantar. `estado_partida` indica quién tiene que decidir en `esperando_cambio_siete` (o `-1`).
  - Con esto no hace falta la regla de "si la pinta le tocaría al compañero se pierde el derecho": en el último robo la pinta siempre va a un rival del ganador, y solo la pareja ganadora puede cambiar.
- **Tanteo y fin (⚠️ interpretaciones pendientes de confirmar):**
  - "Superar los 100" es tener 101 o más.
  - El mínimo de 30 tantos solo de cartas (sin cantes ni diez últimas) se aplica al terminar las idas en los dos casos: si las dos parejas superan los 100 y también si solo una los supera. Una pareja por debajo de ese mínimo pierde, y gana la otra.
  - La vuelta la reparte quien jugó la carta que ganó la última baza de las idas. Los cantes de la vuelta son una mano nueva: se puede volver a cantar un palo cantado en las idas.
  - La vuelta termina en cuanto la pareja que acaba de ganar una baza, o que acaba de cantar tras ganarla, supera los 100 sumando idas y vuelta. En la vuelta no se aplica el mínimo de 30.
  - Siempre termina antes de su 10ª baza: entre idas y vuelta se reparten al menos 260 tantos, así que alguna pareja supera los 100, y eso solo puede pasar al ganar una baza o al cantar tras ganarla, que es justo cuando se comprueba.
- **Renuncio:** online no se puede cometer. El servidor solo acepta jugadas válidas y rechaza las demás con un `error`, así que las penalizaciones de renuncio no se implementan.
- **Estado:** el motor está completo (reparto, robo, arrastre, cantes, Tute, cambio del siete, tanteo y vuelta) y registrado en `MOTORES` de `main_server.gd` como `guinote`. `calcular_resultado` devuelve `{ equipo_ganador, puntos_por_equipo, motivo, manos }`: `motivo` es `tute`, `tantos` o `vuelta`, y `manos` desglosa las idas y, si la hubo, la vuelta en `cartas`, `cantes`, `diez_ultimas` y `total`.
- **Variante a 2 jugadores:** `jugadores_admitidos()` devuelve `[2, 4]`. Sin pareja: `equipo_de(jugador_id) = jugador_id % 2` ya da a cada jugador su propio equipo (0 y 1), así que cantes, cambio del siete y tanteo funcionan sin cambios de reglas, solo iterando sobre `num_jugadores` en vez de una constante fija. Confirmado con el equipo (⚠️ asunción, no un texto de reglamento aportado): mismo mecanismo de reparto y robo que a 4 (6 cartas por jugador, se repone 1 por jugador tras cada baza hasta agotar el mazo), lo que da `14` bazas con robo y `20` bazas por partida (a 4 son `4` y `10`, derivadas de la misma fórmula: `(40 - num_jugadores·6) / num_jugadores` y `40 / num_jugadores`); existe vuelta igual que a 4; se puede cantar Tute igual que a 4.

---

## 9. Reglas funcionales — Mus (PBI-04, prioridad media)

Basado en las reglas oficiales aportadas por el equipo, que describen expresamente la variante de **4 jugadores por parejas** como la de referencia; es la que cubre esta sección. La variante a 2 jugadores (ya contemplada en el criterio de aceptación de PBI-04) se deduce quitando la noción de pareja — cada jugador compara sus jugadas de forma individual, sin señas ni agregación de compañero — pero conviene confirmarlo con el equipo antes de implementarla si surge alguna duda de detalle.

**Objetivo.** Una partida son **3 juegos completos** (al mejor de 3); cada juego completo se gana alcanzando **8 amarrakos (40 piedras)** — o, como variante más corta, 6 amarrakos/30 piedras. 1 amarrako = 5 piedras.

**Baraja y valor comparativo.** Española de 40 cartas, sin triunfo ni distinción de palos. Orden de mayor a menor: **Rey = Tres**, Caballo, Sota, Siete, Seis, Cinco, Cuatro, **Dos = As**. Para la jugada de Juego/Punto, valor de cada carta: Rey, Tres, Caballo y Sota = 10 puntos cada una; el resto, su valor natural, excepto Dos y As que valen 1. *(El reglamento contempla también una variante donde solo los 4 Reyes y los 4 Ases cuentan como cartas "altas/bajas", y Tres/Doses conservan su valor natural — no es la variante por defecto; anotar aquí si el equipo prefiere activarla.)*

**Disposición.** Cada jugador saca una carta: las dos cartas más altas forman pareja contra las dos más bajas. Quien sacó la carta más alta es "mano" y se sienta con su compañero enfrente; a su derecha se sienta el rival que sacó la segunda carta más alta.

**Reparto.** El jugador a la izquierda del "mano" baraja y da a cortar a su izquierda (deben quedar al menos 3 cartas en cada montón). Se reparten 4 cartas a cada jugador, de una en una, empezando por el "mano", en sentido derecha-izquierda.

**Fase de Mus.** Tras ver sus 4 cartas, cada jugador dice, en su turno, "Mus" (quiere descartar) o "No hay mus" (juega con estas 4 cartas). En cuanto un jugador dice "No hay mus", se corta el Mus para todos y empieza el juego con las cartas actuales. Si todos piden Mus, cada uno descarta (hasta las 4 cartas) por turno, empezando por el "mano", y el dador reparte las cartas que faltan; el descarte puede repetirse cuantas veces todos quieran seguir pidiendo Mus. Si se agota el mazo a mitad de un reparto, se barajan juntos los descartes de todos (salvo que solo falte completar la mano de un jugador, cuyo descarte se mantiene aparte).

*Caso especial (primera mano de cada juego parcial):* en vez de decir "Mus", cada jugador que lo desee coloca la baraja a su derecha; si nadie corta el Mus así, el "mano" anterior pasa a repartir, y quien cortó el Mus es el nuevo "mano". Si el dador revela una carta sin querer al repartir, hay "Mus visto" obligatorio (cualquiera puede plantarse con sus cartas sin descartar).

**Jugadas, en el orden en que se anuncian:**

| Jugada | Consiste en | Quién puede envidar |
|---|---|---|
| Grande | Tener las cartas más altas posibles | Todos |
| Chica | Tener las cartas más bajas posibles | Todos |
| Pares | Par (2 iguales), Medias (3 iguales) o Duples (2 pares) | Solo si al menos un jugador de cada pareja tiene pares |
| Juego | Suma de las 4 cartas ≥ 31 (mejor: 31, luego 32, salta a 40 y baja: 37, 36, 35, 34, 33) | Solo si al menos un jugador tiene Juego |
| Punto | Si nadie tiene Juego, se compara la suma sin llegar a 31 (mejor: 30, peor: 4) | Sustituye a Juego cuando nadie lo tiene |

El "mano" habla primero en cada jugada, en este orden fijo: Grande → Chica → Pares → Juego (sí/no). Cada jugador, en su turno, puede: **pasar** (sin quedar eliminado, mientras nadie anterior haya envidado), **envidar** (apostar 2 piedras, "envido"), **igualar/subir** ("y yo", o reenvite al doble), **aceptar** ("quiero"), **rechazar** ("no quiero") o ir al **órdago** (apostar el juego completo de 8 amarrakos). Si un jugador pasa después de que otro ya envidó, queda eliminado de esa jugada concreta (no de la mano entera).

**Señas.** En el Mus presencial los compañeros se comunican su jugada mediante gestos discretos que los rivales no perciben (morderse el labio inferior = 2 reyes para Grande, sacar la punta de la lengua = 2 ases para Chica, etc. — es lo que hace del Mus un juego de "farol" en pareja). Es un mecanismo físico de mesa sin equivalente directo en software. **Decisión de equipo: no se implementan señas en la versión online.** Cada pareja se coordina, si quiere, por un canal ajeno al juego (de palabra, presencialmente o por otra app), igual que ya ocurre en otras plataformas de Mus online.

**Cobro de las jugadas, al final de cada juego parcial:**
- **Grande/Chica:** si todos pasan, quien tenga la mejor jugada se lleva 1 piedra (cada una de las dos, de forma independiente). Si alguien envida y nadie acepta, ese jugador se lleva 1 piedra de "deje" en el acto (no hace falta mostrar cartas).
- **Pares/Juego(sí):** si todos pasan, el mejor se lleva el valor de su jugada, sumado al de su compañero si este también tenía pares/juego. Si alguien envida y nadie acepta, se lleva 1 piedra de "deje" en el acto, y además el valor de su jugada + la de su compañero al final, **aunque sus cartas resultasen peores** que las de algún rival.
- **Juego no (Punto):** igual mecánica que Pares, pero solo se cobra 1 piedra.
- Quien rechaza un envite ("no quiero") pierde el derecho a cobrar esa jugada aunque sus cartas fueran mejores al mostrarlas. Las cartas del compañero con mejor jugada siempre cuentan para la pareja, aunque quien apostó tuviera peores cartas. Una piedra olvidada se pierde en cuanto se corta la baraja para la siguiente mano.

**Valor de cada jugada en piedras:**

| Jugada | Piedras |
|---|---|
| El "no" o deje | 1 |
| Grande en paso | 1 |
| Chica en paso | 1 |
| Par | 1 |
| Medias | 2 |
| Duples | 3 |
| Juego | 2 |
| Juego de 31 | 3 |
| Juego no / Punto | 1 |

**Fin del juego parcial y de la partida.** Un juego parcial (mano) termina cuando se han jugado las 4 jugadas; los jugadores muestran sus cartas para verificar pares/juego. Un juego completo termina cuando una pareja llega o supera 8 amarrakos (40 piedras), o de inmediato si alguien acepta un órdago (se muestran todas las cartas y gana quien tenga mejor jugada en ese momento). La partida completa la gana quien primero gane 3 juegos completos.

*Fuera de alcance deliberado:* el reglamento original también describe una modalidad "con plato" para apuestas de dinero real entre jugadores presenciales. No aplica a una implementación de puntuación online y queda descartada salvo que el equipo indique lo contrario.

**Notas de implementación (`game/server/game_engine/mus/`).** Cómo se traduce lo anterior al motor:
- **Asientos y sentido de juego:** como en el Guiñote, los asientos se numeran en el orden en que se reparte y se habla (derecha-izquierda, antihorario): "a la derecha" de `p` es `(p + 1) % n`. Las parejas quedan 0-2 contra 1-3 (§7); a 2 jugadores, cada uno es su propio equipo.
- **Mano y reparto:** la primera mano se sortea con el generador aleatorio del motor (el sorteo de parejas con una carta lo resuelve quien asigna los asientos, §7). No hay corte: con la baraja mezclada al azar no cambia nada. Se dan 4 cartas de una en una, empezando por la mano.
- **Fase de Mus:** habla la mano y después los demás por orden, con `mus` o `no_mus`; el primer `no_mus` corta el mus y empiezan los lances. Si todos piden mus, cada uno, por turno desde la mano, envía `descartar { cartas }` con entre 1 y 4 de sus cartas. Cuando se ha descartado el último, se dan las que faltan empezando por la mano y se vuelve a preguntar mus, tantas veces como haga falta. Cuántas cartas pidió cada uno es público (`cartas_pedidas` en `estado_partida`).
- **Mazo agotado:** si se acaba a mitad de reparto, se barajan los descartes de rondas anteriores y los de quienes ya han recibido sus cartas en esta ronda, pero nunca los de quien todavía espera las suyas. Generaliza la excepción del texto ("salvo que solo falte completar la mano de un jugador") para que a nadie le vuelvan sus propios descartes.
- **No se implementan (⚠️ pendiente de confirmar):** el caso especial de la primera mano de cada juego (dejar la baraja a la derecha para cortar el mus), que en la mesa sirve para decidir quién es mano y aquí lo decide el sorteo o la rotación; y el "Mus visto", que no puede darse online porque el servidor nunca enseña una carta al repartir.
- **Valoración de las jugadas** (`JugadasMus`): con 8 reyes y 8 ases (el Tres cuenta como Rey y el Dos como As, también para Pares). Grande compara las cartas de la más alta a la más baja, y Chica de la más baja a la más alta. Pares compara primero el tipo (duples, medias, par) y después las cartas de la jugada; cuatro iguales son duples y ganan a cualquier otro duples de ese rango. Juego sigue el orden 31, 32, 40, 37…33, y Punto gana quien más suma. **Empates (⚠️ el texto no lo dice; es la regla habitual):** gana quien esté más cerca de la mano.
- **Quién habla en cada lance:** en Grande, Chica y Punto, todos; en Pares y Juego, solo quienes tienen la jugada. Al llegar a esos dos lances es público quién la tiene (`tienen_pares` y `tienen_juego` en `estado_partida`), como cuando en la mesa se dice "pares sí / no". Si solo una pareja tiene la jugada, no hay a quién envidar: el lance se da por pasado y la jugada se cobra al final. Esto extiende a Juego la regla que §9 da para Pares (⚠️ pendiente de confirmar).
- **Envites:** la palabra va por orden desde la mano. Sin envite se puede `pasar`, `envidar { cantidad }` u `ordago`; si pasan todos, el lance queda "en paso". Ante un envite contestan los rivales con la jugada, por orden a partir de quien envidó: `quiero`, `no_quiero`, subir (`envidar` de nuevo, que suma `cantidad` a lo envidado) u `ordago`. El compañero de quien envida no habla. Basta con que un rival quiera para que el envite sea querido; si el primero no lo quiere, contesta su compañero. Ante un órdago solo se puede querer o no.
- **Cuánto se envida (⚠️ decisión del motor):** de 2 a 10 piedras de una vez, para que `jugadas_validas` pueda enumerarlas. Para más, se sube varias veces o se va al órdago. El "pasar tras un envite queda eliminado" de §9 es el `no_quiero`.
- **No querido ("deje"):** quien envidó cobra en el acto lo que había antes de su envite, o 1 piedra si era el primero. Así, si un envite de 2 se sube a 5 y no se quiere, quien subió cobra 2. La parte de "lo que había" generaliza la piedra de deje de §9 a los reenvites (⚠️ es la regla habitual; pendiente de confirmar).
- **Órdago querido:** no se juega nada más de la mano. Se enseñan las cartas y la pareja con la mejor jugada de ese lance (entre quienes la tienen) gana el juego en el acto.
- **Cobro:** al terminar los lances se enseñan las cartas y se cobra lance a lance, en el orden en que se jugaron. En cada lance se cobra primero lo envidado y después lo que vale la jugada. Grande y Chica: 1 piedra en paso, o lo querido. Pares y Juego: lo querido más el valor de la jugada de cada miembro de la pareja ganadora que la tenga. Punto: lo querido más 1. Si un envite de Pares, Juego o Punto no se quiso, la jugada la cobra la pareja que envidó, aunque sus cartas sean peores. Los cobros de la mano van en `cobros` de `estado_partida`.
- **"Una piedra olvidada se pierde":** no aplica, porque el servidor cobra siempre todo.
- **Fin del juego:** una pareja gana el juego en cuanto llega a 40 piedras (8 amarracos de 5), ya sea con un deje en mitad de los lances o en el cobro final. A partir de ahí no se cobra nada más de esa mano. El juego siguiente empieza de cero piedras, y la mano sigue rotando: tras cada mano, es mano el jugador a la derecha del anterior, que reparte la siguiente.
- **Fin de la partida (⚠️ pendiente de confirmar):** §9 dice a la vez "3 juegos completos (al mejor de 3)" y "quien primero gane 3 juegos completos". El motor toma lo primero: gana la partida quien gana 2 juegos. Tanto los juegos para ganar como las piedras por juego (40, o 30 en la variante corta) son parámetros del constructor de `MotorMus`, así que cambiarlo es una línea.
- **Lo que se ve al terminar cada mano:** `ultima_mano` en `estado_partida` trae las cartas de todos (ya enseñadas), los lances, los cobros y, en `juego_para`, el equipo que ganó el juego en esa mano (o `-1`). El servidor reparte la siguiente mano en el acto, sin esperar a que nadie confirme.
- **Resultado:** `calcular_resultado` devuelve `{ equipo_ganador, puntos_por_equipo, juegos, piedras_por_juego }`. `puntos_por_equipo` son los juegos ganados por cada pareja, y `juegos` dice cómo terminó cada uno: `{ equipo, piedras, motivo }`, con `motivo` igual a `piedras` u `ordago`.
- **Estado:** el motor está completo (reparto, mus y descartes, lances y envites, cobro, fin del juego y de la partida, a 2 y a 4 jugadores) y registrado en `MOTORES` de `main_server.gd` como `mus`. Para poder jugarlo desde el cliente falta que el backend admita crear salas de Mus (`POST /salas` solo admite `guinote`, §5), con su capacidad de 2 o 4.

---

## 10. Reglas funcionales — Tute (PBI-05, prioridad media)

Basado en las reglas oficiales aportadas por el equipo. A diferencia de Guiñote y Mus, el reglamento del Tute define **tres variantes con mecánica distinta según el número de jugadores** — no es solo "menos gente en la mesa": cambia si existe fase de robo o no. **Decisión de equipo: PBI-05 implementa el Tute para 4 jugadores por parejas** (reutiliza el mismo patrón de mesa y motor que Guiñote). **PBI-12 añade la variante de 2 jugadores** al unificar los tres juegos (1 contra 1 y por parejas): en el servidor, `motor_tute.gd` elige entre `motor_tute_dos.gd` y `motor_tute_parejas.gd` según los jugadores de la sala. La variante de 3 jugadores queda documentada por completitud pero **fuera de alcance actual**.

**Baraja, orden y valor (común a las 3 variantes).** Española de 40 cartas. De mayor a menor: As, Tres, Rey, **Caballo, Sota**, Siete, Seis, Cinco, Cuatro, Dos.

| Carta | Valor |
|---|---|
| As | 11 |
| Tres | 10 |
| Rey | 4 |
| Caballo | 3 |
| Sota | 2 |
| Resto ("cartas blancas") | 0 |

⚠️ Aquí el **Caballo vale más que la Sota** — al revés que en Guiñote (§8). Ver el aviso de esa sección sobre no compartir esta tabla entre los dos motores sin parametrizarla por juego.

**Roles de mesa.** "Mano" = quien empieza la baza; "postre" = quien la termina y reparte la siguiente mano. La dirección para repartir, colocarse y jugar es siempre antihoraria.

### Tute para 4 jugadores (por parejas) — única variante en el alcance actual

- 2 parejas sentadas una frente a otra. El dador (por sorteo) reparte **10 cartas** a cada jugador, de una en una, y voltea su propia última carta como triunfo (pinta).
- Reglas de juego: obligatorio **asistir, montar, fallar y pisar** (si vas a fallar y ya hay triunfo jugado, hay que superarlo si se puede). Si no se puede pisar, se permite el **contrafallo** (jugar cualquier carta).
- Cantes: tras ganar baza, **los dos miembros de la pareja pueden cantar a la vez**, un acuse cada uno (Rey+Caballo del mismo palo: 40 si es triunfo — "las cuarenta" —, 20 si no — "las veinte en [palo]").
- Tute: reunir los 4 Reyes ("Tute de reyes") o los 4 Caballos ("Tute de caballos") en la mano de **un solo** integrante de la pareja gana la mano al instante.
- Gana la mano la pareja con más tantos (cartas de bazas + cantes + últimas).

### Tute para 2 jugadores (PBI-12)

- Se reparten **8 cartas** cada uno; el resto queda en un mazo (baceta) bajo la carta de triunfo volteada.
- **Mientras queda baceta:** solo es obligatorio asistir al palo de triunfo (sin necesidad de "montarlo"); para el resto de palos no hay obligación de asistir ni fallar. **Al agotarse la baceta:** pasa a ser obligatorio asistir, montar y fallar (arrastre completo).
- Tras cada baza, cada jugador roba una carta (el ganador roba primero y sale en la siguiente).
- La pinta puede cambiarse por el 7 del mismo palo (si es As/Tres/figura) o por el 2 (si es carta blanca); este cambio y los cantes solo pueden hacerse justo después de ganar una baza.
- **Capote:** jugada especial — anunciándolo de antemano, un jugador puede intentar ganar las 8 bazas que quedan tras agotarse la baceta; si el rival gana aunque sea una, es el rival quien gana la mano entera.
- ⚠️ En esta variante **no se admite la jugada de Tute** (4 reyes/caballos): solo se gana por puntos (101) o por Capote.
- Igual que en Guiñote: si nadie llega a 101 en una mano, se reparte una segunda ("dar la vuelta") llevando el tanteo de memoria.

### Tute para 3 jugadores ("Tute Arrastrado") (fuera de alcance actual — documentado por completitud)

- Participan 4 personas en la mesa pero juegan 3 por mano; quien reparte esa mano no juega ni cobra ni paga, y ese turno de repartir rota.
- Se reparten **13 cartas** a cada uno de los 3 jugadores activos (39 cartas) y se voltea la última carta del mazo (la 40ª) como triunfo — **no queda baceta**: arrastre completo desde la primera baza (asistir, montar, fallar y pisar obligatorios; contrafallo permitido si no se puede pisar).
- Solo se puede cantar un acuse por baza ganada, y **es obligatorio cantar "las cuarenta" antes que "las veinte"** si un jugador tiene ambas disponibles.
- Gana quien hace más tantos de los 3; el Tute (reyes o caballos) también es válido aquí.
- *Fuera de alcance:* el reglamento describe además variantes de cobro con dinero real ("con plato" / "sin plato") pensadas para partidas presenciales con apuestas; no aplican a una implementación de puntuación online y quedan descartadas salvo indicación contraria del equipo.

**Tanteo (común a las 3 variantes).** Puntúan las cartas de las bazas ganadas, los acuses (40 si es triunfo, 20 si no) y la última baza del juego ("diez últimas" = 10 puntos, y desempata). Ganar una mano: cantar Tute (donde esté permitido) o alcanzar 101 tantos.

**Fin de partida.** Igual que en Guiñote (§8), el reglamento deja el número de manos a acuerdo previo de los jugadores — **decisión de equipo: también a una sola mano.** Ganar una mano (cantando Tute o llegando a 101) gana la partida.

---

## 11. Flujo end-to-end (para entender cómo encajan todas las piezas)

1. El usuario abre la aplicación (cliente Godot instalado) y hace login → `POST /auth/login` contra el backend.
2. Ve el lobby → `GET /salas`. Crea o se une a una → `POST /salas` o `POST /salas/:id/unirse`.
3. Cuando la sala se completa, el backend le da la dirección (`host:puerto`) del servidor de partida (`GAME_SERVER_ADDRESS`).
4. El cliente conecta por ENet y envía `unirse_partida { usuario_id, token, sala_id }`. El servidor verifica el token y pide la sala al backend (`GET /interno/salas/:id`).
5. El servidor de partida inicia la partida usando el motor genérico (§7) + el módulo del juego correspondiente, y empieza a intercambiar `jugar_carta` / `estado_partida`.
6. Al terminar, el servidor de partida llama a `POST /interno/partidas` para persistir el resultado.
7. El cliente recibe `partida_terminada` y vuelve al lobby. Desde el botón "Historial" del lobby consulta sus partidas y sus estadísticas (`GET /usuarios/me/historial`, `GET /usuarios/me/estadisticas`) y decide si su historial es público (`PUT /usuarios/me/privacidad`).

---

## 12. Cómo mantener esto sincronizado

- Si alguien cambia un contrato (un campo de la API, un mensaje de red, una regla), **se actualiza este archivo en el mismo Pull Request** — no después, no "ya lo digo en el chat del grupo".
- La pantalla de reglas del cliente (PBI-18, `game/client/ui/reglas/textos_reglas.gd`) resume §8-§10 para los jugadores: objetivo, valor de las cartas y cómo se gana. Si cambia una regla de esas secciones, se cambia también ese resumen en el mismo Pull Request.
- Antes de pedirle a vuestra IA que implemente una PBI, decidle explícitamente qué sección de este documento es la relevante (por ejemplo: "implementa el endpoint POST /auth/registro según la sección 5 de analisis_funcional.md").
- Las secciones marcadas con ⚠️ son avisos permanentes para quien programe (p. ej. que Guiñote y Tute no comparten la tabla de valores de cartas), no decisiones pendientes.
- **Corrección de reglas (23/09/2026):** la fuente usada originalmente para §8 (Guiñote) tenía mal el reparto y la fase de robo; se ha corregido contra el reglamento oficial del torneo aportado por el equipo. Mus (§9) y Tute (§10) no se han tocado en esta revisión — si alguien detecta el mismo tipo de problema en esas secciones, hay que avisar para corregirlas también con una fuente igual de fiable.
- **Estado actual:** las reglas de Mus y Tute siguen cerradas tal como estaban, con sus decisiones de producto ya tomadas (Tute limitado a la variante de 4 jugadores por parejas, sin señas en Mus online). Las de Guiñote (§8) están corregidas, cerradas e implementadas. Las de Mus (§9) están implementadas en el motor. En los dos casos, los puntos que el texto dejaba abiertos y cómo los resuelve el motor están en las notas de implementación de cada sección (marcados con ⚠️), pendientes de que el equipo los confirme.
