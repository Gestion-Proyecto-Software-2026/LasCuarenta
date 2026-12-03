# Cartas Online — Guiñote, Mus y Tute

Aplicación para Windows, Linux y Android para jugar online a tres juegos de baraja española: **Guiñote**, **Mus** y **Tute**. Proyecto de la asignatura Gestión de Proyectos Software.

## Descargar y jugar

1. Entrad en [Releases](https://github.com/Gestion-Proyecto-Software-2026/LasCuarenta/releases) y descargad, de la última versión, el fichero de vuestro sistema:
   - **Windows:** `cartas-online-windows.exe`. Si Windows avisa de que "protegió su PC", pulsad *Más información* → *Ejecutar de todas formas* (el programa no está firmado).
   - **Linux:** `cartas-online-linux.x86_64`. Dadle permiso de ejecución (`chmod +x cartas-online-linux.x86_64`) y abridlo.
   - **Android:** `cartas-online-android.apk`. Abridlo en el móvil y permitid instalar aplicaciones de orígenes desconocidos si lo pide.
2. Registraos, iniciad sesión y cread o uníos a una sala desde el lobby.

No hace falta Godot ni configurar nada: los ejecutables ya llevan la dirección del servidor en línea. Las instrucciones para quien juega están también en [`cliente/LEEME.txt`](cliente/LEEME.txt), que se publica junto a los ejecutables.

> **Antes de tocar código, leed [`docs/analisis_funcional_app.md`](docs/analisis_funcional_app.md).** Es el contrato compartido del equipo: modelo de datos, API REST, protocolo de red, interfaz de los motores y reglas de cada juego. Si una IA o una persona propone algo distinto, se corrige contra ese documento. Este README resume y enlaza; no lo sustituye.

## Índice

1. [Estado del proyecto](#1-estado-del-proyecto)
2. [Arquitectura](#2-arquitectura)
3. [Estructura del repositorio](#3-estructura-del-repositorio)
4. [Requisitos](#4-requisitos)
5. [Puesta en marcha en local](#5-puesta-en-marcha-en-local)
6. [Variables de entorno](#6-variables-de-entorno)
7. [Tests y calidad](#7-tests-y-calidad)
8. [Cómo funciona una partida](#8-cómo-funciona-una-partida)
9. [Los juegos](#9-los-juegos)
10. [Cómo se trabaja en el equipo](#10-cómo-se-trabaja-en-el-equipo)
11. [Integración continua y versiones](#11-integración-continua-y-versiones)
12. [Despliegue en producción](#12-despliegue-en-producción)
13. [Documentación](#13-documentación)
14. [Licencia](#14-licencia)

---

## 1. Estado del proyecto

La pila del producto tiene 9 PBI (talla y prioridad según la Práctica 1). Cada una se sigue en su Issue de GitHub.

| PBI | Prioridad | Estado |
|---|---|---|
| PBI-01 — Registro y autenticación | Alta | ✅ Backend (registro, login, recuperar y restablecer contraseña) y pantallas del cliente |
| PBI-02 — Lobby y gestión de salas | Alta | ✅ Listar, crear y unirse a salas, en el backend y en el cliente. Se pueden crear salas de Guiñote, Mus y Tute, a 2 o a 4 jugadores |
| PBI-03 — Partida completa de Guiñote | Alta | ✅ Motor de reglas completo y registrado en el servidor de partida |
| PBI-04 — Partida completa de Mus | Media | ✅ Motor de reglas completo (2 o 4 jugadores), registrado y jugable desde el cliente en la mesa común (PBI-12) |
| PBI-05 — Partida completa de Tute | Media | ✅ Motor de reglas (2 jugadores y 4 por parejas), registrado y jugable desde el cliente en la mesa común (PBI-12) |
| PBI-06 — Historial y estadísticas | Media | ✅ Historial de partidas y estadísticas (totales, por juego, rachas y últimos resultados) en el backend y en una pantalla del cliente que se abre desde el lobby; público por defecto, cada jugador puede hacerlo privado |
| PBI-07 — Ranking de jugadores | Baja | ✅ Ranking global y por juego: cada partida ganada suma 1, perdida 0 y abandonada −1 (si abandona tu compañero, 0); los empates comparten puesto. Se abre desde el botón *Ranking* del lobby |
| PBI-08 — Chat en partida | Baja | ✅ Chat de la mesa, aislado por sala y por su propio canal de ENet, con nombre y color de cada jugador; se conserva al reconectarse y tras la partida hasta que todos vuelven al lobby. Revelar cartas por el chat se puede denunciar: pausa la partida y, si se admite, gana la parte perjudicada por renuncio |
| PBI-09 — Moderación de salas | Baja | ✅ En la sala de espera el creador ve quién está sentado, puede expulsar a cualquiera antes de empezar (su plaza queda libre) y arranca la partida con EMPEZAR |
| PBI-12 — Unificación de los tres juegos bajo un mismo estilo visual | Alta | ✅ Guiñote, Tute y Mus, 1 contra 1 y por parejas, en la misma mesa (`game/client/ui/mesa/`) contra el servidor de partida |
| PBI-21 — Sonidos | Baja | ✅ Suena una carta al repartir, al robar y al jugarla, y un aviso cuando te toca jugar. Se silencian desde *Ajustes* y el cliente lo recuerda al volver a abrirlo ([sección 5.4](#54-ajustes-del-cliente)). Sonidos libres (CC0), unos 105 KB, con la fuente de cada uno en los [créditos](#créditos) |
| PBI-22 — Animaciones de la mesa | Baja | ✅ Las cartas vuelan del mazo a cada jugador al repartir y al robar (en el Tute por parejas, que no tiene mazo, del sitio donde estaría), y el siete de triunfo y la pinta se cruzan al cambiarlos. Cada animación dura menos de 1 s y se salta al pulsar; son solo visuales, así que no cambian el estado de la partida. Se desactivan desde *Ajustes* ([sección 5.4](#54-ajustes-del-cliente)) |
| PBI-23 — Personalización visual | Baja | ✅ Seis reversos de carta a elegir en *Ajustes* (Clásico en verde, granate y azul, Cachirulo, y Liso en verde y granate; se cambia en caliente en la mesa y se recuerda) y un fondo común para los menús: el tapete con un cachirulo doblado en una esquina, la cinta del Pilar y una mano con los seis reversos. Créditos de las imágenes en `game/client/assets/CREDITOS.md` |

**Todavía no se puede jugar una partida de principio a fin desde el cliente.** Los motores de Guiñote y Mus funcionan y están probados, pero faltan piezas que no pertenecen a ninguna PBI de juego:

- **Rutas internas del backend.** `GET /interno/salas/:id` y `POST /interno/partidas` están en el contrato (§5) y el servidor de partida ya las llama, pero el backend aún no las implementa. Sin ellas, el servidor de partida no puede cargar salas ni guardar resultados.
- **Conexión del cliente con el servidor de partida.** El cliente no abre todavía la conexión ENet ni envía `unirse_partida` cuando la sala se completa. Tampoco hay mesa de juego: `client/scenes/mesa/tapete.tscn` es solo un esqueleto.
- **Salas de Mus.** `POST /salas` solo admite `guinote` (capacidad 4). Falta `mus` con capacidad 2 o 4.

---

## 2. Arquitectura

Tres piezas con responsabilidades separadas (detalle en [`docs/arquitectura.md`](docs/arquitectura.md)):

- **Cliente** — proyecto Godot (GDScript) exportado a ejecutable nativo. Solo pinta lo que le dice el servidor y recoge el input: **nunca decide si una jugada es válida**.
- **Backend REST** — Node.js + Express + PostgreSQL. Todo lo transaccional: cuentas, lobby y salas, historial, ranking. No sabe nada de las reglas de los juegos.
- **Servidor de partida** — Godot headless (GDScript). Es la **autoridad única** sobre el estado de cada partida en curso. Habla con los clientes por ENet (UDP) y notifica el resultado final al backend por HTTP interno.

```text
Cliente (Godot nativo) ──HTTPS REST──▶ nginx ──▶ Backend (Node+Express) ──SQL──▶ PostgreSQL
        │                                                ▲
        │                                                │ HTTP interno (X-Internal-Secret)
        └────────ENet (UDP)────────▶ Servidor de partida ┘
                                     (Godot headless: RoomManager + MotorDeJuego)
```

Tecnologías por componente:

| Componente | Tecnología |
|---|---|
| Cliente | Godot 4.7, GDScript, exportado a Windows y Linux (no a Web) |
| Red cliente ↔ servidor de partida | `ENetMultiplayerPeer` sobre UDP, puerto 9000 por defecto, sin TLS |
| Servidor de partida | Godot 4.7 headless, GDScript |
| Backend | Node.js ≥ 20.12, Express |
| Base de datos | PostgreSQL 16 (extensión `pgcrypto`) |
| Autenticación | JWT (`jsonwebtoken`) y `bcrypt` |
| Correo (recuperar contraseña) | `nodemailer` por SMTP |
| Proxy inverso y TLS | nginx con Let's Encrypt, solo delante del backend |
| Entorno local | Docker Compose (base de datos y backend) |

### Decisiones no negociables

Ya están tomadas ([`docs/analisis_funcional_app.md`](docs/analisis_funcional_app.md) §2). Si alguien o alguna IA propone otra cosa, se corrige contra el documento:

- **GDScript, no C#.** Es una convención de equipo, no un límite técnico.
- **`ENetMultiplayerPeer`, no `WebSocketMultiplayerPeer`.** No hay cliente Web.
- **Estilo de código.** GDScript sigue la [guía oficial de Godot](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html) (`snake_case` y `PascalCase`); el backend usa `camelCase` y se formatea con Prettier.
- **Ninguna Pull Request entra en `main` sin la revisión de otra persona del equipo.**

### Requisitos no funcionales

La fuente es la Definición de Hecho de la Práctica 1:

- Las acciones de juego responden en menos de 500 ms.
- Funciona en Windows 10/11 y en una distribución Linux común (p. ej. Ubuntu LTS).
- La lógica de juego tiene una cobertura de tests ≥ 60 %.
- Se soportan al menos 5 partidas simultáneas sin degradación.
- Las contraseñas se guardan cifradas.

---

## 3. Estructura del repositorio

```text
.
├── backend/                 API REST (Node.js + Express + PostgreSQL)
│   ├── src/
│   │   ├── app.js           monta las rutas bajo /api y expone /health y /api/docs
│   │   ├── index.js         arranca el servidor HTTP (carga backend/.env si existe)
│   │   ├── routes/          un fichero por recurso: auth, lobby, historial, ranking
│   │   ├── services/        lógica de cada recurso (authService, lobbyService)
│   │   ├── middleware/      auth.js = verificación del JWT
│   │   ├── models/db.js     pool de conexión a PostgreSQL (único punto de acceso)
│   │   └── utils/           errores HTTP y envío de correo
│   ├── migrations/          SQL que crea y endurece el esquema (001, 002, 003…)
│   ├── tests/               Jest + Supertest
│   └── openapi.yaml         especificación de la API que se sirve en /api/docs
├── game/                    proyecto Godot (abrir game/project.godot)
│   ├── client/              solo presentación e input
│   │   ├── assets/          texturas de cartas y mesa; sonidos/ con sus créditos (CREDITOS.md)
│   │   ├── autoload/        ClienteApi (REST + JWT), FuncionesGlobales, Ajustes (preferencias), Sonidos
│   │   ├── ui/              login, registro, recuperar, lobby, espera, historial, ajustes, tema visual
│   │   │   └── mesa/        la mesa común de los tres juegos (PBI-12): tapete, cartas y pantalla de partida
│   │   └── scenes/          carta, mesa (cada escena en su carpeta, junto a su script)
│   ├── server/              lógica autoritativa; ningún script hereda de un nodo visual
│   │   ├── main_server.*    punto de entrada headless, abre ENet y registra los motores
│   │   ├── room_manager.gd  salas en memoria, validación de unirse_partida y jugadas
│   │   ├── sala_activa.gd   una sala: asientos, conexiones y estado de su partida
│   │   ├── verificador_jwt.gd, cliente_backend.gd
│   │   └── game_engine/     MotorDeJuego (clase base) + guinote/, mus/, tute/
│   ├── shared/              Carta, Baraja, CanalRed (un RPC por canal: jugadas y chat) y MensajesRed
│   ├── tests/               tests GUT: unit/ (refleja la ruta del script) e integration/
│   └── addons/gut/          framework de testing GUT
├── infra/
│   ├── docker-compose.prod.yml  producción: BD, backend, servidor de partida y nginx
│   ├── .env.prod.example    qué variables lleva el .env del servidor (sin secretos)
│   ├── nginx/               plantilla del proxy inverso con TLS delante del backend
│   └── deploy/              bootstrap.sh, deploy.sh, migrar.sh, certificado.sh (§12)
├── docs/                    análisis funcional, arquitectura, diagramas
├── docker-compose.yml       PostgreSQL + backend para desarrollo
└── CONTRIBUTING.md          flujo de ramas, Pull Requests y Definición de Hecho
```

---

## 4. Requisitos

| Herramienta | Versión | Para qué |
|---|---|---|
| [Docker](https://docs.docker.com/get-docker/) con Docker Compose | cualquiera reciente | Levantar PostgreSQL y el backend |
| [Godot](https://godotengine.org/download/archive/4.7.2-stable/) | **4.7.2**, versión estándar (sin .NET) | Editor del cliente, servidor de partida y tests GUT. Es la versión del CI |
| [Node.js](https://nodejs.org/) | **≥ 20.12** | Solo para trabajar en el backend fuera de Docker y para pasar sus tests |
| Git | — | — |

En los comandos de este README, `godot` es el ejecutable de Godot 4.7.2. En Windows, usad la variante `_console.exe` para ver la salida en la terminal, p. ej. `Godot_v4.7.2-stable_win64_console.exe`.

---

## 5. Puesta en marcha en local

Son tres procesos: base de datos y backend (Docker), servidor de partida (Godot headless) y cliente (Godot).

### 5.1 Backend y base de datos

```bash
docker compose up -d
```

- Levanta `db` (PostgreSQL, puerto `5432`), `backend` (puerto `3000`) y `mailpit` (buzón de pruebas, ver abajo).
- La primera vez, PostgreSQL ejecuta solo las migraciones de `backend/migrations/` y crea las tablas.

Comprobaciones:

- `http://localhost:3000/health` responde `{"ok":true}`.
- `http://localhost:3000/api/docs` muestra la documentación interactiva de la API (Swagger, generada desde `backend/openapi.yaml`).

**Migraciones nuevas.** Solo se ejecutan solas cuando el volumen de la base de datos está vacío. Con un volumen que ya existe, aplicadlas a mano:

```bash
docker compose exec -T db psql -U cartas -d cartas_online < backend/migrations/003_salas_lobby.sql
```

O empezad de cero (⚠️ **borra todos los datos**):

```bash
docker compose down -v && docker compose up -d
```

**Ver los logs del backend:** `docker compose logs -f backend`. **Pararlo todo:** `docker compose down`.

**Correo de recuperar contraseña.** En local no sale ningún correo de verdad: los recoge [Mailpit](https://mailpit.axllent.org/) y se leen en **http://localhost:8025**. Para probarlo: en el juego, «¿Has olvidado tu contraseña?» con una cuenta registrada; el código llega al buzón de Mailpit en un par de segundos. Si no llega, `docker compose logs backend | grep -i -E "smtp|correo"` dice por qué. En producción se usa un SMTP real (§12.4).

#### Backend fuera de Docker (para desarrollar en él)

```bash
cd backend
cp .env.example .env    # y ajustad los valores (sección 6)
npm ci
npm run dev             # nodemon: reinicia al guardar
```

`src/index.js` carga `backend/.env` al arrancar; las variables que ya existan en el entorno tienen prioridad. La base de datos y el buzón de pruebas pueden seguir en Docker: `docker compose up -d db mailpit` (el `.env.example` ya apunta a Mailpit en `localhost:1025`).

### 5.2 Servidor de partida

Necesita **los mismos secretos que el backend**: si no, no arranca. Con los valores de `docker-compose.yml`:

**Linux / macOS / Git Bash:**

```bash
JWT_SECRET=cambia_esto_en_produccion \
INTERNAL_API_SECRET=cambia_esto_tambien_en_produccion \
godot --headless --path game res://server/main_server.tscn
```

**Windows (PowerShell):**

```powershell
$env:JWT_SECRET = "cambia_esto_en_produccion"
$env:INTERNAL_API_SECRET = "cambia_esto_tambien_en_produccion"
godot --headless --path game res://server/main_server.tscn
```

Al arrancar escribe `Servidor de partida escuchando en UDP 9000 (backend: …, juegos: [guinote, mus])`.

- **Otro puerto:** añadid `-- --puerto=9001` al final.
- **Otro backend:** `BACKEND_URL` (opcional, por defecto `http://localhost:3000/api`).
- **Tiempo límite para decidir:** `SEGUNDOS_POR_TURNO` (opcional, por defecto `45`; `0` lo desactiva). Si a un jugador se le acaba, el servidor juega por él; si le pasa 2 veces seguidas, se le da por ausente y el servidor juega por él a los 2 s hasta que vuelva a jugar.
- La dirección que el backend entrega a los clientes (`GAME_SERVER_ADDRESS`, por defecto `localhost:9000`) debe apuntar a este proceso.

### 5.3 Cliente

1. Abrid `game/project.godot` con el editor de Godot 4.7.2.
2. **La escena principal (`client/main_client.tscn`) todavía está vacía.** Para probar el cliente, abrid `client/ui/login/login.tscn` y ejecutadla con **F6** (*Ejecutar escena actual*). Desde el login se llega a registro, recuperar contraseña y, tras iniciar sesión, al lobby.
3. Desde el editor, el cliente usa `http://localhost:3000/api` como backend. Para apuntar a otro, definid la variable de entorno `BACKEND_URL` antes de abrir Godot.

**A qué backend se conecta el cliente** (PBI-13, `ClienteApi.resolver_url`), por este orden:

1. La variable de entorno `BACKEND_URL`.
2. Un `servidor.cfg` junto al ejecutable, con el formato de [`cliente/servidor.cfg.ejemplo`](cliente/servidor.cfg.ejemplo). Sirve para jugar contra otro servidor sin recompilar.
3. Solo en los ejecutables exportados: [`game/servidor.cfg`](game/servidor.cfg), que va dentro con la dirección del servidor en línea.
4. Si no hay ninguno, `http://localhost:3000/api`. Por eso el editor y los tests siguen yendo al backend local aunque el proyecto lleve `game/servidor.cfg`.

Para probar con varios jugadores, abrid varias instancias del cliente: en el editor, menú *Depurar → Personalizar instancias de ejecución…* (*Debug → Customize Run Instances…*). Usad una cuenta distinta en cada una.

### 5.4 Ajustes del cliente

Las preferencias del jugador se cambian en el panel *Ajustes*:

- **En el lobby:** botón *Ajustes*, al final de la fila de acciones.
- **En la mesa:** botón *Ajustes* en la cabecera del chat o, con el chat minimizado, junto a *Chat*.

| Ajuste | Por defecto | Qué hace |
|---|---|---|
| Sonido | Activado | Sonidos de la partida (PBI-21): reparto, robo, carta jugada y aviso de turno. Al desactivarlo se para lo que esté sonando |
| Animaciones | Activado | Animaciones de la mesa (PBI-22): reparto, robo y cambio del siete. Al desactivarlas, las cartas aparecen directamente en su sitio y se termina al instante lo que estuviera en vuelo |

Los guarda el autoload `Ajustes` en `user://ajustes.cfg` (sección `cliente`), así que se recuerdan al volver a abrir la aplicación. Son de cada ordenador, no de la cuenta:

- **Windows:** `%APPDATA%/Godot/app_userdata/Cartas Online/ajustes.cfg`
- **Linux:** `~/.local/share/godot/app_userdata/Cartas Online/ajustes.cfg`

Para volver a los valores por defecto, basta con borrar ese fichero. Si falta o está corrupto, el cliente arranca con los valores por defecto sin dar error.

---

## 6. Variables de entorno

**Backend.** Ejemplo completo en [`backend/.env.example`](backend/.env.example). En Docker, los valores de desarrollo están en `docker-compose.yml`.

| Variable | Ejemplo | Para qué |
|---|---|---|
| `DATABASE_URL` | `postgres://cartas:cartas_dev_password@localhost:5432/cartas_online` | Conexión a PostgreSQL |
| `JWT_SECRET` | `cambia_esto` | Firma de los tokens de login. **Compartido con el servidor de partida** |
| `JWT_EXPIRES_IN` | `24h` | Caducidad del token |
| `INTERNAL_API_SECRET` | `cambia_esto_tambien` | Secreto de las rutas `/interno/*` (cabecera `X-Internal-Secret`). **Compartido con el servidor de partida**; nunca lo usa el cliente |
| `GAME_SERVER_ADDRESS` | `localhost:9000` | `host:puerto` del servidor de partida que se entrega al cliente (`servidor_direccion`) |
| `PORT` | `3000` | Puerto HTTP del backend |
| `BCRYPT_SALT_ROUNDS` | `10` | Coste del `bcrypt` sobre el hash que envía el cliente |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` | `localhost`, `1025`, `false` | Correo de `POST /auth/recuperar`. En local, Mailpit (§5.1); en producción, un proveedor real (§12.4). Si el servidor no responde, el backend lo avisa en el log al arrancar |
| `RECOVERY_CODE_TTL_MIN` | `15` | Minutos de validez del código de recuperación |
| `RECOVERY_MAX_ATTEMPTS` | `5` | Intentos fallidos que admite cada código antes de dejar de valer |
| `RECOVERY_MAX_PER_HOUR` | `3` | Códigos que se pueden pedir por cuenta y hora (pasado el límite, responde igual pero no envía nada) |
| `RECOVERY_RATE_LIMIT`, `RESET_RATE_LIMIT` | `5`, `10` | Peticiones por IP cada 15 minutos a `/auth/recuperar` y `/auth/restablecer`; al pasarse, `429` |
| `TRUST_PROXY` | `1` | Solo con un proxy delante (nginx en producción): para que los límites cuenten la IP real. En local, sin definir |

**Servidor de partida.**

| Variable | Obligatoria | Para qué |
|---|---|---|
| `JWT_SECRET` | Sí | Mismo valor que el backend: el servidor verifica él mismo el token de `unirse_partida` |
| `INTERNAL_API_SECRET` | Sí | Mismo valor que el backend: autentica sus llamadas a `/interno/*` |
| `BACKEND_URL` | No | Por defecto `http://localhost:3000/api` |
| `SEGUNDOS_POR_TURNO` | No | Tiempo límite para decidir; por defecto `45`, `0` lo desactiva |

**Cliente.**

| Variable | Obligatoria | Para qué |
|---|---|---|
| `BACKEND_URL` | No | Por defecto `http://localhost:3000/api` en el editor; los ejecutables exportados usan el servidor en línea ([sección 5.3](#53-cliente)) |

⚠️ Los valores de ejemplo son solo para desarrollo. Si `JWT_SECRET` o `INTERNAL_API_SECRET` se filtran desde cualquiera de los dos procesos, hay que cambiarlos en los dos.

---

## 7. Tests y calidad

### Juego (GUT)

Desde la raíz del repositorio, igual que en el CI:

```bash
godot --headless --path game -s addons/gut/gut_cmdln.gd
```

- **Desde el editor:** usad el panel de GUT (abajo).
- **Solo algunos ficheros:** añadid `-gselect=mus`, por ejemplo, para ejecutar solo los que contienen `mus` en el nombre.
- La primera vez en una copia recién clonada, conviene importar el proyecto antes: `godot --headless --path game --import`.

Convenciones ([CONTRIBUTING.md](CONTRIBUTING.md) §5):

- GUT recorre `game/tests/` y sus subcarpetas, y ejecuta los ficheros `test_*.gd` que heredan de `GutTest`.
- Los tests unitarios van en `game/tests/unit/`, reflejando la ruta del script: `server/game_engine/mus/motor_mus.gd` → `tests/unit/server/game_engine/mus/test_motor_mus.gd`.
- Los que combinan varias piezas (p. ej. `RoomManager` con un motor real) van en `game/tests/integration/`.
- La aleatoriedad del reparto se inyecta (`MotorDeJuego.new(rng)`), así que una partida con semilla fija es reproducible.
- **Cobertura mínima del 60 %** en la lógica de juego (`shared/` y `server/game_engine/`), no en el cliente.

### Backend (Jest + Supertest)

```bash
cd backend
npm ci
npm test               # Jest
npm run lint           # ESLint
npm run format:check   # Prettier (el CI falla si no está formateado)
npm run format         # formatea src/ y tests/
```

Hay un fichero de test por recurso en `backend/tests/`. Las pruebas usan Supertest contra `app`, sin levantar un servidor real.

---

## 8. Cómo funciona una partida

Flujo previsto de principio a fin ([`docs/analisis_funcional_app.md`](docs/analisis_funcional_app.md) §11). Los pasos 3 a 6 todavía no funcionan de extremo a extremo (ver la [sección 1](#1-estado-del-proyecto)).

1. **Login.** El usuario abre el cliente e inicia sesión: `POST /api/auth/login`. El cliente envía el **SHA-256 de la contraseña** (`password_hash`), nunca la contraseña en claro, y el backend le aplica además `bcrypt` antes de guardarla.
2. **Lobby.** Ve las salas con `GET /api/salas` y crea una (`POST /api/salas`) o se une a otra (`POST /api/salas/:id/unirse`). Quien crea la sala ocupa la posición 0; al unirse, el backend da la primera posición libre.
3. **Conexión al servidor de partida.** Con la sala completa, el cliente conecta por ENet a `servidor_direccion` y envía `unirse_partida { usuario_id, token, sala_id }`.
4. **Validación y sala de espera.** El servidor verifica el JWT con el mismo `JWT_SECRET` y pide la sala al backend (`GET /api/interno/salas/:id`). Mientras se espera, todos reciben `sala_actualizada` con quién está sentado. El creador puede expulsar a un jugador (`POST /api/salas/:id/expulsar` + `actualizar_sala`) y, con la sala completa, envía `empezar_partida`: el servidor manda `partida_iniciada` a todos y pasa la sala a `en_curso` (`POST /api/interno/salas/:id/iniciar`).
5. **Juego.** Cada acción viaja como `{ tipo, payload }` por `CanalRed` (el chat, por su propio canal de ENet). Tras cada acción válida, cada jugador recibe `estado_partida`:
   - lleva su vista filtrada (nunca las cartas de los demás);
   - incluye `jugadas_validas`, la lista de lo que puede hacer en ese momento, para que el cliente active cartas y botones sin conocer las reglas.
6. **Resultado.** Al terminar, todos reciben `partida_terminada`, y el servidor guarda el resultado con `POST /api/interno/partidas`.

**Reconexión.** Si un jugador se desconecta, la partida sigue en memoria. Al volver a enviar `unirse_partida` recupera su asiento y se pone al día.

**Lista de mensajes y payloads:** §6 del análisis funcional. **Interfaz que implementa cada juego** (`MotorDeJuego`): §7.

---

## 9. Los juegos

Cada juego es un motor que hereda de `MotorDeJuego` (`game/server/game_engine/`). `RoomManager` solo habla con esa interfaz: **añadir un juego no toca `room_manager.gd`**, basta con registrar su motor en `MOTORES` de `server/main_server.gd`. El `jugador_id` es la posición en la mesa, y en las mesas de 4 las parejas son 0-2 contra 1-3.

| Juego | Jugadores | Reglas | Estado |
|---|---|---|---|
| **Guiñote** | 2 o 4 | §8 | Completo: reparto, 4 bazas con robo, arrastre, cantes (20 y las 40), Tute de reyes o sotas, cambio del siete, tanteo a 101 con "diez últimas" y vuelta |
| **Mus** | 2 o 4 | §9 | Completo: mus y descartes, lances (Grande, Chica, Pares, Juego o Punto), envites (pasar, envidar, subir, órdago, quiero, no quiero), cobro, amarracos, juegos a 40 piedras, partida al mejor de 3 juegos |
| **Tute** | 2 o 4 | §10 | Completo. Por parejas: 10 cartas, sin mazo, hay que montar y pisar, cantes y Tute de reyes o caballos. A 2: 8 cartas con robo, cambio de la pinta por el 7 o el 2 y capote. La variante de 3 jugadores queda fuera de alcance |

⚠️ **Aviso:**

- La **tabla de valores de las cartas no se comparte** entre Guiñote y Tute: en Guiñote la Sota vale más que el Caballo, y en el Tute al revés.
- El Tute de Guiñote es de **sotas o reyes**; el del Tute, de **caballos o reyes**.

Los puntos que el reglamento dejaba abiertos, y cómo los resuelve cada motor, están en las *notas de implementación* de §8 y §9 (marcados con ⚠️). Están pendientes de que el equipo los confirme.

---

## 10. Cómo se trabaja en el equipo

Resumen de [CONTRIBUTING.md](CONTRIBUTING.md), que es la referencia completa.

- **`main` es la única rama larga.** Está protegida: todo entra por Pull Request con al menos **1 revisión aprobada** de otra persona y el CI en verde. Debe quedar siempre desplegable.
- **Una rama por PBI o tarea, nunca por persona**, creada desde `main` actualizado y borrada al fusionar:
  - el nombre va atado a la PBI, p. ej. `pbi-06-historial-estadisticas`;
  - lo que no es de ninguna PBI lleva un nombre que diga qué es, p. ej. `fix-backend-lockfile` o `chore-mantenimiento`.
- **Las PBI grandes (L/XL) se rompen en subtareas**, cada una con su rama y su PR directa a `main`. Por ejemplo, Mus fue `pbi-04-reparto-y-fase-mus` → `pbi-04-jugadas-y-apuestas` → `pbi-04-cobro-y-fin-partida`. La lista de ramas de cada PBI está en CONTRIBUTING §4.
- **Las PR usan la plantilla del repositorio.** `Closes #N` cierra el Issue de la PBI; si la PR es solo una subtarea, se pone `Parte de #N`.
- **Los contratos cambian en el mismo PR.** Si cambia un campo de la API, un mensaje de red o una regla, se actualiza `docs/analisis_funcional_app.md` en ese mismo PR, no después. Si cambia un componente, un puerto o un límite de confianza, se actualiza `docs/arquitectura.md`.
- **Con una IA:** pasadle el análisis funcional y decidle qué sección es la relevante (p. ej. "implementa X según §9").

**Definición de Hecho** (checklist antes de abrir una PR):

- [ ] Los tests automáticos (unitarios y de integración) pasan en CI.
- [ ] La cobertura de la lógica de juego es ≥ 60 %.
- [ ] La documentación (`README`, `docs/`) está actualizada si la PBI la afecta.
- [ ] El backend está formateado con Prettier (`npm run format`).
- [ ] El GDScript sigue la guía de estilo oficial de Godot. Los ficheros van en `snake_case`, igual que el nombre de la clase (`class_name Baraja` → `baraja.gd`).
- [ ] La funcionalidad se ha probado en el entorno de pruebas.

---

## 11. Integración continua y versiones

Workflows de `.github/workflows/`:

| Workflow | Cuándo se ejecuta | Qué hace |
|---|---|---|
| `Backend CI` (`backend-ci.yml`, check `backend`) | Todas las PR (si no tocan `backend/` sale en verde sin ejecutar nada) y push a `main` que tocan `backend/` | `npm ci`, `npm run lint`, `npm run format:check`, `npm test` con Node 20 |
| `Godot CI` (`godot-ci.yml`, check `godot`) | Todas las PR (si no tocan `game/` sale en verde sin ejecutar nada) y push a `main` que tocan `game/` | Todos los tests GUT en headless con Godot 4.7.2 |
| `Build and release client` (`godot-release.yml`) | Al subir un tag `v*` | Exporta el cliente para Windows y Linux y publica una GitHub Release con los ejecutables |
| `Deploy to production` (`deploy.yml`) | Al subir un tag `v*` (nunca en PR ni en push a `main`) | Pasa los tests del backend y despliega el tag en el servidor: actualiza el sistema, reconstruye las imágenes, aplica migraciones y relanza todo (§12) |

**Publicar una versión (cliente + servidor).** Las versiones no tienen rama propia: salen de un tag sobre `main`. El mismo tag publica el cliente y despliega el servidor.

```bash
git checkout main && git pull
git tag v0.2.0
git push origin v0.2.0
```

Los presets de exportación están en `game/export_presets.cfg`: `Windows Desktop` → `build/cartas-online-windows.exe`, `Linux` → `build/cartas-online-linux.x86_64` y `Android` → `build/cartas-online-android.apk`. Windows y Linux salen en un único fichero (el `.pck` va dentro). Ninguno incluye `server/`, `tests/` ni GUT, y todos incluyen `game/servidor.cfg`. Para exportar en local hacen falta las plantillas de exportación de Godot 4.7.2:

```bash
cd game
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" ../build/cartas-online-windows.exe
godot --headless --path . --export-release "Linux" ../build/cartas-online-linux.x86_64
godot --headless --path . --export-debug "Android" ../build/cartas-online-android.apk
```

Para Android hacen falta además el SDK de Android, un JDK 17 y un keystore de depuración, configurados en el editor (*Editor → Configuración del editor → Exportar → Android*) o con las variables `GODOT_ANDROID_KEYSTORE_DEBUG_PATH`, `GODOT_ANDROID_KEYSTORE_DEBUG_USER` y `GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD`. El APK va firmado con ese keystore de depuración: se instala a mano, pero no vale para Google Play.

**Cambiar el servidor en línea.** Se cambia `backend_url` en `game/servidor.cfg` y se publica una versión nueva. El backend de ese servidor tiene que entregar en `GAME_SERVER_ADDRESS` la dirección pública del servidor de partida (con el puerto UDP abierto), no `localhost:9000`.

---

## 12. Despliegue en producción

Backend, PostgreSQL, servidor de partida y nginx corren en un servidor Oracle Cloud (Oracle Linux 9) con [`infra/docker-compose.prod.yml`](infra/docker-compose.prod.yml). Detalle de la arquitectura en [`docs/arquitectura.md`](docs/arquitectura.md) §4.

```text
internet ──443/TCP (HTTPS)──▶ nginx ──▶ backend:3000 ──▶ db:5432 (sin puerto publicado)
         ──80/TCP──▶ nginx (solo redirige a HTTPS y atiende el reto de Let's Encrypt)
         ──9000/UDP (ENet)──▶ game-server ──HTTP interno──▶ backend:3000
```

| Servicio | Puertos en el host | Notas |
|---|---|---|
| `db` (postgres:16) | ninguno | solo la ven los contenedores; datos en el volumen `lascuarenta_db_data` |
| `backend` | `127.0.0.1:3000` | solo local (para depurar por túnel SSH); desde fuera se entra por nginx |
| `game-server` | `9000/udp` | el cliente se conecta directo a `GAME_SERVER_ADDRESS`, sin nginx |
| `nginx` | `80`, `443` | TLS con Let's Encrypt; plantilla en [`infra/nginx/nginx.conf.template`](infra/nginx/nginx.conf.template) |

Todos con `restart: always` y healthchecks: se levantan solos si se caen y al reiniciar el servidor.

**En el servidor** todo vive en `/opt/lascuarenta`:

```text
/opt/lascuarenta/
├── .env              secretos de producción (permisos 600, NUNCA en el repo)
├── releases/<tag>/   código de cada versión desplegada (se guardan las 3 últimas)
├── current ->        enlace a la versión en marcha
├── certs/            certificado que usa nginx (autofirmado hasta pedir el de Let's Encrypt)
├── letsencrypt/      estado de certbot
└── acme/             reto HTTP-01
```

### 12.1 Preparar un servidor nuevo (una sola vez)

1. En la consola de OCI, en la *security list* (o NSG) de la subred, abrir **solo** `80/TCP`, `443/TCP` y `9000/UDP` desde `0.0.0.0/0` (el 22/TCP ya viene abierto). **No** abrir 5432 ni 3000.
2. Copiar el repo al servidor y lanzar el bootstrap, que instala Docker, crea `/opt/lascuarenta/.env` con secretos aleatorios (`openssl rand`), un certificado autofirmado provisional, el cortafuegos del host (firewalld: ssh, 80, 443, 9000/udp) y el temporizador que renueva el certificado:
   ```bash
   DOMAIN=129-151-235-232.sslip.io GAME_SERVER_ADDRESS=129.151.235.232:9000 \
     bash infra/deploy/bootstrap.sh
   ```
   Sin dominio propio sirve `<ip-con-guiones>.sslip.io`, que resuelve a esa IP. Con dominio propio, se cambia `DOMAIN` en `/opt/lascuarenta/.env`.
3. Primer despliegue: subir un tag (§12.2) o, a mano en el servidor, `bash infra/deploy/deploy.sh v0.0.0-manual <tarball>` (el tarball sale de `git archive --format=tar.gz -o release.tgz HEAD`).
4. Con los puertos ya abiertos, pedir el certificado de Let's Encrypt (luego se renueva solo cada día):
   ```bash
   bash /opt/lascuarenta/current/infra/deploy/certificado.sh
   ```

### 12.2 Actualizar (despliegue continuo por tags)

Cada tag `v*` sobre `main` despliega solo ([`.github/workflows/deploy.yml`](.github/workflows/deploy.yml)); las PR y los push a `main` **no** despliegan:

```bash
git checkout main && git pull
git tag v1.1.0
git push origin v1.1.0
```

El workflow pasa los tests del backend y, si salen en verde, sube el código del tag por SSH y lanza [`infra/deploy/deploy.sh`](infra/deploy/deploy.sh), que:

1. Actualiza los paquetes del sistema (`dnf upgrade`). Si hace falta reiniciar (kernel nuevo) lo avisa en el log, pero no reinicia solo.
2. Reconstruye las imágenes del backend y del servidor de partida (con las bases actualizadas) y baja `postgres` y `nginx` nuevos.
3. Aplica las migraciones pendientes de `backend/migrations/` con [`infra/deploy/migrar.sh`](infra/deploy/migrar.sh) (tabla `schema_migrations`). En producción **no** se usa `docker-entrypoint-initdb.d`: una migración nueva se aplica sola en el siguiente despliegue.
4. Relanza todos los servicios y comprueba `/health` por nginx. Si falla, el job sale en rojo con los logs.

Los secretos del workflow están en *Settings → Secrets and variables → Actions*: `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY` (clave SSH exclusiva para el despliegue) y `DEPLOY_KNOWN_HOSTS` (`ssh-keyscan <host>`).

**Volver a una versión anterior** (si su carpeta sigue en `releases/`):

```bash
ssh opc@<servidor> 'bash /opt/lascuarenta/releases/v0.2.0/infra/deploy/deploy.sh v0.2.0'
```

### 12.3 Operación

```bash
cd /opt/lascuarenta/current
alias dc='docker compose -p lascuarenta -f infra/docker-compose.prod.yml --env-file /opt/lascuarenta/.env'
dc ps                        # estado
dc logs -f backend           # logs (también game-server, nginx, db)
dc exec db psql -U cartas cartas_online
docker exec lascuarenta-db-1 pg_dump -U cartas cartas_online > copia.sql   # copia de seguridad
ssh -L 3000:127.0.0.1:3000 opc@<servidor>   # backend directo, sin nginx (p. ej. /api/docs)
```

El cliente se apunta al servidor con la variable `BACKEND_URL=https://<DOMAIN>/api` (por defecto `http://localhost:3000/api`).

### 12.4 Correo de recuperar contraseña (SMTP)

`POST /auth/recuperar` envía el código por correo. En local lo recoge Mailpit (§5); en producción hace falta un proveedor SMTP real. **Las credenciales van solo en `/opt/lascuarenta/.env`**, nunca en el repositorio ni en los secretos de GitHub.

1. **Elegir proveedor.** Por ejemplo, una cuenta de Gmail con verificación en 2 pasos y una [contraseña de aplicación](https://myaccount.google.com/apppasswords), o un servicio de envío (Brevo, SendGrid…). Comprobad en el proveedor el host, el puerto y los límites de envío diarios.
2. **Rellenar los `SMTP_*`** en `/opt/lascuarenta/.env` (ejemplos comentados en [`infra/.env.prod.example`](infra/.env.prod.example)):
   ```bash
   SMTP_HOST=smtp.gmail.com
   SMTP_PORT=465
   SMTP_SECURE=true          # true con el 465 (TLS directo); false con el 587 (STARTTLS)
   SMTP_USER=cuenta@gmail.com
   SMTP_PASS=<contraseña de aplicación>
   SMTP_FROM=cuenta@gmail.com
   ```
   El puerto 25 no sirve: Oracle Cloud bloquea por defecto la salida por él.
3. **Remitente y spam.** `SMTP_FROM` tiene que ser una dirección que el proveedor os deje usar (con Gmail, la propia cuenta). Si enviáis desde un dominio propio, añadid en su DNS los registros SPF y DKIM que os dé el proveedor. Con `sslip.io` no hay dominio propio: usad la dirección del proveedor.
4. **Aplicar y comprobar:**
   ```bash
   dc up -d backend                        # recrea el backend con el .env nuevo
   dc logs backend | grep -i smtp          # al arrancar dice si el servidor SMTP responde
   ```
   Después, pedid un código desde el juego («¿Has olvidado tu contraseña?») con una cuenta del equipo y comprobad que llega y que no cae en spam.

**Límites de confianza:**

- El canal REST va cifrado, porque viajan credenciales.
- El canal ENet no lleva TLS: es un juego por turnos y la identidad se valida con el token en `unirse_partida`.
- Las rutas `/interno/*` solo las llama el servidor de partida, con el secreto compartido.
- El backend no valida reglas de juego: solo guarda lo que le informa el servidor de partida.
- PostgreSQL no tiene puerto publicado y el backend solo escucha en `127.0.0.1`: desde internet solo se llega a 80/443 (nginx) y 9000/UDP.

---

## 13. Documentación

| Documento | Contenido |
|---|---|
| [`docs/analisis_funcional_app.md`](docs/analisis_funcional_app.md) | **Fuente de verdad:** convenciones (§2), modelo de datos (§4), API REST (§5), protocolo en tiempo real (§6), interfaz de los motores (§7), reglas de Guiñote (§8), Mus (§9) y Tute (§10), flujo completo (§11) |
| [`docs/arquitectura.md`](docs/arquitectura.md) | Componentes, tecnologías, entornos, despliegue, límites de confianza y escalado |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Ramas, Pull Requests, tests y Definición de Hecho |
| [`backend/openapi.yaml`](backend/openapi.yaml) | Especificación OpenAPI que se sirve en `http://localhost:3000/api/docs` |

---

## 14. Licencia

[MIT](LICENSE) © 2026 Gestion-Proyecto-Software-2026.

### Créditos

- **Icono de la aplicación** (`game/icon.png`): el as de oros de la baraja del juego sobre una tela de cachirulo dibujada con código. Detalle en [`game/client/assets/CREDITOS.md`](game/client/assets/CREDITOS.md).
- **Sonidos** ([`game/client/assets/sonidos/`](game/client/assets/sonidos/)): de [Kenney](https://kenney.nl), con licencia [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) (dominio público). La fuente de cada fichero está en [`CREDITOS.md`](game/client/assets/sonidos/CREDITOS.md). Un sonido nuevo debe tener licencia libre y añadir allí su fila.
