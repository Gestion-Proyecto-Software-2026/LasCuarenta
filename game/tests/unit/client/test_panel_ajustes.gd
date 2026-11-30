extends GutTest
## Panel de ajustes del cliente (PBI-21 y PBI-22): las casillas del sonido y
## de las animaciones reflejan su ajuste y al pulsarlas lo cambian (y se guarda).
## Con unos ajustes de prueba en un fichero temporal, nunca con los de verdad.

const PanelAjustes := preload("res://client/ui/ajustes/panel_ajustes.gd")
const AjustesScript := preload("res://client/autoload/ajustes.gd")
const RUTA := "user://test_ajustes_panel.cfg"

var ajustes: Node
var panel: AcceptDialog


func before_each() -> void:
	ajustes = AjustesScript.new()
	ajustes.ruta = RUTA
	add_child_autofree(ajustes)


func after_each() -> void:
	if is_instance_valid(panel):
		panel.hide()
	if FileAccess.file_exists(RUTA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA))


func _abrir() -> void:
	panel = PanelAjustes.new()
	panel.ajustes = ajustes
	add_child_autofree(panel)
	panel.popup_centered()
	await wait_frames(1)


func test_es_un_dialogo_de_ajustes_que_se_abre() -> void:
	await _abrir()
	assert_true(panel.visible)
	assert_eq(panel.title, "Ajustes")
	assert_eq(panel.get_ok_button().text, "Cerrar")
	assert_eq(panel.casilla_sonido.text, "Sonido")


func test_la_casilla_refleja_el_ajuste() -> void:
	await _abrir()
	assert_true(panel.casilla_sonido.button_pressed)
	panel.hide()
	ajustes.sonido = false
	panel.popup_centered()
	assert_false(panel.casilla_sonido.button_pressed, "se vuelve a leer al abrirse")


func test_pulsar_la_casilla_cambia_y_guarda_el_ajuste() -> void:
	await _abrir()
	panel.casilla_sonido.button_pressed = false
	assert_false(ajustes.sonido)
	assert_true(FileAccess.file_exists(RUTA), "se guarda sin tener que confirmar")
	panel.casilla_sonido.button_pressed = true
	assert_true(ajustes.sonido)


func test_leer_los_ajustes_no_los_vuelve_a_guardar() -> void:
	ajustes.sonido = false
	await _abrir()
	assert_false(panel.casilla_sonido.button_pressed)
	assert_false(FileAccess.file_exists(RUTA))


func test_cerrar_lo_oculta() -> void:
	await _abrir()
	panel.get_ok_button().pressed.emit()
	assert_false(panel.visible)


## La ventana base del juego es de 1152×648 (en headless es mucho menor, así
## que se compara con esa). Un texto partido en líneas sin ancho fijo hacía que
## al abrirlo por segunda vez pidiera más de 1200 px de alto.
func test_cabe_en_la_ventana_base_al_abrirlo_otra_vez() -> void:
	var tamanos := []
	for vez in 2:
		await _abrir_o_reabrir()
		tamanos.append(panel.size)
		assert_lt(panel.size.x, 1152, "vez %d: ancho %s" % [vez + 1, panel.size])
		assert_lt(panel.size.y, 648, "vez %d: alto %s" % [vez + 1, panel.size])
		panel.hide()
	assert_eq(tamanos[1], tamanos[0], "abrirlo otra vez no lo agranda")


func _abrir_o_reabrir() -> void:
	if is_instance_valid(panel) and panel.is_inside_tree():
		panel.popup_centered()
		await wait_frames(1)
	else:
		await _abrir()


# --- Animaciones (PBI-22) ---

func test_hay_una_casilla_de_animaciones_debajo_del_sonido() -> void:
	await _abrir()
	assert_eq(panel.casilla_animaciones.text, "Animaciones")
	assert_gt(panel.casilla_animaciones.get_index(), panel.casilla_sonido.get_index())


func test_la_casilla_de_animaciones_refleja_el_ajuste() -> void:
	await _abrir()
	assert_true(panel.casilla_animaciones.button_pressed)
	panel.hide()
	ajustes.animaciones = false
	panel.popup_centered()
	assert_false(panel.casilla_animaciones.button_pressed, "se vuelve a leer al abrirse")


func test_pulsar_la_casilla_de_animaciones_cambia_y_guarda_el_ajuste() -> void:
	await _abrir()
	panel.casilla_animaciones.button_pressed = false
	assert_false(ajustes.animaciones)
	assert_true(ajustes.sonido, "el sonido no se toca")
	assert_true(FileAccess.file_exists(RUTA), "se guarda sin tener que confirmar")
	panel.casilla_animaciones.button_pressed = true
	assert_true(ajustes.animaciones)


# --- Reverso de las cartas (PBI-23) ---

func test_hay_un_boton_por_reverso_con_su_imagen() -> void:
	await _abrir()

	assert_eq(panel.botones_reverso.size(), Reversos.IDS.size())
	for id: String in Reversos.IDS:
		var boton: Button = panel.botones_reverso[id]
		assert_not_null(boton.icon, "el reverso %s tiene vista previa" % id)
		assert_eq(boton.text, Reversos.NOMBRES[id])


func test_el_reverso_elegido_sale_marcado() -> void:
	ajustes.poner_reverso("liso")
	await _abrir()

	assert_true((panel.botones_reverso["liso"] as Button).button_pressed)
	assert_false((panel.botones_reverso["clasico"] as Button).button_pressed)


func test_pulsar_un_reverso_lo_cambia_y_lo_guarda() -> void:
	await _abrir()

	(panel.botones_reverso["cachirulo"] as Button).pressed.emit()

	assert_eq(ajustes.reverso, "cachirulo")
	var otra: Node = AjustesScript.new()
	otra.ruta = RUTA
	add_child_autofree(otra)
	assert_eq(otra.reverso, "cachirulo", "se recuerda")
