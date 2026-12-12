extends Node
## Une la escena del mundo con la red: manda la posición del jugador (10 veces por segundo), crea y mueve a
## los otros jugadores, y muestra los golpes PvP (daño flotante), el KO (estrellitas) y la reaparición en la base.

const Son := preload("res://juego3d/audio/son.gd")
const JugadorRemoto := preload("res://juego3d/red/jugador_remoto.gd")
const NumeroFlotante := preload("res://juego/combate/numero_flotante.gd")
const Bases := preload("res://juego3d/red/bases.gd")
const ENVIO := 0.1                 # segundos entre envíos de posición
const VIDA_MAX := 2000

var jugador: CharacterBody3D = null
var mundo: Node = null
var hud: Node = null

var _remotos := {}                 # id -> JugadorRemoto
var _capa: Control = null
var _t := 0.0


func _ready() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 0
	add_child(cl)
	_capa = Control.new()
	_capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_capa)
	Red.estado.connect(_estado)
	Red.golpe.connect(_golpe)
	Red.ko.connect(_ko)
	Red.reaparecer.connect(_reaparecer)
	Red.habilidad_vista.connect(_habilidad_vista)
	Red.revivir.connect(_revivir)
	_enviar()


func _process(delta: float) -> void:
	_t += delta
	if _t >= ENVIO:
		_t = 0.0
		_enviar()


func _enviar() -> void:
	if jugador != null and not jugador.ko:
		Red.enviar_movimiento(jugador.global_position, jugador.angulo(), jugador.caminando(), jugador.golpes, jugador._dur_ataque, jugador.punto_ataque)


func _estado(lista: Array) -> void:
	var vistos := {}
	for d in lista:
		var id := str(d.get("id", ""))
		if id == Red.usuario_id:
			continue                         # la barra sigue la vida del jugador (antes la pisaba la del PvP y nunca bajaba)
		vistos[id] = true
		if _remotos.has(id):
			_remotos[id].actualizar(d)
		else:
			var r := JugadorRemoto.new()
			mundo.get_parent().add_child(r)
			r.iniciar(d, str(Red.personaje.get("bando", "")), _capa)
			_remotos[id] = r
	for id in _remotos.keys():
		if not vistos.has(id):
			_remotos[id].queue_free()
			_remotos.erase(id)


func _golpe(d: Dictionary) -> void:
	var obj := str(d.get("objetivo", ""))
	var cabeza := Vector3.ZERO
	if obj == Red.usuario_id:
		cabeza = jugador.global_position + Vector3(0, 2.3, 0)
		Son.ef(jugador.sonido_voz("herido"), jugador.global_position + Vector3(0, 1, 0))
		# el servidor lleva la vida del PvP sobre VIDA_MAX: se pasa la misma fracción a la vida del jugador
		jugador.perder_vida_pvp(float(d.get("danio", 0)) / VIDA_MAX)
	elif _remotos.has(obj):
		cabeza = _remotos[obj].cabeza()
	else:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var p := cam.unproject_position(cabeza)
		if obj == Red.usuario_id and cam.get("primera_persona") == true:
			p = get_viewport().get_visible_rect().size * Vector2(0.5, 0.62)   # en primera persona: el daño que recibo, al centro
		elif cam.is_position_behind(cabeza):
			p = Vector2(-1000, -1000)
		NumeroFlotante.crear(_capa, p, int(d.get("danio", 0)))
	_estado_de_habilidad(d, obj)


## Si el golpe fue de una habilidad con efecto de estado, se aplica (a mí de verdad; al otro, cómo se ve).
func _estado_de_habilidad(d: Dictionary, obj: String) -> void:
	var id = d.get("habilidad")
	if id == null or not id is String:
		return
	var h := _habilidad(id)
	var est: Dictionary = h.get("mecanica", {}).get("estado", {})
	if est.is_empty():
		return
	var nodo: Node3D = jugador if obj == Red.usuario_id else _remotos.get(obj)
	var quien: Node3D = _remotos.get(str(d.get("atacante", "")))
	if nodo == null:
		return
	var valor := float(est.get("valor", 0))
	if str(est["tipo"]) in ["quemado", "veneno", "maldito"]:
		valor = 0.0                          # el daño en el tiempo lo calcula el servidor con los golpes
	Estados.de(nodo).aplicar(str(est["tipo"]), float(est["s"]), valor,
			quien.global_position if quien else nodo.global_position, quien)


## Habilidad por id en cualquier raza (para las de otros jugadores).
static func _habilidad(id: String) -> Dictionary:
	for r in Progresion.datos().get("razas", []):
		for rama in r["ramas"]:
			for h in rama["habilidades"]:
				if h["id"] == id:
					return h
	return {}


## Otro jugador lanzó una habilidad: se dibuja igual que la mía, sin daño (el servidor hace la mecánica).
func _habilidad_vista(d: Dictionary) -> void:
	var r: Node3D = _remotos.get(str(d.get("lanzador", "")))
	var lan = jugador.get("lanzador")
	if r == null or lan == null:
		return
	var h := _habilidad(str(d.get("id", "")))
	if h.is_empty():
		return
	var dir := Vector3(float(d.get("dx", 0)), 0, float(d.get("dz", 1)))
	var punto := Vector3(float(d.get("px", r.global_position.x)), r.global_position.y, float(d.get("pz", r.global_position.z)))
	lan.ejecutar(r, str(h["id"]), h.get("mecanica", {}), true, dir, punto)


func _revivir(d: Dictionary) -> void:
	var obj := str(d.get("objetivo", ""))
	if obj == Red.usuario_id:
		jugador.poner_ko(false)
		jugador.curar_todo()
	elif _remotos.has(obj):
		_remotos[obj].poner_ko(false)


func _ko(d: Dictionary) -> void:
	var obj := str(d.get("objetivo", ""))
	if obj == Red.usuario_id:
		jugador.poner_ko(true)
	elif _remotos.has(obj):
		_remotos[obj].poner_ko(true)


func _reaparecer(d: Dictionary) -> void:
	if str(d.get("objetivo", "")) != Red.usuario_id:
		return
	var base := Bases.base(str(Red.personaje.get("bando", "gatos")))
	if Red.en_batalla and d.has("x"):          # en el Battleground: la base de su bando en la arena
		base = Vector3(float(d["x"]), float(d.get("y", 9)), float(d["z"]))
	var c := Vector2i(floori(base.x), floori(base.z))
	mundo.preparar(c)
	jugador.colocar(mundo.centro_celda(c))
	jugador.poner_ko(false)
	jugador.curar_todo()
	_enviar()
