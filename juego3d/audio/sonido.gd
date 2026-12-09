extends Node
## Música y efectos de sonido (autoload "Sonido").
## Los archivos salen de juego/audio/ y se generan con herramientas/audio/musica.py y efectos.py.
##
## Uso desde cualquier script (sin depender del nombre global):
##     const Son := preload("res://juego3d/audio/son.gd")
##     Son.ef("impacto", objetivo.global_position)   # efecto 3D en esa posición
##     Son.ef("ui_confirmar")                         # efecto 2D (interfaz)
##     Son.musica("titulo")
##
## Música: una por zona, con fundido cruzado al cambiar de región; mientras un jefe te
## persigue suena "jefe" y al terminar vuelve la de la zona.
## Botones de los menús: cualquier Button con texto suena "ui_clic" solo (meta "sin_sonido" lo evita).

const RUTA_MUSICA := "res://juego/audio/musica/%s.ogg"
const RUTA_EFECTO := "res://juego/audio/efectos/%s.ogg"
const INDICE := "res://juego/audio/efectos/indice.json"
const CONFIG := "user://audio.cfg"

const MUSICA_ZONA := {
	"bosque": "bosque", "pueblo": "pueblo", "puerto": "puerto", "pantano": "pantano",
	"montana": "montana", "fort": "fortaleza",
}
## efectos con varias versiones: se elige una al azar (nombre_1, nombre_2, ...)
const VARIANTES := {"paso_pasto": 3, "paso_piedra": 3, "paso_agua": 3}

const MUSICA_DB := -7.0          # la música va por debajo de los efectos
const FUNDIDO := 1.6             # segundos del fundido cruzado
const VOCES_2D := 12
const VOCES_3D := 28
const ANTI_REPETIR := 0.045      # el mismo efecto no se repite antes de esto (s)

var volumen_musica := 0.8
var volumen_efectos := 1.0

var _musica: Array[AudioStreamPlayer] = []
var _activa := 0
var _actual := ""
var _zona := ""
var _jefes := {}
var _vol_db := {}
var _cache := {}
var _voces2d: Array[AudioStreamPlayer] = []
var _voces3d := 0
var _ultimo := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_bus("Musica")
	_crear_bus("Efectos")
	_cargar_config()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musica"
		p.volume_db = -80.0
		add_child(p)
		_musica.append(p)
	for i in VOCES_2D:
		var v := AudioStreamPlayer.new()
		v.bus = "Efectos"
		add_child(v)
		_voces2d.append(v)
	if FileAccess.file_exists(INDICE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(INDICE))
		if d is Dictionary:
			_vol_db = d.get("volumen_db", {})
	get_tree().node_added.connect(_al_agregar_nodo)


# ------------------------------------------------------------------ música

func musica(nombre: String) -> void:
	if nombre == _actual:
		return
	var st := _stream(RUTA_MUSICA % nombre)
	if st == null:
		return
	_actual = nombre
	if "loop" in st:
		st.set("loop", true)
	var viejo := _musica[_activa]
	_activa = 1 - _activa
	var nuevo := _musica[_activa]
	nuevo.stream = st
	nuevo.volume_db = -40.0
	nuevo.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(nuevo, "volume_db", MUSICA_DB, FUNDIDO).set_trans(Tween.TRANS_SINE)
	if viejo.playing:
		tw.tween_property(viejo, "volume_db", -60.0, FUNDIDO).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(viejo.stop)


func parar_musica() -> void:
	_actual = ""
	for p in _musica:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -60.0, FUNDIDO)
			tw.tween_callback(p.stop)


## La región del mundo cambió (id de zona del índice: bosque, pueblo, puerto, pantano, montana, fort).
func musica_zona(id: String) -> void:
	_zona = id
	if _jefes.is_empty():
		musica(MUSICA_ZONA.get(id, "bosque"))


## Un jefe empezó a perseguir al jugador.
func jefe_caza(n: Node) -> void:
	_jefes[n.get_instance_id()] = true
	musica("jefe")


## El jefe cayó, volvió a su casa o desapareció.
func jefe_suelta(n: Node) -> void:
	_jefes.erase(n.get_instance_id())
	if _jefes.is_empty() and _zona != "":
		musica(MUSICA_ZONA.get(_zona, "bosque"))


# ------------------------------------------------------------------ efectos

## pos: Vector3 para sonido en el mundo (se oye más fuerte cerca de la cámara), o null para 2D.
func efecto(nombre: String, pos: Variant = null, vol_db := 0.0, tono := 1.0, variar := 0.06) -> void:
	var base := nombre
	if VARIANTES.has(nombre):
		nombre = "%s_%d" % [nombre, randi_range(1, int(VARIANTES[nombre]))]
	var ahora := Time.get_ticks_msec() / 1000.0
	if ahora - float(_ultimo.get(base, -1.0)) < ANTI_REPETIR:
		return
	_ultimo[base] = ahora
	var st := _stream(RUTA_EFECTO % nombre)
	if st == null:
		return
	var db := float(_vol_db.get(nombre, _vol_db.get(base, 0.0))) + vol_db
	var t := tono * randf_range(1.0 - variar, 1.0 + variar)
	if pos is Vector3:
		if _voces3d >= VOCES_3D:
			return
		var p := AudioStreamPlayer3D.new()
		p.stream = st
		p.bus = "Efectos"
		p.volume_db = db
		p.pitch_scale = t
		p.unit_size = 7.0
		p.max_distance = 50.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		p.global_position = pos
		_voces3d += 1
		p.finished.connect(func() -> void:
			_voces3d -= 1
			p.queue_free())
		p.play()
	else:
		var v := _voz_libre()
		v.stream = st
		v.volume_db = db
		v.pitch_scale = t
		v.play()


func _voz_libre() -> AudioStreamPlayer:
	var mejor := _voces2d[0]
	var mayor := -1.0
	for v in _voces2d:
		if not v.playing:
			return v
		var pos := v.get_playback_position()
		if pos > mayor:
			mayor = pos
			mejor = v
	return mejor


func _stream(ruta: String) -> AudioStream:
	if _cache.has(ruta):
		return _cache[ruta]
	var st: AudioStream = null
	if ResourceLoader.exists(ruta):
		st = load(ruta) as AudioStream
	_cache[ruta] = st
	return st


func _al_agregar_nodo(n: Node) -> void:
	if n is Button and not n.has_meta("sin_sonido"):
		var b := n as Button
		b.pressed.connect(func() -> void:
			if b.text != "" and not b.has_meta("sin_sonido"):
				efecto("ui_clic"))


# ------------------------------------------------------------------ volumen

func poner_volumen_musica(v: float) -> void:
	volumen_musica = clampf(v, 0.0, 1.0)
	_aplicar_volumen()
	_guardar_config()


func poner_volumen_efectos(v: float) -> void:
	volumen_efectos = clampf(v, 0.0, 1.0)
	_aplicar_volumen()
	_guardar_config()


func _aplicar_volumen() -> void:
	for par in [["Musica", volumen_musica], ["Efectos", volumen_efectos]]:
		var i := AudioServer.get_bus_index(par[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(par[1], 0.0001)))
			AudioServer.set_bus_mute(i, par[1] <= 0.001)


func _crear_bus(nombre: String) -> void:
	if AudioServer.get_bus_index(nombre) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, nombre)
	AudioServer.set_bus_send(i, "Master")


func _cargar_config() -> void:
	var c := ConfigFile.new()
	if c.load(CONFIG) == OK:
		volumen_musica = float(c.get_value("audio", "musica", volumen_musica))
		volumen_efectos = float(c.get_value("audio", "efectos", volumen_efectos))
	_aplicar_volumen()


func _guardar_config() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "musica", volumen_musica)
	c.set_value("audio", "efectos", volumen_efectos)
	c.save(CONFIG)
