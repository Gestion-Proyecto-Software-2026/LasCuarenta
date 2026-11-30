extends Control
## Fondo de los menús (PBI-23): el tapete de la mesa con los bordes algo oscurecidos,
## un cachirulo doblado en triángulo tapando la esquina de abajo a la izquierda, la
## cinta del Pilar en el lateral derecho y, abajo en el centro, una mano con los seis
## reversos de carta que se pueden elegir en los ajustes. No recibe el ratón: los
## paneles de cada pantalla se dibujan encima.

const ANCHO_CARTA := 116.0
const ALTO_CARTA := 178.0
## Cuánto gira cada carta de la mano, de izquierda a derecha.
const ANGULOS: Array[float] = [-22.5, -13.5, -4.5, 4.5, 13.5, 22.5]
## Las cartas giran alrededor de un punto que queda por debajo de ellas (como la
## muñeca al sujetar la mano), a esta distancia de su borde de abajo: así se abren
## en arco en vez de amontonarse.
const RADIO := 240.0
## Ese punto, respecto al centro del borde de abajo de la pantalla (hacia abajo es
## positivo): las cartas asoman por abajo como una mano.
const PIVOTE := Vector2(0.0, RADIO + 45.0)
## Sombra de cada carta sobre el tapete.
const DESPLAZAMIENTO_SOMBRA := Vector2(5.0, 7.0)
const COLOR_SOMBRA := Color(0, 0, 0, 0.35)


func _ready() -> void:
	_crear_vineta()
	_crear_mano()


## Oscurece un poco los bordes del tapete para que la vista vaya al centro.
func _crear_vineta() -> void:
	var degradado := Gradient.new()
	degradado.set_color(0, Color(0, 0, 0, 0))
	degradado.set_color(1, Color(0, 0, 0, 0.55))
	degradado.set_offset(0, 0.45)
	var textura := GradientTexture2D.new()
	textura.gradient = degradado
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.45)
	textura.fill_to = Vector2(1.1, 1.05)
	var vineta := TextureRect.new()
	vineta.name = "Vineta"
	vineta.texture = textura
	vineta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vineta.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vineta.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(vineta)
	# Encima del tapete y debajo del cachirulo y la cinta.
	move_child(vineta, $Tapete.get_index() + 1)


func _crear_mano() -> void:
	var abanico := Control.new()
	abanico.name = "Abanico"
	abanico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	abanico.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	add_child(abanico)
	for i in mini(Reversos.IDS.size(), ANGULOS.size()):
		var textura := Reversos.textura(Reversos.IDS[i])
		var sombra := _carta(textura, "Sombra_%s" % Reversos.IDS[i], ANGULOS[i])
		sombra.modulate = COLOR_SOMBRA
		sombra.position += DESPLAZAMIENTO_SOMBRA
		abanico.add_child(sombra)
		abanico.add_child(_carta(textura, "Reverso_%s" % Reversos.IDS[i], ANGULOS[i]))


func _carta(textura: Texture2D, nombre: String, angulo: float) -> TextureRect:
	var carta := TextureRect.new()
	carta.name = nombre
	carta.texture = textura
	carta.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	carta.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	carta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carta.size = Vector2(ANCHO_CARTA, ALTO_CARTA)
	carta.pivot_offset = Vector2(ANCHO_CARTA / 2.0, ALTO_CARTA + RADIO)
	carta.position = PIVOTE - carta.pivot_offset
	carta.rotation_degrees = angulo
	return carta
