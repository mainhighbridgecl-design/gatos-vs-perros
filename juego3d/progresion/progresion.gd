extends RefCounted
class_name Progresion
## Progresión del personaje: nivel (máximo 15), experiencia, puntos de stats y de habilidades,
## árbol de habilidades de su raza (juego/datos/habilidades.json) y lo equipado (4 activas + 2 pasivas).
##
## Reglas:
##  - Cada vez que sube de nivel gana 1 punto de stat y 1 punto de habilidad (al empezar, en nivel 1, ya tiene 1 de habilidad).
##  - Stats: vida, fuerza, habilidad, defensa, resistencia, velocidad, crítico. Un punto va a cualquiera.
##  - Árbol: 3 ramas por raza. En cada rama: activa (nv 1) -> activa (nv 6) -> pasiva (nv 10) -> definitiva (nv 15);
##    cada una pide el nivel y la anterior de su rama. Desbloquear cuesta 1 punto; cada punto más sube el rango (máx 3).
##  - Se equipan 4 activas (slots alrededor del botón de ataque) y 2 pasivas (slots hexagonales).
##    La pasiva de la raza siempre está activa y no ocupa slot.
##
## Se guarda dentro del personaje: personaje["progreso"] = a_diccionario().
## La UI (pantalla de stats, árbol, slots) solo llama a estas funciones y escucha `cambio` / `nivel_subido`.

signal cambio                       # cualquier cosa cambió (exp, puntos, stats, árbol, equipo)
signal nivel_subido(nivel: int)

const RUTA_HABILIDADES := "res://juego/datos/habilidades.json"
const NIVEL_MAX := 15
const RANGO_MAX := 3
const SLOTS_ACTIVAS := 4
const SLOTS_PASIVAS := 2
const STATS := ["vida", "fuerza", "habilidad", "defensa", "resistencia", "velocidad", "critico"]
const NOMBRE_STAT := {
	"vida": "Vida", "fuerza": "Fuerza", "habilidad": "Habilidad", "defensa": "Defensa",
	"resistencia": "Resistencia", "velocidad": "Velocidad", "critico": "Crítico",
}
## Qué da cada punto (para mostrarlo en la pantalla de stats).
const TEXTO_STAT := {
	"vida": "+60 de vida máxima",
	"fuerza": "+5 de ataque",
	"habilidad": "+6 de poder de habilidades y +15 de maná",
	"defensa": "menos daño de golpes",
	"resistencia": "menos daño de habilidades",
	"velocidad": "+2% de velocidad de movimiento y de ataque",
	"critico": "+2% de probabilidad de golpe crítico",
}

static var _datos := {}             # habilidades.json, se lee una vez

var raza := ""                      # id corto: "maine_coon", "husky_siberiano"...
var nivel := 1
var experiencia := 0
var puntos_stat := 0
var puntos_habilidad := 1
var stats := {}                     # stat -> puntos puestos
var rangos := {}                    # id de habilidad -> rango (1..3)
var activas: Array = ["", "", "", ""]
var pasivas: Array = ["", ""]


## raza_juego: "gato_maine_coon" o "maine_coon".
static func nueva(raza_juego: String, d: Dictionary = {}) -> Progresion:
	var p := Progresion.new()
	p.raza = raza_juego.trim_prefix("gato_").trim_prefix("perro_")
	for s in STATS:
		p.stats[s] = 0
	p.desde_diccionario(d)
	return p


# ------------------------------------------------------------------ experiencia y nivel

## Experiencia que pide el nivel actual para pasar al siguiente (0 en el máximo).
static func exp_para_nivel(n: int) -> int:
	if n >= NIVEL_MAX:
		return 0
	return int(round(100.0 * pow(float(n), 1.6) / 10.0)) * 10


func exp_para_subir() -> int:
	return exp_para_nivel(nivel)


func en_nivel_max() -> bool:
	return nivel >= NIVEL_MAX


## Suma experiencia; sube los niveles que alcance. Devuelve cuántos niveles subió.
func sumar_exp(cantidad: int) -> int:
	if cantidad <= 0 or en_nivel_max():
		return 0
	experiencia += cantidad
	var subidos := 0
	while not en_nivel_max() and experiencia >= exp_para_subir():
		experiencia -= exp_para_subir()
		nivel += 1
		puntos_stat += 1
		puntos_habilidad += 1
		subidos += 1
		nivel_subido.emit(nivel)
	if en_nivel_max():
		experiencia = 0
	cambio.emit()
	return subidos


# ------------------------------------------------------------------ stats

func subir_stat(s: String) -> bool:
	if puntos_stat <= 0 or not s in STATS:
		return false
	stats[s] = int(stats.get(s, 0)) + 1
	puntos_stat -= 1
	cambio.emit()
	return true


## Valores finales que usa el combate y el HUD.
func valores() -> Dictionary:
	var v := int(stats.get("vida", 0))
	var f := int(stats.get("fuerza", 0))
	var h := int(stats.get("habilidad", 0))
	var d := 10 + 6 * int(stats.get("defensa", 0))
	var r := 10 + 6 * int(stats.get("resistencia", 0))
	var ve := int(stats.get("velocidad", 0))
	var c := int(stats.get("critico", 0))
	var nv := nivel - 1                                     # un poco de crecimiento por nivel, aparte de los puntos
	return {
		"vida_max": 600 + 60 * v + 20 * nv,
		"mana_max": 200 + 15 * h + 5 * nv,
		"ataque_min": 40 + 5 * f + 2 * nv,
		"ataque_max": 55 + 5 * f + 2 * nv,
		"poder": 40 + 6 * h + 2 * nv,                        # base de daño y curación de las habilidades
		"reduccion_golpes": float(d) / float(d + 100),     # 0.09 al empezar, 0.50 con 15 puntos
		"reduccion_habilidades": float(r) / float(r + 100),
		"velocidad": 1.0 + 0.02 * ve,                       # multiplica movimiento y rapidez de ataque
		"prob_critico": 0.05 + 0.02 * c,
		"danio_critico": 1.5,
	}


# ------------------------------------------------------------------ árbol de habilidades

static func datos() -> Dictionary:
	if _datos.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_HABILIDADES))
		_datos = d if d is Dictionary else {"razas": []}
	return _datos


## La raza en habilidades.json: {nombre, clase, pasiva_raza, ramas: [{nombre, icono, habilidades: [...]}]}.
func arbol() -> Dictionary:
	for r in datos().get("razas", []):
		if r["id"] == raza:
			return r
	return {}


func pasiva_raza() -> Dictionary:
	return arbol().get("pasiva_raza", {})


## Habilidad por id, con "rama" (0..2) y "pos" (0..3) agregados.
func habilidad(id: String) -> Dictionary:
	var ramas: Array = arbol().get("ramas", [])
	for i in ramas.size():
		var lista: Array = ramas[i]["habilidades"]
		for j in lista.size():
			if lista[j]["id"] == id:
				var h: Dictionary = lista[j].duplicate()
				h["rama"] = i
				h["pos"] = j
				return h
	return {}


func rango(id: String) -> int:
	return int(rangos.get(id, 0))


func desbloqueada(id: String) -> bool:
	return rango(id) > 0


## "" si se puede desbloquear o subir de rango; si no, el motivo para mostrarlo en la UI.
func motivo_no_desbloquear(id: String) -> String:
	var h := habilidad(id)
	if h.is_empty():
		return "Esa habilidad no es de tu raza."
	if rango(id) >= RANGO_MAX:
		return "Ya está en el rango máximo."
	if puntos_habilidad <= 0:
		return "No tienes puntos de habilidad. Sube de nivel."
	if nivel < int(h["nivel"]):
		return "Se desbloquea en el nivel %d." % int(h["nivel"])
	if int(h["pos"]) > 0:
		var previa: Dictionary = arbol()["ramas"][int(h["rama"])]["habilidades"][int(h["pos"]) - 1]
		if not desbloqueada(previa["id"]):
			return "Primero desbloquea %s." % previa["nombre"]
	return ""


## Desbloquea (rango 1) o sube un rango. Gasta 1 punto. Si es nueva y hay un slot libre del tipo, la equipa sola.
func desbloquear(id: String) -> bool:
	if motivo_no_desbloquear(id) != "":
		return false
	var es_nueva := not desbloqueada(id)
	rangos[id] = rango(id) + 1
	puntos_habilidad -= 1
	if es_nueva:
		var lista := activas if habilidad(id)["tipo"] == "activa" else pasivas
		var libre := lista.find("")
		if libre >= 0:
			lista[libre] = id
	cambio.emit()
	return true


## Pone una habilidad desbloqueada en un slot (0..3 activas, 0..1 pasivas). Si ya estaba en otro slot, se cambian.
func equipar(id: String, slot: int) -> bool:
	if not desbloqueada(id):
		return false
	var lista := activas if habilidad(id)["tipo"] == "activa" else pasivas
	if slot < 0 or slot >= lista.size():
		return false
	var antes := lista.find(id)
	if antes >= 0:
		lista[antes] = lista[slot]
	lista[slot] = id
	cambio.emit()
	return true


func quitar(tipo: String, slot: int) -> void:
	var lista := activas if tipo == "activa" else pasivas
	if slot >= 0 and slot < lista.size():
		lista[slot] = ""
		cambio.emit()


## Multiplicador de efecto por rango: 1.0, 1.15, 1.30.
func mejora(id: String) -> float:
	return 1.0 + 0.15 * maxi(0, rango(id) - 1)


# ------------------------------------------------------------------ guardar / cargar

func a_diccionario() -> Dictionary:
	return {
		"nivel": nivel, "exp": experiencia, "puntos_stat": puntos_stat, "puntos_habilidad": puntos_habilidad,
		"stats": stats.duplicate(), "rangos": rangos.duplicate(),
		"activas": activas.duplicate(), "pasivas": pasivas.duplicate(),
	}


func desde_diccionario(d: Dictionary) -> void:
	if d.is_empty():
		return
	nivel = clampi(int(d.get("nivel", 1)), 1, NIVEL_MAX)
	experiencia = maxi(0, int(d.get("exp", 0)))
	puntos_stat = maxi(0, int(d.get("puntos_stat", 0)))
	puntos_habilidad = maxi(0, int(d.get("puntos_habilidad", 0)))
	var st: Dictionary = d.get("stats", {})
	for s in STATS:
		stats[s] = maxi(0, int(st.get(s, 0)))
	rangos = {}
	var rg: Dictionary = d.get("rangos", {})
	for id in rg:
		if not habilidad(str(id)).is_empty():
			rangos[str(id)] = clampi(int(rg[id]), 1, RANGO_MAX)
	activas = _slots(d.get("activas", []), SLOTS_ACTIVAS, "activa")
	pasivas = _slots(d.get("pasivas", []), SLOTS_PASIVAS, "pasiva")


func _slots(guardado: Array, n: int, tipo: String) -> Array:
	var r := []
	for i in n:
		var id := str(guardado[i]) if i < guardado.size() else ""
		r.append(id if desbloqueada(id) and habilidad(id).get("tipo", "") == tipo else "")
	return r
