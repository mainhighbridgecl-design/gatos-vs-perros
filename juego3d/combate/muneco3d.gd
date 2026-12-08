extends Node3D
## Muñeco de entrenamiento en 3D: modelos de vóxeles de herramientas/muneco_vox.py exportados a
## arte3d/objetos/muneco_entrenamiento/{normal,golpe}.glb; al recibir un golpe muestra la pose "golpe".
## Misma barra que se recarga y mismo número de daño flotante (juego/combate/).
## La barra y los números se dibujan en pantalla sobre el punto 3D del muñeco.

signal derribado                  # la barra llegó a 0 (da experiencia mientras el jugador aprende)

const NumeroFlotante := preload("res://juego/combate/numero_flotante.gd")

const VIDA_MAX := 1000
const ESPERA_RECARGA := 2.5
const ESPERA_SI_VACIO := 0.8
const VELOCIDAD_RECARGA := 800.0
## Barra y número: en px del arte (127.6 px = 1 bloque de alto) sobre la cabeza del modelo.
const BARRA_SOBRE_CABEZA := 40.0
const NUMERO_SOBRE_CABEZA := 22.0
const MEDIO_ANCHO_BARRA := 60.0
const ESCALA_BARRA := 0.364
const ALTO_BLOQUE_PX := 127.6
const TIEMPO_GOLPE := 0.15        # segundos que se ve la pose de golpe

var mundo: Node = null
var vida := float(VIDA_MAX)
var _sin_golpes := 0.0
var _alto_px := 228.0             # alto del modelo en px del arte (se calcula al colocarlo)
var _t_golpe := 0.0
var _normal: Node3D = null
var _golpe: Node3D = null

@onready var superposicion: Control = $Superposicion/Raiz
@onready var barra: TextureProgressBar = $Superposicion/Raiz/Barra


func _ready() -> void:
	add_to_group("objetivo_combate")
	barra.max_value = VIDA_MAX
	barra.value = vida


func colocar(c: Vector2i) -> void:
	global_position = mundo.centro_celda(c)
	var material := ShaderMaterial.new()
	material.shader = load("res://juego3d/materiales/voxel.gdshader")
	_normal = _modelo("normal", material)
	_golpe = _modelo("golpe", material)
	_golpe.visible = false
	var alto := 0.0
	for mi in _normal.find_children("*", "MeshInstance3D", true, false):
		alto = maxf(alto, (mi as MeshInstance3D).get_aabb().end.y)
	_alto_px = alto * ALTO_BLOQUE_PX


func _modelo(pose: String, material: Material) -> Node3D:
	var n: Node3D = (load("res://arte3d/objetos/muneco_entrenamiento/%s.glb" % pose) as PackedScene).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = material
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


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
	var antes := vida
	vida = maxf(0.0, vida - danio)
	if antes > 0.0 and vida <= 0.0:
		derribado.emit()
	barra.value = vida
	_sin_golpes = 0.0
	_t_golpe = TIEMPO_GOLPE
	if _normal != null:
		_normal.visible = false
		_golpe.visible = true
	NumeroFlotante.crear(superposicion, _en_pantalla(Vector2(0.0, -_alto_px - NUMERO_SOBRE_CABEZA)), danio)


func _process(delta: float) -> void:
	var e := _escala()
	barra.position = _en_pantalla(Vector2(-MEDIO_ANCHO_BARRA, -_alto_px - BARRA_SOBRE_CABEZA))
	barra.scale = Vector2.ONE * ESCALA_BARRA * e
	if _t_golpe > 0.0:
		_t_golpe -= delta
		if _t_golpe <= 0.0 and _normal != null:
			_normal.visible = true
			_golpe.visible = false
	if vida >= VIDA_MAX:
		return
	_sin_golpes += delta
	var espera := ESPERA_SI_VACIO if vida <= 0.0 else ESPERA_RECARGA
	if _sin_golpes >= espera:
		vida = minf(VIDA_MAX, vida + VELOCIDAD_RECARGA * delta)
		barra.value = vida
