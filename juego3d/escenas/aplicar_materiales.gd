extends Node
## Fuerza los materiales visuales correctos al iniciar la escena (propuesta de Infinall/Fable):
## mundo con cubo_mundo.gdshader (y las texturas de patrón), agua con agua_pantano.gdshader
## y personajes con el voxel.gdshader cinematográfico. Lo crea principal3d.gd al principio de _ready().

const SHADER_MUNDO := preload("res://juego3d/materiales/cubo_mundo.gdshader")
const SHADER_AGUA := preload("res://juego3d/materiales/agua_pantano.gdshader")
const SHADER_VOXEL := preload("res://juego3d/materiales/voxel.gdshader")

## Parámetros del mundo (deben coincidir con cubo_mundo.gdshader)
const TINTE_PANTANO := Color(0.78, 0.92, 0.78)
const LUZ_CALIDA := Color(1.08, 0.97, 0.82)
const SOMBRA_FRIA := Color(0.80, 0.93, 0.98)
const SATURACION := 1.10


func _ready() -> void:
	await get_tree().process_frame          # espera un cuadro para que el mundo cargue
	_aplicar_mundo()
	_aplicar_voxel()
	print("AplicarMateriales: shaders visuales forzados.")


func _aplicar_mundo() -> void:
	var mundo := get_tree().root.find_child("Mundo3D", true, false)
	if mundo == null:
		push_warning("AplicarMateriales: no se encontró Mundo3D.")
		return
	var mat_mundo := _mat_mundo()
	var mat_agua := _mat_agua()
	for trozo in mundo.get_children():
		if not (trozo is Node3D):
			continue
		for hijo in trozo.get_children():
			if not (hijo is MeshInstance3D):
				continue
			if hijo.name == "Agua" or hijo.name == "LosasAgua":
				hijo.material_override = mat_agua
			else:
				hijo.material_override = mat_mundo


func _mat_mundo() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_MUNDO
	for cara in ["arriba", "x", "z"]:
		m.set_shader_parameter("patron_" + cara, load("res://arte3d/objetos/patron_%s.png" % cara))
	m.set_shader_parameter("tinte_pantano", Vector3(TINTE_PANTANO.r, TINTE_PANTANO.g, TINTE_PANTANO.b))
	m.set_shader_parameter("luz_calida", Vector3(LUZ_CALIDA.r, LUZ_CALIDA.g, LUZ_CALIDA.b))
	m.set_shader_parameter("sombra_fria", Vector3(SOMBRA_FRIA.r, SOMBRA_FRIA.g, SOMBRA_FRIA.b))
	m.set_shader_parameter("saturacion", SATURACION)
	return m


func _mat_agua() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_AGUA
	return m


## Busca los MeshInstance3D de los personajes y les pone el shader cinematográfico.
func _aplicar_voxel() -> void:
	for jugador in get_tree().get_nodes_in_group("jugadores"):
		_voxel_en(jugador)
	for nombre in ["Jugador3D", "Muneco3D"]:
		var n := get_tree().root.find_child(nombre, true, false)
		if n != null:
			_voxel_en(n)


func _voxel_en(raiz: Node) -> void:
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi as MeshInstance3D
		if mesh == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_VOXEL
		mat.set_shader_parameter("calidad", 0)
		mesh.material_override = mat
