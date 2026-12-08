extends Node
## Une la escena del mundo con la red: manda la posición del jugador (10 veces por segundo), crea y mueve a
## los otros jugadores, y muestra los golpes PvP (daño flotante), el KO (estrellitas) y la reaparición en la base.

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
	_enviar()


func _process(delta: float) -> void:
	_t += delta
	if _t >= ENVIO:
		_t = 0.0
		_enviar()


func _enviar() -> void:
	if jugador != null and not jugador.ko:
		Red.enviar_movimiento(jugador.global_position, jugador.angulo(), jugador.caminando())


func _estado(lista: Array) -> void:
	var vistos := {}
	for d in lista:
		var id := str(d.get("id", ""))
		if id == Red.usuario_id:
			hud.poner_vida(int(d.get("vida", VIDA_MAX)), VIDA_MAX)
			continue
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
		hud.poner_vida(int(d.get("vida", 0)), VIDA_MAX)
	elif _remotos.has(obj):
		cabeza = _remotos[obj].cabeza()
	else:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		NumeroFlotante.crear(_capa, cam.unproject_position(cabeza), int(d.get("danio", 0)))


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
	var c := Vector2i(floori(base.x), floori(base.z))
	mundo.preparar(c)
	jugador.colocar(mundo.centro_celda(c))
	jugador.poner_ko(false)
	hud.poner_vida(VIDA_MAX, VIDA_MAX)
	_enviar()
