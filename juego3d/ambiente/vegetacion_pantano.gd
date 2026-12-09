extends Node3D
## Vegetación y props del Pantano Pulga: árboles torcidos, juncos, rocas y troncos (avance 5 de gráficos).
## Dispersión determinista por celda alrededor del jugador, con MultiMesh (barato en GL Compatibility).
## Solo en la zona "pantano" y solo sobre suelo sólido. Los juncos solo al borde del agua.

const PANTANO_ID := "pantano"

@export var objetivo: Node3D = null
@export var mundo: Node = null
@export var radio := 26                  # celdas alrededor del jugador con vegetación
@export var separacion := 3              # candidato cada N celdas (3 = tamaño de bloque)
@export var excluir_centro := Vector2i(486, 517)   # zona postal (avance 6): sin vegetación automática
@export var excluir_radio := 24

var _arboles: MultiMeshInstance3D
var _juncos: MultiMeshInstance3D
var _rocas: MultiMeshInstance3D
var _troncos: MultiMeshInstance3D

var _ultima_celda := Vector2i(999999, 999999)
var _activo := true


func _ready() -> void:
	name = "VegetacionPantano"
	_arboles = _nueva_capa(_mesh_arbol())
	_juncos = _nueva_capa(_mesh_junco())
	_rocas = _nueva_capa(_mesh_roca())
	_troncos = _nueva_capa(_mesh_tronco())
	for capa in [_arboles, _juncos, _rocas, _troncos]:
		add_child(capa)
	_poner_activo(false)


func _process(_delta: float) -> void:
	if objetivo == null or mundo == null or not is_instance_valid(objetivo):
		_poner_activo(false)
		return
	if not mundo.has_method("clase_en") or not mundo.has_method("celda_de"):
		return
	var c: Vector2i = mundo.celda_de(objetivo.global_position)
	var en := _en_pantano(c)
	_poner_activo(en)
	if not en or c == _ultima_celda:
		return
	_ultima_celda = c
	_rellenar(c)


func _en_pantano(c: Vector2i) -> bool:
	if not mundo.has_method("zona_en"):
		return false
	var i: int = mundo.zona_en(c)
	if i < 0 or i >= mundo.zonas.size():
		return false
	return str(mundo.zonas[i].get("id", "")) == PANTANO_ID


func _poner_activo(v: bool) -> void:
	if _activo == v:
		return
	_activo = v
	for capa in [_arboles, _juncos, _rocas, _troncos]:
		if capa != null:
			capa.visible = v


# ------------------------------------------------------------------ dispersión

func _rellenar(centro: Vector2i) -> void:
	var tr := {"arbol": [], "junco": [], "roca": [], "tronco": []}
	var cl := {"arbol": [], "junco": [], "roca": [], "tronco": []}
	var r2 := radio * radio
	for dz in range(-radio, radio + 1, separacion):
		for dx in range(-radio, radio + 1, separacion):
			if dx * dx + dz * dz > r2:
				continue
			var c := centro + Vector2i(dx, dz)
			if excluir_radio > 0 and Vector2(c - excluir_centro).length() < float(excluir_radio):
				continue
			if int(mundo.clase_en(c)) != 0:
				continue
			var h := _hash01(c)
			var tipo := ""
			if _cerca_agua(c):
				if h < 0.55:
					tipo = "junco"
			elif h < 0.05:
				tipo = "arbol"
			elif h < 0.085:
				tipo = "roca"
			elif h < 0.105:
				tipo = "tronco"
			if tipo == "":
				continue
			var y: float = mundo.superficie(c)
			var jx := _hash01(c + Vector2i(13, 7)) - 0.5
			var jz := _hash01(c + Vector2i(31, 17)) - 0.5
			var pos := Vector3(c.x + 0.5 + jx, y, c.y + 0.5 + jz)
			var giro := _hash01(c + Vector2i(5, 5)) * TAU
			var esc := 0.8 + _hash01(c + Vector2i(9, 2)) * 0.6
			var base := Basis(Vector3.UP, giro).scaled(Vector3(esc, esc, esc))
			if tipo == "arbol":
				var inclina := (_hash01(c + Vector2i(3, 8)) - 0.5) * 0.22
				base = Basis(Vector3(0, 0, 1), inclina) * base
			tr[tipo].append(Transform3D(base, pos))
			var t := 0.88 + _hash01(c + Vector2i(2, 2)) * 0.24
			cl[tipo].append(Color(t, t, t))
	_aplicar(_arboles, tr["arbol"], cl["arbol"])
	_aplicar(_juncos, tr["junco"], cl["junco"])
	_aplicar(_rocas, tr["roca"], cl["roca"])
	_aplicar(_troncos, tr["tronco"], cl["tronco"])


func _cerca_agua(c: Vector2i) -> bool:
	for d in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		if int(mundo.clase_en(c + d)) == 1:
			return true
	return false


func _aplicar(capa: MultiMeshInstance3D, trans: Array, cols: Array) -> void:
	var mm := capa.multimesh
	mm.instance_count = trans.size()
	for i in trans.size():
		mm.set_instance_transform(i, trans[i])
		mm.set_instance_color(i, cols[i])


func _hash01(c: Vector2i) -> float:
	var n: int = (c.x * 73856093) ^ (c.y * 19349663)
	n = (n << 13) ^ n
	var m: int = (n * (n * n * 15731 + 789221) + 1376312589) & 0x7fffffff
	return float(m) / 2147483647.0


# ------------------------------------------------------------------ mallas

func _nueva_capa(mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _agregar_caja(st: SurfaceTool, centro: Vector3, tam: Vector3, col: Color) -> void:
	var box := BoxMesh.new()
	box.size = tam
	var arr := box.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(col)
		st.set_normal(norms[i])
		st.add_vertex(verts[i] + centro)


func _confirmar(st: SurfaceTool) -> ArrayMesh:
	st.set_material(_material())
	return st.commit()


func _mesh_arbol() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tronco := Color(0.36, 0.26, 0.17)
	var hoja := Color(0.26, 0.40, 0.21)
	var hoja2 := Color(0.33, 0.49, 0.26)
	_agregar_caja(st, Vector3(0.0, 1.4, 0.0), Vector3(0.5, 2.8, 0.5), tronco)
	_agregar_caja(st, Vector3(0.1, 3.0, 0.0), Vector3(2.0, 1.4, 2.0), hoja)
	_agregar_caja(st, Vector3(-0.1, 3.9, 0.1), Vector3(1.3, 1.1, 1.3), hoja2)
	return _confirmar(st)


func _mesh_junco() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tallo := Color(0.42, 0.52, 0.28)
	var punta := Color(0.5, 0.38, 0.22)
	for o in [Vector3(0.0, 0.0, 0.0), Vector3(0.22, 0.0, 0.15), Vector3(-0.18, 0.0, -0.12)]:
		var alto := 1.3 + _hash01(Vector2i(int(o.x * 97), int(o.z * 97))) * 0.6
		_agregar_caja(st, o + Vector3(0.0, alto * 0.5, 0.0), Vector3(0.1, alto, 0.1), tallo)
		_agregar_caja(st, o + Vector3(0.0, alto, 0.0), Vector3(0.14, 0.3, 0.14), punta)
	return _confirmar(st)


func _mesh_roca() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := Color(0.42, 0.45, 0.43)
	var g2 := Color(0.34, 0.37, 0.36)
	_agregar_caja(st, Vector3(0.0, 0.35, 0.0), Vector3(1.3, 0.8, 1.1), g)
	_agregar_caja(st, Vector3(0.3, 0.75, -0.2), Vector3(0.7, 0.6, 0.6), g2)
	return _confirmar(st)


func _mesh_tronco() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var madera := Color(0.34, 0.24, 0.16)
	var musgo := Color(0.3, 0.42, 0.24)
	_agregar_caja(st, Vector3(0.0, 0.35, 0.0), Vector3(2.4, 0.6, 0.6), madera)
	_agregar_caja(st, Vector3(0.2, 0.68, 0.0), Vector3(1.6, 0.12, 0.5), musgo)
	return _confirmar(st)
