extends Control
## Lobby de Guiñote: lista las salas en espera y permite crear o unirse a una.
## Todo va por ClienteApi (REST). ENet solo entra cuando la sala se completa.

const ESCENA_FILA := preload("res://client/ui/lobby/sala_fila.tscn")
const ESCENA_CREAR_SALA := preload("res://client/ui/lobby/crear_sala.tscn")
## Historial y estadísticas del usuario (PBI-06).
const ESCENA_HISTORIAL := "res://client/ui/historial/historial.tscn"
const ESCENA_LOGIN := "res://client/ui/login/login.tscn"
const ESCENA_ESPERA := "res://client/ui/espera/espera.tscn"
const ESCENA_RANKING := "res://client/ui/ranking/ranking.tscn"
## Ajustes del cliente, como el sonido (PBI-21).
const PanelAjustes := preload("res://client/ui/ajustes/panel_ajustes.gd")
## Resumen de las reglas de cada juego (PBI-18).
const PanelReglas := preload("res://client/ui/reglas/panel_reglas.gd")

@onready var etiqueta_usuario: Label = %EtiquetaUsuario
@onready var etiqueta_error: Label = %EtiquetaError
@onready var etiqueta_vacia: Label = %EtiquetaVacia
@onready var boton_crear: Button = %BotonCrear
@onready var boton_historial: Button = %BotonHistorial
@onready var boton_actualizar: Button = %BotonActualizar
@onready var boton_cerrar_sesion: Button = %BotonCerrarSesion
@onready var boton_ranking: Button = %BotonRanking
@onready var boton_ajustes: Button = %BotonAjustes
@onready var boton_reglas: Button = %BotonReglas
@onready var lista_salas: VBoxContainer = %ListaSalas

## Por defecto el autoload; los tests de GUT lo sustituyen por un doble.
var api = ClienteApi
## Se crea la primera vez que se pulsa "Ajustes" y luego se reutiliza.
var panel_ajustes: AcceptDialog
## Igual con las reglas (PBI-18).
var panel_reglas: AcceptDialog


func _ready() -> void:
	if not api.esta_autenticado():
		get_tree().change_scene_to_file.call_deferred(ESCENA_LOGIN)
		return
	etiqueta_usuario.text = "Bienvenido/a, %s" % api.usuario.get("nombre_visible", "")
	etiqueta_error.visible = false
	boton_crear.pressed.connect(_on_boton_crear_pressed)
	boton_historial.pressed.connect(_on_boton_historial_pressed)
	boton_actualizar.pressed.connect(_on_boton_actualizar_pressed)
	boton_cerrar_sesion.pressed.connect(_on_boton_cerrar_sesion_pressed)
	boton_ranking.pressed.connect(_on_boton_ranking_pressed)
	boton_ajustes.pressed.connect(_on_boton_ajustes_pressed)
	boton_reglas.pressed.connect(_on_boton_reglas_pressed)
	refrescar()


func _on_boton_ranking_pressed() -> void:
	get_tree().change_scene_to_file(ESCENA_RANKING)


## Los ajustes no son otra pantalla: un panel encima del lobby.
func _on_boton_ajustes_pressed() -> void:
	if panel_ajustes == null:
		panel_ajustes = PanelAjustes.new()
		panel_ajustes.name = "PanelAjustes"
		add_child(panel_ajustes)
	panel_ajustes.popup_centered()


## Las reglas tampoco: un panel encima del lobby, con una pestaña por juego.
func _on_boton_reglas_pressed() -> void:
	if panel_reglas == null:
		panel_reglas = PanelReglas.new()
		panel_reglas.name = "PanelReglas"
		add_child(panel_reglas)
	panel_reglas.mostrar()


func refrescar() -> void:
	_bloquear(true)
	var resultado: Dictionary = await api.listar_salas()
	_bloquear(false)
	if resultado.ok:
		_pintar_salas(resultado.datos)
	elif resultado.codigo == 401:
		_cerrar_sesion_caducada()
	else:
		_mostrar_error(_mensaje_de(resultado))


func _pintar_salas(salas: Array) -> void:
	for fila in lista_salas.get_children():
		lista_salas.remove_child(fila)
		fila.queue_free()

	etiqueta_vacia.visible = salas.is_empty()
	for sala in salas:
		var fila = ESCENA_FILA.instantiate()
		lista_salas.add_child(fila)
		fila.configurar(sala)
		fila.unirse_pulsado.connect(_on_unirse_pulsado)


func _on_boton_actualizar_pressed() -> void:
	_ocultar_error()
	refrescar()


## Abre el diálogo de crear sala (juego, capacidad, nombre, contraseña); la
## llamada al backend solo ocurre si se confirma (ver _on_crear_sala_confirmada).
func _on_boton_crear_pressed() -> void:
	_ocultar_error()
	var dialogo := ESCENA_CREAR_SALA.instantiate()
	add_child(dialogo)
	dialogo.confirmado.connect(_on_crear_sala_confirmada.bind(dialogo))
	dialogo.cancelado.connect(dialogo.queue_free)


func _on_crear_sala_confirmada(juego: String, capacidad: int, nombre: String, password: String, dialogo: Control) -> void:
	dialogo.queue_free()
	_bloquear(true)
	var resultado: Dictionary = await api.crear_sala(juego, capacidad, nombre, password)
	if resultado.ok:
		_entrar_en_sala_o_refrescar(resultado.datos)
	elif resultado.codigo == 401:
		_cerrar_sesion_caducada()
	else:
		_bloquear(false)
		_mostrar_error(_mensaje_de(resultado))


func _on_unirse_pulsado(sala_id: String, password: String) -> void:
	_ocultar_error()
	_bloquear(true)
	var resultado: Dictionary = await api.unirse_sala(sala_id, password)
	if resultado.ok:
		_entrar_en_sala_o_refrescar(resultado.datos)
	elif resultado.codigo == 401:
		_cerrar_sesion_caducada()
	else:
		_mostrar_error(_mensaje_de(resultado))
		refrescar()


## Tras crear/unirse, si el backend ya ha devuelto `servidor_direccion` (sala
## lista para jugar), pasa a la sala de espera de la partida. Si no (p. ej. los
## dobles de test, que no rellenan ese campo), se comporta como antes: refresca
## la lista sin más.
func _entrar_en_sala_o_refrescar(datos: Dictionary) -> void:
	var sala_id: String = datos.get("id", "")
	var servidor_direccion: String = datos.get("servidor_direccion", "")
	if sala_id.is_empty() or servidor_direccion.is_empty():
		refrescar()
		return
	ClienteRed.preparar(sala_id, servidor_direccion)
	get_tree().change_scene_to_file(ESCENA_ESPERA)


## Abre tus partidas terminadas y tus estadísticas.
func _on_boton_historial_pressed() -> void:
	get_tree().change_scene_to_file(ESCENA_HISTORIAL)


func _on_boton_cerrar_sesion_pressed() -> void:
	api.cerrar_sesion()
	get_tree().change_scene_to_file(ESCENA_LOGIN)


func _cerrar_sesion_caducada() -> void:
	api.cerrar_sesion()
	get_tree().change_scene_to_file(ESCENA_LOGIN)


func _mensaje_de(resultado: Dictionary) -> String:
	if resultado.datos is Dictionary:
		return resultado.datos.get("error", "No se pudo completar la acción")
	return "No se pudo conectar con el servidor"


func _mostrar_error(mensaje: String) -> void:
	etiqueta_error.text = mensaje
	etiqueta_error.visible = true


func _ocultar_error() -> void:
	etiqueta_error.visible = false


func _bloquear(bloqueado: bool) -> void:
	boton_crear.disabled = bloqueado
	boton_actualizar.disabled = bloqueado
	for fila in lista_salas.get_children():
		fila.bloquear(bloqueado)
