extends Node3D
## Mapa de prueba 3D por trozos (juego/datos/pantano_pulga.json; el mundo real va por zonas en mundo_zonas.gd). Arma
## alrededor del jugador solo los trozos de TROZO×TROZO celdas que se ven; los lejanos se descargan.
## Cubos de 1×1×1 con las caras del arte de arte/terreno (ver herramientas/exportar_3d.py), objetos como
## cubos 3D (herramientas/objetos_bloques.json) y colisión por trozo.
##
## Coordenadas: la celda (x, z) ocupa X en [x, x+1] y Z en [z, z+1]; la cara de arriba de
## una columna de altura h está en Y = h. Mismas reglas de bloques que juego/mundo/mundo.gd.

signal region_cambiada(nombre: String, nivel: String, bando: String)

const RUTA_OBJETOS := "res://herramientas/objetos_bloques.json"
const ALTO_MURO := 4.0               # muros invisibles: agua, lava y objetos
## Un objeto bloquea las celdas donde tiene cubos por debajo de esta altura (el jugador mide ~1.8).
const ALTO_CHOQUE_OBJETO := 2
const TROZO := 16                    # celdas por lado de cada trozo
const RADIO := 2                     # trozos cargados alrededor del jugador (5×5)
const RADIO_DESCARGA := 3            # se descargan los que quedan más lejos que esto
const TROZOS_POR_CUADRO := 1         # trozos que se arman por cuadro (evita tirones)

@export_file("*.json") var ruta_datos := "res://juego/datos/pantano_pulga.json"

var ancho := 0
var largo := 0
var inicio := Vector2i.ZERO
var pos_muneco := Vector2i.ZERO
var alturas: Array = []
var tipos: Array = []
var objetos: Array = []
var regiones: Array = []
var region_celdas: Array = []        # [x][z] -> índice en regiones, -1 = mar
var objetivo: Node3D = null          # el jugador: los trozos se cargan a su alrededor
var region_actual := -2

var _bloqueadas := {}                 # Vector2i -> true
var _materiales := {}
var _defs_objetos := {}               # tipo -> {"huella": n, "cubos": [...]}
var _mallas_objetos := {}             # tipo -> ArrayMesh
var _material_cubo: ShaderMaterial = null
var _objetos_por_trozo := {}          # Vector2i -> [objeto]
var _trozos := {}                     # Vector2i -> Node3D
var _pendientes: Array[Vector2i] = []


func _ready() -> void:
	_cargar()
	_material_cubo = ShaderMaterial.new()
	_material_cubo.shader = load("res://juego3d/materiales/cubo.gdshader")
	for cara in ["arriba", "x", "z"]:
		_material_cubo.set_shader_parameter("patron_" + cara, load("res://arte3d/objetos/patron_%s.png" % cara))
	_armar_bordes()


## Arma de inmediato los trozos alrededor de una celda (al aparecer) y deja el resto en cola.
func preparar(c: Vector2i) -> void:
	var t := _trozo_de(c)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			_armar_trozo(t + Vector2i(dx, dz))
	_actualizar_cola(t)


func _process(_delta: float) -> void:
	if objetivo == null:
		return
	var c := celda_de(objetivo.global_position)
	_actualizar_cola(_trozo_de(c))
	var n := 0
	while n < TROZOS_POR_CUADRO and not _pendientes.is_empty():
		_armar_trozo(_pendientes.pop_front())
		n += 1
	_revisar_region(c)


# ------------------------------------------------------------------ consultas

func dentro(cx: int, cz: int) -> bool:
	return cx >= 0 and cz >= 0 and cx < ancho and cz < largo


func altura(cx: int, cz: int) -> int:
	return int(alturas[cx][cz]) if dentro(cx, cz) else 0


func tipo(cx: int, cz: int) -> String:
	return str(tipos[cx][cz]) if dentro(cx, cz) else ""


## Punto 3D en el centro de la cara de arriba de una celda.
func centro_celda(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, altura(c.x, c.y), c.y + 0.5)


func celda_de(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


func region_de(c: Vector2i) -> int:
	if region_celdas.is_empty() or not dentro(c.x, c.y):
		return -1
	return int(region_celdas[c.x][c.y])


func trozos_cargados() -> int:
	return _trozos.size()


# ------------------------------------------------------------------ carga de datos

func _cargar() -> void:
	var f := FileAccess.open(ruta_datos, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	ancho = int(d["ancho"])
	largo = int(d["largo"])
	inicio = Vector2i(int(d["inicio"]["x"]), int(d["inicio"]["z"]))
	alturas = d["alturas"]
	tipos = d["tipos"]
	objetos = d["objetos"]
	regiones = d.get("regiones", [])
	region_celdas = d.get("region", [])
	var fo := FileAccess.open(RUTA_OBJETOS, FileAccess.READ)
	_defs_objetos = JSON.parse_string(fo.get_as_text())
	for o in objetos:
		var c := Vector2i(int(o["x"]), int(o["z"]))
		var t := str(o["tipo"])
		if t == "muneco_entrenamiento":
			pos_muneco = c
			_bloqueadas[c] = true
			continue
		var tr := _trozo_de(c)
		if not _objetos_por_trozo.has(tr):
			_objetos_por_trozo[tr] = []
		_objetos_por_trozo[tr].append(o)
		# bloquea las celdas donde el objeto tiene cubos a la altura del jugador
		# (troncos, rocas, faroles, arbustos: su celda; torre y casas: sus muros)
		var def: Dictionary = _defs_objetos.get(t, {})
		var r := int(def.get("huella", 1)) / 2
		for cubo in def.get("cubos", []):
			if int(cubo[1]) < ALTO_CHOQUE_OBJETO:
				_bloqueadas[c + Vector2i(int(cubo[0]) - r, int(cubo[2]) - r)] = true


func _no_se_pisa(x: int, z: int) -> bool:
	var t := tipo(x, z)
	return t == "agua" or t == "lava"


func _bloque_para(t: String, y: int, h: int) -> String:
	if y == h:
		return t
	if t == "madera_puente":
		return "agua" if y == 1 else ""
	if t == "nieve" or t == "piedra":
		return "piedra"
	return "tierra"


func _material(clave: String) -> StandardMaterial3D:
	if not _materiales.has(clave):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = load("res://arte3d/terreno/%s.png" % clave)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.texture_repeat = false
		_materiales[clave] = m
	return _materiales[clave]


# ------------------------------------------------------------------ trozos

func _trozo_de(c: Vector2i) -> Vector2i:
	return Vector2i(floori(float(c.x) / TROZO), floori(float(c.y) / TROZO))


func _trozo_valido(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x * TROZO < ancho and t.y * TROZO < largo


func _actualizar_cola(centro: Vector2i) -> void:
	# descarga los lejanos
	for t in _trozos.keys():
		if maxi(absi(t.x - centro.x), absi(t.y - centro.y)) > RADIO_DESCARGA:
			_trozos[t].queue_free()
			_trozos.erase(t)
	# encola los que faltan, los más cercanos primero
	_pendientes.clear()
	for dx in range(-RADIO, RADIO + 1):
		for dz in range(-RADIO, RADIO + 1):
			var t := centro + Vector2i(dx, dz)
			if _trozo_valido(t) and not _trozos.has(t):
				_pendientes.append(t)
	_pendientes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - centro).length_squared() < (b - centro).length_squared())


func _armar_trozo(t: Vector2i) -> void:
	if _trozos.has(t) or not _trozo_valido(t):
		return
	var nodo := Node3D.new()
	nodo.name = "Trozo_%d_%d" % [t.x, t.y]
	add_child(nodo)
	_trozos[t] = nodo
	var x0 := t.x * TROZO
	var z0 := t.y * TROZO
	var x1 := mini(x0 + TROZO, ancho)
	var z1 := mini(z0 + TROZO, largo)
	_armar_terreno(nodo, x0, z0, x1, z1)
	_armar_muros(nodo, x0, z0, x1, z1)
	_armar_objetos(nodo, _objetos_por_trozo.get(t, []))


# ------------------------------------------------------------------ terreno

func _armar_terreno(padre: Node3D, x0: int, z0: int, x1: int, z1: int) -> void:
	var superficies := {}             # clave de textura -> SurfaceTool
	var choque := PackedVector3Array()
	for x in range(x0, x1):
		for z in range(z0, z1):
			var h := altura(x, z)
			var t := tipo(x, z)
			# cara de arriba
			_cara(superficies, choque, t + "_arriba", Vector3.UP, [
				Vector3(x, h, z), Vector3(x + 1, h, z), Vector3(x + 1, h, z + 1), Vector3(x, h, z + 1)],
				[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			# caras de los lados que asoman sobre el vecino
			for lado in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var hv := altura(x + lado.x, z + lado.y)
				for y in range(maxi(hv, 0) + 1, h + 1):
					var nombre := _bloque_para(t, y, h)
					var y0 := float(y - 1)
					var y1 := float(y)
					var q: Array
					if lado.x == 1:
						q = [Vector3(x + 1, y1, z), Vector3(x + 1, y1, z + 1), Vector3(x + 1, y0, z + 1), Vector3(x + 1, y0, z)]
					elif lado.x == -1:
						q = [Vector3(x, y1, z + 1), Vector3(x, y1, z), Vector3(x, y0, z), Vector3(x, y0, z + 1)]
					elif lado.y == 1:
						q = [Vector3(x, y1, z + 1), Vector3(x + 1, y1, z + 1), Vector3(x + 1, y0, z + 1), Vector3(x, y0, z + 1)]
					else:
						q = [Vector3(x + 1, y1, z), Vector3(x, y1, z), Vector3(x, y0, z), Vector3(x + 1, y0, z)]
					# los lados -X / -Z no se ven con la cámara fija; usan la misma textura que +X / +Z
					var cara := "_x" if lado.x != 0 else "_z"
					var clave := "" if nombre == "" else nombre + cara
					_cara(superficies, choque, clave, Vector3(lado.x, 0, lado.y), q, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var malla := ArrayMesh.new()
	for clave in superficies:
		var st: SurfaceTool = superficies[clave]
		st.set_material(_material(clave))
		st.commit(malla)
	var mi := MeshInstance3D.new()
	mi.name = "Terreno"
	mi.mesh = malla
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "ColisionTerreno"
	var forma := ConcavePolygonShape3D.new()
	forma.backface_collision = true
	forma.set_faces(choque)
	var cs := CollisionShape3D.new()
	cs.shape = forma
	cuerpo.add_child(cs)
	padre.add_child(cuerpo)


## Agrega un cuadrilátero a la malla y a la colisión. `n` es la normal hacia fuera; el orden de
## las esquinas se ajusta para que quede en sentido horario visto desde fuera (cara frontal en Godot).
func _cara(superficies: Dictionary, choque: PackedVector3Array, clave: String, n: Vector3, q: Array, uv: Array) -> void:
	if (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0:
		q = [q[0], q[3], q[2], q[1]]
		uv = [uv[0], uv[3], uv[2], uv[1]]
	choque.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
	if clave == "":
		return   # hueco bajo el puente: solo colisión
	if not superficies.has(clave):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		superficies[clave] = st
	var s: SurfaceTool = superficies[clave]
	for i in [0, 1, 2, 0, 2, 3]:
		s.set_normal(n)
		s.set_uv(uv[i])
		s.add_vertex(q[i])


# ------------------------------------------------------------------ objetos (cubos 3D)

func _armar_objetos(padre: Node3D, lista: Array) -> void:
	for o in lista:
		var t := str(o["tipo"])
		var malla := _malla_objeto(t)
		if malla == null:
			push_warning("objeto sin cubos en objetos_bloques.json: " + t)
			continue
		var x := int(o["x"])
		var z := int(o["z"])
		var r := int(_defs_objetos[t].get("huella", 1)) / 2
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d_%d" % [t, x, z]
		mi.mesh = malla
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(x - r, altura(x, z), z - r)
		padre.add_child(mi)


## Malla de un objeto: un cubo de 1×1×1 por entrada [x, y, z, color_lado, color_arriba],
## solo con las caras que no tapa otro cubo del mismo objeto (sin la de abajo).
func _malla_objeto(t: String) -> ArrayMesh:
	if _mallas_objetos.has(t):
		return _mallas_objetos[t]
	if not _defs_objetos.has(t):
		return null
	var cubos: Array = _defs_objetos[t]["cubos"]
	var ocupado := {}
	for c in cubos:
		ocupado[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for c in cubos:
		var p := Vector3i(int(c[0]), int(c[1]), int(c[2]))
		var lado := Color8(int(c[3][0]), int(c[3][1]), int(c[3][2]))
		var arriba := Color8(int(c[4][0]), int(c[4][1]), int(c[4][2]))
		var x := float(p.x)
		var y := float(p.y)
		var z := float(p.z)
		var caras := [
			[Vector3i(0, 1, 0), arriba, [Vector3(x, y + 1, z), Vector3(x + 1, y + 1, z), Vector3(x + 1, y + 1, z + 1), Vector3(x, y + 1, z + 1)]],
			[Vector3i(1, 0, 0), lado, [Vector3(x + 1, y + 1, z), Vector3(x + 1, y + 1, z + 1), Vector3(x + 1, y, z + 1), Vector3(x + 1, y, z)]],
			[Vector3i(-1, 0, 0), lado, [Vector3(x, y + 1, z + 1), Vector3(x, y + 1, z), Vector3(x, y, z), Vector3(x, y, z + 1)]],
			[Vector3i(0, 0, 1), lado, [Vector3(x, y + 1, z + 1), Vector3(x + 1, y + 1, z + 1), Vector3(x + 1, y, z + 1), Vector3(x, y, z + 1)]],
			[Vector3i(0, 0, -1), lado, [Vector3(x + 1, y + 1, z), Vector3(x, y + 1, z), Vector3(x, y, z), Vector3(x + 1, y, z)]],
		]
		for cara in caras:
			var d: Vector3i = cara[0]
			if ocupado.has(p + d):
				continue
			var q: Array = cara[2]
			var u: Array = uv
			var n := Vector3(d)
			if (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0:
				q = [q[0], q[3], q[2], q[1]]
				u = [uv[0], uv[3], uv[2], uv[1]]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_color(cara[1])
				st.set_uv(u[i])
				st.add_vertex(q[i])
	st.set_material(_material_cubo)
	var malla := st.commit()
	_mallas_objetos[t] = malla
	return malla


# ------------------------------------------------------------------ muros invisibles

## Muros en las celdas de agua o lava que tocan tierra pisable (el mar adentro no hace falta)
## y en las celdas ocupadas por objetos.
func _armar_muros(padre: Node3D, x0: int, z0: int, x1: int, z1: int) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Muros"
	padre.add_child(cuerpo)
	for x in range(x0, x1):
		for z in range(z0, z1):
			var muro := _bloqueadas.has(Vector2i(x, z))
			if not muro and _no_se_pisa(x, z):
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if dentro(x + d.x, z + d.y) and not _no_se_pisa(x + d.x, z + d.y):
						muro = true
						break
			if muro:
				_muro(cuerpo, Vector3(x, altura(x, z), z), Vector3(1, ALTO_MURO, 1))


func _armar_bordes() -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Bordes"
	add_child(cuerpo)
	var alto := 40.0
	_muro(cuerpo, Vector3(-1, 0, -1), Vector3(1, alto, largo + 2))
	_muro(cuerpo, Vector3(ancho, 0, -1), Vector3(1, alto, largo + 2))
	_muro(cuerpo, Vector3(0, 0, -1), Vector3(ancho, alto, 1))
	_muro(cuerpo, Vector3(0, 0, largo), Vector3(ancho, alto, 1))


func _muro(cuerpo: StaticBody3D, esquina: Vector3, tam: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	cs.shape = b
	cs.position = esquina + tam * 0.5
	cuerpo.add_child(cs)


# ------------------------------------------------------------------ regiones

func _revisar_region(c: Vector2i) -> void:
	var r := region_de(c)
	if r == region_actual:
		return
	region_actual = r
	if r >= 0 and r < regiones.size():
		var g: Dictionary = regiones[r]
		region_cambiada.emit(str(g["nombre"]), str(g.get("nivel", "")), str(g.get("bando", "")))
