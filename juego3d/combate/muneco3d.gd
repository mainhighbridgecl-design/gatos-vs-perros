extends Node3D
## Muñeco de entrenamiento en 3D: su PNG (arte/objetos/muneco_entrenamiento.png) puesto igual que en 2D,
## con la misma barra que se recarga y el mismo número de daño flotante (juego/combate/).
## La barra y los números se dibujan en pantalla sobre el punto 3D del muñeco.

const NumeroFlotante := preload("res://juego/combate/numero_flotante.gd")

const VIDA_MAX := 1000
const ESPERA_RECARGA := 2.5
const ESPERA_SI_VACIO := 0.8
const VELOCIDAD_RECARGA := 800.0
## Posiciones en px del arte respecto al centro de la cara de arriba de su celda (como en 2D).
const BARRA_ARTE := Vector2(-60.0, -300.0)
const ESCALA_BARRA := 0.364
const NUMERO_ARTE := Vector2(0.0, -282.0)
const ALTO_BLOQUE_PX := 127.6

var mundo: Node = null
var vida := float(VIDA_MAX)
var _sin_golpes := 0.0

@onready var superposicion: Control = $Superposicion/Raiz
@onready var barra: TextureProgressBar = $Superposicion/Raiz/Barra


func _ready() -> void:
	add_to_group("objetivo_combate")
	barra.max_value = VIDA_MAX
	barra.value = vida


func colocar(c: Vector2i) -> void:
	global_position = mundo.centro_celda(c)
	var tex: Texture2D = load("res://arte/objetos/muneco_entrenamiento.png")
	mundo.poner_imagen(tex, mundo.ANCLA_MUNECO, global_position, self)


## Punto en pantalla de un desplazamiento en px del arte (escala según el zoom de la cámara).
func _en_pantalla(arte: Vector2) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2.ZERO
	var p0 := cam.unproject_position(global_position)
	var p1 := cam.unproject_position(global_position + Vector3.UP)
	var escala := p0.distance_to(p1) / ALTO_BLOQUE_PX
	return p0 + arte * escala


func _escala() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1.0
	return cam.unproject_position(global_position).distance_to(cam.unproject_position(global_position + Vector3.UP)) / ALTO_BLOQUE_PX


func recibir_golpe(danio: int) -> void:
	vida = maxf(0.0, vida - danio)
	barra.value = vida
	_sin_golpes = 0.0
	NumeroFlotante.crear(superposicion, _en_pantalla(NUMERO_ARTE), danio)


func _process(delta: float) -> void:
	var e := _escala()
	barra.position = _en_pantalla(BARRA_ARTE)
	barra.scale = Vector2.ONE * ESCALA_BARRA * e
	if vida >= VIDA_MAX:
		return
	_sin_golpes += delta
	var espera := ESPERA_SI_VACIO if vida <= 0.0 else ESPERA_RECARGA
	if _sin_golpes >= espera:
		vida = minf(VIDA_MAX, vida + VELOCIDAD_RECARGA * delta)
		barra.value = vida
