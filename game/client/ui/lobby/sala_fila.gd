extends HBoxContainer
## Una sala de la lista del lobby: estado de plazas y botón para unirse.

const ESCENA_PEDIR_PASSWORD := preload("res://client/ui/lobby/pedir_password.tscn")
## Nombre que se enseña de cada juego: el lobby lista las salas de todos juntas.
const NOMBRES_JUEGO := {"guinote": "Guiñote", "mus": "Mus", "tute": "Tute"}

## [param password] vacía si la sala no tenía contraseña.
signal unirse_pulsado(sala_id: String, password: String)

@onready var etiqueta: Label = %Etiqueta
@onready var boton_unirse: Button = %BotonUnirse

var sala_id := ""
var _tiene_contrasena := false


func _ready() -> void:
	boton_unirse.pressed.connect(_on_boton_unirse_pressed)


## Llamar después de add_child, cuando los nodos únicos ya están listos.
func configurar(sala: Dictionary) -> void:
	sala_id = sala.get("id", "")
	_tiene_contrasena = sala.get("tiene_contrasena", false)
	var candado := " 🔒" if _tiene_contrasena else ""
	etiqueta.text = "%s%s%s · %d/%d jugadores%s" % [
		_prefijo_juego(sala.get("juego", "")),
		sala.get("nombre", "Sala de Guiñote"),
		candado,
		sala.get("jugadores_actuales", 0),
		sala.get("capacidad", 4),
		_sufijo_nombres(sala.get("jugadores", [])),
	]


## "[Mus] " delante del nombre, o "" si la sala no trae el juego (p. ej. los
## dobles de test que no rellenan `juego`).
func _prefijo_juego(juego: Variant) -> String:
	var clave := str(juego)
	if clave.is_empty():
		return ""
	return "[%s] " % NOMBRES_JUEGO.get(clave, clave.capitalize())


## " (Ana, Luis)" con los nombres de quien ya está sentado, o "" si la sala no
## trae esa información (p. ej. los dobles de test que no rellenan `jugadores`).
func _sufijo_nombres(jugadores: Variant) -> String:
	if not jugadores is Array:
		return ""
	var nombres: Array = []
	for jugador: Variant in jugadores:
		if jugador is Dictionary:
			var nombre: String = str(jugador.get("nombre_visible", ""))
			if not nombre.is_empty():
				nombres.append(nombre)
	if nombres.is_empty():
		return ""
	return " (%s)" % ", ".join(nombres)


func bloquear(bloqueado: bool) -> void:
	boton_unirse.disabled = bloqueado


func _on_boton_unirse_pressed() -> void:
	if not _tiene_contrasena:
		unirse_pulsado.emit(sala_id, "")
		return
	var dialogo := ESCENA_PEDIR_PASSWORD.instantiate()
	# SalaFila es un HBoxContainer (una fila de la lista): si el diálogo se
	# añadiera aquí, el contenedor lo trataría como un hijo más de su layout y
	# lo encogería/colocaría dentro de la fila en vez de superponerlo a pantalla
	# completa (igual que lobby.gd añade el diálogo de "crear sala" a sí mismo,
	# que sí es la pantalla entera). Se añade a la escena raíz para que ocupe
	# toda la pantalla y quede centrado.
	get_tree().current_scene.add_child(dialogo)
	dialogo.confirmada.connect(func(password: String) -> void:
		dialogo.queue_free()
		unirse_pulsado.emit(sala_id, password))
	dialogo.cancelada.connect(dialogo.queue_free)
