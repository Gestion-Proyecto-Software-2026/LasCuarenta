extends GutTest
## Escala de la interfaz en el móvil (botones, listas y ventanas al doble en Android).

const EscalaPantalla := preload("res://client/autoload/escala_pantalla.gd")


func test_en_escritorio_no_se_escala() -> void:
	assert_eq(EscalaPantalla.factor_para(Vector2i(1920, 1080), false), 1.0)
	assert_eq(EscalaPantalla.factor_para(Vector2i(3840, 2160), false), 1.0)


func test_movil_full_hd_se_dobla() -> void:
	assert_eq(EscalaPantalla.factor_para(Vector2i(2400, 1080), true), 2.0)


func test_movil_de_mucha_resolucion_no_pasa_del_doble() -> void:
	assert_eq(EscalaPantalla.factor_para(Vector2i(3200, 1440), true), 2.0)


func test_movil_en_vertical_usa_el_lado_corto() -> void:
	assert_eq(EscalaPantalla.factor_para(Vector2i(1080, 2400), true), 2.0)


func test_movil_de_poca_resolucion_escala_menos_para_que_quepan_los_menus() -> void:
	assert_almost_eq(EscalaPantalla.factor_para(Vector2i(1280, 720), true), 720.0 / 540.0, 0.001)
	assert_eq(EscalaPantalla.factor_para(Vector2i(800, 480), true), 1.0)


func test_tamano_desconocido_usa_el_doble() -> void:
	assert_eq(EscalaPantalla.factor_para(Vector2i.ZERO, true), 2.0)
