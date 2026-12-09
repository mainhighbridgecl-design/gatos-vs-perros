extends Node3D
## Partículas baratas para dar vida al Pantano Pulga (avance 4 de gráficos).
## No dependen de GPU particles: CPUParticles3D es más predecible en GL Compatibility Android.
## El nodo sigue al jugador, así no llenamos todos los chunks con partículas.

const PANTANO_ID := "pantano"

@export var objetivo: Node3D = null
@export var mundo: Node = null

@export var radio_visible := 18.0
@export var altura_centro := 2.2
@export var suavizado := 8.0

@export var luciernagas_max := 28
@export var polen_max := 42
@export var bruma_max := 18

var _luciernagas: CPUParticles3D
var _polen: CPUParticles3D
var _bruma: CPUParticles3D

var _activo := true            # empiezan encendidas por defecto: _ready las apaga hasta entrar al pantano


func _ready() -> void:
	name = "ParticulasAmbiente"
	_luciernagas = _crear_luciernagas()
	_polen = _crear_polen()
	_bruma = _crear_bruma()
	add_child(_luciernagas)
	add_child(_polen)
	add_child(_bruma)
	_poner_activo(false)


func _process(delta: float) -> void:
	if objetivo == null or mundo == null or not is_instance_valid(objetivo):
		_poner_activo(false)
		return
	var destino := objetivo.global_position + Vector3(0.0, altura_centro, 0.0)
	global_position = global_position.lerp(destino, clampf(delta * suavizado, 0.0, 1.0))
	_poner_activo(_esta_en_pantano())


func _esta_en_pantano() -> bool:
	if mundo == null or objetivo == null:
		return false
	if not mundo.has_method("celda_de") or not mundo.has_method("zona_en"):
		return false
	var celda: Vector2i = mundo.celda_de(objetivo.global_position)
	var indice: int = mundo.zona_en(celda)
	if indice < 0 or indice >= mundo.zonas.size():
		return false
	return str(mundo.zonas[indice].get("id", "")) == PANTANO_ID


func _poner_activo(v: bool) -> void:
	if _activo == v:
		return
	_activo = v
	for p in [_luciernagas, _polen, _bruma]:
		if p == null:
			continue
		p.emitting = v
		p.visible = v


func _material_particula(color: Color, energia: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = energia > 0.0
	m.emission = color
	m.emission_energy_multiplier = energia
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.disable_receive_shadows = true
	return m


func _mesh_quad(tam: float, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	q.material = mat
	return q


func _crear_luciernagas() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Luciernagas"
	p.amount = luciernagas_max
	p.lifetime = 5.5
	p.preprocess = 4.0
	p.speed_scale = 0.7
	p.local_coords = true
	p.draw_order = CPUParticles3D.DRAW_ORDER_INDEX
	p.mesh = _mesh_quad(0.075, _material_particula(Color(1.0, 0.86, 0.34, 0.82), 0.9))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radio_visible, 3.2, radio_visible)
	p.direction = Vector3(0.0, 0.2, 0.0)
	p.spread = 180.0
	p.gravity = Vector3(0.0, 0.0, 0.0)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.42
	p.angular_velocity_min = -30.0
	p.angular_velocity_max = 30.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.7
	p.hue_variation_min = -0.04
	p.hue_variation_max = 0.04
	return p


func _crear_polen() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Polen"
	p.amount = polen_max
	p.lifetime = 6.5
	p.preprocess = 5.0
	p.speed_scale = 0.45
	p.local_coords = true
	p.mesh = _mesh_quad(0.045, _material_particula(Color(0.78, 0.86, 0.55, 0.32), 0.0))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radio_visible, 4.0, radio_visible)
	p.direction = Vector3(0.25, 0.08, -0.15)
	p.spread = 120.0
	p.gravity = Vector3(0.0, -0.012, 0.0)
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.25
	p.angular_velocity_min = -15.0
	p.angular_velocity_max = 15.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	return p


func _crear_bruma() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "BrumaBaja"
	p.amount = bruma_max
	p.lifetime = 8.0
	p.preprocess = 7.0
	p.speed_scale = 0.25
	p.local_coords = true
	p.mesh = _mesh_quad(1.8, _material_particula(Color(0.55, 0.68, 0.56, 0.14), 0.0))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radio_visible, 0.45, radio_visible)
	p.direction = Vector3(0.25, 0.02, -0.2)
	p.spread = 90.0
	p.gravity = Vector3(0.0, 0.0, 0.0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.18
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.8
	return p
