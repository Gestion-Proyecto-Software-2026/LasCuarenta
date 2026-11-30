extends Control
## Fondo de los menús (PBI-23): el tapete de la mesa con un pañuelo (cachirulo) en la
## esquina de abajo a la izquierda, la cinta del Pilar en el lateral derecho y, abajo
## en el centro, los reversos de carta que se pueden elegir en los ajustes, abiertos
## como la mano de la mesa. No recibe el ratón: los paneles de cada pantalla se
## dibujan encima.

const ANCHO_CARTA := 130.0
const ALTO_CARTA := 199.0
## Cuánto gira cada carta del abanico, de izquierda a derecha.
const ANGULOS: Array[float] = [-32.0, -11.0, 11.0, 32.0]
## Punto sobre el que giran las cartas, respecto al centro del borde de abajo
## (hacia abajo es positivo): así se ve solo la parte de arriba, como una mano.
const PIVOTE := Vector2(0.0, 55.0)


func _ready() -> void:
	var abanico := Control.new()
	abanico.name = "Abanico"
	abanico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	abanico.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	add_child(abanico)
	for i in mini(Reversos.IDS.size(), ANGULOS.size()):
		var carta := TextureRect.new()
		carta.name = "Reverso_%s" % Reversos.IDS[i]
		carta.texture = Reversos.textura(Reversos.IDS[i])
		carta.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		carta.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		carta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carta.size = Vector2(ANCHO_CARTA, ALTO_CARTA)
		carta.pivot_offset = Vector2(ANCHO_CARTA / 2.0, ALTO_CARTA)
		carta.position = PIVOTE - carta.pivot_offset
		carta.rotation_degrees = ANGULOS[i]
		abanico.add_child(carta)
