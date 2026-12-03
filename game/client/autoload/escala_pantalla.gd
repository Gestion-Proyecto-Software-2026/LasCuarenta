extends Node
## Agranda toda la interfaz en el móvil. En Android la pantalla tiene muchos
## más píxeles por centímetro que un monitor, así que botones, listas con
## desplazamiento y ventanas (ajustes, reglas, última baza...) salían
## diminutos y costaba pulsarlos con el dedo. Se duplica el tamaño de todo
## con [member Window.content_scale_factor] de la ventana raíz, que afecta a
## todas las escenas y a las ventanas emergentes, y no cambia nada en el
## escritorio.

## Cuánto se agranda en el móvil.
const ESCALA_MOVIL := 2.0
## Alto lógico mínimo (en píxeles ya escalados) que necesitan las pantallas
## para caber. En un móvil de poca resolución se escala menos que
## [constant ESCALA_MOVIL] para no cortar los menús.
const ALTO_MINIMO := 540.0


func _ready() -> void:
	var factor := factor_para(DisplayServer.screen_get_size(), OS.has_feature("mobile"))
	if factor != 1.0:
		get_tree().root.content_scale_factor = factor


## Factor de escala para una pantalla de [param tamano] píxeles. Fuera del
## móvil siempre 1. En el móvil [constant ESCALA_MOVIL], salvo que con ese
## factor no quepa [constant ALTO_MINIMO] en el lado corto de la pantalla.
static func factor_para(tamano: Vector2i, es_movil: bool) -> float:
	if not es_movil:
		return 1.0
	var lado_corto := float(mini(tamano.x, tamano.y))
	if lado_corto <= 0.0:
		return ESCALA_MOVIL
	return clampf(lado_corto / ALTO_MINIMO, 1.0, ESCALA_MOVIL)
