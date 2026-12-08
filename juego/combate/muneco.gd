extends Node2D
## Muñeco de entrenamiento: recibe golpes, muestra el daño flotante y su barra de vida
## se recarga sola (tras unos segundos sin golpes, o al llegar a 0).

const NumeroFlotante := preload("res://juego/combate/numero_flotante.gd")

const VIDA_MAX := 1000
const ESPERA_RECARGA := 2.5     # segundos sin golpes antes de recargar
const ESPERA_SI_VACIO := 0.8
const VELOCIDAD_RECARGA := 800.0  # vida por segundo

var mundo: Node = null
var pos := Vector2.ZERO
var alto := 0.0
var vida := float(VIDA_MAX)
var _sin_golpes := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var barra: TextureProgressBar = $Barra


func _ready() -> void:
	add_to_group("objetivo_combate")
	barra.max_value = VIDA_MAX
	barra.value = vida


func colocar(celda: Vector2i) -> void:
	pos = Vector2(celda.x, celda.y)
	if mundo == null:
		return
	alto = mundo.altura_suave(pos.x, pos.y)
	position = mundo.celda_a_pantalla(pos.x, pos.y, alto)
	z_index = mundo.orden_z(pos.x, pos.y, alto)


func recibir_golpe(danio: int) -> void:
	vida = maxf(0.0, vida - danio)
	barra.value = vida
	_sin_golpes = 0.0
	NumeroFlotante.crear(get_parent(), position + Vector2(0, sprite.offset.y - 20.0), danio)


func _process(delta: float) -> void:
	if vida >= VIDA_MAX:
		return
	_sin_golpes += delta
	var espera := ESPERA_SI_VACIO if vida <= 0.0 else ESPERA_RECARGA
	if _sin_golpes >= espera:
		vida = minf(VIDA_MAX, vida + VELOCIDAD_RECARGA * delta)
		barra.value = vida
