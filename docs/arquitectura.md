# Arquitectura

**Estado:** borrador vivo — actualizadlo en el mismo PR que cambie un componente o un límite de confianza (ver §7).

Este documento describe **cómo se despliegan y comunican las piezas** del sistema. Para los contratos exactos (modelo de datos, endpoints REST, mensajes ENet, reglas de cada juego) la fuente de verdad es [`analisis_funcional_app.md`](./analisis_funcional_app.md) — no se duplican aquí para no mantener dos versiones del mismo contrato.

---

## 1. Visión general

Tres piezas con responsabilidades separadas: un cliente que solo pinta, un backend transaccional, y un servidor de partida que es la única autoridad sobre el estado de una partida en curso.

- **Cliente** — proyecto Godot (GDScript) exportado a ejecutable nativo (Windows/Linux) y a APK de Android. Solo presentación e input; nunca decide si una jugada es válida.
- **Backend REST** (Node.js + Express + PostgreSQL) — todo lo transaccional: cuentas, lobby/salas, historial, ranking. Sin conocimiento de las reglas de los juegos.
- **Servidor de partida** (Godot headless, GDScript) — autoridad única sobre el estado de una partida. Aloja el motor de reglas (`MotorDeJuego`, ver `analisis_funcional_app.md` §7) y no persiste nada por sí mismo: notifica el resultado final al backend.

```
                         ┌────────────────────────────┐
                         │       Cliente Godot        │
                         │  (Windows / Linux, nativo) │
                         └───────────┬─────────┬──────┘
                                     │         │
                      HTTPS (TLS) ───┘         └─── ENet/UDP (sin TLS)
                                     │         │
                         ┌───────────▼───┐   ┌─▼───────────────────────┐
                         │  nginx (proxy │   │ Servidor de partida     │
                         │  inverso, TLS)│   │ (Godot headless)        │
                         └───────────┬───┘   │  RoomManager            │
                                     │       │  └─ MotorDeJuego        │
                         ┌───────────▼───┐   │     (guinote/mus/tute)  │
                         │ Backend       │   └───────────┬─────────────┘
                         │ Node+Express  │               │
                         └───────────┬───┘  HTTP interno │ (secreto compartido)
                                     │  ◀───────────────┘
                              SQL    │  POST /interno/partidas
                         ┌───────────▼───┐
                         │  PostgreSQL   │
                         └───────────────┘
```

Diagrama de componentes exportado: `diagramas/arquitectura.png` (pendiente de añadir; el diagrama ASCII de arriba es la referencia mientras tanto).

---

## 2. Componentes y responsabilidades por carpeta

Correspondencia directa entre el árbol del repositorio y las tres piezas de §1 (recordatorio; el detalle vive en `analisis_funcional_app.md` §3):

| Carpeta | Pieza | Responsabilidad | Regla dura |
|---|---|---|---|
| `game/client/` | Cliente | Presentación e input | Nunca decide si una jugada es válida — se lo pregunta al servidor |
| `game/server/` | Servidor de partida | Lógica autoritativa (`RoomManager` + `MotorDeJuego` por juego) | Ningún script hereda de un nodo visual (`Node2D`, `Control`, etc.) |
| `game/shared/` | Cliente + Servidor de partida | Definición de carta (`carta.gd`, `baraja.gd`), constantes de mensajes de red, tipos comunes | Sin duplicar entre cliente y servidor; nada de texturas ni nodos visuales |
| `backend/` | Backend REST | Cuentas, lobby, historial, ranking | Sin conocimiento de las reglas de ningún juego |
| `infra/` | Despliegue | nginx + TLS delante del backend | El servidor de partida (ENet/UDP) no pasa por aquí |
| `docs/` | — | Documentación técnica y de arquitectura | — |

Dentro de `backend/src/`, la estructura actual ya separa por capa: `routes/` (un fichero por recurso: `auth.js`, `lobby.js`, `historial.js`, `ranking.js`), `middleware/` (`auth.js` = verificación de JWT), `models/` (`db.js` = pool de conexión `pg`, único punto de acceso a PostgreSQL). `app.js` monta cada grupo de rutas bajo su prefijo (`/api/auth`, `/api/salas`, `/api/usuarios`, `/api/ranking`) y expone `/health`; `index.js` solo arranca el servidor HTTP.

En `game/server/`:
- `main_server.tscn`/`main_server.gd` — punto de entrada headless. Lee la configuración del entorno (§3), abre el `ENetMultiplayerPeer` (puerto 9000 por defecto, `-- --puerto=N` para cambiarlo) y conecta la red (`CanalRed`) con `RoomManager`. Su constante `MOTORES` asocia cada juego con su motor (hoy, `guinote` y `mus`); cada PBI de juego añade ahí su línea.
- `room_manager.gd` — mantiene `salas_activas` (`sala_id → SalaActiva`) y es el único punto que conoce qué motor corresponde a cada sala. Valida `unirse_partida` (token con `verificador_jwt.gd`, sala con `cliente_backend.gd`), sienta a cada jugador en su posición, arranca la partida cuando están todos, pasa cada jugada al motor, difunde el estado filtrado y registra el resultado en el backend. También reenvía el chat de cada sala y atiende sus denuncias, que pausan la partida (`chat_sala.gd`, PBI-08). No conoce ENet ni ninguna regla de juego: recibe mensajes y emite señales, así que se prueba sin red.
- `sala_activa.gd` — una sala en memoria: asientos, conexiones y estado de la partida.
- `game_engine/motor_de_juego.gd` — clase base abstracta `MotorDeJuego` (con `estado_partida.gd` y `resultado_jugada.gd`), que implementarán `guinote/`, `mus/` y `tute/` (contrato completo en `analisis_funcional_app.md` §7).

En `game/shared/`, además de `carta.gd` y `baraja.gd`: `canal_red.gd` (autoload `CanalRed`, por el que viajan todos los mensajes: dos RPC, uno por canal de ENet, el de las jugadas y el del chat, que acaban en la misma señal) y `mensajes_red.gd` (nombres de los mensajes del protocolo).

En `game/client/autoload/`, además de `ClienteApi` (REST + JWT), `ClienteRed` (conexión ENet con el servidor de partida) y `FuncionesGlobales`:
- `ajustes.gd` — autoload `Ajustes`: preferencias del jugador en este ordenador (hoy, `sonido` y `animaciones`), guardadas con `ConfigFile` en `user://ajustes.cfg` para que se recuerden al volver a abrir la aplicación. Emite `cambiado(clave, valor)` al cambiar un ajuste. Se cambian desde el panel `ui/ajustes/panel_ajustes.gd`, que se abre en el lobby y en la mesa (PBI-21).
- `sonidos.gd` — autoload `Sonidos` (PBI-21): carga los sonidos de `client/assets/sonidos/` (créditos y licencias en su `CREDITOS.md`) y los reproduce por nombre (`repartir`, `robar`, `carta`, `turno`), una variante al azar de cada uno. Con `Ajustes.sonido` desactivado no suena nada. Qué sonido toca en cada momento lo decide la mesa (`ui/mesa/sonidos_mesa.gd`) comparando el `estado_partida` anterior con el nuevo, sin que el servidor ni el protocolo sepan nada de sonidos.

En `game/client/ui/mesa/`, `animaciones_mesa.gd` (PBI-22) anima la mesa: lo crea `tapete_mesa.gd` y lanza los vuelos de las cartas desde el mazo (en el Tute por parejas, que no tiene mazo, desde el sitio donde estaría, nunca desde el centro, que es donde se sueltan las cartas para jugarlas) al repartir y al robar, y el cruce del siete de triunfo con la pinta al cambiarlos. Cada animación dura menos de 1 s y cualquier clic o toque la salta (la rueda del ratón no) y sigue sirviendo para lo que fuera: la carta que vuela bajo el puntero se queda donde está, para cogerla ahí. Son solo visuales: nunca retrasan ni cambian lo que se envía al servidor, las jugadas válidas ni la cola de estados de la mesa, así que con animaciones o sin ellas la mesa termina en el mismo sitio. Se desactivan con `Ajustes.animaciones`.

---

## 3. Tecnologías por componente

| Componente | Tecnología | Notas |
|---|---|---|
| Cliente | Godot 4.7, GDScript | Exportado a ejecutable Windows/Linux y APK de Android (PBI-13), no a Web. Los ejecutables llevan `game/servidor.cfg` con la dirección del servidor en línea |
| Red cliente ↔ servidor de partida | `ENetMultiplayerPeer` sobre UDP | Sin TLS en este canal (ver §5) |
| Servidor de partida | Godot 4.7 headless, GDScript | `godot --headless --path game res://server/main_server.tscn`, puerto 9000 (`-- --puerto=N` para cambiarlo). Lee del entorno `JWT_SECRET` y `INTERNAL_API_SECRET` (obligatorios) y `BACKEND_URL` (opcional) |
| Backend | Node.js + Express | `backend/src/app.js` |
| Base de datos | PostgreSQL 16 | Extensión `pgcrypto` para `gen_random_uuid()` (`migrations/001_init.sql`) |
| Autenticación | JWT (`jsonwebtoken`) + `bcrypt` para contraseñas | Verificado en `backend/src/middleware/auth.js` |
| Envío de correo | `nodemailer` (SMTP) | Solo para `POST /auth/recuperar`; credenciales en `SMTP_*` (`backend/.env.example`) |
| Proxy inverso / TLS | nginx + Let's Encrypt (Certbot) | Solo delante del backend REST (`infra/nginx/nginx.conf.template`) |
| Orquestación local/dev | Docker Compose | Levanta `db` + `backend` + `game-server` (`docker-compose.yml`, `game/Dockerfile`); solo el cliente se ejecuta fuera de Compose (no tiene sentido dockerizar una app de escritorio) |

---

## 4. Entornos y despliegue

**Desarrollo local:**
1. `docker compose up -d` — levanta `db` (Postgres, puerto expuesto `5432`), `backend` (puerto `3000`) y `game-server` (puerto `9000/udp`), con `JWT_SECRET`/`INTERNAL_API_SECRET`/`DATABASE_URL` de ejemplo en el propio `docker-compose.yml` (mismo valor de `JWT_SECRET`/`INTERNAL_API_SECRET` en `backend` y `game-server`, o el servidor de partida no arranca).
2. Las migraciones de `backend/migrations/` se aplican solas la primera vez, cuando PostgreSQL crea la base de datos (están montadas en `docker-entrypoint-initdb.d`). Con un volumen que ya existe no se vuelven a ejecutar: una migración nueva se aplica a mano, o se empieza de cero con `docker compose down -v` (borra los datos).
3. `game/Dockerfile` descarga el binario headless de Godot y, en el build, corre `godot --headless --editor --quit --path .` una vez para importar los assets y generar `.godot/global_script_class_cache.cfg` — sin ese paso, los scripts con `class_name` (`MotorDeJuego`, `RoomManager`, `MensajesRed`...) no se resuelven y el contenedor no arranca (mismo problema que documenta `docs/mapa/cliente.md` para GUT headless, pero aquí sin ningún caché previo porque el contenedor nunca pasó por el editor). Para lanzar el servidor de partida fuera de Docker (p. ej. para depurar), sigue sirviendo:
   ```bash
   JWT_SECRET=cambia_esto_en_produccion INTERNAL_API_SECRET=cambia_esto_tambien_en_produccion godot --headless --path game res://server/main_server.tscn
   ```
   `BACKEND_URL` es opcional (por defecto `http://localhost:3000/api`; dentro de Compose, `game-server` usa `http://backend:3000/api`).
4. Para arrancar el backend fuera de Docker (`npm run dev` en `backend/`), copiad `backend/.env.example` a `backend/.env`: `src/index.js` lo carga al arrancar, y las variables que ya existan en el entorno tienen prioridad.

**Producción (`infra/docker-compose.prod.yml`, README §12):**
- Un único servidor (Oracle Cloud, Oracle Linux 9) con Docker Compose y cuatro servicios, todos con `restart: always` y healthchecks: `db`, `backend`, `game-server` y `nginx`. Los secretos (`JWT_SECRET`, `INTERNAL_API_SECRET`, contraseña de PostgreSQL) se generan al preparar el servidor (`infra/deploy/bootstrap.sh`) y viven solo en `/opt/lascuarenta/.env`, fuera del repositorio.
- nginx expone el backend en `https://$DOMAIN` (puerto 443, certificado de Let's Encrypt renovado a diario por un temporizador systemd) y hace `proxy_pass` a `backend:3000`. El puerto 80 solo redirige a HTTPS y atiende el reto HTTP-01.
- PostgreSQL no publica puertos y el backend solo escucha en `127.0.0.1:3000`. Desde internet solo están abiertos 80/TCP, 443/TCP y 9000/UDP (lista de seguridad de OCI + firewalld).
- El servidor de partida no está detrás de nginx: el cliente se conecta directamente por ENet/UDP a la `servidor_direccion` (`GAME_SERVER_ADDRESS`, `host:9000`) que el backend le entrega al completarse una sala (contrato en `analisis_funcional_app.md` §5). Un único proceso aloja todas las salas, suficiente para el mínimo de 5 partidas simultáneas; si se cae, Docker lo reinicia (las partidas en curso se pierden).
- Las migraciones se aplican con `infra/deploy/migrar.sh` (tabla `schema_migrations`), no con `docker-entrypoint-initdb.d`.
- Despliegue continuo: un tag `v*` lanza `.github/workflows/deploy.yml`, que pasa los tests del backend, sube el código por SSH y ejecuta `infra/deploy/deploy.sh` (actualiza el sistema, reconstruye imágenes, migra y relanza todo). Las PR no despliegan.
- Sin balanceo entre varias instancias del backend: con un solo servidor no hace falta para la carga prevista.

---

## 5. Límites de confianza y seguridad

- **Cliente ↔ Backend (REST):** cifrado (HTTPS vía nginx), porque viajan credenciales de login. Autenticación por JWT en `Authorization: Bearer <token>` en todas las rutas salvo registro, login, recuperación de contraseña y ranking (ver `analisis_funcional_app.md` §5). Las rutas de lobby (listado, creación y unión a salas) también exigen token.
- **Cliente ↔ Servidor de partida (ENet/UDP):** sin TLS — decisión de equipo, ya que es un juego por turnos y no hay credenciales viajando por ese canal (la identidad ya se valida en `unirse_partida` con el token obtenido del login).
- **Servidor de partida → Backend (HTTP interno):** rutas `GET /interno/salas/:id` (el servidor pide la composición de una sala la primera vez que alguien se une) y `POST /interno/partidas` (resultado final). La comunicación siempre va en ese sentido; el backend nunca llama al servidor de partida. Protegidas por un secreto compartido servidor-a-servidor (no JWT de usuario) mandado en la cabecera `X-Internal-Secret`. Solo las invoca el servidor de partida, nunca el cliente. El secreto vive en la variable de entorno `INTERNAL_API_SECRET` (ya definida en `backend/.env.example` y `docker-compose.yml`); el servidor de partida debe leer el mismo valor de su propia configuración cuando se implemente esa llamada.
- **Tokens de usuario en el servidor de partida:** el servidor de partida verifica el JWT de `unirse_partida` por su cuenta, con el mismo `JWT_SECRET` que el backend. Por tanto `JWT_SECRET` es un secreto compartido entre los dos procesos, igual que `INTERNAL_API_SECRET`; si se filtra desde cualquiera de ellos hay que rotarlo en ambos.
- **Contraseñas:** cifradas con `bcrypt` antes de guardarse (`usuarios.password_hash`).
- El backend no confía en ningún dato de estado de partida que no venga de esa ruta interna — el backend no valida reglas de juego, solo persiste lo que le informa el servidor de partida.

---

## 6. Escalado y requisitos no funcionales relevantes para la arquitectura

Recordatorio de los NFR que condicionan decisiones de arquitectura (fuente completa: informe de la Práctica 1, §4 Definición de Hecho):

- Tiempo de respuesta de las acciones de juego: < 500 ms → motiva UDP/ENet en vez de HTTP para el canal de partida.
- Mínimo de partidas simultáneas sin degradación: 5 → cada partida corre dentro del mismo proceso headless de Godot vía `RoomManager`; no hay todavía criterio de cuándo pasar a múltiples procesos/instancias.
- Compatibilidad: Windows 10/11 y una distribución Linux común → condiciona que el cliente se exporte como ejecutable nativo por plataforma, no como un único binario multiplataforma.

---

## 7. Cómo mantener esto sincronizado

- Si cambia un componente, un puerto, una tecnología o un límite de confianza, se actualiza este archivo en el mismo Pull Request.
- Los contratos detallados (API, protocolo de red, modelo de datos, reglas de juego) se mantienen únicamente en `analisis_funcional_app.md` — este documento solo referencia las secciones relevantes, no las repite.
- Pendiente: diagrama exportado en `diagramas/arquitectura.png`, y decisión de despliegue/orquestación del servidor de partida en producción (§4).
