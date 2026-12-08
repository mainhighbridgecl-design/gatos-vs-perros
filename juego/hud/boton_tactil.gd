extends TextureRect
## Botón redondo multitáctil, sin texto. Cambia a la textura "presionado" mientras
## el dedo está encima (si se le asigna una).

signal presionado
signal soltado

@export var textura_normal: Texture2D
@export var textura_presionado: Texture2D

var _dedo := -1


func _ready() -> void:
	if textura_normal != null:
		texture = textura_normal


func _dentro(punto: Vector2) -> bool:
	var r := get_global_rect()
	return punto.distance_to(r.get_center()) <= minf(r.size.x, r.size.y) / 2.0


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _dedo == -1 and _dentro(event.position):
			_dedo = event.index
			if textura_presionado != null:
				texture = textura_presionado
			presionado.emit()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _dedo:
			_dedo = -1
			if textura_normal != null:
				texture = textura_normal
			soltado.emit()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _dedo:
		get_viewport().set_input_as_handled()
