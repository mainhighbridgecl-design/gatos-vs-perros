extends RefCounted
## Elementos de las habilidades (decisión del dueño, 12 dic 2026).
##   Agua, Fuego, Eléctrico, Hielo y Tierra (la naturaleza cuenta como tierra): cada uno le gana a 2 y pierde
##   contra 2. Luz y Oscuridad aparte: cada una le gana a la otra.
##   Un objetivo PETRIFICADO cuenta como Tierra mientras dura la piedra.
##   Sin elemento = físico (golpes normales y el resto de las habilidades): siempre neutro.
## La habilidad lo trae en "elemento" (juego/datos/habilidades.json). El monstruo lo traerá en "elemento" de
## juego/datos/monstruos.json: por ahora ninguno lo tiene, así que todavía no cambia el daño (vendrán el pato de
## fuego, el mono de hielo...). Solo contra monstruos y jefes: en PvP no cuenta.

const EstadosH := preload("res://juego3d/habilidades/estados.gd")
const EFICAZ := 1.25
const RESISTE := 0.8
const LE_GANA := {
	"agua": ["fuego", "tierra"],          # apaga el fuego, deshace la tierra en barro
	"fuego": ["electrico", "hielo"],      # quema los cables, derrite el hielo
	"electrico": ["agua", "hielo"],       # el agua conduce, el rayo quiebra el hielo
	"hielo": ["agua", "tierra"],          # congela el agua y escarcha las plantas
	"tierra": ["fuego", "electrico"],     # ahoga el fuego, descarga el rayo
	"luz": ["oscuridad"],
	"oscuridad": ["luz"],
}
const NOMBRE := {"agua": "Agua", "fuego": "Fuego", "electrico": "Eléctrico", "hielo": "Hielo", "tierra": "Tierra", "luz": "Luz", "oscuridad": "Oscuridad"}
const COLOR := {
	"agua": Color8(90, 170, 255), "fuego": Color8(255, 130, 50), "electrico": Color8(255, 226, 70),
	"hielo": Color8(170, 230, 255), "tierra": Color8(170, 130, 80),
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
## Petrificado: Tierra mientras dura la piedra.
static func de_objetivo(o: Object) -> String:
	if o == null or not o.has_method("recibir_golpe"):
		return ""
	var est = EstadosH.si_hay(o as Node3D) if o is Node3D else null
	if est != null and est.tiene("petrificado"):
		return "tierra"
	var d = o.get("datos")
	return str(d.get("elemento", "")) if d is Dictionary else ""
