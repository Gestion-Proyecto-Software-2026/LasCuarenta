extends AcceptDialog
## Pantalla de reglas (PBI-18): una pestaña por juego (Guiñote, Mus y Tute) con
## el resumen de textos_reglas.gd. Se abre desde el lobby (botón "Reglas") y
## desde la mesa (botón "?"). Es un diálogo encima de la pantalla, no otra
## escena: en la mesa la partida sigue (conexión, estado y cuenta atrás) y al
## cerrarlo se vuelve a ella tal cual. Construido en código, como panel_ajustes.gd,
## con el panel de cartulina y los colores del tema del cliente (ui/theme).

const TextosReglas := preload("res://client/ui/reglas/textos_reglas.gd")
const ESTILO_PANEL := preload("res://client/ui/theme/panel_cartulina.tres")
const FUENTE_TITULO := preload("res://client/ui/theme/fuente_titulo_bold.tres")
## Los colores del texto del tema: tinta y marrón de los botones de enlace.
const COLOR_TINTA := Color(0.106, 0.086, 0.071, 1)
const COLOR_MARRON := Color(0.267, 0.157, 0.078, 1)
const COLOR_DORADO := Color(0.722, 0.525, 0.043, 1)
## Fondo del texto (un poco más claro que la cartulina) y de las pestañas no elegidas.
const COLOR_PAPEL := Color(0.992, 0.976, 0.925, 1)
const COLOR_PESTANA := Color(0.851, 0.788, 0.635, 1)

## Lo justo para que quepa en la ventana base de la mesa (1152x648).
const TAMANO_TEXTO := Vector2(560, 330)

## Las pestañas, una por juego en el orden de TextosReglas.JUEGOS.
var pestanas: TabContainer
## El texto de cada juego: id del juego -> RichTextLabel.
var textos: Dictionary = {}
## Aviso de que la partida sigue: solo se ve si se abre desde la mesa.
var nota_partida: Label


func _ready() -> void:
	title = "Reglas"
	ok_button_text = "Volver"
	_construir()


## Abre el diálogo en la pestaña de [param juego] ("guinote", "mus", "tute" o
## "tute_dos", como lo llama la mesa). Sin juego, en la que estuviera.
## [param en_partida]: se abre desde la mesa, con la partida en marcha.
func mostrar(juego: String = "", en_partida := false) -> void:
	if not juego.is_empty():
		pestanas.current_tab = TextosReglas.pestana_de(juego)
	nota_partida.visible = en_partida
	popup_centered()


func _construir() -> void:
	var panel := PanelContainer.new()
	panel.name = "PanelCartulina"
	panel.add_theme_stylebox_override("panel", ESTILO_PANEL)
	add_child(panel)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	panel.add_child(columna)

	var titulo := Label.new()
	titulo.name = "Titulo"
	titulo.text = "REGLAS"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_override("font", FUENTE_TITULO)
	titulo.add_theme_font_size_override("font_size", 24)
	titulo.add_theme_color_override("font_color", COLOR_TINTA)
	columna.add_child(titulo)

	pestanas = TabContainer.new()
	pestanas.name = "Pestanas"
	_estilar_pestanas()
	columna.add_child(pestanas)
	for juego in TextosReglas.JUEGOS:
		var texto := RichTextLabel.new()
		# El nombre del hijo es el título de la pestaña.
		texto.name = TextosReglas.nombre(juego)
		texto.bbcode_enabled = true
		texto.text = TextosReglas.bbcode(juego)
		texto.custom_minimum_size = TAMANO_TEXTO
		texto.scroll_active = true
		texto.selection_enabled = true
		texto.add_theme_font_size_override("normal_font_size", 15)
		texto.add_theme_font_size_override("bold_font_size", 16)
		texto.add_theme_color_override("default_color", COLOR_TINTA)
		pestanas.add_child(texto)
		textos[juego] = texto

	nota_partida = Label.new()
	nota_partida.name = "NotaPartida"
	nota_partida.text = "La partida sigue mientras lees: vuelve a tiempo si te toca."
	nota_partida.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nota_partida.add_theme_font_size_override("font_size", 12)
	nota_partida.add_theme_color_override("font_color", COLOR_MARRON)
	nota_partida.visible = false
	columna.add_child(nota_partida)


## Pestañas en los colores de la cartulina: la elegida, del color del papel y
## con el borde marrón; las otras, algo más oscuras.
func _estilar_pestanas() -> void:
	pestanas.add_theme_stylebox_override("panel", _caja(COLOR_PAPEL, 12))
	pestanas.add_theme_stylebox_override("tab_selected", _caja(COLOR_PAPEL, 6))
	pestanas.add_theme_stylebox_override("tab_unselected", _caja(COLOR_PESTANA, 6))
	pestanas.add_theme_stylebox_override("tab_hovered", _caja(COLOR_PESTANA.lightened(0.3), 6))
	pestanas.add_theme_color_override("font_selected_color", COLOR_TINTA)
	pestanas.add_theme_color_override("font_unselected_color", COLOR_MARRON)
	pestanas.add_theme_color_override("font_hovered_color", COLOR_DORADO)
	pestanas.add_theme_font_override("font", FUENTE_TITULO)
	pestanas.add_theme_font_size_override("font_size", 15)


func _caja(fondo: Color, margen: float) -> StyleBoxFlat:
	var caja := StyleBoxFlat.new()
	caja.bg_color = fondo
	caja.border_color = COLOR_MARRON
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(6)
	caja.set_content_margin_all(margen)
	caja.content_margin_left = margen * 1.5
	caja.content_margin_right = margen * 1.5
	return caja
