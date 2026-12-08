extends CanvasLayer
## Muestra el nombre y el nivel de la región al entrar en ella (arriba al centro), y se desvanece.

const ENTRADA := 0.3
const QUIETO := 2.4
const SALIDA := 0.7

@onready var caja: Control = $Caja
@onready var nombre: Label = $Caja/Nombre
@onready var nivel: Label = $Caja/Nivel

var _tween: Tween = null


func _ready() -> void:
	caja.modulate.a = 0.0


func mostrar(n: String, nv: String, _bando: String = "") -> void:
	nombre.text = n
	nivel.text = nv
	nivel.visible = nv != ""
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(caja, "modulate:a", 1.0, ENTRADA)
	_tween.tween_interval(QUIETO)
	_tween.tween_property(caja, "modulate:a", 0.0, SALIDA)
