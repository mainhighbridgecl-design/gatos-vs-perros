extends Node3D
## Aparición de monstruos: lee los puntos de juego/datos/mundo/indice.json ("monstruos": [{tipo, x, z}]) y los
## datos de juego/datos/monstruos.json. Solo existen los que están cerca del jugador (los lejanos se borran y
## vuelven a aparecer al acercarse); los derrotados reaparecen en su punto después de "reaparece" segundos.
## Al derrotar uno, el jugador gana su experiencia (Red.progreso).
## Por ahora los monstruos son de cada jugador (no se comparten online).

signal botin(id: String, resultado: String)   # objeto que soltó un monstruo y qué pasó con él

## Probabilidad de soltar equipo y pesos de rareza (normal, superior, épico, legendario) según el rango.
const PROB_BOTIN := {"normal": 0.22, "minijefe": 1.0, "jefe": 1.0}
const PESOS := {"normal": [70, 24, 5, 1], "minijefe": [30, 45, 20, 5], "jefe": [0, 40, 45, 15]}
const RAREZAS := ["normal", "superior", "epico", "legendario"]

const Monstruo := preload("res://juego3d/combate/monstruo3d.gd")
const RUTA_INDICE := "res://juego/datos/mundo/indice.json"
const RUTA_DATOS := "res://juego/datos/monstruos.json"
const CERCA := 40.0               # bloques: aparecen
const LEJOS := 55.0               # bloques: se borran
const REVISAR_CADA := 0.5

var mundo: Node = null
var jugador: Node3D = null
var capa: Control = null

var _datos := {}                  # id -> datos
var _puntos: Array = []           # [{tipo, x, z}]
var _vivos := {}                  # índice del punto -> monstruo
var _vuelve_en := {}              # índice del punto -> segundos que faltan para reaparecer
var _t := 0.0


func _ready() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_DATOS))
	if d is Dictionary:
		for m in d.get("monstruos", []):
			_datos[str(m["id"])] = m
	var i = JSON.parse_string(FileAccess.get_file_as_string(RUTA_INDICE))
	if i is Dictionary:
		for p in i.get("monstruos", []):
			if _datos.has(str(p["tipo"])):
				_puntos.append(p)


func _process(delta: float) -> void:
	for k in _vuelve_en.keys():
		_vuelve_en[k] -= delta
		if _vuelve_en[k] <= 0.0:
			_vuelve_en.erase(k)
	_t -= delta
	if _t > 0.0 or jugador == null or mundo == null:
		return
	_t = REVISAR_CADA
	var pj := Vector2(jugador.global_position.x, jugador.global_position.z)
	for idx in _puntos.size():
		var p: Dictionary = _puntos[idx]
		var d := pj.distance_to(Vector2(float(p["x"]), float(p["z"])))
		if _vivos.has(idx):
			var m = _vivos[idx]
			if not is_instance_valid(m):
				_vivos.erase(idx)
			elif d > LEJOS and m._estado != "ko":
				m.queue_free()
				_vivos.erase(idx)
		elif d < CERCA and not _vuelve_en.has(idx):
			_aparecer(idx)


func _aparecer(idx: int) -> void:
	var p: Dictionary = _puntos[idx]
	var c := Vector2i(floori(float(p["x"])), floori(float(p["z"])))
	var m := Monstruo.new()
	m.mundo = mundo
	m.jugador = jugador
	m.capa = capa
	add_child(m)
	m.preparar(_datos[str(p["tipo"])], Vector3(float(p["x"]), mundo.superficie(c), float(p["z"])))
	m.derrotado.connect(func(mm: Node3D) -> void: _al_derrotar(idx, mm.get("ultimo_de_bot") == true))
	_vivos[idx] = m


func _al_derrotar(idx: int, de_bot := false) -> void:
	var d: Dictionary = _datos[str(_puntos[idx]["tipo"])]
	_vuelve_en[idx] = float(d["reaparece"])
	if Red.progreso != null and not de_bot:          # lo que derrota un bot no da experiencia ni botín
		Red.exp_monstruo(str(d["id"]))          # en línea el servidor valida y suma la misma exp
		Red.progreso.sumar_exp(int(d["exp"]))
		_soltar_botin(d)


## Equipo para la raza del jugador: rareza según el rango del monstruo (las mejores, solo de monstruos de más nivel).
func _soltar_botin(d: Dictionary) -> void:
	var rango := str(d.get("rango", "normal"))
	if randf() > float(PROB_BOTIN.get(rango, 0.2)):
		return
	var pesos: Array = PESOS.get(rango, PESOS["normal"]).duplicate()
	var nv := int(d.get("nivel", 1))
	if nv < 8: pesos[1] = 0
	if nv < 20: pesos[2] = 0
	if nv < 35: pesos[3] = 0
	var total := 0
	for w in pesos:
		total += int(w)
	if total <= 0:
		return
	var tiro := randi() % total
	var rareza := "normal"
	for i in pesos.size():
		tiro -= int(pesos[i])
		if tiro < 0:
			rareza = RAREZAS[i]
			break
	var opciones := []
	for id in Red.progreso.objetos_de_mi_raza():
		if str(Progresion.objeto(id)["rareza"]) == rareza:
			opciones.append(id)
	if opciones.is_empty():
		return
	var id: String = opciones[randi() % opciones.size()]
	botin.emit(id, Red.progreso.recibir_objeto(id))
