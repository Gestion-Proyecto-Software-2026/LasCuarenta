extends GutTest
## Los reversos de carta que se pueden elegir (PBI-23): todos existen, miden lo
## mismo que las cartas del juego y un id que no existe cae en el de por defecto.

const ANCHO := 208
const ALTO := 319


func test_todos_los_reversos_existen_y_miden_como_una_carta() -> void:
	for id: String in Reversos.IDS:
		var textura := Reversos.textura(id)
		assert_not_null(textura, "existe el reverso %s" % id)
		assert_eq(textura.get_size(), Vector2(ANCHO, ALTO), "el reverso %s mide 208x319" % id)


func test_cada_reverso_tiene_nombre() -> void:
	for id: String in Reversos.IDS:
		assert_true(Reversos.NOMBRES.has(id), id)


func test_el_de_por_defecto_es_uno_de_la_lista() -> void:
	assert_true(Reversos.es_valido(Reversos.POR_DEFECTO))


func test_un_id_desconocido_usa_el_de_por_defecto() -> void:
	assert_eq(Reversos.textura("no_existe"), Reversos.textura(Reversos.POR_DEFECTO))
	assert_false(Reversos.es_valido("no_existe"))
	assert_false(Reversos.es_valido(7))


func test_las_imagenes_no_se_confunden_entre_si() -> void:
	var tamanos := {}
	for id: String in Reversos.IDS:
		tamanos[id] = Reversos.textura(id).get_image().get_data().size()
	assert_eq(tamanos.values().size(), Reversos.IDS.size())
