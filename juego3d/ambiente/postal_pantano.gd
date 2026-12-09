extends Node3D
## Zona postal del Pantano Pulga (avance 6 de gráficos): composición hecha a mano, como el concepto.
## Puente de madera sobre el agua, torre de captura al fondo, camino serpenteante y arboledas.
## Se construye una sola vez, cuando el jugador se acerca, y no toca los chunks ni los JSON.
## También abre los muros invisibles que mundo_zonas.gd pone sobre el agua, para poder cruzar el puente.

const PANTANO_ID := "pantano"
const ALTO_MURO := 10.0                  # mismo valor que mundo_zonas.gd
const REVISAR_MUROS_CADA := 0.4

@export var objetivo: Node3D = null
@export var mundo: Node = null
@export var centro := Vector2i(486, 517) # corazón del Pantano (origen 324,387 + mitad de 324x261)
@export var distancia_construir := 110.0
@export var arco := 1.3                  # cuánto se curva el puente hacia arriba

var _construido := false
var _puente := Rect2()                   # huella del puente en celdas, para abrir los muros del agua
var _reloj := 0.0
var _luz: OmniLight3D = null
@export var alcance_luz := 70.0          # la luz de la torre solo se enciende de cerca (las omni son caras en Android)


func _ready() -> void:
	name = "PostalPantano"


func _process(delta: float) -> void:
	if mundo == null or objetivo == null or not is_instance_valid(objetivo):
		return
	if not _construido:
		var p := objetivo.global_position
		if Vector2(p.x, p.z).distance_to(Vector2(centro.x, centro.y)) < distancia_construir:
			_construir()
		return
	var d := objetivo.global_position.distance_to(_centro_puente())
	if _luz != null:
		_luz.visible = d < alcance_luz
	if d > 70.0:
		return
	_reloj -= delta
	if _reloj <= 0.0:
		_reloj = REVISAR_MUROS_CADA
		_abrir_muros()


# ------------------------------------------------------------------ construcción

func _construir() -> void:
	_construido = true
	var cruce := _buscar_cruce()
	var z: int = int(cruce["z"])
	var x0: int = int(cruce["x0"])
	var x1: int = int(cruce["x1"])
	var margen := 5
	var ini := x0 - margen
	var fin := x1 + margen
	var alto := maxf(_suelo(Vector2i(ini, z)), _suelo(Vector2i(fin, z))) + 1.6
	_puente = Rect2(Vector2(ini - 1, z - 2), Vector2(fin - ini + 2, 5))
	_hacer_puente(ini, fin, z, alto)
	_hacer_torre(Vector2i(fin + 13, z - 9))
	_hacer_camino(Vector2i(ini - 1, z), -1)
	_hacer_camino(Vector2i(fin + 1, z), 1)
	_hacer_arboledas(ini, fin, z)
	_abrir_muros()


## Busca el canal de agua más ancho cerca del centro para cruzarlo con el puente.
## Si no hay agua (o falta clase_en), usa una quebrada seca en el centro.
func _buscar_cruce() -> Dictionary:
	if not mundo.has_method("clase_en"):
		push_warning("postal_pantano: falta clase_en() en mundo_zonas.gd. Puente sin agua.")
		return {"z": centro.y, "x0": centro.x - 9, "x1": centro.x + 9}
	var mejor := {}
	var mejor_largo := 0
	for dz in range(-27, 28, 3):
		var z: int = centro.y + dz
		var ini := -1
		for x in range(centro.x - 48, centro.x + 49):
			var agua: bool = int(mundo.clase_en(Vector2i(x, z))) == 1
			if agua and ini < 0:
				ini = x
			elif not agua and ini >= 0:
				var largo := x - ini
				if largo >= 6 and largo <= 42 and largo > mejor_largo:
					mejor_largo = largo
					mejor = {"z": z, "x0": ini, "x1": x}
				ini = -1
	if mejor.is_empty():
		return {"z": centro.y, "x0": centro.x - 9, "x1": centro.x + 9}
	return mejor


func _suelo(c: Vector2i) -> float:
	if mundo.has_method("superficie"):
		return float(mundo.superficie(c))
	return 0.0


func _altura_arco(t: float, base: float) -> float:
	return base + sin(clampf(t, 0.0, 1.0) * PI) * arco


# ------------------------------------------------------------------ puente

func _hacer_puente(ini: int, fin: int, z: int, base: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var madera := Color(0.40, 0.28, 0.18)
	var madera2 := Color(0.33, 0.23, 0.15)
	var musgo := Color(0.28, 0.40, 0.23)
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "PuenteColision"
	var largo := float(fin - ini)

	for x in range(ini, fin + 1):
		var t := float(x - ini) / maxf(largo, 1.0)
		var y := _altura_arco(t, base)
		var col := madera if (x % 2 == 0) else madera2
		_caja(st, Vector3(x + 0.5, y, z + 0.5), Vector3(0.92, 0.22, 3.4), col)
		if x % 7 == 0:
			_caja(st, Vector3(x + 0.5, y + 0.13, z + 0.5), Vector3(0.9, 0.06, 3.0), musgo)
		if x % 3 == 0:                                   # barandas
			for lado in [-1.55, 1.55]:
				_caja(st, Vector3(x + 0.5, y + 0.6, z + 0.5 + lado), Vector3(0.22, 1.1, 0.22), madera2)
		if x % 6 == 0 and x > ini + 1 and x < fin - 1:   # pilotes hasta el agua
			for lado in [-1.2, 1.2]:
				_caja(st, Vector3(x + 0.5, y * 0.5, z + 0.5 + lado), Vector3(0.3, y, 0.3), madera2)

	# pasamanos continuos
	var pasos := 12
	for i in pasos:
		var t0 := float(i) / float(pasos)
		var t1 := float(i + 1) / float(pasos)
		var xa := ini + largo * t0
		var xb := ini + largo * t1
		var ya := _altura_arco(t0, base) + 1.05
		var yb := _altura_arco(t1, base) + 1.05
		for lado in [-1.55, 1.55]:
			var cx := (xa + xb) * 0.5 + 0.5
			var cy := (ya + yb) * 0.5
			_caja(st, Vector3(cx, cy, z + 0.5 + lado), Vector3(largo / float(pasos) + 0.1, 0.16, 0.18), madera)

	# colisión: tramos rectos que siguen el arco
	var tramos := 10
	for i in tramos:
		var t := (float(i) + 0.5) / float(tramos)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(largo / float(tramos) + 0.4, 0.5, 3.4)
		cs.shape = b
		cs.position = Vector3(ini + largo * t + 0.5, _altura_arco(t, base) - 0.15, z + 0.5)
		cuerpo.add_child(cs)
	# topes laterales para no caerse
	for lado in [-1.75, 1.75]:
		var cs2 := CollisionShape3D.new()
		var b2 := BoxShape3D.new()
		b2.size = Vector3(largo + 1.0, 1.4, 0.25)
		cs2.shape = b2
		cs2.position = Vector3(ini + largo * 0.5 + 0.5, base + arco * 0.5 + 0.7, z + 0.5 + lado)
		cuerpo.add_child(cs2)

	_malla(st, "Puente")
	add_child(cuerpo)


# ------------------------------------------------------------------ torre de captura

func _hacer_torre(c: Vector2i) -> void:
	var celda := _tierra_cerca(c)
	var y := _suelo(celda)
	var p := Vector3(celda.x + 0.5, y, celda.y + 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var piedra := Color(0.44, 0.46, 0.42)
	var piedra2 := Color(0.36, 0.39, 0.36)
	var musgo := Color(0.30, 0.42, 0.25)
	var madera := Color(0.38, 0.27, 0.17)
	var tela := Color(0.85, 0.62, 0.25)

	_caja(st, p + Vector3(0, 0.8, 0), Vector3(7.0, 1.6, 7.0), piedra2)
	_caja(st, p + Vector3(0, 1.7, 0), Vector3(6.2, 0.4, 6.2), musgo)
	_caja(st, p + Vector3(0, 7.0, 0), Vector3(4.6, 11.0, 4.6), piedra)
	_caja(st, p + Vector3(0, 4.0, 2.4), Vector3(1.2, 2.2, 0.3), madera)       # puerta
	_caja(st, p + Vector3(0, 12.8, 0), Vector3(5.8, 0.8, 5.8), piedra2)
	for dx in [-2.2, 0.0, 2.2]:
		for dz in [-2.2, 0.0, 2.2]:
			if dx == 0.0 and dz == 0.0:
				continue
			_caja(st, p + Vector3(dx, 13.8, dz), Vector3(1.1, 1.2, 1.1), piedra)
	_caja(st, p + Vector3(0, 16.5, 0), Vector3(0.22, 4.0, 0.22), madera)      # mástil
	_caja(st, p + Vector3(0.9, 17.4, 0), Vector3(1.8, 1.9, 0.12), tela)       # estandarte

	_malla(st, "TorreCaptura")

	var cuerpo := StaticBody3D.new()
	cuerpo.name = "TorreColision"
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(5.0, 14.0, 5.0)
	cs.shape = b
	cs.position = p + Vector3(0, 7.0, 0)
	cuerpo.add_child(cs)
	add_child(cuerpo)

	_luz = OmniLight3D.new()
	_luz.position = p + Vector3(0, 13.6, 0)
	_luz.light_color = Color(1.0, 0.76, 0.42)
	_luz.light_energy = 6.0
	_luz.omni_range = 22.0
	_luz.omni_attenuation = 0.7
	_luz.shadow_enabled = false
	add_child(_luz)


func _tierra_cerca(c: Vector2i) -> Vector2i:
	if not mundo.has_method("clase_en"):
		return c
	if int(mundo.clase_en(c)) == 0:
		return c
	for r in range(3, 31, 3):
		for d in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r),
				Vector2i(r, r), Vector2i(-r, -r), Vector2i(r, -r), Vector2i(-r, r)]:
			if int(mundo.clase_en(c + d)) == 0:
				return c + d
	return c


# ------------------------------------------------------------------ camino serpenteante

func _hacer_camino(desde: Vector2i, dir: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tierra := Color(0.42, 0.34, 0.24)
	var tierra2 := Color(0.36, 0.29, 0.21)
	var piedra := Color(0.48, 0.48, 0.44)
	var puesto := false
	for i in range(0, 38):
		var x: int = desde.x + dir * i
		var z: int = desde.y + int(round(sin(float(i) * 0.22) * 6.0))
		for dz in [-1, 0, 1]:
			var c := Vector2i(x, z + dz)
			if mundo.has_method("clase_en") and int(mundo.clase_en(c)) != 0:
				continue
			var y := _suelo(c)
			var col := tierra if ((x + z + dz) % 3 != 0) else tierra2
			_caja(st, Vector3(c.x + 0.5, y + 0.04, c.y + 0.5), Vector3(1.0, 0.08, 1.0), col)
			puesto = true
		if i % 9 == 4:
			var cp := Vector2i(x, z + 2)
			if not mundo.has_method("clase_en") or int(mundo.clase_en(cp)) == 0:
				_caja(st, Vector3(cp.x + 0.5, _suelo(cp) + 0.3, cp.y + 0.5), Vector3(1.1, 0.6, 0.9), piedra)
	if puesto:
		_malla(st, "Camino_%d" % dir, 70.0, false)


# ------------------------------------------------------------------ arboledas que encuadran

func _hacer_arboledas(ini: int, fin: int, z: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grupos := [
		Vector2i(ini - 6, z - 9), Vector2i(ini - 9, z + 8),
		Vector2i(fin + 7, z + 10), Vector2i(fin + 11, z - 14),
		Vector2i(ini - 14, z - 4),
	]
	var n := 0
	for g in grupos:
		for k in 4:
			var c: Vector2i = g + Vector2i((k * 7) % 11 - 5, (k * 5) % 9 - 4)
			if mundo.has_method("clase_en") and int(mundo.clase_en(c)) != 0:
				continue
			_arbol(st, Vector3(c.x + 0.5, _suelo(c), c.y + 0.5), 0.85 + float((k * 3) % 7) * 0.09)
			n += 1
	if n > 0:
		_malla(st, "Arboleda", 95.0, false)


func _arbol(st: SurfaceTool, p: Vector3, esc: float) -> void:
	var tronco := Color(0.34, 0.25, 0.16)
	var hoja := Color(0.24, 0.38, 0.20)
	var hoja2 := Color(0.32, 0.48, 0.25)
	var h := 4.4 * esc
	_caja(st, p + Vector3(0, h * 0.5, 0), Vector3(0.7 * esc, h, 0.7 * esc), tronco)
	_caja(st, p + Vector3(0.2 * esc, h + 0.9 * esc, 0), Vector3(3.4 * esc, 1.9 * esc, 3.2 * esc), hoja)
	_caja(st, p + Vector3(-0.2 * esc, h + 2.2 * esc, 0.2 * esc), Vector3(2.2 * esc, 1.4 * esc, 2.2 * esc), hoja2)
	_caja(st, p + Vector3(1.1 * esc, h * 0.6, 0.3 * esc), Vector3(1.6 * esc, 0.25 * esc, 0.25 * esc), tronco)


# ------------------------------------------------------------------ muros del agua

## Desactiva los muros invisibles que mundo_zonas.gd crea sobre el agua, solo bajo el puente.
func _abrir_muros() -> void:
	if _puente.size == Vector2.ZERO or mundo == null:
		return
	for trozo in mundo.get_children():
		if not (trozo is Node3D):
			continue
		for hijo in trozo.get_children():
			if not (hijo is StaticBody3D):
				continue
			for cs in hijo.get_children():
				if not (cs is CollisionShape3D) or cs.disabled:
					continue
				var b := cs.shape as BoxShape3D
				if b == null or absf(b.size.y - ALTO_MURO) > 0.01:
					continue
				if _puente.has_point(Vector2(cs.position.x, cs.position.z)):
					cs.disabled = true


# ------------------------------------------------------------------ utilidades

func _caja(st: SurfaceTool, centro_caja: Vector3, tam: Vector3, col: Color) -> void:
	var box := BoxMesh.new()
	box.size = tam
	var arr := box.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(col)
		st.set_normal(norms[i])
		st.add_vertex(verts[i] + centro_caja)


func _centro_puente() -> Vector3:
	var c := _puente.position + _puente.size * 0.5
	return Vector3(c.x, objetivo.global_position.y, c.y)


## alcance: distancia a partir de la cual la pieza deja de dibujarse (0 = siempre visible).
func _malla(st: SurfaceTool, nombre: String, alcance: float = 0.0, sombra: bool = true) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if alcance > 0.0:
		mi.visibility_range_end = alcance
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(mi)
