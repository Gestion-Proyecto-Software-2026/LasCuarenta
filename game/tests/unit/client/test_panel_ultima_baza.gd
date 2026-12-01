extends GutTest
## "Última baza" de la mesa (PBI-19): el diálogo pinta las cartas de la baza
## anterior con quién las echó y quién la ganó; en el Mus, la última mano.

const PanelUltimaBaza := preload("res://client/ui/mesa/panel_ultima_baza.gd")

const NOMBRES_4 := ["Ana", "Luis", "Marta", "Pablo"]
const BAZA := {
	"ganador": 2,
	"cartas": [
		{"jugador_id": 1, "carta_id": "copas_4"},
		{"jugador_id": 2, "carta_id": "copas_1"},
		{"jugador_id": 3, "carta_id": "copas_7"},
		{"jugador_id": 0, "carta_id": "bastos_2"},
	],
}
const MANO_MUS := {
	"mano": 1,
	"manos": [
		["oros_12", "copas_12", "bastos_1", "espadas_4"],
		["oros_3", "copas_5", "bastos_6", "espadas_7"],
	],
	"lances": [],
	"cobros": [{"lance": "grande", "equipo": 0, "piedras": 1}],
	"juego_para": -1,
}

var panel: AcceptDialog


func before_each() -> void:
	panel = PanelUltimaBaza.new()
	add_child_autofree(panel)


func after_each() -> void:
	if is_instance_valid(panel):
		panel.hide()


func test_el_titulo_depende_del_juego() -> void:
	assert_eq(PanelUltimaBaza.titulo("guinote"), "Última baza")
	assert_eq(PanelUltimaBaza.titulo("tute_dos"), "Última baza")
	assert_eq(PanelUltimaBaza.titulo("mus"), "Última mano")


func test_solo_hay_ultima_cuando_el_estado_la_trae() -> void:
	assert_false(PanelUltimaBaza.hay_ultima("guinote", {"ultima_baza": {}}))
	assert_false(PanelUltimaBaza.hay_ultima("guinote", {}))
	assert_true(PanelUltimaBaza.hay_ultima("tute", {"ultima_baza": BAZA}))
	assert_false(PanelUltimaBaza.hay_ultima("mus", {"ultima_mano": {}}))
	assert_true(PanelUltimaBaza.hay_ultima("mus", {"ultima_mano": MANO_MUS}))


func test_quien_la_gano() -> void:
	assert_eq(PanelUltimaBaza.texto_ganador(BAZA, NOMBRES_4), "La ganó J3 · Marta (la pareja A (Ana y Marta))")
	assert_eq(PanelUltimaBaza.texto_ganador({"ganador": 1, "cartas": []}, ["Ana", ""]), "La ganó J2")


func test_pinta_las_cartas_en_el_orden_en_que_se_echaron() -> void:
	panel.mostrar("guinote", {"ultima_baza": BAZA}, NOMBRES_4)
	await wait_frames(1)
	assert_true(panel.visible)
	assert_eq(panel.title, "Última baza")
	var fila: HBoxContainer = panel.find_child("Cartas", true, false)
	var nombres: Array = fila.get_children().map(func(c: Node) -> String: return c.name)
	assert_eq(nombres, ["Carta_copas_4", "Carta_copas_1", "Carta_copas_7", "Carta_bastos_2"])
	var etiqueta: Label = fila.get_child(1).get_child(1)
	assert_eq(etiqueta.text, "J3 · Marta")
	assert_not_null((fila.get_child(1).find_child("copas_1", true, false) as TextureRect).texture)
	assert_eq((panel.find_child("Ganador", true, false) as Label).text, PanelUltimaBaza.texto_ganador(BAZA, NOMBRES_4))


func test_sin_ultima_baza_no_se_abre() -> void:
	panel.mostrar("guinote", {"ultima_baza": {}}, NOMBRES_4)
	assert_false(panel.visible)


func test_al_volver_a_abrir_pinta_la_baza_nueva() -> void:
	panel.mostrar("guinote", {"ultima_baza": BAZA}, NOMBRES_4)
	panel.hide()
	var otra := {"ganador": 0, "cartas": [{"jugador_id": 0, "carta_id": "oros_1"}, {"jugador_id": 1, "carta_id": "oros_2"}]}
	panel.mostrar("guinote", {"ultima_baza": otra}, ["Ana", "Luis"])
	await wait_frames(1)
	var fila: HBoxContainer = panel.find_child("Cartas", true, false)
	assert_eq(fila.get_child_count(), 2)
	assert_eq(panel.find_children("Cartas", "", true, false).size(), 1, "no se quedan las de antes")


func test_mus_ensena_las_cartas_de_todos_y_los_cobros() -> void:
	panel.mostrar("mus", {"ultima_mano": MANO_MUS}, ["Ana", "Luis"])
	await wait_frames(1)
	assert_eq(panel.title, "Última mano")
	for asiento in 2:
		var fila: HBoxContainer = panel.find_child("Mano_%d" % asiento, true, false)
		assert_not_null(fila)
		assert_eq(fila.get_child_count(), 5, "nombre y 4 cartas")
	assert_eq((panel.find_child("Mano_1", true, false).get_child(0) as Label).text, "J2 · Luis (mano)")
	assert_eq((panel.find_child("Cobros", true, false) as Label).text, "Grande: Ana +1")


func test_mus_juego_para() -> void:
	var mano := MANO_MUS.duplicate(true)
	mano["juego_para"] = 1
	mano["cobros"] = []
	assert_eq(PanelUltimaBaza.texto_cobros(mano, ["Ana", "Luis"]), "Nadie cobró nada.\n¡Juego para Luis!")
