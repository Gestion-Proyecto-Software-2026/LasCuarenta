extends GutTest
## Abandonar una partida en curso (PBI-17): quien la deja pierde. A dos jugadores
## gana el rival al momento; a cuatro, su asiento lo juega una máquina y la partida
## sigue. No se puede volver a un asiento abandonado.

const BackendFalso := preload("res://tests/unit/server/backend_falso.gd")
const JwtDePrueba := preload("res://tests/unit/server/jwt_de_prueba.gd")

const SECRETO := "secreto_de_prueba"
const SALA := "7c9e6679-7425-40de-944b-e07fc1f90ae7"
const USUARIOS := [
	"00000000-0000-4000-8000-000000000000", "11111111-1111-4111-8111-111111111111",
	"22222222-2222-4222-8222-222222222222", "33333333-3333-4333-8333-333333333333",
]

var backend: Node
var rm: RoomManager
var enviados: Array[Dictionary] = []  # { peer, tipo, payload }


func before_each() -> void:
	backend = BackendFalso.new()
	add_child_autofree(backend)
	rm = RoomManager.new(backend, SECRETO, {"guinote": preload("res://server/game_engine/guinote/motor_guinote.gd")})
	rm.retardo_maquina_ms = 0
	add_child_autofree(rm)
	enviados.clear()
	rm.mensaje_para.connect(func(peer: int, m: Dictionary) -> void:
		enviados.append({"peer": peer, "tipo": m["tipo"], "payload": m["payload"]}))


# --- Ayudas ---

func _sala(capacidad: int) -> void:
	var participantes := []
	for i in capacidad:
		participantes.append({"usuario_id": USUARIOS[i], "posicion": i, "equipo": i % 2, "nombre_visible": "Jugador %d" % i})
	backend.salas[SALA] = {"id": SALA, "juego": "guinote", "estado": "esperando", "capacidad": capacidad,
		"creador_id": USUARIOS[0], "participantes": participantes, "maquinas": []}


func _unirse(peer: int, usuario: String) -> void:
	rm.conectar(peer)
	rm.recibir(peer, MensajesRed.crear(MensajesRed.UNIRSE_PARTIDA,
		{"usuario_id": usuario, "token": JwtDePrueba.firmar({"id": usuario}, SECRETO), "sala_id": SALA}))


## Sienta a todos (peer = 10 + asiento) y el creador empieza la partida.
func _empezar(capacidad: int) -> void:
	_sala(capacidad)
	for i in capacidad:
		_unirse(10 + i, USUARIOS[i])
	rm.recibir(10, MensajesRed.crear(MensajesRed.EMPEZAR_PARTIDA))


func _abandonar(peer: int) -> void:
	rm.recibir(peer, MensajesRed.crear(MensajesRed.ABANDONAR_PARTIDA))


func _de(peer: int, tipo: String) -> Array[Dictionary]:
	return enviados.filter(func(e: Dictionary) -> bool: return e["peer"] == peer and e["tipo"] == tipo)


# --- A dos jugadores ---

func test_a_dos_gana_el_rival_por_abandono() -> void:
	_empezar(2)
	_abandonar(11)

	assert_false(rm.salas_activas.has(SALA), "la partida terminó")
	var fin: Dictionary = _de(10, MensajesRed.PARTIDA_TERMINADA).back()["payload"]["resultado"]
	assert_eq(fin["equipo_ganador"], 0)
	assert_eq(fin["causa"], "abandono")
	assert_eq(fin["abandonaron"], [USUARIOS[1]])
	assert_true(_de(11, MensajesRed.PARTIDA_TERMINADA).is_empty(), "quien se va ya no está en la partida")


func test_el_rival_recibe_el_aviso_de_abandono() -> void:
	_empezar(2)
	_abandonar(10)

	var aviso: Dictionary = _de(11, MensajesRed.JUGADOR_ABANDONO).back()["payload"]
	assert_eq(aviso["posicion"], 0)
	assert_eq(aviso["nombre"], "Jugador 0")
	assert_false(aviso["sustituido"], "a dos no hay máquina: la partida acaba")


func test_el_abandono_se_guarda_como_derrota_del_que_se_fue() -> void:
	_empezar(2)
	_abandonar(11)

	assert_eq(backend.partidas_registradas.size(), 1)
	var guardada: Dictionary = backend.partidas_registradas[0]
	assert_eq(guardada["resultado"]["causa"], "abandono")
	assert_eq(guardada["resultado"]["abandonaron"], [USUARIOS[1]])
	assert_eq(guardada["jugadores"].size(), 2, "los dos quedan en el historial")


# --- A cuatro ---

func test_a_cuatro_su_asiento_pasa_a_una_maquina_y_la_partida_sigue() -> void:
	_empezar(4)
	_abandonar(12)

	var sala: SalaActiva = rm.salas_activas[SALA]
	assert_true(sala.es_maquina(2), "el asiento 2 lo juega una máquina")
	assert_true(rm.salas_activas.has(SALA), "la partida sigue")
	for peer in [10, 11, 13]:
		var aviso: Dictionary = _de(peer, MensajesRed.JUGADOR_ABANDONO).back()["payload"]
		assert_true(aviso["sustituido"])
		assert_eq(aviso["posicion"], 2)


func test_la_maquina_que_releva_juega_y_la_partida_llega_al_final() -> void:
	_empezar(4)
	_abandonar(12)
	var pasos := 0
	while rm.salas_activas.has(SALA) and pasos < 800:
		pasos += 1
		var sala: SalaActiva = rm.salas_activas[SALA]
		var esperados := sala.motor.jugadores_esperados(sala.estado)
		var humano := esperados.filter(func(p: int) -> bool: return not sala.es_maquina(p))
		if humano.is_empty():
			rm.comprobar_maquinas()
		else:
			var jugada := sala.motor.jugada_por_tiempo(sala.estado, humano[0])
			rm.recibir(10 + humano[0], MensajesRed.crear(jugada["tipo"], jugada))
	assert_false(rm.salas_activas.has(SALA), "la partida terminó")
	var guardada: Dictionary = backend.partidas_registradas[0]
	assert_eq(guardada["resultado"]["abandonaron"], [USUARIOS[2]])
	assert_false(guardada["resultado"].has("contra_maquina"), "el relevo no excluye la partida del ranking")
	assert_eq(guardada["jugadores"].size(), 4, "el que se fue sigue en el historial")


func test_quien_abandona_no_puede_volver_a_su_asiento() -> void:
	_empezar(4)
	_abandonar(12)
	rm.desconectar(12)
	_unirse(20, USUARIOS[2])

	assert_eq(_de(20, MensajesRed.ERROR).size(), 1, "se rechaza")
	assert_true(_de(20, MensajesRed.ESTADO_PARTIDA).is_empty())


# --- Casos que no son abandonar ---

func test_no_se_puede_abandonar_antes_de_empezar() -> void:
	_sala(2)
	_unirse(10, USUARIOS[0])
	_abandonar(10)

	assert_eq(_de(10, MensajesRed.ERROR).size(), 1)
	assert_eq(rm.salas_activas[SALA].abandonaron, [] as Array[String])


func test_sin_sala_se_rechaza() -> void:
	rm.conectar(10)
	_abandonar(10)

	assert_eq(_de(10, MensajesRed.ERROR).size(), 1)


func test_cerrar_el_programa_no_es_abandonar() -> void:
	_empezar(2)
	rm.desconectar(11)

	var sala: SalaActiva = rm.salas_activas[SALA]
	assert_eq(sala.abandonaron, [] as Array[String])
	assert_false(sala.es_maquina(1), "sigue siendo su asiento (modo ausente)")
