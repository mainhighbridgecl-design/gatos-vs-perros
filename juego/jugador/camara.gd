extends Camera2D
## Cámara que sigue al jugador (es hija del Jugador) con zoom por pellizco (2 dedos),
## gesto de trackpad y rueda del mouse. Los dedos que usa el HUD (joystick, botones)
## no llegan aquí porque el HUD los marca como manejados.

const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.6
const PASO_RUEDA := 1.1

var _dedos := {}            # índice -> posición en pantalla
var _distancia_inicial := 0.0
var _zoom_inicial := 1.0


const ZOOM_INICIAL := 0.6   # se ve más mapa al empezar (antes 1.0)


func _ready() -> void:
	zoom = Vector2(ZOOM_INICIAL, ZOOM_INICIAL)
	make_current()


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
		_fijar_zoom(zoom.x * event.factor)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_fijar_zoom(zoom.x * PASO_RUEDA)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_fijar_zoom(zoom.x / PASO_RUEDA)


func _reiniciar_pellizco() -> void:
	if _dedos.size() >= 2:
		var p := _dedos.values()
		_distancia_inicial = (p[0] as Vector2).distance_to(p[1])
		_zoom_inicial = zoom.x
	else:
		_distancia_inicial = 0.0


func _fijar_zoom(z: float) -> void:
	z = clampf(z, ZOOM_MIN, ZOOM_MAX)
	zoom = Vector2(z, z)
