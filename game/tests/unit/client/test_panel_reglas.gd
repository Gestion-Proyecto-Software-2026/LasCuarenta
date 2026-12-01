extends GutTest
## Pantalla de reglas (PBI-18): un diálogo con una pestaña por juego que se abre
## en la del juego que se le pide y cabe en la ventana base de la mesa.

const PanelReglas := preload("res://client/ui/reglas/panel_reglas.gd")
const TextosReglas := preload("res://client/ui/reglas/textos_reglas.gd")

var panel: AcceptDialog


func before_each() -> void:
	panel = PanelReglas.new()
	add_child_autofree(panel)


func after_each() -> void:
	if is_instance_valid(panel):
		panel.hide()


func test_es_un_dialogo_de_reglas_que_se_cierra_con_volver() -> void:
	panel.mostrar()
	await wait_frames(1)
	assert_true(panel.visible)
	assert_eq(panel.title, "Reglas")
	assert_eq(panel.get_ok_button().text, "Volver")


func test_tiene_una_pestana_por_juego_con_su_resumen() -> void:
	assert_eq(panel.pestanas.get_tab_count(), 3)
	assert_eq(panel.pestanas.get_tab_title(0), "Guiñote")
	assert_eq(panel.pestanas.get_tab_title(1), "Mus")
	assert_eq(panel.pestanas.get_tab_title(2), "Tute")
	for juego in TextosReglas.JUEGOS:
		var texto: RichTextLabel = panel.textos[juego]
		assert_eq(texto.text, TextosReglas.bbcode(juego), juego)
		assert_string_contains(texto.get_parsed_text(), "Cómo se gana")


func test_se_abre_en_la_pestana_del_juego() -> void:
	panel.mostrar("mus")
	assert_eq(panel.pestanas.current_tab, 1)
	panel.hide()
	panel.mostrar("tute_dos")
	assert_eq(panel.pestanas.current_tab, 2)
	panel.hide()
	panel.mostrar()
	assert_eq(panel.pestanas.current_tab, 2, "sin juego, se queda en la que estaba")


func test_el_aviso_de_la_partida_solo_desde_la_mesa() -> void:
	panel.mostrar("guinote", true)
	assert_true(panel.nota_partida.visible)
	panel.hide()
	panel.mostrar("guinote")
	assert_false(panel.nota_partida.visible)


func test_usa_el_panel_de_cartulina_del_tema() -> void:
	var cartulina: PanelContainer = panel.find_child("PanelCartulina", true, false)
	assert_not_null(cartulina)
	assert_eq(cartulina.get_theme_stylebox("panel"), preload("res://client/ui/theme/panel_cartulina.tres"))


func test_cabe_en_la_ventana_base_de_la_mesa() -> void:
	panel.mostrar("guinote")
	await wait_frames(1)
	assert_lt(panel.size.x, 1152, "ancho: %s" % panel.size)
	assert_lt(panel.size.y, 648, "alto: %s" % panel.size)
