extends AcceptDialog
## "Última baza" de la mesa (PBI-19): las cartas de la baza anterior, en el
## orden en que se echaron, con quién echó cada una y quién se la llevó. Sale de
## `ultima_baza` de estado_partida (docs/analisis_funcional_app.md §6), que solo
## trae cartas ya jugadas, nunca las manos de nadie.
##
## El Mus no tiene bazas: lo que se ve es la última mano (`ultima_mano`), con
## las cartas de todos, que ya se enseñaron al terminarla, y lo que cobró cada
## pareja.
##
## Un diálogo encima de la mesa, como las reglas o los ajustes: la partida sigue
## mientras está abierto.

const Tapete := preload("res://client/ui/mesa/tapete_mesa.gd")
const Textos := preload("res://client/ui/mesa/textos_mesa.gd")
const ChatMesa := preload("res://client/ui/mesa/chat_mesa.gd")

const TAMANO_CARTA := Vector2(70, 107)
const TAMANO_CARTA_MUS := Vector2(46, 70)

## Donde se pintan las cartas; se rehace cada vez que se abre.
var contenido: VBoxContainer


func _ready() -> void:
	ok_button_text = "Volver"
	contenido = VBoxContainer.new()
	contenido.name = "Contenido"
	contenido.add_theme_constant_override("separation", 10)
	add_child(contenido)


## El nombre del botón y del diálogo para [param juego] (como lo llama la mesa).
static func titulo(juego: String) -> String:
	return "Última mano" if juego == "mus" else "Última baza"


## Si en [param vista] hay algo que enseñar: no lo hay al empezar la partida
## (ni al empezar la vuelta, que se reparte de nuevo).
static func hay_ultima(juego: String, vista: Dictionary) -> bool:
	var clave := "ultima_mano" if juego == "mus" else "ultima_baza"
	var ultima: Variant = vista.get(clave, {})
	return ultima is Dictionary and not (ultima as Dictionary).is_empty()


## "La ganó J2 · Luis" (a 4, con su pareja).
static func texto_ganador(ultima_baza: Dictionary, nombres: Array) -> String:
	var ganador: int = ultima_baza.get("ganador", -1)
	var texto := "La ganó %s" % _etiqueta(ganador, nombres)
	if nombres.size() == 4 and ganador >= 0:
		texto += " (%s)" % Textos.nombre_equipo(ganador % 2, nombres)
	return texto


## Lo que cobró cada pareja en la última mano del Mus, un lance por línea.
static func texto_cobros(ultima_mano: Dictionary, nombres: Array) -> String:
	var lineas := PackedStringArray()
	for cobro: Dictionary in ultima_mano.get("cobros", []):
		lineas.append("%s: %s +%d" % [str(cobro.get("lance", "")).capitalize(),
			Textos.nombre_equipo(cobro.get("equipo", -1), nombres), cobro.get("piedras", 0)])
	if lineas.is_empty():
		lineas.append("Nadie cobró nada.")
	var juego_para: int = ultima_mano.get("juego_para", -1)
	if juego_para != -1:
		lineas.append("¡Juego para %s!" % Textos.nombre_equipo(juego_para, nombres))
	return "\n".join(lineas)


## Pinta lo último de [param vista] y abre el diálogo. Si no hay nada, no se abre.
func mostrar(juego: String, vista: Dictionary, nombres: Array) -> void:
	if not hay_ultima(juego, vista):
		return
	title = titulo(juego)
	for hijo in contenido.get_children():
		contenido.remove_child(hijo)
		hijo.queue_free()
	if juego == "mus":
		_pintar_mano(vista["ultima_mano"], nombres)
	else:
		_pintar_baza(vista["ultima_baza"], nombres)
	reset_size()
	popup_centered()


func _pintar_baza(ultima: Dictionary, nombres: Array) -> void:
	var fila := HBoxContainer.new()
	fila.name = "Cartas"
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 12)
	contenido.add_child(fila)
	var ganador: int = ultima.get("ganador", -1)
	for jugada: Dictionary in ultima.get("cartas", []):
		var asiento: int = jugada.get("jugador_id", -1)
		var columna := VBoxContainer.new()
		columna.name = "Carta_%s" % jugada.get("carta_id", "")
		columna.alignment = BoxContainer.ALIGNMENT_CENTER
		var marco := PanelContainer.new()
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = Color(0, 0, 0, 0)
		estilo.set_content_margin_all(3)
		estilo.set_corner_radius_all(6)
		if asiento == ganador:
			estilo.border_color = Tapete.COLOR_TURNO
			estilo.set_border_width_all(3)
		marco.add_theme_stylebox_override("panel", estilo)
		marco.add_child(_imagen(jugada.get("carta_id", ""), TAMANO_CARTA))
		columna.add_child(marco)
		columna.add_child(_texto(_etiqueta(asiento, nombres), Tapete.COLOR_PAREJA[asiento % 2] if asiento >= 0 else Color.WHITE))
		fila.add_child(columna)
	var pie := _texto(texto_ganador(ultima, nombres), Tapete.COLOR_TURNO)
	pie.name = "Ganador"
	contenido.add_child(pie)


func _pintar_mano(ultima: Dictionary, nombres: Array) -> void:
	var manos: Array = ultima.get("manos", [])
	for asiento in manos.size():
		var fila := HBoxContainer.new()
		fila.name = "Mano_%d" % asiento
		fila.add_theme_constant_override("separation", 6)
		var nombre := _texto(_etiqueta(asiento, nombres), Tapete.COLOR_PAREJA[asiento % 2])
		nombre.custom_minimum_size = Vector2(110, 0)
		if asiento == ultima.get("mano", -1):
			nombre.text += " (mano)"
		fila.add_child(nombre)
		for id: String in manos[asiento]:
			fila.add_child(_imagen(id, TAMANO_CARTA_MUS))
		contenido.add_child(fila)
	var pie := _texto(texto_cobros(ultima, nombres), Tapete.COLOR_TURNO)
	pie.name = "Cobros"
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	contenido.add_child(pie)


static func _etiqueta(asiento: int, nombres: Array) -> String:
	var nombre := str(nombres[asiento]) if asiento >= 0 and asiento < nombres.size() else ""
	return ChatMesa.etiqueta_de(asiento, nombre)


func _imagen(carta_id: String, tamano: Vector2) -> TextureRect:
	var imagen := TextureRect.new()
	imagen.name = carta_id
	if ResourceLoader.exists(Tapete.RUTA_CARTAS % carta_id):
		imagen.texture = load(Tapete.RUTA_CARTAS % carta_id)
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen.custom_minimum_size = tamano
	imagen.tooltip_text = carta_id
	return imagen


func _texto(texto: String, color: Color) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.add_theme_font_size_override("font_size", 15)
	return etiqueta
