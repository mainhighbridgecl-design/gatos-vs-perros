extends Node3D
## Aparición de monstruos: lee los puntos de juego/datos/mundo/indice.json ("monstruos": [{tipo, x, z}]) y los
## datos de juego/datos/monstruos.json. Solo existen los que están cerca del jugador (los lejanos se borran y
## vuelven a aparecer al acercarse); los derrotados reaparecen en su punto después de "reaparece" segundos.
## Al derrotar uno, el jugador gana su experiencia (Red.progreso).
## Por ahora los monstruos son de cada jugador (no se comparten online).

signal botin(id: String, resultado: String)   # material o usable que soltó un monstruo: cuántos entraron ("2") o "lleno"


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
		# cartas de experiencia: el servidor suma lo mismo (mira las cartas del equipo guardado)
		Red.progreso.sumar_exp(int(round(int(d["exp"]) * (1.0 + float(Red.progreso.efectos_cartas()["exp"]) / 100.0))))
		if not Red.en_mundo:
			_soltar_oro_local(d)                 # en línea el oro lo da el servidor (con la experiencia)
		_soltar_botin(d)


## Botín (juego/datos/forja.json, herramientas/forja.py): materiales del tramo del monstruo y a veces usables.
## Ya no se suelta equipo listo: se forja con los materiales.
func _soltar_botin(d: Dictionary) -> void:
	var f := Progresion.forja()
	var rango := str(d.get("rango", "normal"))
	var t := Progresion.tramo_de_nivel(int(d.get("nivel", 1)))
	var pb: Dictionary = f.get("botin", {}).get(rango, f.get("botin", {}).get("normal", {}))
	var pu: Dictionary = f.get("botin_usables", {}).get(rango, {})
	var ec: Dictionary = Red.progreso.efectos_cartas()
	var mas_mat := float(ec["materiales"]) / 100.0       # carta del Ratón ladrón: a veces un material más
	var mas_poc := 1.0 + float(ec["pociones"]) / 100.0   # carta del Mapache: más pociones
	var sale := {}
	if randf() < float(pb.get("comun", 0.0)):
		_sumar(sale, "mat_%d_%s" % [t, "a" if randf() < 0.6 else "b"], 1 if rango == "normal" else 3)
	if randf() < float(pb.get("comun_extra", 0.0)):
		_sumar(sale, "mat_%d_%s" % [t, "b" if randf() < 0.6 else "a"], 1 if rango == "normal" else 3)
	if randf() < float(pb.get("esencia", 0.0)):
		_sumar(sale, "mat_%d_esencia" % t, 1 if rango != "jefe" else 2)
	if randf() < float(pb.get("nucleo", 0.0)):
		_sumar(sale, "mat_%d_nucleo" % t, 1)
	if mas_mat > 0.0 and randf() < mas_mat:
		_sumar(sale, "mat_%d_%s" % [t, "a" if randf() < 0.5 else "b"], 1)
	if randf() < float(pu.get("pocion", 0.0)) * mas_poc:
		_sumar(sale, "pocion_%d" % t, 1 if rango == "normal" else 2)
	if randf() < float(pu.get("pergamino", 0.0)):
		_sumar(sale, "pergamino_regreso", 1)
	# carta del monstruo: la misma probabilidad para todos (también minijefes y jefes)
	if randf() < float(f.get("prob_carta", 0.0001)) and not Progresion.carta("carta_" + str(d.get("id", ""))).is_empty():
		_sumar(sale, "carta_" + str(d["id"]), 1)
	for id in sale:
		var entro := Red.progreso.recibir_cosa(id, int(sale[id]))
		botin.emit(id, "%d" % entro if entro > 0 else "lleno")


static var _reglas_oro := {}


## Oro sin conexión, con las mismas reglas que el servidor (juego/datos/mercado.json).
func _soltar_oro_local(d: Dictionary) -> void:
	if _reglas_oro.is_empty():
		var r0 = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mercado.json"))
		_reglas_oro = r0 if r0 is Dictionary else {"oro": {"normal": {}}}
	var reglas := _reglas_oro
	var r: Dictionary = reglas["oro"].get(str(d.get("rango", "normal")), reglas["oro"]["normal"])
	if randf() >= float(r.get("prob", 0.0)):
		return
	var n := int(floor(float(r.get("base", 1)) + int(d.get("nivel", 1)) * float(r.get("por_nivel", 0.0))))
	Red.sumar_oro_local(randi_range(maxi(1, ceili(n / 2.0)), maxi(1, n)))


static func _sumar(d: Dictionary, id: String, n: int) -> void:
	d[id] = int(d.get(id, 0)) + n
