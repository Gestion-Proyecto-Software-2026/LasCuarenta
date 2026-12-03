extends GutTest
## En el móvil (EscalaPantalla.factor = 2) los menús van al doble, pero en la
## mesa solo crecen los botones y las ventanas: las cartas se ven como siempre.

const PARTIDA_MESA := preload("res://client/ui/mesa/partida_mesa.tscn")
const ClienteRedFalso := preload("res://tests/unit/client/cliente_red_falso.gd")
const TapeteMesa := preload("res://client/ui/mesa/tapete_mesa.gd")
const EscalaPantallaScript := preload("res://client/autoload/escala_pantalla.gd")

const JUGADORES_2 := [
	{"usuario_id": "u0", "posicion": 0, "equipo": 0, "nombre": "Ana"},
	{"usuario_id": "u1", "posicion": 1, "equipo": 1, "nombre": "Luis"},
]
const GUINOTE := {
	"fase": "robo", "dador": 1, "turno": 0, "palo_triunfo": "oros", "pinta": "oros_5",
	"cartas_en_mazo": 28,
	"mi_mano": ["oros_1", "copas_12", "copas_10", "bastos_10", "espadas_3", "oros_7"],
	"cartas_por_jugador": [6, 6], "baza_actual": [], "ultima_baza": {},
	"bazas_por_equipo": [0, 0], "bazas_jugadas": 0, "cantes": [], "tute": {},
	"esperando_cambio_siete": -1, "capote": -1, "mano": "idas", "tanteo_idas": [],
	"ultima_jugada": {},
	"jugadas_validas": [
		{"tipo": "jugar_carta", "carta_id": "oros_1"},
		{"tipo": "cantar", "palo": "copas"},
		{"tipo": "cambiar_siete"},
	],
}

var partida: Control
var _factor_previo: float


func before_each() -> void:
	_factor_previo = EscalaPantalla.factor
	EscalaPantalla.aplicar(2.0)


func after_each() -> void:
	EscalaPantalla.aplicar(_factor_previo)


func _abrir() -> void:
	var red = ClienteRedFalso.new()
	red.config = {"sala_id": "s1", "juego": "guinote", "tu_posicion": 0, "jugadores": JUGADORES_2}
	red.ultimo_estado = GUINOTE
	add_child_autofree(red)
	partida = PARTIDA_MESA.instantiate()
	partida.red = red
	add_child_autofree(partida)
	await wait_frames(2)


func _rect_visible(control: Control) -> Rect2:
	return control.get_global_transform() * Rect2(Vector2.ZERO, control.size)


func test_la_mesa_quita_el_doble_y_lo_devuelve_al_salir() -> void:
	await _abrir()
	assert_eq(get_tree().root.content_scale_factor, 1.0, "la mesa no se agranda entera")
	partida.free()
	assert_eq(get_tree().root.content_scale_factor, 2.0, "al volver a los menús, otra vez al doble")


func test_las_cartas_no_cambian_de_tamano() -> void:
	await _abrir()
	var mano: Array = partida.tapete.cartas_en_mano
	assert_eq(mano.size(), 6)
	for carta in mano:
		assert_eq(carta.escala_base, TapeteMesa.ESCALA_MESA)


func test_los_botones_de_la_mesa_crecen_sin_salirse() -> void:
	await _abrir()
	var tam := partida.get_viewport_rect().size
	var abandonar: Button = partida.find_child("BotonAbandonar", true, false)
	var reglas: Button = partida.find_child("BotonReglas", true, false)
	var ultima: Button = partida.find_child("BotonUltimaBaza", true, false)
	for boton: Button in [abandonar, reglas, ultima]:
		assert_eq(boton.scale, Vector2(2, 2), "%s al doble" % boton.name)
		var rect := _rect_visible(boton)
		assert_true(Rect2(Vector2.ZERO, tam).encloses(rect), "%s cabe en la pantalla" % boton.name)
	assert_false(_rect_visible(reglas).intersects(_rect_visible(abandonar)), "el ? no pisa Abandonar")


func test_los_botones_de_accion_no_tapan_la_mano_ni_se_salen() -> void:
	await _abrir()
	var tam := partida.get_viewport_rect().size
	var caja: Control = partida.tapete.find_child("Acciones", true, false)
	assert_not_null(caja)
	assert_gt(caja.get_child_count(), 0)
	var rect := _rect_visible(caja)
	assert_lte(rect.end.x, tam.x, "no se sale por la derecha")
	assert_gte(rect.position.x, tam.x / 2.0 + 200.0, "a la derecha de la mano")
	assert_false(rect.intersects(_rect_visible(partida.find_child("BotonUltimaBaza", true, false))),
		"no pisa Última baza")


func test_el_dialogo_de_abandonar_se_abre_agrandado() -> void:
	await _abrir()
	partida._on_boton_abandonar_pressed()
	await wait_frames(2)
	var dialogo: Window = partida.find_child("DialogoAbandonar", true, false)
	assert_true(dialogo.visible)
	assert_gt(dialogo.content_scale_factor, 1.0)
	dialogo.hide()
	partida._on_boton_abandonar_pressed()
	await wait_frames(2)
	assert_eq(Vector2(dialogo.size), (Vector2(dialogo.get_contents_minimum_size()) * dialogo.content_scale_factor).ceil(),
		"al reabrirlo no crece más")
	dialogo.hide()


func test_una_ventana_crece_solo_hasta_donde_cabe() -> void:
	assert_eq(EscalaPantallaScript.factor_ventana(Vector2(300, 100), Vector2(1000, 600), 2.0), 2.0)
	assert_almost_eq(EscalaPantallaScript.factor_ventana(Vector2(600, 100), Vector2(900, 600), 2.0), 1.5, 0.001)
	assert_eq(EscalaPantallaScript.factor_ventana(Vector2(700, 600), Vector2(900, 550), 2.0), 1.0, "nunca más pequeña")
