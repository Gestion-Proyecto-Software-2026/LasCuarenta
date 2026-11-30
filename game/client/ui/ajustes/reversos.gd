class_name Reversos
extends RefCounted
## Los reversos de carta que el jugador puede elegir en los ajustes (PBI-23).
## Las imágenes están en client/assets/cartas/reversos/ y sus créditos en
## client/assets/CREDITOS.md.

const IDS: Array[String] = ["clasico", "clasico_rojo", "clasico_azul", "cachirulo", "liso", "liso_rojo"]
const NOMBRES := {"clasico": "Clásico", "clasico_rojo": "Granate", "clasico_azul": "Azul",
	"cachirulo": "Cachirulo", "liso": "Liso", "liso_rojo": "Liso granate"}
const POR_DEFECTO := "clasico"
const RUTA := "res://client/assets/cartas/reversos/%s.png"


static func es_valido(id: Variant) -> bool:
	return id is String and id in IDS


## La imagen del reverso [param id]; si no existe, la del de por defecto.
static func textura(id: String) -> Texture2D:
	return load(RUTA % (id if es_valido(id) else POR_DEFECTO))
