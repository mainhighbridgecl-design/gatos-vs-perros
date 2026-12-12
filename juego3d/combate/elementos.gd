extends RefCounted
## Elementos de las habilidades (decisión del dueño, 12 dic 2026).
##   Agua, Fuego y Eléctrico en triángulo: agua le gana al fuego, fuego al eléctrico, eléctrico al agua.
##   Luz y Oscuridad aparte: cada una le gana a la otra.
##   Sin elemento = físico (golpes normales y el resto de las habilidades): siempre neutro.
## La habilidad lo trae en "elemento" (juego/datos/habilidades.json). El monstruo lo traerá en "elemento" de
## juego/datos/monstruos.json: por ahora ninguno lo tiene, así que todavía no cambia el daño (vendrán el pato de
## fuego, el mono de hielo...). Solo contra monstruos y jefes: en PvP no cuenta.

const EFICAZ := 1.25
const RESISTE := 0.8
const LE_GANA := {
	"agua": ["fuego"],
	"fuego": ["electrico"],
	"electrico": ["agua"],
	"luz": ["oscuridad"],
	"oscuridad": ["luz"],
}
const NOMBRE := {"agua": "Agua", "fuego": "Fuego", "electrico": "Eléctrico", "luz": "Luz", "oscuridad": "Oscuridad"}
const COLOR := {
	"agua": Color8(90, 170, 255), "fuego": Color8(255, 130, 50), "electrico": Color8(255, 226, 70),
	"luz": Color8(255, 244, 170), "oscuridad": Color8(170, 110, 230),
}


## Multiplicador del daño de un ataque de `ataque` contra un objetivo de `defensa` ("" = físico).
static func multiplicador(ataque: String, defensa: String) -> float:
	if ataque == "" or defensa == "":
		return 1.0
	if defensa in LE_GANA.get(ataque, []):
		return EFICAZ
	if ataque in LE_GANA.get(defensa, []):
		return RESISTE
	return 1.0


static func nombre(e: String) -> String:
	return str(NOMBRE.get(e, "Físico"))


static func color(e: String) -> Color:
	return COLOR.get(e, Color(0.85, 0.85, 0.85))


## Elemento de un objetivo del mundo: solo los monstruos (y jefes) con "elemento" en sus datos.
static func de_objetivo(o: Object) -> String:
	if o == null or not o.has_method("recibir_golpe"):
		return ""
	var d = o.get("datos")
	return str(d.get("elemento", "")) if d is Dictionary else ""
