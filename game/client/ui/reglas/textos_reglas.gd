extends RefCounted
## Resumen de las reglas del Guiñote, el Mus y el Tute (PBI-18) para la pantalla
## de reglas: objetivo, valor de las cartas y cómo se gana. Es un resumen de
## docs/analisis_funcional_app.md §8-§10, el reglamento oficial del equipo; si
## una regla cambia allí, se cambia aquí en el mismo PR. Son datos y funciones
## puras, como textos_mesa.gd, para poder probarlos sin la escena.

## Orden de las pestañas.
const JUEGOS: Array[String] = ["guinote", "mus", "tute"]

const NOMBRES := {"guinote": "Guiñote", "mus": "Mus", "tute": "Tute"}

## Por juego, sus apartados en orden: [título, texto]. Los tres primeros de cada
## juego son los que pide la PBI: objetivo, valor de las cartas y cómo se gana.
const APARTADOS := {
	"guinote": [
		["Objetivo",
			"Se juega 1 contra 1 o por parejas (a 4, los compañeros se sientan enfrente). Gana quien pasa de 100 tantos sumando las cartas de las bazas que gana y los cantes."],
		["Valor de las cartas",
			"Baraja española de 40 cartas. De mayor a menor: As (11), Tres (10), Rey (4), Sota (3), Caballo (2), y 7, 6, 5, 4 y 2, que no valen nada. Ojo: en el Guiñote la Sota va por encima del Caballo. El triunfo gana siempre a cualquier carta de otro palo."],
		["Cómo se gana",
			"Al terminar las bazas, la última vale 10 tantos más («las diez últimas»). Si solo uno pasa de 100, gana. Si pasan los dos, gana quien hizo la última baza, siempre que tenga al menos 30 tantos solo de cartas. Si nadie pasa de 100, se juega la vuelta sumando lo que ya se tenía, y gana el primero que pasa de 100 al ganar una baza. Cantar Tute gana la partida al momento."],
		["Cómo se juega",
			"Se reparten 6 cartas y la siguiente, boca arriba, marca el triunfo. Mientras queda mazo se puede echar cualquier carta y, tras cada baza, todos roban una (primero el que la ganó). Gana la baza el triunfo más alto o, si no hay triunfo, la carta más alta del palo de salida. Cuando se acaba el mazo empieza el arrastre: hay que asistir al palo de salida y montar si se puede; sin ese palo, hay que fallar con un triunfo que supere a los de los rivales."],
		["Cantes y cambio del siete",
			"Si tu pareja acaba de ganar la baza, puedes cantar la Sota y el Rey del mismo palo: 40 tantos en el triunfo («las cuarenta») y 20 en los demás. Con las 4 sotas o los 4 reyes se canta Tute. En ese momento también puedes cambiar el 7 de triunfo por la carta que marca el triunfo."],
	],
	"mus": [
		["Objetivo",
			"Se juega 1 contra 1 o por parejas. La partida es al mejor de 3 juegos, y cada juego lo gana quien llega a 40 piedras (8 amarracos de 5)."],
		["Valor de las cartas",
			"Baraja española de 40 cartas, sin triunfo ni palos. De mayor a menor: Rey y Tres (iguales), Caballo, Sota, 7, 6, 5, 4, y As y Dos (iguales). Para el Juego y el Punto, Rey, Tres, Caballo y Sota valen 10; As y Dos, 1; las demás, su número."],
		["Cómo se gana",
			"Cada mano se juegan cuatro lances: Grande (cartas más altas), Chica (más bajas), Pares (par, medias o duples) y Juego (sumar 31 o más; el mejor es 31, luego 32, 40, 37, 36, 35, 34 y 33). Si nadie tiene juego, se juega al Punto (gana quien más se acerca a 30). Al final se enseñan las cartas y se cobran las piedras de cada lance: lo envidado más lo que vale la jugada (par 1, medias 2, duples 3, juego 2, juego de 31 3, punto 1, grande o chica en paso 1). Un órdago querido decide el juego entero."],
		["Cómo se juega",
			"Se reparten 4 cartas. Empieza la fase de mus: cada uno dice «mus» si quiere cambiar cartas o «no hay mus» para jugar con las que tiene. Si todos piden mus, cada uno descarta de 1 a 4 cartas y recibe otras tantas. En cada lance se puede pasar, envidar (de 2 a 10 piedras), querer, no querer, subir el envite o echar un órdago. Si un envite no se quiere, quien envidó se lleva el deje: 1 piedra, o lo que ya había envidado antes si lo ha subido."],
	],
	"tute": [
		["Objetivo",
			"Se juega 1 contra 1 o por parejas (a 4, los compañeros se sientan enfrente). Gana quien hace más tantos sumando las cartas de las bazas que gana y los cantes."],
		["Valor de las cartas",
			"Baraja española de 40 cartas. De mayor a menor: As (11), Tres (10), Rey (4), Caballo (3), Sota (2), y 7, 6, 5, 4 y 2, que no valen nada. Ojo: en el Tute el Caballo va por encima de la Sota, al revés que en el Guiñote. El triunfo gana siempre a cualquier carta de otro palo."],
		["Cómo se gana",
			"La última baza vale 10 tantos más («las diez últimas»). Por parejas se juega una sola mano y gana la pareja con más tantos (si empatan, la de la última baza). 1 contra 1 gana quien pasa de 100; si nadie llega, se juega la vuelta sumando lo que ya se tenía. Cantar Tute (los 4 reyes o los 4 caballos en la mano de un jugador) gana al momento, solo por parejas. 1 contra 1 se puede ganar también por capote."],
		["Cómo se juega",
			"Por parejas se reparten 10 cartas a cada uno y la última del que reparte marca el triunfo; desde la primera baza hay que asistir, montar, fallar y pisar el triunfo de otro si se puede. 1 contra 1 se reparten 8 cartas y el resto queda en el mazo: mientras queda mazo solo hay que asistir si sale triunfo, se roba tras cada baza y, al acabarse, se juega con las obligaciones completas."],
		["Cantes, cambio de la pinta y capote",
			"Si tu pareja acaba de ganar la baza, puedes cantar el Rey y el Caballo del mismo palo: 40 tantos en el triunfo («las cuarenta») y 20 en los demás. 1 contra 1, en ese momento también se puede cambiar la pinta por el 7 de triunfo (o por el 2, si la pinta es una carta blanca). Al acabarse el mazo, un jugador puede anunciar capote: si gana todas las bazas que quedan gana la partida, y si pierde una la gana el rival."],
	],
}


static func nombre(juego: String) -> String:
	return NOMBRES.get(juego, juego.capitalize())


## Los apartados de [param juego] ([] si no es ninguno de los tres).
static func apartados(juego: String) -> Array:
	return APARTADOS.get(juego, [])


## El texto de la pestaña de [param juego], en BBCode: cada apartado con su
## título en negrita.
static func bbcode(juego: String) -> String:
	var partes: PackedStringArray = []
	for apartado: Array in apartados(juego):
		partes.append("[b]%s[/b]\n%s" % [apartado[0], apartado[1]])
	return "\n\n".join(partes)


## La pestaña que se abre para el juego de una mesa: el Tute de 2 ("tute_dos"
## en la mesa) es el Tute. Si no es ninguno de los tres, la primera.
static func pestana_de(juego: String) -> int:
	var base := "tute" if juego == "tute_dos" else juego
	return maxi(JUEGOS.find(base), 0)
