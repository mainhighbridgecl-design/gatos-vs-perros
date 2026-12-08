extends Node3D
## Estrellitas de KO (sin sangre): 3 estrellas de cubitos dorados que giran sobre la cabeza.
## Mismo estilo de vóxeles; el dorado es el de los personajes (GOLD de herramientas/personajes_v2.py).

const DORADO := Color8(236, 190, 72)
const CLARO := Color8(255, 236, 160)
const CUBO := 0.12
const RADIO := 0.6
const ANCLA := Vector3(0, 1.9, 0)     # cabeza, en coordenadas del modelo (aunque esté tumbado)
const SOBRE := 0.7                    # altura sobre la cabeza
const VUELTAS_POR_SEGUNDO := 0.6

var _t := 0.0
var _estrellas: Array[Node3D] = []


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = DORADO
	var mat_centro := StandardMaterial3D.new()
	mat_centro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_centro.albedo_color = CLARO
	var caja := BoxMesh.new()
	caja.size = Vector3.ONE * CUBO
	for i in 3:
		var e := Node3D.new()
		# estrella de 5 cubitos: centro claro y 4 puntas
		for d in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
			var mi := MeshInstance3D.new()
			mi.mesh = caja
			mi.material_override = mat_centro if d == Vector3.ZERO else mat
			mi.position = d * CUBO
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			e.add_child(mi)
		add_child(e)
		_estrellas.append(e)


func _process(delta: float) -> void:
	_t += delta
	# sobre la cabeza y siempre horizontal, aunque el cuerpo esté tumbado
	var padre := get_parent() as Node3D
	global_transform = Transform3D(Basis.IDENTITY, padre.global_transform * ANCLA + Vector3(0, SOBRE, 0))
	for i in _estrellas.size():
		var a := TAU * (_t * VUELTAS_POR_SEGUNDO + float(i) / _estrellas.size())
		_estrellas[i].position = Vector3(cos(a) * RADIO, 0.08 * sin(a * 2.0), sin(a) * RADIO)
		_estrellas[i].rotation.y = -a
