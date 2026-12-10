extends RefCounted
class_name Progresion
## Progresión del personaje: nivel (máximo 80), experiencia, puntos de stats y de habilidades,
## árbol de habilidades de su raza (juego/datos/habilidades.json) y lo equipado (4 activas + 2 pasivas).
##
## Reglas:
##  - Cada vez que sube de nivel gana 1 punto de stat y 1 punto de habilidad (al empezar, en nivel 1, ya tiene 1 de habilidad).
##  - Stats: vida, fuerza, habilidad, defensa, resistencia, agilidad, crítico. Un punto va a cualquiera.
##    (Ya no hay stat de velocidad: la velocidad de movimiento sale de la agilidad.)
##  - Árbol: 3 ramas por raza. En cada rama: activa (nv 1) -> activa (nv 10) -> pasiva (nv 20) -> definitiva (nv 30);
##    cada una pide el nivel y la anterior de su rama. Desbloquear cuesta 1 punto; cada punto más sube el rango (máx 5).
##  - Se equipan 4 activas (slots alrededor del botón de ataque) y 2 pasivas (slots hexagonales).
##    La pasiva de la raza siempre está activa y no ocupa slot.
##
##  - Equipo: piezas de juego/datos/equipo.json (las viejas, que ya no se sueltan) y las que se forjan
##    (juego/datos/forja.json, herramientas/forja.py): 8 tramos de 10 niveles, 4 rarezas según la receta.
##  - Bolsa: materiales y usables apilados {id: cantidad} (no ocupan el inventario de equipo). Los monstruos
##    sueltan materiales y usables; con los materiales se forja (forjar) y los usables se usan (usar).
##  - Cartas: una por monstruo, muy raras. Van en la bolsa hasta que se ponen en una ranura de una pieza
##    (poner_carta; las ranuras dependen de la rareza). Una pieza con cartas se guarda como "id|carta_a|carta_b"
##    (en el equipo y en el inventario). Sacar una carta la rompe. Sus efectos: efectos_cartas().
##
## Se guarda dentro del personaje: personaje["progreso"] = a_diccionario().
## La UI (pantalla de stats, árbol, slots) solo llama a estas funciones y escucha `cambio` / `nivel_subido`.

signal cambio                       # cualquier cosa cambió (exp, puntos, stats, árbol, equipo)
signal nivel_subido(nivel: int)
signal equipo_cambiado              # cambió lo que lleva puesto (para el modelo 3D)

const RUTA_HABILIDADES := "res://juego/datos/habilidades.json"
const RUTA_EQUIPO := "res://juego/datos/equipo.json"
const SLOTS_EQUIPO := ["casco", "armadura", "pantalones", "zapatos", "arma"]
const INVENTARIO_MAX := 40
const NIVEL_MAX := 80
const RUTA_FORJA := "res://juego/datos/forja.json"
const RUTA_BATALLA := "res://juego/datos/battleground.json"
const RANGO_MAX := 5
const SLOTS_ACTIVAS := 4
const SLOTS_PASIVAS := 2
const STATS := ["vida", "fuerza", "habilidad", "defensa", "resistencia", "agilidad", "critico"]
const NOMBRE_STAT := {
	"vida": "Vida", "fuerza": "Fuerza", "habilidad": "Habilidad", "defensa": "Defensa",
	"resistencia": "Resistencia", "agilidad": "Agilidad", "critico": "Crítico",
}
## Altura de salto de cada raza en bloques (sin agilidad). Caminando se sube solo 1 bloque; para 2 o más hay que
## saltar (Espacio / botón). Todas pasan 2 bloques; los gatos ágiles saltan más y los perros pesados menos.
const SALTO_RAZA := {
	"maine_coon": 2.4, "esfinge": 2.5, "mau_egipcio": 2.9, "angora": 2.5, "gato_negro": 3.0, "siames": 3.0, "gato_rubio": 2.7,
	"mastin_tibetano": 2.2, "golden_retriever": 2.4, "labrador": 2.4, "beagle": 2.6, "rottweiler": 2.2,
	"pastor_aleman": 2.5, "husky_siberiano": 2.7,
}
const SALTO_POR_AGILIDAD := 0.05     # bloques por punto
const MOVIMIENTO_POR_AGILIDAD := 0.01  # +1% de velocidad de movimiento por punto (tope +60%)
const SUBE_CAMINANDO := 1.0          # bloques que se suben sin saltar
## Qué da cada punto (para mostrarlo en la pantalla de stats).
const TEXTO_STAT := {
	"vida": "+60 de vida máxima",
	"fuerza": "+5 de ataque",
	"habilidad": "+6 de poder de habilidades y +15 de maná",
	"defensa": "menos daño de golpes",
	"resistencia": "menos daño de habilidades",
	"agilidad": "+2% de velocidad de ataque, +1% de velocidad de movimiento y saltas más alto",
	"critico": "+2% de probabilidad de golpe crítico",
}

static var _datos := {}             # habilidades.json, se lee una vez
static var _objetos := {}           # equipo.json + piezas de forja.json: id -> objeto
static var _forja := {}             # forja.json
static var _cosas := {}             # materiales y usables: id -> datos
static var _batalla := {}           # battleground.json (modos, tienda)

var raza := ""                      # id corto: "maine_coon", "husky_siberiano"...
var nivel := 1
var experiencia := 0
var puntos_stat := 0
var puntos_habilidad := 1
var stats := {}                     # stat -> puntos puestos
var rangos := {}                    # id de habilidad -> rango (1..3)
var activas: Array = ["", "", "", ""]
var pasivas: Array = ["", ""]
var equipo := {}                    # slot -> id de objeto (juego/datos/equipo.json)
var inventario: Array = []          # ids de objetos guardados
var bolsa := {}                     # materiales y usables: id -> cantidad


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
	var t := stats_totales()
	var v := int(t.get("vida", 0))
	var f := int(t.get("fuerza", 0))
	var h := int(t.get("habilidad", 0))
	var d := 10 + 6 * int(t.get("defensa", 0))
	var r := 10 + 6 * int(t.get("resistencia", 0))
	var ag := int(t.get("agilidad", 0))
	var c := int(t.get("critico", 0))
	var nv := nivel - 1                                     # un poco de crecimiento por nivel, aparte de los puntos
	var b := bonos_pasivas()                               # % de las pasivas que suben stats (raza + equipadas)
	var ec := efectos_cartas()                             # % de las cartas puestas
	var vel := 1.0 + MOVIMIENTO_POR_AGILIDAD * ag              # la agilidad también da velocidad de movimiento
	return {
		"vida_max": int(round((600 + 60 * v + 20 * nv) * (1.0 + (b["vida"] + ec["vida"]) / 100.0))),
		"mana_max": int(round((200 + 15 * h + 5 * nv) * (1.0 + (b["mana"] + ec["mana"]) / 100.0))),
		"ataque_min": int(round((40 + 5 * f + 2 * nv) * (1.0 + b["ataque"] / 100.0))),
		"ataque_max": int(round((55 + 5 * f + 2 * nv) * (1.0 + b["ataque"] / 100.0))),
		"poder": int(round((40 + 6 * h + 2 * nv) * (1.0 + ec["poder"] / 100.0))),   # base de daño y curación de las habilidades
		"reduccion_golpes": minf(0.75, 1.0 - (1.0 - float(d) / float(d + 100)) * (1.0 - b["defensa"] / 100.0)),  # tope 75%
		"reduccion_habilidades": minf(0.75, float(r) / float(r + 100)),
		"velocidad": minf(1.6, vel * (1.0 + (b["velocidad"] + ec["velocidad"]) / 100.0)),   # movimiento (tope +60%)
		"velocidad_ataque": minf(1.8, (1.0 + 0.02 * ag) * (1.0 + b["velocidad"] / 200.0) * (1.0 + ec["vel_ataque"] / 100.0)),   # rapidez del ataque básico (tope +80%)
		"salto": float(SALTO_RAZA.get(raza, 2.4)) + SALTO_POR_AGILIDAD * ag + salto_pasivas() + ec["salto"],   # bloques que alcanza a subir de un salto
		"sube_caminando": SUBE_CAMINANDO,
		"prob_critico": minf(0.6, 0.05 + 0.02 * c),         # tope 60%
		"danio_critico": 1.5 * (1.0 + ec["critico_danio"] / 100.0),
	}


## Pasivas que suben stats siempre (la de raza y las equipadas en los slots hexagonales), en %:
## {vida, mana, ataque, defensa, velocidad}. Las que actúan en un momento están en juego3d/habilidades/lanzador.gd.
const PASIVAS_STATS := {
	# de raza
	"maine_coon__melena_de_leon": {"vida": 8},
	"esfinge__mente_antigua": {"mana": 10},
	"mastin_tibetano__muralla_viva": {"vida": 15},
	"rottweiler__mandibula_de_hierro": {"ataque": 10},
	"husky_siberiano__hijo_de_la_nieve": {"velocidad": 10},
	# equipables
	"piel_dura": {"defensa": 10},
	"carcaj_ligero": {"velocidad": 10},
	"pies_ligeros": {"velocidad": 12},
	"cuerpo_templado": {"vida": 10, "defensa": 10},
	"brazos_fuertes": {"ataque": 10},
	"duro_de_roer": {"vida": 12},
}


func bonos_pasivas() -> Dictionary:
	var b := {"vida": 0.0, "mana": 0.0, "ataque": 0.0, "defensa": 0.0, "velocidad": 0.0}
	var ids: Array = [str(pasiva_raza().get("id", ""))]
	for id in pasivas:
		ids.append(str(id))
	for id in ids:
		if id == "":
			continue
		var clave: String = id if PASIVAS_STATS.has(id) else id.get_slice("__", 1)
		if id == str(pasiva_raza().get("id", "")) and not PASIVAS_STATS.has(id):
			continue                          # una pasiva de raza solo cuenta con su id completo
		for k in PASIVAS_STATS.get(clave, {}):
			b[k] = float(b[k]) + float(PASIVAS_STATS[clave][k])
	return b


## Bloques de salto extra de las pasivas equipadas (Husky: Agarre firme +1).
const PASIVAS_SALTO := {"husky_siberiano__agarre_firme": 1.0}


func salto_pasivas() -> float:
	var extra := 0.0
	for id in pasivas:
		extra += float(PASIVAS_SALTO.get(str(id), 0.0))
	return extra


## Puntos de stat repartidos + los bonos del equipo puesto.
func stats_totales() -> Dictionary:
	var t := stats.duplicate()
	for slot in equipo:
		var o := objeto(str(equipo[slot]))
		var b: Dictionary = o.get("bonos", {})
		for s in b:
			var k: String = "agilidad" if s == "velocidad" else s   # equipo viejo con "velocidad": cuenta como agilidad
			t[k] = int(t.get(k, 0)) + int(b[s])
	var ef := efectos_cartas()
	for s in ef["stats"]:
		t[s] = int(t.get(s, 0)) + int(ef["stats"][s])
	return t


# ------------------------------------------------------------------ equipo

static func objetos() -> Dictionary:
	if _objetos.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_EQUIPO))
		if d is Dictionary:
			for o in d.get("objetos", []):
				_objetos[str(o["id"])] = o
		for o in forja().get("piezas", []):
			_objetos[str(o["id"])] = o
		for o in batalla().get("piezas", []):         # equipo de batalla (tienda del Battleground)
			_objetos[str(o["id"])] = o
	return _objetos


static func batalla() -> Dictionary:
	if _batalla.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_BATALLA))
		_batalla = d if d is Dictionary else {"modos": {}, "piezas": [], "usables": []}
	return _batalla


# ------------------------------------------------------------------ forja y bolsa

static func forja() -> Dictionary:
	if _forja.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_FORJA))
		_forja = d if d is Dictionary else {"piezas": [], "materiales": [], "usables": [], "tramos": []}
	return _forja


## Material o usable: {id, tipo: "material"|"usable", nombre, texto, tramo, color, ...} o {}.
static func cosa(id: String) -> Dictionary:
	if _cosas.is_empty():
		for c in forja().get("materiales", []) + forja().get("usables", []) + forja().get("cartas", []) + batalla().get("usables", []):
			_cosas[str(c["id"])] = c
	return _cosas.get(id, {})


## Tramo de un nivel de monstruo: 1..10 -> 1, 11..20 -> 2, ... (máx 8).
static func tramo_de_nivel(n: int) -> int:
	return clampi(1 + (maxi(1, n) - 1) / 10, 1, forja().get("tramos", []).size())


func cuantos(id: String) -> int:
	return int(bolsa.get(id, 0))


## Suma a la bolsa (tope pila_max). Devuelve cuántos entraron.
func recibir_cosa(id: String, n := 1) -> int:
	if cosa(id).is_empty() or n <= 0:
		return 0
	var tope := int(forja().get("pila_max", 999))
	var entra := mini(n, tope - cuantos(id))
	if entra <= 0:
		return 0
	bolsa[id] = cuantos(id) + entra
	cambio.emit()
	return entra


func _gastar(id: String, n: int) -> bool:
	if cuantos(id) < n:
		return false
	bolsa[id] = cuantos(id) - n
	if int(bolsa[id]) <= 0:
		bolsa.erase(id)
	return true


## Piezas que esta raza puede forjar en un tramo (todas las rarezas), en orden de slot y rareza.
func piezas_forjables(tramo: int) -> Array:
	var r := []
	for o in forja().get("piezas", []):
		if int(o["tramo"]) == tramo and raza in o.get("razas", []):
			r.append(o)
	return r


## "" si se puede forjar; si no, el motivo para la UI.
func motivo_no_forjar(id: String) -> String:
	var o := objeto(id)
	if o.is_empty() or not o.has("receta"):
		return "Eso no se forja."
	if not raza in o.get("razas", []):
		return "Tu raza no puede usarlo."
	var receta: Dictionary = o["receta"]
	for m in receta:
		if cuantos(str(m)) < int(receta[m]):
			return "Faltan materiales."
	if inventario.size() >= INVENTARIO_MAX:
		return "Inventario lleno."
	return ""


## Gasta la receta y deja la pieza en el inventario (no se la pone sola: puede pedir más nivel).
func forjar(id: String) -> bool:
	if motivo_no_forjar(id) != "":
		return false
	var receta: Dictionary = objeto(id)["receta"]
	for m in receta:
		_gastar(str(m), int(receta[m]))
	inventario.append(id)
	cambio.emit()
	return true


## Usa un usable de la bolsa: lo descuenta y devuelve sus datos (el efecto lo hace quien llama: curar, volver a
## la base). {} si no tiene.
func usar(id: String) -> Dictionary:
	var c := cosa(id)
	if c.get("tipo", "") != "usable" or not _gastar(id, 1):
		return {}
	cambio.emit()
	return c


## {id, nombre, slot, rareza, razas, nivel, bonos} o {}.
static func objeto(id: String) -> Dictionary:
	return objetos().get(id.get_slice("|", 0), {})


# ------------------------------------------------------------------ cartas

## Pieza con cartas: "id|carta_a|carta_b" -> "id" y ["carta_a", "carta_b"].
static func base_de(pieza: String) -> String:
	return pieza.get_slice("|", 0)


static func cartas_de(pieza: String) -> Array:
	var r := Array(pieza.split("|"))
	r.remove_at(0)
	return r.filter(func(c): return c != "")


static func ranuras(pieza: String) -> int:
	return int(forja().get("ranuras", {}).get(str(objeto(pieza).get("rareza", "normal")), 1))


static func carta(id: String) -> Dictionary:
	var c := cosa(id)
	return c if c.get("tipo", "") == "carta" else {}


## "" si esa carta se puede poner en esa pieza; si no, el motivo para la UI.
static func motivo_no_carta(pieza: String, id: String) -> String:
	var c := carta(id)
	var o := objeto(pieza)
	if c.is_empty() or o.is_empty():
		return "No se puede."
	if str(c["pieza"]) != "cualquiera" and str(c["pieza"]) != str(o["slot"]):
		return "Esa carta va en %s." % str(c["pieza"])
	if cartas_de(pieza).size() >= ranuras(pieza):
		return "No quedan ranuras."
	if bool(c.get("jefe", false)) and id in cartas_de(pieza):
		return "Esa carta de jefe ya está en la pieza."
	return ""


## Pone una carta de la bolsa en una pieza. de: "equipo" (clave = slot) o "inventario" (clave = índice).
func poner_carta(de: String, clave, id: String) -> bool:
	var pieza := _pieza_en(de, clave)
	if pieza == "" or cuantos(id) <= 0 or motivo_no_carta(pieza, id) != "":
		return false
	_gastar(id, 1)
	_poner_pieza(de, clave, pieza + "|" + id)
	return true


## Saca (y rompe) la carta n de una pieza.
func sacar_carta(de: String, clave, n: int) -> bool:
	var pieza := _pieza_en(de, clave)
	var cs := cartas_de(pieza)
	if pieza == "" or n < 0 or n >= cs.size():
		return false
	cs.remove_at(n)
	_poner_pieza(de, clave, "|".join([base_de(pieza)] + cs))
	return true


func _pieza_en(de: String, clave) -> String:
	if de == "equipo":
		return str(equipo.get(str(clave), ""))
	var i := int(clave)
	return str(inventario[i]) if i >= 0 and i < inventario.size() else ""


func _poner_pieza(de: String, clave, pieza: String) -> void:
	if de == "equipo":
		equipo[str(clave)] = pieza
		equipo_cambiado.emit()
	else:
		inventario[int(clave)] = pieza
	cambio.emit()


## Efectos sumados de las cartas puestas (las de jefe cuentan una sola vez). Se recalcula cuando cambia el equipo.
var _cache_cartas := {}
var _cache_clave := ""


func efectos_cartas() -> Dictionary:
	var clave := str(equipo)
	if clave == _cache_clave and not _cache_cartas.is_empty():
		return _cache_cartas
	var r := {"stats": {}, "vida": 0.0, "mana": 0.0, "velocidad": 0.0, "vel_ataque": 0.0, "poder": 0.0, "danio": 0.0,
		"recibido": 0.0, "critico_danio": 0.0, "salto": 0.0, "materiales": 0.0, "pociones": 0.0, "exp": 0.0,
		"cura_pociones": 0.0, "robo_vida": 0.0, "contra_control": 0.0, "noche": 0.0, "espinas": 0.0, "esquivar": 0.0,
		"regeneracion": 1.0, "quemado_doble": false, "procs": [], "rayos": [], "invisible": [], "escudos": [],
		"inmune": {}, "duracion": {}}
	var jefes := {}
	for slot in equipo:
		for id in cartas_de(str(equipo[slot])):
			var c := carta(str(id))
			if c.is_empty() or (bool(c.get("jefe", false)) and jefes.has(id)):
				continue
			jefes[id] = true
			var e: Dictionary = c["efectos"]
			for k in e:
				match k:
					"stats":
						for s2 in e[k]:
							r["stats"][s2] = int(r["stats"].get(s2, 0)) + int(e[k][s2])
					"proc": r["procs"].append(e[k])
					"rayo": r["rayos"].append(e[k])
					"invisible": r["invisible"].append(e[k])
					"escudo": r["escudos"].append(e[k])
					"inmune":
						for t in e[k]:
							r["inmune"][t] = true
					"duracion":
						for t in e[k]:
							r["duracion"][t] = float(r["duracion"].get(t, 1.0)) * float(e[k][t])
					"regeneracion": r["regeneracion"] = float(r["regeneracion"]) * float(e[k])
					"quemado_doble": r["quemado_doble"] = true
					_: r[k] = float(r.get(k, 0.0)) + float(e[k])
	_cache_cartas = r
	_cache_clave = clave
	return r


## Objetos que puede usar esta raza (para botín).
func objetos_de_mi_raza() -> Array:
	var r := []
	for id in objetos():
		if raza in objetos()[id].get("razas", []):
			r.append(id)
	return r


## "" si puede ponérselo; si no, el motivo para la UI.
func motivo_no_equipar(id: String) -> String:
	var o := objeto(id)
	if o.is_empty():
		return "Ese objeto no existe."
	if not raza in o.get("razas", []):
		return "Tu raza no puede usarlo."
	if nivel < int(o.get("nivel", 1)):
		return "Necesitas nivel %d." % int(o["nivel"])
	return ""


## Se pone un objeto del inventario; lo que tenía en ese slot vuelve al inventario.
func equipar_objeto(id: String) -> bool:
	if motivo_no_equipar(id) != "" or not id in inventario:
		return false
	var slot := str(objeto(id)["slot"])
	inventario.erase(id)
	if equipo.has(slot):
		inventario.append(equipo[slot])
	equipo[slot] = id
	equipo_cambiado.emit()
	cambio.emit()
	return true


## Tira un objeto del inventario (se pierde).
func tirar_objeto(id: String) -> bool:
	if not id in inventario:
		return false
	inventario.erase(id)
	cambio.emit()
	return true


func quitar_objeto(slot: String) -> bool:
	if not equipo.has(slot) or inventario.size() >= INVENTARIO_MAX:
		return false
	inventario.append(equipo[slot])
	equipo.erase(slot)
	equipo_cambiado.emit()
	cambio.emit()
	return true


## Botín: si el slot está vacío o el objeto es de mejor rareza y lo puede usar, se lo pone solo;
## si no, va al inventario (si hay espacio). Devuelve "equipado", "guardado" o "lleno".
func recibir_objeto(id: String) -> String:
	if objeto(id).is_empty():
		return "lleno"
	var slot := str(objeto(id)["slot"])
	var orden := ["normal", "superior", "epico", "legendario"]
	var actual := objeto(str(equipo.get(slot, "")))
	var mejor := actual.is_empty() or orden.find(objeto(id)["rareza"]) > orden.find(actual.get("rareza", "normal"))
	if motivo_no_equipar(id) == "" and mejor:
		if not actual.is_empty():
			if inventario.size() < INVENTARIO_MAX:
				inventario.append(equipo[slot])
		equipo[slot] = id
		equipo_cambiado.emit()
		cambio.emit()
		return "equipado"
	if inventario.size() >= INVENTARIO_MAX:
		return "lleno"
	inventario.append(id)
	cambio.emit()
	return "guardado"


## {slot: rareza} de lo que lleva puesto, para el modelo 3D.
func rarezas_puestas() -> Dictionary:
	var r := {}
	for slot in equipo:
		var o := objeto(str(equipo[slot]))
		if not o.is_empty():
			r[slot] = str(o["rareza"])
	return r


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


## Multiplicador de efecto por rango: 1.0, 1.15, 1.30, 1.45, 1.60.
func mejora(id: String) -> float:
	return 1.0 + 0.15 * maxi(0, rango(id) - 1)


# ------------------------------------------------------------------ guardar / cargar

func a_diccionario() -> Dictionary:
	return {
		"nivel": nivel, "exp": experiencia, "puntos_stat": puntos_stat, "puntos_habilidad": puntos_habilidad,
		"stats": stats.duplicate(), "rangos": rangos.duplicate(),
		"activas": activas.duplicate(), "pasivas": pasivas.duplicate(),
		"equipo": equipo.duplicate(), "inventario": inventario.duplicate(), "bolsa": bolsa.duplicate(),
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
	stats["agilidad"] = int(stats["agilidad"]) + maxi(0, int(st.get("velocidad", 0)))   # la stat velocidad se quitó: sus puntos pasan a agilidad
	rangos = {}
	var rg: Dictionary = d.get("rangos", {})
	for id in rg:
		if not habilidad(str(id)).is_empty():
			rangos[str(id)] = clampi(int(rg[id]), 1, RANGO_MAX)
		else:
			# habilidad que ya no existe (el Labrador pasó de Lanzador de huesos a Brujo): se devuelven sus puntos
			puntos_habilidad += clampi(int(rg[id]), 0, RANGO_MAX)
	activas = _slots(d.get("activas", []), SLOTS_ACTIVAS, "activa")
	pasivas = _slots(d.get("pasivas", []), SLOTS_PASIVAS, "pasiva")
	equipo = {}
	var eq: Dictionary = d.get("equipo", {})
	for slot in eq:
		var o := objeto(str(eq[slot]))
		if not o.is_empty() and str(o["slot"]) == str(slot) and raza in o.get("razas", []):
			equipo[str(slot)] = _limpiar_cartas(str(eq[slot]))
	inventario = []
	for id in d.get("inventario", []):
		if not objeto(str(id)).is_empty() and inventario.size() < INVENTARIO_MAX:
			inventario.append(_limpiar_cartas(str(id)))
	bolsa = {}
	var bl = d.get("bolsa", {})
	if not bl is Dictionary:           # el servidor puede mandar una bolsa vacía como lista
		bl = {}
	for id in bl:
		var n := clampi(int(bl[id]), 0, int(forja().get("pila_max", 999)))
		if n > 0 and not cosa(str(id)).is_empty():
			bolsa[str(id)] = n


## Deja solo las cartas que existen y caben en la pieza.
static func _limpiar_cartas(pieza: String) -> String:
	var r := base_de(pieza)
	for c in cartas_de(pieza):
		if motivo_no_carta(r, str(c)) == "":
			r += "|" + str(c)
	return r


func _slots(guardado: Array, n: int, tipo: String) -> Array:
	var r := []
	for i in n:
		var id := str(guardado[i]) if i < guardado.size() else ""
		r.append(id if desbloqueada(id) and habilidad(id).get("tipo", "") == tipo else "")
	return r
