extends RefCounted
class_name Kit
## Kit de efectos visuales reutilizable para las habilidades (estilo del juego: cubitos y partículas cuadradas,
## colores planos del elemento, sin sangre). Cada pieza se crea en `padre` (la escena del mundo), se anima sola
## y se borra sola. Con estas piezas se componen las recetas de cada habilidad (recetas_*.gd).
##
## Piezas: estallido, chispas_suben, anillo, marca_suelo, columna, proyectil, rayo, corte_arco, nube, aura, estela,
## lluvia, destello, glifo (pixel art de cubitos), vox (modelo de cajas), sobre_cabeza, silueta, texto.
## Distancias en bloques del juego (1 bloque = 1 unidad). Un personaje mide ~2.

const CUBO := 0.14

static var _mats := {}
static var _caja: BoxMesh = null


# ------------------------------------------------------------------ materiales y cubos

static func mat(c: Color, emision := 0.0) -> StandardMaterial3D:
	var k := "%s|%.2f" % [c.to_html(), emision]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = false
	_mats[k] = m
	return m


static func caja() -> BoxMesh:
	if _caja == null:
		_caja = BoxMesh.new()
		_caja.size = Vector3.ONE
	return _caja


static func cubo(c: Color, tam := CUBO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = caja()
	mi.material_override = mat(c)
	mi.scale = Vector3.ONE * tam
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Material propio (para cambiar su alfa al desvanecer sin tocar los compartidos).
static func mat_propio(c: Color) -> StandardMaterial3D:
	var m := (mat(Color(c.r, c.g, c.b, 0.5)) as StandardMaterial3D).duplicate()
	m.albedo_color = c
	return m


static func al_azar(colores: Array) -> Color:
	return colores[randi() % colores.size()]


# ------------------------------------------------------------------ nodos animados

## Nodo que llama paso(n, f 0..1, dt) cada cuadro durante `dur` segundos y después se borra.
class Animado extends Node3D:
	var dur := 1.0
	var t := 0.0
	var paso: Callable
	var al_final: Callable

	func _process(dt: float) -> void:
		t += dt
		if paso.is_valid():
			paso.call(self, clampf(t / dur, 0.0, 1.0), dt)
		if t >= dur:
			if al_final.is_valid():
				al_final.call(self)
			queue_free()


static func animado(padre: Node, pos: Vector3, dur: float, paso: Callable = Callable()) -> Animado:
	var a := Animado.new()
	a.dur = maxf(0.01, dur)
	a.paso = paso
	padre.add_child(a)
	if a.is_inside_tree():
		a.global_position = pos
	else:
		a.position = pos              # todavía fuera del árbol (invocaciones que se arman antes de entrar)
	return a


## Partículas cuadradas: cada cubo con velocidad, vida, gravedad y giro; se achican al morir.
class Particulas extends Node3D:
	var items: Array = []             # [mi, vel, vida, vida0, tam]
	var gravedad := 0.0
	var arrastre := 0.0
	var girar := true
	var mantener := false             # no borrarse al quedar vacío (auras que siguen emitiendo)

	func agregar(p: Vector3, vel: Vector3, c: Color, tam: float, vida: float) -> void:
		var mi := Kit.cubo(c, tam)
		add_child(mi)
		mi.position = p
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, 0) if girar else Vector3.ZERO
		items.append([mi, vel, vida, vida, tam])

	func _process(dt: float) -> void:
		var i := items.size() - 1
		while i >= 0:
			var it: Array = items[i]
			it[2] -= dt
			var mi: MeshInstance3D = it[0]
			if it[2] <= 0.0:
				mi.queue_free()
				items.remove_at(i)
			else:
				var v: Vector3 = it[1]
				v.y -= gravedad * dt
				v *= maxf(0.0, 1.0 - arrastre * dt)
				it[1] = v
				mi.position += v * dt
				if girar:
					mi.rotation += Vector3(3.0, 2.0, 0.0) * dt
				var f: float = it[2] / it[3]
				mi.scale = Vector3.ONE * float(it[4]) * clampf(f * 1.6, 0.0, 1.0)
			i -= 1
		if items.is_empty() and not mantener:
			queue_free()


static func particulas(padre: Node, pos: Vector3, gravedad := 0.0, arrastre := 0.0) -> Particulas:
	var p := Particulas.new()
	p.gravedad = gravedad
	p.arrastre = arrastre
	padre.add_child(p)
	p.global_position = pos
	return p


# ------------------------------------------------------------------ piezas

## Estallido de cubitos hacia afuera (choques, explosiones, polvo). `arriba` empuja hacia arriba.
static func estallido(padre: Node, pos: Vector3, colores: Array, n := 24, rapidez := 4.0, vida := 0.6,
		tam := CUBO, gravedad := 8.0, arriba := 0.5, plano := false) -> void:
	var p := particulas(padre, pos, gravedad, 1.5)
	for i in n:
		var d := Vector3(randf_range(-1, 1), randf_range(0.0, 1.0) * (0.0 if plano else 1.0) + arriba, randf_range(-1, 1)).normalized()
		p.agregar(Vector3.ZERO, d * rapidez * randf_range(0.5, 1.0), al_azar(colores), tam * randf_range(0.7, 1.2),
				vida * randf_range(0.7, 1.2))


## Cubitos (o glifos chicos) que suben suaves desde un disco: curaciones, chispitas, vapor.
static func chispas_suben(padre: Node, pos: Vector3, colores: Array, n := 14, radio := 0.8, alto := 2.0, dur := 1.2,
		tam := CUBO) -> void:
	var p := particulas(padre, pos, 0.0, 0.0)
	for i in n:
		var a := randf() * TAU
		var r := sqrt(randf()) * radio
		var v := alto / dur * randf_range(0.6, 1.2)
		p.agregar(Vector3(cos(a) * r, randf() * 0.5, sin(a) * r), Vector3(0, v, 0), al_azar(colores), tam, dur * randf_range(0.6, 1.0))


## Anillo de cubos en el suelo que se expande de r0 a r1 (ondas, novas, choques). alto = cubos apilados.
static func anillo(padre: Node, centro: Vector3, r0: float, r1: float, colores: Array, dur := 0.6, n := 28,
		tam := 0.2, alto := 1, y := 0.15, ola := 0.0) -> Animado:
	var cubos: Array = []
	var a := animado(padre, centro, dur)
	for i in n:
		for k in alto:
			var c := cubo(al_azar(colores), tam)
			a.add_child(c)
			cubos.append([c, TAU * i / n, k])
	a.paso = func(nodo: Animado, f: float, _dt: float) -> void:
		var r := lerpf(r0, r1, ease(f, 0.4))
		for it in cubos:
			var ang: float = it[1]
			var h: float = y + float(it[2]) * tam + (sin(f * PI) * ola * (0.6 + 0.4 * sin(ang * 3.0)) if ola > 0.0 else 0.0)
			(it[0] as Node3D).position = Vector3(cos(ang) * r, h, sin(ang) * r)
			(it[0] as Node3D).scale = Vector3.ONE * tam * (1.0 - f * 0.7)
	return a


## Marca plana en el suelo (círculo o cuadrado) translúcida, con borde de cubitos. Aparece, dura y se va.
static func marca_suelo(padre: Node, centro: Vector3, radio: float, color: Color, dur := 1.0, forma := "circulo",
		borde := true, girar := 0.0) -> Animado:
	var a := animado(padre, centro, dur)
	var disco := MeshInstance3D.new()
	if forma == "cuadro":
		var bm := BoxMesh.new()
		bm.size = Vector3(radio * 2.0, 0.03, radio * 2.0)
		disco.mesh = bm
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = radio
		cm.bottom_radius = radio
		cm.height = 0.03
		cm.radial_segments = 24
		disco.mesh = cm
	var m := mat_propio(Color(color.r, color.g, color.b, 0.0))
	disco.material_override = m
	disco.position.y = 0.06
	disco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(disco)
	var bordes := Node3D.new()
	a.add_child(bordes)
	if borde:
		var n := maxi(10, int(radio * 10.0))
		for i in n:
			var c := cubo(color.lightened(0.2), 0.16)
			var ang := TAU * i / n
			c.position = Vector3(cos(ang) * radio, 0.1, sin(ang) * radio) if forma != "cuadro" \
					else _en_cuadro(float(i) / n, radio)
			bordes.add_child(c)
	a.paso = func(_n: Animado, f: float, dt: float) -> void:
		var al := clampf(minf(f * 6.0, (1.0 - f) * 5.0), 0.0, 1.0)
		m.albedo_color.a = color.a * al
		bordes.visible = al > 0.3
		bordes.rotation.y += girar * dt
	return a


static func _en_cuadro(f: float, r: float) -> Vector3:
	var lado := int(f * 4.0)
	var t := fmod(f * 4.0, 1.0) * 2.0 - 1.0
	match lado:
		0: return Vector3(t * r, 0.1, -r)
		1: return Vector3(r, 0.1, t * r)
		2: return Vector3(-t * r, 0.1, r)
	return Vector3(-r, 0.1, -t * r)


## Columna de luz o fuego que baja del cielo (o sube del suelo) y se desvanece.
static func columna(padre: Node, pos: Vector3, color: Color, radio := 0.6, alto := 8.0, dur := 1.0,
		desde_cielo := true, cuadrada := true) -> Animado:
	var a := animado(padre, pos, dur)
	var mi := MeshInstance3D.new()
	if cuadrada:
		var bm := BoxMesh.new()
		bm.size = Vector3(radio * 2.0, 1.0, radio * 2.0)
		mi.mesh = bm
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = radio
		cm.bottom_radius = radio
		cm.height = 1.0
		mi.mesh = cm
	var m := mat_propio(color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(mi)
	var nucleo := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(radio * 0.8, 1.0, radio * 0.8)
	nucleo.mesh = bm2
	var m2 := mat_propio(Color(1, 1, 1, 0.8))
	nucleo.material_override = m2
	a.add_child(nucleo)
	a.paso = func(_n: Animado, f: float, _dt: float) -> void:
		var crece := clampf(f * 5.0, 0.0, 1.0)
		var h := maxf(0.01, alto * crece)
		var y := alto - h / 2.0 if desde_cielo else h / 2.0
		for x in [mi, nucleo]:
			(x as Node3D).scale.y = h
			(x as Node3D).position.y = y
		var al := clampf((1.0 - f) * 3.0, 0.0, 1.0)
		m.albedo_color.a = color.a * al
		m2.albedo_color.a = 0.8 * al
		mi.scale.x = 1.0 + 0.15 * sin(f * 40.0)
		mi.scale.z = mi.scale.x
	return a


## Lleva `modelo` de `desde` a `hasta` (con arco opcional), dejando estela de cubitos; al llegar llama al_llegar.
## Devuelve el tiempo de viaje.
static func proyectil(padre: Node, modelo: Node3D, desde: Vector3, hasta: Vector3, rapidez := 14.0,
		estela_colores: Array = [], al_llegar: Callable = Callable(), arco := 0.0, girar := Vector3.ZERO,
		estela_tam := 0.12) -> float:
	var dist := desde.distance_to(hasta)
	var dur := maxf(0.05, dist / rapidez)
	var a := animado(padre, desde, dur)
	a.add_child(modelo)
	var rastro := particulas(padre, Vector3.ZERO, 0.0, 0.0) if not estela_colores.is_empty() else null
	if rastro != null:
		rastro.mantener = true
	var dir := (hasta - desde)
	if Vector2(dir.x, dir.z).length() > 0.01:
		modelo.rotation.y = atan2(dir.x, dir.z)
	var acum := [0.0]
	a.paso = func(n: Animado, f: float, dt: float) -> void:
		n.global_position = desde.lerp(hasta, f) + Vector3(0, sin(f * PI) * arco, 0)
		modelo.rotation += girar * dt
		acum[0] += dt
		if rastro != null and acum[0] > 0.02:
			acum[0] = 0.0
			rastro.agregar(n.global_position - rastro.global_position + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), 0),
					Vector3(0, 0.4, 0), al_azar(estela_colores), estela_tam, 0.35)
	a.al_final = func(_n: Animado) -> void:
		if rastro != null:
			rastro.mantener = false
		if al_llegar.is_valid():
			al_llegar.call()
	return dur


## Rayo de cubos entre dos puntos; zigzag > 0 lo quiebra (electricidad). Parpadea y se apaga.
static func rayo(padre: Node, desde: Vector3, hasta: Vector3, colores: Array, zigzag := 0.0, dur := 0.35,
		tam := 0.16, densidad := 6.0) -> Animado:
	var a := animado(padre, desde, dur)
	var puntos := [desde]
	var tramos := maxi(1, int(desde.distance_to(hasta) / 0.6)) if zigzag > 0.0 else 1
	for i in range(1, tramos):
		var p: Vector3 = desde.lerp(hasta, float(i) / tramos)
		puntos.append(p + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * zigzag)
	puntos.append(hasta)
	for i in puntos.size() - 1:
		var p0: Vector3 = puntos[i]
		var p1: Vector3 = puntos[i + 1]
		var n := maxi(2, int(p0.distance_to(p1) * densidad))
		for k in n:
			var c := cubo(al_azar(colores), tam)
			c.position = p0.lerp(p1, float(k) / n) - desde
			a.add_child(c)
	a.paso = func(n: Animado, f: float, _dt: float) -> void:
		n.visible = f < 0.6 or fmod(f * 30.0, 2.0) < 1.0
		n.scale = Vector3.ONE
	return a


## Corte en arco (media luna) de cubos alrededor de `centro`, barriendo de ang_desde a ang_hasta (radianes,
## 0 = hacia `dir`). Los cubos aparecen siguiendo el barrido y se apagan.
static func corte_arco(padre: Node, centro: Vector3, dir: Vector3, radio: float, ang_desde: float, ang_hasta: float,
		colores: Array, dur := 0.4, y := 1.0, grosor := 3, tam := 0.16, inclinacion := 0.0) -> Animado:
	var a := animado(padre, centro + Vector3(0, y, 0), dur)
	a.rotation.y = atan2(dir.x, dir.z)
	a.rotation.z = inclinacion
	var n := maxi(8, int(absf(ang_hasta - ang_desde) * radio * 6.0))
	var cubos: Array = []
	for i in n:
		for g in grosor:
			var f := float(i) / (n - 1)
			var ang := lerpf(ang_desde, ang_hasta, f)
			var r := radio - g * tam * 0.9 * (0.4 + 0.6 * sin(f * PI))
			var c := cubo(colores[mini(g, colores.size() - 1)], tam)
			c.position = Vector3(sin(ang) * r, 0, cos(ang) * r)
			c.visible = false
			a.add_child(c)
			cubos.append([c, f])
	a.paso = func(_n: Animado, f: float, _dt: float) -> void:
		var barrido := clampf(f * 2.2, 0.0, 1.0)
		for it in cubos:
			var cf: float = it[1]
			var vis: bool = cf <= barrido and cf > barrido - 0.75 - f
			(it[0] as Node3D).visible = vis
			(it[0] as Node3D).scale = Vector3.ONE * tam * clampf((1.0 - f) * 2.0, 0.0, 1.0)
	return a


## Nube de cubos que se infla, flota y se desvanece (humo, polvo, nubes de tormenta).
static func nube(padre: Node, centro: Vector3, radio: float, colores: Array, dur := 1.5, alto := 0.8, n := 30,
		tam := 0.5) -> Animado:
	var a := animado(padre, centro, dur)
	var cubos: Array = []
	for i in n:
		var ang := randf() * TAU
		var r := sqrt(randf()) * radio
		var c := cubo(al_azar(colores), tam * randf_range(0.6, 1.2))
		c.position = Vector3(cos(ang) * r, randf() * alto, sin(ang) * r)
		a.add_child(c)
		cubos.append([c, c.scale.x, randf() * TAU])
	a.paso = func(_n: Animado, f: float, _dt: float) -> void:
		var inflar := clampf(f * 4.0, 0.0, 1.0) * clampf((1.0 - f) * 4.0, 0.0, 1.0)
		for it in cubos:
			var c: Node3D = it[0]
			c.scale = Vector3.ONE * float(it[1]) * inflar
			c.position.y += sin(f * 6.0 + float(it[2])) * 0.002
	return a


## Aura pegada a un nodo: cubitos que suben alrededor de él mientras dure. Devuelve el emisor (se puede borrar antes).
static func aura(nodo: Node3D, colores: Array, dur := 2.0, radio := 0.7, alto := 2.2, cada := 0.04, tam := 0.12) -> Animado:
	var a := animado(nodo, nodo.global_position, dur)
	var p := Particulas.new()
	p.mantener = true
	a.add_child(p)
	var acum := [0.0]
	a.paso = func(n: Animado, f: float, dt: float) -> void:
		n.position = Vector3.ZERO
		acum[0] += dt
		while acum[0] > cada:
			acum[0] -= cada
			var ang := randf() * TAU
			p.agregar(Vector3(cos(ang) * radio, randf() * alto * 0.4, sin(ang) * radio), Vector3(0, 1.4, 0),
					al_azar(colores), tam, 0.6)
	return a


## Estela: deja cubitos quietos en el camino de un nodo mientras dure (carreras, saltos, flechas).
static func estela(nodo: Node3D, padre: Node, colores: Array, dur := 0.6, cada := 0.025, alto := 0.5,
		tam := 0.14, vida := 0.5) -> Animado:
	var p := particulas(padre, Vector3.ZERO)
	p.mantener = true
	p.girar = false
	var a := animado(padre, Vector3.ZERO, dur)
	var acum := [0.0]
	a.paso = func(_n: Animado, _f: float, dt: float) -> void:
		if not is_instance_valid(nodo):
			return
		acum[0] += dt
		if acum[0] >= cada:
			acum[0] = 0.0
			p.agregar(nodo.global_position + Vector3(randf_range(-0.2, 0.2), randf() * alto, randf_range(-0.2, 0.2)),
					Vector3.ZERO, al_azar(colores), tam, vida)
	a.al_final = func(_n: Animado) -> void:
		p.mantener = false
	return a


## Lluvia: cada `cada` segundos crea una cosa (crear.call() -> Node3D) arriba y la deja caer en el área.
## diagonal inclina la caída. al_caer(pos) se llama al tocar el suelo.
static func lluvia(padre: Node, centro: Vector3, radio: float, dur: float, cada: float, crear: Callable,
		alto := 7.0, rapidez := 14.0, diagonal := Vector3.ZERO, al_caer: Callable = Callable()) -> Animado:
	var a := animado(padre, centro, dur)
	var acum := [cada]
	a.paso = func(n: Animado, f: float, dt: float) -> void:
		acum[0] += dt
		while acum[0] >= cada and f < 0.95:
			acum[0] -= cada
			var ang := randf() * TAU
			var r := sqrt(randf()) * radio
			var suelo := n.global_position + Vector3(cos(ang) * r, 0, sin(ang) * r)
			var arriba := suelo + Vector3(0, alto, 0) - diagonal * alto
			var cosa: Node3D = crear.call()
			proyectil(padre, cosa, arriba, suelo, rapidez, [], func() -> void:
				if al_caer.is_valid():
					al_caer.call(suelo))
	return a


## Destello: un cubo grande translúcido que crece y se apaga (impactos).
static func destello(padre: Node, pos: Vector3, color: Color, tam := 1.2, dur := 0.25) -> Animado:
	var a := animado(padre, pos, dur)
	var mi := MeshInstance3D.new()
	mi.mesh = caja()
	var m := mat_propio(color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(mi)
	a.paso = func(_n: Animado, f: float, _dt: float) -> void:
		mi.scale = Vector3.ONE * tam * (0.3 + f)
		mi.rotation = Vector3(0.6, f * 2.0, 0.4)
		m.albedo_color.a = color.a * (1.0 - f)
	return a


# ------------------------------------------------------------------ vóxeles: glifos y modelos

## Pixel art de cubitos: `patron` = filas de texto (arriba primero); cada letra es un color de `colores`
## ("." o " " = vacío). Se extruye `grosor` cubos. El centro queda en el medio del dibujo.
static func glifo(patron: Array, colores: Dictionary, tam := 0.1, grosor := 1) -> Node3D:
	var raiz := Node3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var celdas: Array = []
	var alto := patron.size()
	var ancho := 0
	for fila in patron:
		ancho = maxi(ancho, str(fila).length())
	for j in alto:
		var fila: String = patron[j]
		for i in fila.length():
			var ch := fila[i]
			if colores.has(ch):
				for g in grosor:
					celdas.append([Vector3((i - (ancho - 1) / 2.0) * tam, ((alto - 1) / 2.0 - j) * tam, (g - (grosor - 1) / 2.0) * tam), colores[ch]])
	mm.mesh = caja()
	mm.instance_count = celdas.size()
	for k in celdas.size():
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * tam), celdas[k][0]))
		mm.set_instance_color(k, celdas[k][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(mmi)
	return raiz


## Modelo de cajas: [[x, y, z, ancho, alto, fondo, color], ...] en cubos de `tam`. Origen en (0,0,0) del modelo.
static func vox(cajas: Array, tam := 0.1, sombreado := true) -> Node3D:
	var raiz := Node3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = caja()
	var lista: Array = []
	for c in cajas:
		for x in int(c[3]):
			for y in int(c[4]):
				for z in int(c[5]):
					var col: Color = c[6]
					if sombreado:
						col = col.darkened(0.12 * float(z == 0) + 0.06 * float(x == 0))
					lista.append([Vector3(float(c[0]) + x, float(c[1]) + y, float(c[2]) + z) * tam, col])
	mm.instance_count = lista.size()
	for k in lista.size():
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * tam), lista[k][0]))
		mm.set_instance_color(k, lista[k][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(mmi)
	return raiz


## Cartel que siempre mira a la cámara (para glifos sobre cabezas).
class Cartel extends Node3D:
	func _process(_dt: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			global_rotation = Vector3(0, cam.global_rotation.y, 0)


## Pone `cosa` sobre la cabeza de `nodo` (mirando a la cámara) por `dur` segundos; sube un poco y se apaga.
static func sobre_cabeza(nodo: Node3D, cosa: Node3D, dur := 1.2, altura := 2.6, sube := 0.3, latido := 0.0) -> Animado:
	var a := animado(nodo, nodo.global_position + Vector3(0, altura, 0), dur)
	var c := Cartel.new()
	c.add_child(cosa)
	a.add_child(c)
	a.paso = func(n: Animado, f: float, _dt: float) -> void:
		n.position = Vector3(0, altura + sube * ease(f, 0.5), 0)
		var s := clampf(f * 8.0, 0.0, 1.0) * clampf((1.0 - f) * 6.0, 0.0, 1.0)
		if latido > 0.0:
			s *= 1.0 + latido * sin(f * dur * 12.0)
		c.scale = Vector3.ONE * maxf(0.01, s)
	return a


## Silueta de un modelo (copias, sombras, transparencias): duplica sus mallas con un color plano.
static func silueta(origen: Node3D, color: Color) -> Node3D:
	var raiz := Node3D.new()
	var m := mat_propio(color)
	for mi in origen.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree():
			continue
		var c := MeshInstance3D.new()
		c.mesh = (mi as MeshInstance3D).mesh
		c.material_override = m
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(c)
		c.transform = origen.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
	raiz.set_meta("material", m)
	return raiz


## Texto flotante 3D (curaciones "+120", "¡Esquivado!"): sube y se apaga.
static func texto(padre: Node, pos: Vector3, t: String, color: Color, tam := 64, dur := 0.9) -> Animado:
	var a := animado(padre, pos, dur)
	var l := Label3D.new()
	l.text = t
	l.font_size = tam
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0.12, 0.08, 0.1)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.006
	a.add_child(l)
	a.paso = func(n: Animado, f: float, _dt: float) -> void:
		l.position.y = 0.8 * ease(f, 0.4)
		l.modulate.a = clampf((1.0 - f) * 2.0, 0.0, 1.0)
	return a
