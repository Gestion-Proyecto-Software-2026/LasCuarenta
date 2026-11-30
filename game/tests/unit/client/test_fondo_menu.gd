extends GutTest
## El fondo de los menús (PBI-23): el tapete y un abanico con los reversos en la
## esquina, sin tocar el ratón: los paneles de cada pantalla van encima.

const FONDO := preload("res://client/ui/fondo/fondo_menu.tscn")
const MENUS := [
	"res://client/ui/login/login.tscn", "res://client/ui/lobby/lobby.tscn", "res://client/ui/espera/espera.tscn",
	"res://client/ui/historial/historial.tscn", "res://client/ui/ranking/ranking.tscn",
	"res://client/ui/recuperar/recuperar.tscn", "res://client/ui/registro/registro.tscn",
]


func test_el_abanico_lleva_todos_los_reversos() -> void:
	var fondo: Control = FONDO.instantiate()
	add_child_autofree(fondo)
	await wait_frames(1)

	var abanico: Control = fondo.get_node("Abanico")
	var cartas := abanico.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Reverso_"))
	assert_eq(cartas.size(), Reversos.IDS.size(), "una carta por reverso")
	assert_eq(Reversos.IDS.size(), 6, "una mano de seis reversos")
	for id: String in Reversos.IDS:
		assert_not_null(abanico.get_node_or_null("Reverso_%s" % id), id)


func test_el_fondo_lleva_el_panuelo_y_la_cinta_con_su_imagen() -> void:
	var fondo: Control = FONDO.instantiate()
	add_child_autofree(fondo)
	await wait_frames(1)

	for nombre in ["Cachirulo", "Cinta"]:
		assert_not_null((fondo.get_node(nombre) as TextureRect).texture, nombre)


func test_el_fondo_no_recibe_el_ratón() -> void:
	var fondo: Control = FONDO.instantiate()
	add_child_autofree(fondo)
	await wait_frames(1)

	assert_eq(fondo.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq((fondo.get_node("Abanico") as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)
	for nombre in ["Tapete", "Cachirulo", "Cinta"]:
		assert_eq((fondo.get_node(nombre) as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, nombre)


func test_todos_los_menus_usan_el_fondo_nuevo() -> void:
	for ruta: String in MENUS:
		var texto := FileAccess.get_file_as_string(ruta)
		assert_true(texto.contains("fondo_menu.tscn"), "%s lleva el fondo de los menús" % ruta)
