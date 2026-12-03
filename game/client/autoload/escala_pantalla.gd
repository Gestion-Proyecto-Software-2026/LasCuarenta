extends Node
## Agranda los botones, las listas con desplazamiento y las ventanas en el
## móvil. En Android la pantalla tiene muchos más píxeles por centímetro que un
## monitor, así que salían diminutos y costaba pulsarlos con el dedo.
##
## En los menús (login, lobby, historial...) se duplica todo con
## [member Window.content_scale_factor] de la ventana raíz. La mesa de juego no:
## ya se adapta sola al tamaño de la pantalla y las cartas tienen que verse
## como siempre. Allí partida_mesa.gd quita ese factor mientras está abierta
## y agranda solo sus botones ([method agrandar]) y sus ventanas emergentes
## ([method preparar_ventana]). En el escritorio [member factor] es 1 y no
## cambia nada.

## Cuánto se agranda en el móvil.
const ESCALA_MOVIL := 2.0
## Alto lógico mínimo (en píxeles ya escalados) que necesitan los menús para
## caber. En un móvil de poca resolución se escala menos que
## [constant ESCALA_MOVIL] para no cortarlos.
const ALTO_MINIMO := 540.0
## Parte del área visible que puede ocupar como mucho una ventana agrandada.
const OCUPACION_MAXIMA_VENTANA := Vector2(0.95, 0.85)

## Cuánto se agrandan botones y ventanas en este dispositivo (1 = nada).
var factor := 1.0


func _ready() -> void:
	aplicar(factor_para(DisplayServer.screen_get_size(), OS.has_feature("mobile")))


## Fija [member factor] y agranda con él los menús (la ventana raíz).
func aplicar(nuevo_factor: float) -> void:
	factor = nuevo_factor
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


## Agranda un botón (o un grupo de controles) de la mesa sin moverlo de su
## sitio: [param esquina] es el punto que se queda quieto, en proporción a su
## tamaño (Vector2(1, 0) = arriba a la derecha). [param maximo] limita el
## factor cuando no hay sitio para el doble.
func agrandar(control: Control, esquina: Vector2, maximo := INF) -> void:
	var f := clampf(minf(factor, maximo), 1.0, factor)
	control.pivot_offset_ratio = esquina
	control.scale = Vector2.ONE * f


## La ventana emergente [param ventana] (abandonar, reglas, última baza...)
## se abrirá agrandada, centrada y sin salirse de la pantalla.
func preparar_ventana(ventana: Window) -> void:
	if factor > 1.0 and not ventana.about_to_popup.is_connected(_agrandar_ventana):
		ventana.about_to_popup.connect(_agrandar_ventana.bind(ventana))


## Se llama al abrirse: el tamaño ya está calculado sin agrandar, así que se
## agranda después, en diferido.
func _agrandar_ventana(ventana: Window) -> void:
	_reajustar_ventana.call_deferred(ventana)


func _reajustar_ventana(ventana: Window) -> void:
	if not is_instance_valid(ventana) or not ventana.visible:
		return
	ventana.content_scale_factor = 1.0
	# Sin agrandar (no el tamaño actual: al reabrirla ya viene agrandada).
	var minimo := Vector2(ventana.get_contents_minimum_size())
	if minimo.x <= 0.0 or minimo.y <= 0.0:
		return
	var area := ventana.get_parent().get_viewport().get_visible_rect().size * OCUPACION_MAXIMA_VENTANA
	var f := factor_ventana(minimo, area, factor)
	ventana.content_scale_factor = f
	ventana.size = Vector2i((minimo * f).ceil())
	ventana.move_to_center()


## Cuánto se puede agrandar una ventana de [param tamano] sin pasar de
## [param area]: como mucho [param maximo] y nunca menos de 1.
static func factor_ventana(tamano: Vector2, area: Vector2, maximo: float) -> float:
	var cabe := minf(area.x / tamano.x, area.y / tamano.y)
	return clampf(minf(maximo, cabe), 1.0, maximo)
