extends Node3D
## Aparición de monstruos: lee los puntos de juego/datos/mundo/indice.json ("monstruos": [{tipo, x, z}]) y los
## datos de juego/datos/monstruos.json. Solo existen los que están cerca del jugador (los lejanos se borran y
## vuelven a aparecer al acercarse); los derrotados reaparecen en su punto después de "reaparece" segundos.
## Al derrotar uno, el jugador gana su experiencia (Red.progreso).
## Por ahora los monstruos son de cada jugador (no se comparten online).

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
	m.derrotado.connect(func(_m: Node3D) -> void: _al_derrotar(idx))
	_vivos[idx] = m


func _al_derrotar(idx: int) -> void:
	var d: Dictionary = _datos[str(_puntos[idx]["tipo"])]
	_vuelve_en[idx] = float(d["reaparece"])
	if Red.progreso != null:
		Red.progreso.sumar_exp(int(d["exp"]))
