extends GutTest
## Dirección del backend para el cliente descargable (PBI-13): se lee de un
## servidor.cfg junto al ejecutable o, en el exportado, del que lleva dentro.

const ClienteApiScript := preload("res://client/autoload/cliente_api.gd")
const RUTA := "user://servidor_de_prueba.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA))


func _escribir(contenido: String) -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	f.store_string(contenido)
	f.close()


func test_lee_la_direccion_del_fichero() -> void:
	_escribir('[servidor]\nbackend_url="https://cartas.ejemplo.es/api"\n')
	assert_eq(ClienteApiScript.url_desde_config(RUTA), "https://cartas.ejemplo.es/api")


func test_quita_espacios_y_la_barra_final() -> void:
	_escribir('[servidor]\nbackend_url="  http://192.168.1.20:3000/api/  "\n')
	assert_eq(ClienteApiScript.url_desde_config(RUTA), "http://192.168.1.20:3000/api")


func test_sin_fichero_no_hay_direccion() -> void:
	assert_eq(ClienteApiScript.url_desde_config("user://no_existe.cfg"), "")


func test_sin_la_clave_no_hay_direccion() -> void:
	_escribir('[servidor]\notra_cosa="x"\n')
	assert_eq(ClienteApiScript.url_desde_config(RUTA), "")


func test_una_direccion_sin_http_se_ignora() -> void:
	_escribir('[servidor]\nbackend_url="cartas.ejemplo.es"\n')
	assert_eq(ClienteApiScript.url_desde_config(RUTA), "")


func test_un_fichero_mal_formado_se_ignora() -> void:
	_escribir("esto no es un fichero de configuración [[[")
	assert_eq(ClienteApiScript.url_desde_config(RUTA), "")


# --- resolver_url: el orden entre entorno, fichero externo e incluido ---

const OTRA := "user://servidor_incluido_de_prueba.cfg"


func _escribir_en(ruta: String, url: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string('[servidor]
backend_url="%s"
' % url)
	f.close()


func test_la_variable_de_entorno_manda_sobre_todo() -> void:
	_escribir('[servidor]
backend_url="https://fichero.es/api"
')
	_escribir_en(OTRA, "https://incluido.es/api")
	assert_eq(ClienteApiScript.resolver_url("http://entorno:3000/api/", RUTA, true, OTRA), "http://entorno:3000/api")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OTRA))


func test_el_fichero_junto_al_ejecutable_manda_sobre_el_incluido() -> void:
	_escribir('[servidor]
backend_url="https://fichero.es/api"
')
	_escribir_en(OTRA, "https://incluido.es/api")
	assert_eq(ClienteApiScript.resolver_url("", RUTA, true, OTRA), "https://fichero.es/api")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OTRA))


func test_el_exportado_usa_el_incluido_si_no_hay_otro() -> void:
	_escribir_en(OTRA, "https://incluido.es/api")
	assert_eq(ClienteApiScript.resolver_url("", "user://no_existe.cfg", true, OTRA), "https://incluido.es/api")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OTRA))


func test_en_el_editor_no_se_usa_el_incluido() -> void:
	_escribir_en(OTRA, "https://incluido.es/api")
	assert_eq(ClienteApiScript.resolver_url("", "user://no_existe.cfg", false, OTRA), ClienteApiScript.URL_BASE_POR_DEFECTO)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OTRA))


func test_sin_nada_va_a_localhost() -> void:
	assert_eq(ClienteApiScript.resolver_url("", "", true, "user://no_existe.cfg"), ClienteApiScript.URL_BASE_POR_DEFECTO)


func test_el_servidor_cfg_del_proyecto_apunta_al_servidor_en_linea() -> void:
	var url := ClienteApiScript.url_desde_config(ClienteApiScript.CONFIG_INCLUIDA)
	assert_true(url.begins_with("https://"), "debe ir por HTTPS: %s" % url)
	assert_true(url.ends_with("/api"), url)
