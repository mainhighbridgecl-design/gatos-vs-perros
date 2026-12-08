extends Control
## Joystick virtual multitáctil (joystick_base + joystick_palanca).
## Sigue a un solo dedo por su índice, así otro dedo puede usar el botón de ataque.

signal movido(vector: Vector2)   # largo 0..1, espacio de pantalla

const RADIO := 80.0          # recorrido máximo de la palanca (px)
const MARGEN_TOQUE := 70.0   # zona extra alrededor de la base que también activa

var vector := Vector2.ZERO
var _dedo := -1

@onready var palanca: TextureRect = $Palanca


func _centro() -> Vector2:
	return get_global_rect().get_center()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _dedo == -1:
			if get_global_rect().grow(MARGEN_TOQUE).has_point(event.position):
				_dedo = event.index
				_mover(event.position)
				get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _dedo:
			_dedo = -1
			_soltar()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _dedo:
		_mover(event.position)
		get_viewport().set_input_as_handled()


func _mover(punto: Vector2) -> void:
	var d := (punto - _centro()).limit_length(RADIO)
	vector = d / RADIO
	_colocar_palanca(d)
	movido.emit(vector)


func _soltar() -> void:
	vector = Vector2.ZERO
	_colocar_palanca(Vector2.ZERO)
	movido.emit(vector)


func _colocar_palanca(d: Vector2) -> void:
	palanca.position = size / 2.0 - palanca.size / 2.0 + d
