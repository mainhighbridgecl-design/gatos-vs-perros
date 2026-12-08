extends Camera3D
## Cámara ortográfica isométrica fija (45° de giro, 35.26° de inclinación: la misma
## proyección que el arte 2D) que sigue al jugador. Zoom con pellizco, trackpad y rueda.
## Con zoom 1 un bloque mide en pantalla lo mismo que en el arte (110.5 px de medio ancho).

const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.6
const ZOOM_INICIAL := 0.6        # igual que la cámara 2D
const PASO_RUEDA := 1.1
const DISTANCIA := 40.0
const SUAVIZADO := 8.0
## Alto visible (en unidades del mundo) con zoom 1 en una pantalla de 1080 px de alto.
const TAMANO_ZOOM_1 := 1080.0 / (127.6 / 0.81649658)

var objetivo: Node3D = null
var zoom := ZOOM_INICIAL
var _dedos := {}
var _distancia_inicial := 0.0
var _zoom_inicial := 1.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	rotation = Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0)
	near = 0.5
	far = 200.0
	_fijar_zoom(ZOOM_INICIAL)
	make_current()
	if objetivo != null:
		global_position = _destino()


func _process(delta: float) -> void:
	if objetivo == null:
		return
	global_position = global_position.lerp(_destino(), clampf(SUAVIZADO * delta, 0.0, 1.0))


func _destino() -> Vector3:
	# apunta al cuerpo del jugador (un poco sobre los pies)
	return objetivo.global_position + Vector3(0, 1.0, 0) + global_basis.z * DISTANCIA


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_dedos[event.index] = event.position
		else:
			_dedos.erase(event.index)
		_reiniciar_pellizco()
	elif event is InputEventScreenDrag:
		if not _dedos.has(event.index):
			return
		_dedos[event.index] = event.position
		if _dedos.size() >= 2 and _distancia_inicial > 0.0:
			var p := _dedos.values()
			var d: float = (p[0] as Vector2).distance_to(p[1])
			_fijar_zoom(_zoom_inicial * d / _distancia_inicial)
			get_viewport().set_input_as_handled()
	elif event is InputEventMagnifyGesture:
		_fijar_zoom(zoom * event.factor)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_fijar_zoom(zoom * PASO_RUEDA)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_fijar_zoom(zoom / PASO_RUEDA)


func _reiniciar_pellizco() -> void:
	if _dedos.size() >= 2:
		var p := _dedos.values()
		_distancia_inicial = (p[0] as Vector2).distance_to(p[1])
		_zoom_inicial = zoom
	else:
		_distancia_inicial = 0.0


func _fijar_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	keep_aspect = KEEP_HEIGHT
	size = TAMANO_ZOOM_1 / zoom
