extends GutTest
## Resumen de reglas (PBI-18): los tres juegos tienen objetivo, valor de las
## cartas y cómo se gana, con los valores de docs/analisis_funcional_app.md §8-§10.

const TextosReglas := preload("res://client/ui/reglas/textos_reglas.gd")


func _texto(juego: String, titulo: String) -> String:
	for apartado: Array in TextosReglas.apartados(juego):
		if apartado[0] == titulo:
			return apartado[1]
	return ""


func test_hay_un_juego_por_pestana_en_orden() -> void:
	assert_eq(TextosReglas.JUEGOS, ["guinote", "mus", "tute"] as Array[String])
	assert_eq(TextosReglas.nombre("guinote"), "Guiñote")
	assert_eq(TextosReglas.nombre("mus"), "Mus")
	assert_eq(TextosReglas.nombre("tute"), "Tute")


func test_cada_juego_empieza_por_objetivo_valor_y_como_se_gana() -> void:
	for juego in TextosReglas.JUEGOS:
		var titulos: Array = TextosReglas.apartados(juego).map(func(a: Array) -> String: return a[0])
		assert_eq(titulos.slice(0, 3), ["Objetivo", "Valor de las cartas", "Cómo se gana"], juego)
		for apartado: Array in TextosReglas.apartados(juego):
			assert_false((apartado[1] as String).is_empty(), "%s: %s" % [juego, apartado[0]])


func test_en_el_guinote_la_sota_vale_mas_que_el_caballo() -> void:
	var valor := _texto("guinote", "Valor de las cartas")
	assert_string_contains(valor, "As (11), Tres (10), Rey (4), Sota (3), Caballo (2)")
	assert_string_contains(_texto("guinote", "Cómo se gana"), "100")


func test_en_el_tute_el_caballo_vale_mas_que_la_sota() -> void:
	var valor := _texto("tute", "Valor de las cartas")
	assert_string_contains(valor, "As (11), Tres (10), Rey (4), Caballo (3), Sota (2)")
	assert_string_contains(_texto("tute", "Cómo se gana"), "capote")


func test_el_mus_se_gana_a_40_piedras_y_al_mejor_de_3() -> void:
	assert_string_contains(_texto("mus", "Objetivo"), "40 piedras")
	assert_string_contains(_texto("mus", "Objetivo"), "mejor de 3")
	assert_string_contains(_texto("mus", "Valor de las cartas"), "Rey y Tres")


func test_el_bbcode_lleva_cada_titulo_en_negrita() -> void:
	var texto := TextosReglas.bbcode("mus")
	assert_true(texto.begins_with("[b]Objetivo[/b]\n"), texto.left(40))
	assert_string_contains(texto, "\n\n[b]Cómo se gana[/b]\n")
	assert_eq(TextosReglas.bbcode("parchis"), "")


func test_la_pestana_de_cada_juego_de_la_mesa() -> void:
	assert_eq(TextosReglas.pestana_de("guinote"), 0)
	assert_eq(TextosReglas.pestana_de("mus"), 1)
	assert_eq(TextosReglas.pestana_de("tute"), 2)
	assert_eq(TextosReglas.pestana_de("tute_dos"), 2, "el Tute de 2 es el Tute")
	assert_eq(TextosReglas.pestana_de(""), 0)
