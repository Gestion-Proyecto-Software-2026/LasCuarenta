extends AcceptDialog
## Panel de ajustes del cliente (PBI-21 y PBI-22): una casilla por ajuste del autoload
## Ajustes, que se guarda en cuanto se pulsa (no hay que confirmar nada; el
## botón solo cierra). Se abre desde el lobby (botón "Ajustes") y desde la mesa
## (botón "Ajustes" del chat). Construido en código, como chat_mesa.gd.

const ANCHO := 300.0

## Inyectable en tests (una instancia de ajustes.gd con una ruta temporal).
var ajustes = Ajustes

## "Sonido": si suenan las cartas y el aviso de turno (PBI-21).
var casilla_sonido: CheckButton
## "Animaciones": si las cartas vuelan por la mesa (PBI-22).
var casilla_animaciones: CheckButton
## Un botón por reverso, con su imagen (PBI-23): id -> botón.
var botones_reverso: Dictionary = {}

## Donde van las casillas, una debajo de otra.
var _casillas: VBoxContainer


func _ready() -> void:
	title = "Ajustes"
	ok_button_text = "Cerrar"
	_construir()
	# Se lee al abrirse: el ajuste ha podido cambiar desde otra pantalla.
	about_to_popup.connect(leer_ajustes)
	leer_ajustes()


## Pone las casillas como están los ajustes, sin volver a guardarlos.
func leer_ajustes() -> void:
	casilla_sonido.set_pressed_no_signal(ajustes.sonido)
	casilla_animaciones.set_pressed_no_signal(ajustes.animaciones)
	if botones_reverso.has(ajustes.reverso):
		(botones_reverso[ajustes.reverso] as Button).set_pressed_no_signal(true)


func _on_sonido_cambiado(activado: bool) -> void:
	ajustes.poner_sonido(activado)


func _on_animaciones_cambiado(activadas: bool) -> void:
	ajustes.poner_animaciones(activadas)


func _on_reverso_elegido(id: String) -> void:
	ajustes.poner_reverso(id)


func _construir() -> void:
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	columna.custom_minimum_size = Vector2(ANCHO, 0)
	add_child(columna)

	_casillas = VBoxContainer.new()
	_casillas.name = "Casillas"
	columna.add_child(_casillas)
	casilla_sonido = _crear_casilla("CasillaSonido", "Sonido", "Las cartas al repartir, robar y jugarlas, y un aviso cuando te toca.")
	casilla_sonido.toggled.connect(_on_sonido_cambiado)
	casilla_animaciones = _crear_casilla("CasillaAnimaciones", "Animaciones", "Las cartas vuelan del mazo al repartir y robar, y al cambiar el siete. Se saltan pulsando en la mesa.")
	casilla_animaciones.toggled.connect(_on_animaciones_cambiado)

	var titulo_reverso := Label.new()
	titulo_reverso.text = "Reverso de las cartas"
	columna.add_child(titulo_reverso)
	var fila := HBoxContainer.new()
	fila.name = "Reversos"
	fila.add_theme_constant_override("separation", 6)
	columna.add_child(fila)
	var grupo := ButtonGroup.new()
	for id in Reversos.IDS:
		var boton := Button.new()
		boton.name = "Reverso_%s" % id
		boton.toggle_mode = true
		boton.button_group = grupo
		boton.text = Reversos.NOMBRES[id]
		boton.icon = Reversos.textura(id)
		boton.expand_icon = true
		boton.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		boton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		boton.custom_minimum_size = Vector2(66, 112)
		boton.add_theme_font_size_override("font_size", 11)
		boton.tooltip_text = "Reverso %s" % Reversos.NOMBRES[id]
		boton.pressed.connect(_on_reverso_elegido.bind(id))
		fila.add_child(boton)
		botones_reverso[id] = boton

	var nota := Label.new()
	nota.text = "Se guardan en este ordenador y se recuerdan al volver a abrir el juego."
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Con un ancho fijo: un texto que se parte en líneas sin ancho mínimo pide
	# muchísimo alto y el diálogo se abre fuera de la ventana.
	nota.custom_minimum_size = Vector2(ANCHO, 0)
	nota.add_theme_font_size_override("font_size", 12)
	nota.modulate = Color(1, 1, 1, 0.7)
	columna.add_child(nota)


func _crear_casilla(nombre: String, texto: String, ayuda: String) -> CheckButton:
	var casilla := CheckButton.new()
	casilla.name = nombre
	casilla.text = texto
	casilla.tooltip_text = ayuda
	_casillas.add_child(casilla)
	return casilla
