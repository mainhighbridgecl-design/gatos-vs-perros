extends Node3D
## Mundo 3D: lee juego/datos/pantano_pulga.json y arma el mapa con cubos de 1×1×1
## (texturas = caras del arte de arte/terreno, ver herramientas/exportar_3d.py), con colisión.
##
## Coordenadas: la celda (x, z) ocupa X en [x, x+1] y Z en [z, z+1]; la cara de arriba de
## una columna de altura h está en Y = h. Mismas reglas de bloques que juego/mundo/mundo.gd.

const RUTA_DATOS := "res://juego/datos/pantano_pulga.json"
const ALTO_MURO := 4.0               # muros invisibles: agua, troncos, torre y bordes del mapa
## Escala del arte 2D en 3D: medio ancho del rombo (110.5 px) = media diagonal de una celda.
const PIXEL := 0.70710678 / 110.5
const MARGEN_ARTE := 4.0             # borde transparente inferior de los objetos (igual que en 2D)
## Ancla del muñeco en su PNG (centro de la cara superior de su celda), igual que en 2D.
const ANCLA_MUNECO := Vector2(94.5, 262.0)

var ancho := 0
var largo := 0
var inicio := Vector2i.ZERO
var pos_muneco := Vector2i.ZERO
var alturas: Array = []
var tipos: Array = []
var objetos: Array = []
var _bloqueadas := {}                 # Vector2i -> true
var _materiales := {}


func _ready() -> void:
	_cargar()
	_armar_terreno()
	_armar_objetos()
	_armar_muros()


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


# ------------------------------------------------------------------ carga

func _cargar() -> void:
	var f := FileAccess.open(RUTA_DATOS, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	ancho = int(d["ancho"])
	largo = int(d["largo"])
	inicio = Vector2i(int(d["inicio"]["x"]), int(d["inicio"]["z"]))
	alturas = d["alturas"]
	tipos = d["tipos"]
	objetos = d["objetos"]
	for o in objetos:
		var c := Vector2i(int(o["x"]), int(o["z"]))
		if str(o["tipo"]) == "muneco_entrenamiento":
			pos_muneco = c
		# la torre bloquea su huella 3x3; el resto (troncos, rocas, cofre, faroles,
		# arbustos, muñeco) solo su celda central, igual que en 2D
		var r := 1 if str(o["tipo"]) == "torre_captura" else 0
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				_bloqueadas[c + Vector2i(dx, dz)] = true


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


# ------------------------------------------------------------------ terreno

func _armar_terreno() -> void:
	var superficies := {}             # clave de textura -> SurfaceTool
	var choque := PackedVector3Array()
	for x in ancho:
		for z in largo:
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
	add_child(mi)
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "ColisionTerreno"
	var forma := ConcavePolygonShape3D.new()
	forma.backface_collision = true
	forma.set_faces(choque)
	var cs := CollisionShape3D.new()
	cs.shape = forma
	cuerpo.add_child(cs)
	add_child(cuerpo)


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


# ------------------------------------------------------------------ objetos (PNG en 3D)

## Coloca el PNG de un objeto en un plano mirando a la cámara isométrica, de modo que se vea
## igual que en 2D: el píxel `ancla` del PNG cae sobre el punto 3D `punto`.
func poner_imagen(tex: Texture2D, ancla: Vector2, punto: Vector3, padre: Node3D = null) -> MeshInstance3D:
	var base := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
	var arriba_pantalla := base.y
	var hacia_camara := base.z
	var tam := Vector2(tex.get_width(), tex.get_height())
	# baja el plano hacia la cámara si el dibujo pasa por debajo del suelo (no cambia cómo se ve
	# porque la cámara es ortográfica)
	var abajo_px := tam.y - MARGEN_ARTE - ancla.y
	var p := punto
	if abajo_px > 0.0:
		p += hacia_camara * (abajo_px * PIXEL * arriba_pantalla.y / hacia_camara.y)
	var q := QuadMesh.new()
	q.size = tam * PIXEL
	q.center_offset = Vector3((tam.x * 0.5 - ancla.x) * PIXEL, (ancla.y - tam.y * 0.5) * PIXEL, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(padre if padre != null else self).add_child(mi)
	mi.global_transform = Transform3D(base, p)
	return mi


func _armar_objetos() -> void:
	var nodo := Node3D.new()
	nodo.name = "Objetos"
	add_child(nodo)
	for o in objetos:
		var t := str(o["tipo"])
		if t == "muneco_entrenamiento":
			continue   # lo pone el combate (Parte B)
		var x := int(o["x"])
		var z := int(o["z"])
		var n := int(o["huella"])
		var tex: Texture2D = load("res://arte/objetos/%s.png" % t)
		# en 2D: centro-abajo del PNG (menos el margen) sobre el vértice delantero de la huella
		var frente := Vector3(x + 0.5 + n * 0.5, altura(x, z), z + 0.5 + n * 0.5)
		var ancla := Vector2(tex.get_width() * 0.5, tex.get_height() - MARGEN_ARTE)
		poner_imagen(tex, ancla, frente, nodo)


# ------------------------------------------------------------------ muros invisibles

func _armar_muros() -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Muros"
	add_child(cuerpo)
	for x in ancho:
		for z in largo:
			var c := Vector2i(x, z)
			if tipo(x, z) == "agua" or _bloqueadas.has(c):
				_muro(cuerpo, Vector3(x, altura(x, z), z), Vector3(1, ALTO_MURO, 1))
	# bordes del mapa
	var alto := 20.0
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
