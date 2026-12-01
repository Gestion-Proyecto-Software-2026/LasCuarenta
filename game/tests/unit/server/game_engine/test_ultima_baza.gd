extends GutTest
## Última baza (PBI-19): lo que cada jugador recibe en `ultima_baza` de
## estado_partida (Guiñote y Tute, a 2 y a 4) y en `ultima_mano` (Mus): solo
## cartas ya jugadas o ya enseñadas, nunca las manos de los demás.

const SEMILLA := 20261201


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEMILLA
	return rng


## Los motores de bazas y los jugadores de cada mesa.
func _mesas() -> Array:
	return [
		["guinote", MotorGuinote.new(_rng()), 2],
		["guinote", MotorGuinote.new(_rng()), 4],
		["tute", MotorTute.new(_rng()), 2],
		["tute", MotorTute.new(_rng()), 4],
	]


## Juega una baza entera echando cada uno la primera carta que puede, y
## devuelve [estado, cartas echadas en orden como { jugador_id, carta_id }].
func _jugar_baza(motor: MotorDeJuego, e: EstadoGuinote) -> Array:
	var echadas: Array[Dictionary] = []
	var bazas := e.bazas_jugadas
	while e.bazas_jugadas == bazas:
		var quien := e.turno
		var cartas := motor.jugadas_validas(e, quien).filter(
			func(j: Dictionary) -> bool: return j["tipo"] == MensajesRed.JUGAR_CARTA)
		assert_false(cartas.is_empty(), "el jugador %d tiene que poder echar carta" % quien)
		var resultado := motor.aplicar_jugada(e, quien, cartas[0])
		assert_true(resultado.ok, resultado.error)
		echadas.append({"jugador_id": quien, "carta_id": cartas[0]["carta_id"]})
		e = resultado.estado
	if e.siete_pendiente != -1:
		e = motor.aplicar_jugada(e, e.siete_pendiente, {"tipo": MensajesRed.NO_CAMBIAR_SIETE}).estado
	return [e, echadas]


func test_al_empezar_no_hay_ultima_baza() -> void:
	for mesa: Array in _mesas():
		var motor: MotorDeJuego = mesa[1]
		var e := motor.iniciar(mesa[2])
		for jugador in mesa[2]:
			assert_eq(motor.vista_para_jugador(e, jugador)["ultima_baza"], {}, "%s a %d" % [mesa[0], mesa[2]])


func test_tras_una_baza_todos_ven_sus_cartas_en_orden_y_quien_la_gano() -> void:
	for mesa: Array in _mesas():
		var motor: MotorDeJuego = mesa[1]
		var n: int = mesa[2]
		var jugada := _jugar_baza(motor, motor.iniciar(n) as EstadoGuinote)
		var e: EstadoGuinote = jugada[0]
		var echadas: Array = jugada[1]
		var que := "%s a %d" % [mesa[0], n]
		assert_eq(echadas.size(), n, que)
		for jugador in n:
			var ultima: Dictionary = motor.vista_para_jugador(e, jugador)["ultima_baza"]
			assert_eq(ultima["cartas"], echadas, que + ": las cartas de la baza, en el orden en que se echaron")
			assert_eq(ultima["ganador"], e.ultima_baza["ganador"], que)
			assert_eq(ultima["ganador"], e.turno, que + ": quien la gana sale en la siguiente")


func test_la_ultima_baza_es_siempre_la_anterior() -> void:
	for mesa: Array in _mesas():
		var motor: MotorDeJuego = mesa[1]
		var primera := _jugar_baza(motor, motor.iniciar(mesa[2]) as EstadoGuinote)
		var segunda := _jugar_baza(motor, primera[0])
		var vista: Dictionary = motor.vista_para_jugador(segunda[0], 0)
		assert_eq(vista["ultima_baza"]["cartas"], segunda[1], "%s a %d" % [mesa[0], mesa[2]])
		assert_eq(vista["bazas_jugadas"], 2)


func test_la_ultima_baza_no_revela_ninguna_carta_de_las_manos() -> void:
	for mesa: Array in _mesas():
		var motor: MotorDeJuego = mesa[1]
		var n: int = mesa[2]
		var e: EstadoGuinote = _jugar_baza(motor, motor.iniciar(n) as EstadoGuinote)[0]
		var en_manos: Array[String] = []
		for mano: Array in e.manos:
			for carta: Carta in mano:
				en_manos.append(carta.id)
		for jugador in n:
			var ultima: Dictionary = motor.vista_para_jugador(e, jugador)["ultima_baza"]
			assert_eq(ultima.keys(), ["ganador", "cartas"], "solo el ganador y las cartas echadas")
			for jugada: Dictionary in ultima["cartas"]:
				assert_eq(jugada.keys(), ["jugador_id", "carta_id"])
				assert_false(en_manos.has(jugada["carta_id"]), "%s a %d: %s ya no está en ninguna mano" % [mesa[0], n, jugada["carta_id"]])


# --- Mus: no hay bazas; lo último es la mano anterior ---

## Juega hasta que acaba la primera mano: corta el mus y pasa en todo.
func _jugar_mano_de_mus(motor: MotorMus, e: EstadoMus) -> EstadoMus:
	var preferidas := [MensajesRed.NO_MUS, MensajesRed.PASAR, MensajesRed.NO_QUIERO]
	for _vuelta in 100:
		if not e.ultima_mano.is_empty():
			return e
		var jugado := false
		for jugador in e.num_jugadores:
			var validas := motor.jugadas_validas(e, jugador)
			if validas.is_empty():
				continue
			var elegida: Dictionary = validas[0]
			for jugada: Dictionary in validas:
				if preferidas.has(jugada["tipo"]):
					elegida = jugada
					break
			var resultado := motor.aplicar_jugada(e, jugador, elegida)
			assert_true(resultado.ok, resultado.error)
			e = resultado.estado
			jugado = true
			break
		assert_true(jugado, "alguien tiene que poder jugar")
	return e


func test_mus_al_empezar_no_hay_ultima_mano_y_tras_una_mano_si() -> void:
	for n in [2, 4]:
		var motor := MotorMus.new(_rng())
		var e := motor.iniciar(n) as EstadoMus
		assert_eq(motor.vista_para_jugador(e, 0)["ultima_mano"], {}, "a %d" % n)
		e = _jugar_mano_de_mus(motor, e)
		for jugador in n:
			var ultima: Dictionary = motor.vista_para_jugador(e, jugador)["ultima_mano"]
			assert_eq((ultima["manos"] as Array).size(), n, "a %d: las cartas de todos, ya enseñadas" % n)
			for mano: Array in ultima["manos"]:
				assert_eq(mano.size(), 4)
			assert_true(ultima.has("cobros"))
			assert_eq(ultima["juego_para"], -1)
