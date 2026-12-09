extends Recetas
class_name RecetasPerros
## Cómo se ve cada habilidad activa de los perros, con el mismo Kit y las mismas ayudas que Recetas (gatos).
## Una función por habilidad (nombre = parte del id tras "__"), siguiendo su campo "efecto".

const ROJO_OSC := [Color(0.62, 0.08, 0.08), Color(0.78, 0.12, 0.1), Color(0.5, 0.05, 0.06)]
const MADERA := [Color(0.55, 0.38, 0.2), Color(0.45, 0.3, 0.15), Color(0.65, 0.46, 0.26)]
const HIERRO := [Color(0.48, 0.5, 0.55), Color(0.62, 0.64, 0.7), Color(0.36, 0.38, 0.42)]
const AZUL_AGUA := [Color(0.25, 0.55, 0.95), Color(0.45, 0.72, 1.0), Color(0.18, 0.42, 0.85)]
const ESPUMA := [Color(1, 1, 1), Color(0.88, 0.95, 1.0)]

const G_HUELLA := [".X.X.", "X...X", "..X..", ".XXX.", ".XXX."]
const G_FLECHA_ABAJO := ["XXX", "XXX", "XXX", "XXXXX", ".XXX.", "..X.."]
const G_LUNA := ["..XXX", ".XX..", "XX...", "XX...", "XX...", ".XX..", "..XXX"]
const G_CLAC := ["XXX.X....XX...XXX", "X...X...X..X.X...", "X...X...XXXX.X...", "X...X...X..X.X...", "XXX.XXX.X..X..XXX"]


# ------------------------------------------------------------------ piezas propias

static func _hueso(tam := 0.09) -> Node3D:
	var b := Color(0.96, 0.94, 0.88)
	return Kit.vox([[-1, 0, -4, 2, 1, 8, b], [-2, 0, -5, 2, 1, 2, b], [0, 0, -5, 2, 1, 2, b], [-2, 0, 3, 2, 1, 2, b], [0, 0, 3, 2, 1, 2, b]], tam)


static func _virote(escala := 1.0) -> Node3D:
	var v := Kit.vox([[0, 0, 0, 1, 1, 7, Color(0.45, 0.3, 0.16)], [0, 0, 7, 1, 1, 2, Color(0.75, 0.78, 0.85)], [-1, 0, 0, 3, 1, 1, Color(0.85, 0.3, 0.2)]], 0.09)
	v.scale = Vector3.ONE * escala
	return v


## Chorro de cubitos en cono (alientos, salpicaduras).
static func _cono_particulas(escena: Node, desde: Vector3, dir: Vector3, angulo: float, colores: Array, n := 40,
		rapidez := 7.0, vida := 0.5, tam := 0.14) -> void:
	var p := Kit.particulas(escena, desde, 0.0, 0.8)
	for i in n:
		var d := dir.rotated(Vector3.UP, deg_to_rad(randf_range(-angulo / 2.0, angulo / 2.0))) + Vector3(0, randf_range(-0.1, 0.2), 0)
		p.agregar(Vector3.ZERO, d.normalized() * rapidez * randf_range(0.6, 1.0), Kit.al_azar(colores), tam, vida * randf_range(0.6, 1.0))


## Huella de pata plana en el suelo que se apaga.
static func _huella(escena: Node, pos: Vector3, color: Color, ang: float, dur := 1.2) -> void:
	var g := Kit.glifo(G_HUELLA, {"X": color}, 0.07, 1)
	g.rotation = Vector3(-PI / 2.0, ang, 0)
	var a := Kit.animado(escena, pos + Vector3(0, 0.07, 0), dur)
	a.add_child(g)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: g.scale = Vector3.ONE * clampf((1.0 - f) * 3.0, 0.01, 1.0)


## Siluetas que siguen al que lanza (corteza, escarcha, armadura de hierro).
static func _cubierta(q: Node3D, color: Color, dur: float, escala := 1.06) -> void:
	var m := _modelo(q)
	var sil := Kit.silueta(m, color)
	sil.scale = Vector3.ONE * escala
	var a := Kit.animado(q, q.global_position, dur)
	a.add_child(sil)
	var mat: StandardMaterial3D = sil.get_meta("material")
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		n.position = m.position
		sil.rotation.y = m.rotation.y
		mat.albedo_color.a = color.a * clampf(f * 10.0, 0.0, 1.0) * clampf((1.0 - f) * 8.0, 0.0, 1.0)


static func _frente(q: Node3D) -> Vector3:
	var r := _modelo(q).rotation.y
	return Vector3(sin(r), 0, cos(r))


# ================================================================== MASTÍN TIBETANO

## Destello cuadrado blanco al frente del escudo y estrellitas sobre el enemigo.
static func golpe_de_escudo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var p: Vector3 = _pecho(q, 1.0) + ctx["dir"] * 1.0
	var a := Kit.animado(_e(ctx), p, 0.3)
	var placa := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.3, 1.3, 0.05)
	placa.mesh = bm
	var mat := Kit.mat_propio(Color(1, 1, 1, 0.9))
	placa.material_override = mat
	a.add_child(placa)
	a.rotation.y = atan2(ctx["dir"].x, ctx["dir"].z)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		placa.scale = Vector3.ONE * (0.6 + f)
		mat.albedo_color.a = 0.9 * (1.0 - f)
	Kit.estallido(_e(ctx), p, [BLANCO] + PLATA, 12, 3.0, 0.3, 0.1)
	if ctx["solo_visual"] and ctx["principal"] != null:
		Kit.sobre_cabeza(ctx["principal"], _g(G_ESTRELLA, {"X": RAYO[0]}, 0.06, 1), 1.0, _alto(ctx["principal"]) + 0.4)


## Ondas rojas del mastín y una flecha roja apuntándolo sobre cada enemigo.
static func provocar(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for i in 3:
		_tras(ctx, i * 0.18, func() -> void: Kit.anillo(_e(ctx), q.global_position, 0.4, 5.0, ROJOS, 0.6, 30, 0.18, 1, 1.0))
	for o in (ctx["lanzador"] as Lanzador).en_circulo(q.global_position, 5.0, q):
		var flecha := Kit.vox([[0, 0, 0, 1, 1, 5, Color(0.92, 0.15, 0.12)], [-1, 0, 4, 3, 1, 1, Color(0.92, 0.15, 0.12)],
				[-2, 0, 3, 5, 1, 1, Color(0.92, 0.15, 0.12)]], 0.11)
		var a := Kit.animado(o, o.global_position, 5.0)
		a.add_child(flecha)
		a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
			n.position = Vector3(0, _alto(o) + 0.8 + 0.1 * sin(f * 30.0), 0)
			if is_instance_valid(q):
				var v: Vector3 = q.global_position - o.global_position
				flecha.rotation.y = atan2(v.x, v.z) - n.global_rotation.y + n.rotation.y
			n.scale = Vector3.ONE * clampf(f * 20.0, 0.01, 1.0) * clampf((1.0 - f) * 15.0, 0.01, 1.0)


## Muralla de bloques de piedra translúcidos detrás del mastín y bandera del bando arriba.
static func bastion(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 8))
	var cajas := []
	for x in 7:
		for y in 4 - absi(x - 3) / 2:
			cajas.append([x * 4 - 14, y * 4, 0, 4, 4, 3, Color(0.6, 0.6, 0.62, 0.45) if (x + y) % 2 else Color(0.7, 0.7, 0.72, 0.45)])
	var muro := Kit.vox(cajas, 0.1, false)
	(muro.get_child(0) as MultiMeshInstance3D).material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var bandera := Kit.vox([[0, 0, 0, 1, 26, 1, Color(0.45, 0.3, 0.16)], [1, 18, 0, 9, 7, 1, Color(0.8, 0.2, 0.18)],
			[4, 20, -1, 3, 3, 1, Color(0.98, 0.92, 0.8)]], 0.08)
	var a := Kit.animado(q, q.global_position, dur)
	a.add_child(muro)
	a.add_child(bandera)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		var d := _frente(q)
		n.position = -d * 1.2
		n.rotation.y = atan2(d.x, d.z)
		bandera.position = Vector3(0.2, 1.4, 0)
		bandera.rotation.y = 0.15 * sin(f * dur * 5.0)
		n.scale = Vector3(1, clampf(f * dur * 3.0, 0.01, 1.0) * clampf((1.0 - f) * dur * 3.0, 0.01, 1.0), 1)


## La maza baja con estela gris y deja una grieta en el suelo.
static func mazazo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 1.3, -1.4, 0.7, GRISES, 0.25, 0.9, 3, 0.15, PI / 2.0)
	var p: Vector3 = ctx["principal"].global_position if ctx["principal"] != null and is_instance_valid(ctx["principal"]) else q.global_position + ctx["dir"] * 1.4
	_tras(ctx, 0.12, func() -> void:
		var lado := Vector3(ctx["dir"].z, 0, -ctx["dir"].x)
		for i in 9:
			var pos: Vector3 = p + ctx["dir"] * (i - 4) * 0.22 + lado * (0.12 if i % 2 else -0.12)
			Kit.marca_suelo(_e(ctx), pos, 0.12, Color(0.18, 0.13, 0.1, 0.9), 2.0, "cuadro", false)
		Kit.estallido(_e(ctx), p + Vector3(0, 0.2, 0), TIERRA + GRISES, 14, 3.0, 0.4, 0.13, 8.0, 0.8))


## Anillo de bloques de tierra que se levantan y caen en ola.
static func temblor(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	var a := Kit.animado(q, q.global_position, 0.25)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: m.position.y = 0.4 * sin(f * PI)
	_tras(ctx, 0.25, func() -> void:
		Kit.anillo(_e(ctx), q.global_position, 0.5, 3.2, TIERRA, 0.9, 32, 0.35, 2, 0.1, 1.1)
		Kit.anillo(_e(ctx), q.global_position, 0.3, 2.0, TIERRA, 0.7, 22, 0.3, 1, 0.1, 0.8))


## Rocas de vóxeles ruedan con el mastín levantando una nube de nieve y polvo.
static func avalancha(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var rocas := []
	for i in 3:
		var r := Kit.vox([[-2, -2, -2, 4, 4, 4, GRISES[i % 3]], [-1, 2, -1, 2, 1, 2, Color(0.95, 0.97, 1.0)]], 0.13)
		rocas.append(r)
	var a := Kit.animado(q, q.global_position, 0.6)
	for r in rocas:
		a.add_child(r)
	a.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		n.position = Vector3.ZERO
		var d := _frente(q)
		var lado := Vector3(d.z, 0, -d.x)
		for i in rocas.size():
			(rocas[i] as Node3D).position = d * 0.9 + lado * (i - 1) * 0.8 + Vector3(0, 0.3, 0)
			(rocas[i] as Node3D).rotation += lado * dt * 14.0
	Kit.estela(q, _e(ctx), [BLANCO, Color(0.9, 0.95, 1.0)] + POLVO, 0.6, 0.015, 0.6, 0.3, 0.8)


## El pelaje se cubre de escarcha blanca y copos que caen alrededor.
static func pelaje_de_nieve(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 6))
	ctx["color_escudo"] = Color(0.85, 0.95, 1.0, 0.25)
	ctx["borde_escudo"] = Color(0.95, 0.98, 1.0)
	_cubierta(q, Color(0.95, 0.98, 1.0, 0.45), dur, 1.04)
	var a := Kit.animado(q, q.global_position, dur)
	var copo := func() -> Node3D: return Kit.cubo(Kit.al_azar([BLANCO, HIELO[1]]), 0.09)
	Kit.lluvia(a, q.global_position, 1.3, dur, 0.06, copo, 3.0, 2.5)


## Onda celeste con copos que sale de la boca en cono.
static func aullido_helado(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var boca: Vector3 = _pecho(q, 1.5) + ctx["dir"] * 0.5
	_cono_particulas(_e(ctx), boca, ctx["dir"], 90.0, HIELO + [BLANCO], 60, 8.0, 0.5, 0.14)
	for i in 6:
		var d: Vector3 = (ctx["dir"] as Vector3).rotated(Vector3.UP, deg_to_rad(-35.0 + i * 14.0))
		var c := _g(G_COPO, {"X": BLANCO}, 0.08, 1)
		Kit.proyectil(_e(ctx), c, boca, boca + d * 4.0 - Vector3(0, 0.8, 0), 9.0, [], Callable(), 0.0, Vector3(0, 6, 3))
	Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 2.5, -0.8, 0.8, HIELO, 0.4, 1.3, 2, 0.14)


## Montaña de vóxeles fantasma detrás del mastín y aura blanca muy brillante.
static func guardian_del_himalaya(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 6))
	var cajas := []
	for k in 7:
		var w := 14 - k * 2
		cajas.append([-w, k * 3, -2, w * 2, 3, 4, Color(0.75, 0.85, 1.0, 0.35) if k < 5 else Color(1, 1, 1, 0.55)])
	var monte := Kit.vox(cajas, 0.16, false)
	(monte.get_child(0) as MultiMeshInstance3D).material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var a := Kit.animado(q, q.global_position, dur)
	a.add_child(monte)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		var d := _frente(q)
		n.position = -d * 2.2
		n.rotation.y = atan2(d.x, d.z)
		n.scale = Vector3(1, clampf(f * dur * 2.0, 0.01, 1.0) * clampf((1.0 - f) * dur * 2.0, 0.01, 1.0), 1)
	Kit.aura(q, [BLANCO, Color(0.9, 0.95, 1.0), Color(1, 1, 0.9)], dur, 0.8, 2.4, 0.015, 0.15)
	Kit.destello(_e(ctx), _pecho(q, 1.0), Color(1, 1, 1, 0.8), 2.6, 0.35)


# ================================================================== GOLDEN RETRIEVER

## Tótem de madera tallada que brota del suelo; sus ojos brillan verdes y sueltan hojas.
static func totem_de_vida(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var dur := float(ctx["mec"].get("duracion", 8))
	var verde := Color(0.4, 1.0, 0.45)
	var totem := Kit.vox([[-2, 0, -2, 4, 14, 4, MADERA[0]], [-3, 4, -2, 6, 1, 4, MADERA[1]], [-3, 9, -2, 6, 1, 4, MADERA[1]],
			[-1, 11, 2, 1, 1, 1, verde], [1, 11, 2, 1, 1, 1, verde], [-3, 14, -3, 6, 2, 6, MADERA[2]], [-1, 16, -1, 2, 2, 2, VERDE[0]]], 0.11)
	var a := Kit.animado(_e(ctx), p, dur)
	a.add_child(totem)
	var acum := [0.0]
	a.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		totem.scale = Vector3(1, clampf(f * dur * 3.0, 0.01, 1.0) * clampf((1.0 - f) * dur * 3.0, 0.01, 1.0), 1)
		acum[0] += dt
		if acum[0] > 0.5:
			acum[0] = 0.0
			Kit.chispas_suben(_e(ctx), n.global_position, VERDE_CLARO, 6, 3.5, 1.6, 1.0, 0.1)
			var hoja := _g(G_HOJA, {"X": Kit.al_azar(VERDE)}, 0.07, 1)
			Kit.proyectil(_e(ctx), hoja, n.global_position + Vector3(0, 1.25, 0),
					n.global_position + Vector3(randf_range(-1.5, 1.5), 0.1, randf_range(-1.5, 1.5)), 2.0, [], Callable(), 0.4, Vector3(0, 4, 2))
	Kit.marca_suelo(_e(ctx), p, 4.0, Color(0.4, 0.95, 0.4, 0.15), dur, "circulo", true, 0.3)
	Kit.estallido(_e(ctx), p + Vector3(0, 0.2, 0), TIERRA + VERDE, 16, 2.5, 0.5, 0.13, 6.0, 0.8)


## Patita verde brillante que toca al aliado y deja hojas que giran.
static func toque_sanador(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var obj: Node3D = ctx.get("aliado", q)
	if obj == null:
		obj = q
	var pata := _g(G_HUELLA, {"X": Color(0.45, 1.0, 0.45)}, 0.12, 2)
	var c := Kit.Cartel.new()
	c.add_child(pata)
	var hacia: Vector3 = _pecho(obj, 1.1)
	var hojas := func() -> void:
		var lista := []
		for i in 6:
			lista.append(_g(G_HOJA, {"X": VERDE[i % 3]}, 0.08, 1))
		_orbita(obj, _e(ctx), lista, 1.6, 0.8, 0.8, 0.7, 0.8)
		Kit.chispas_suben(_e(ctx), obj.global_position, VERDE_CLARO, 10, 0.6, 2.2, 1.0)
	if obj == q:
		Kit.sobre_cabeza(q, c, 0.7, 2.6, 0.0, 0.2)
		hojas.call()
	else:
		Kit.proyectil(_e(ctx), c, _pecho(q, 1.3), hacia, 10.0, VERDE_CLARO, hojas)


## Espíritu de perro gigante verde y translúcido que aúlla al cielo.
static func gran_espiritu(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	var sil := Kit.silueta(m, Color(0.45, 1.0, 0.5, 0.35))
	var a := Kit.animado(_e(ctx), q.global_position - _frente(q) * 1.2, 2.4)
	a.add_child(sil)
	var mat: StandardMaterial3D = sil.get_meta("material")
	sil.rotation.y = m.rotation.y
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		sil.scale = Vector3.ONE * lerpf(1.0, 2.8, ease(minf(f * 2.0, 1.0), 0.4))
		sil.rotation.x = -0.45 * clampf(f * 3.0 - 0.6, 0.0, 1.0)
		mat.albedo_color.a = 0.35 * clampf((1.0 - f) * 3.0, 0.0, 1.0)
	for i in 3:
		_tras(ctx, 0.8 + i * 0.25, func() -> void: Kit.anillo(_e(ctx), q.global_position, 0.6, 6.0, VERDE_CLARO, 0.7, 34, 0.18, 1, 3.0))


## Ola de cubitos azules con forma de pez que choca al enemigo.
static func espiritu_del_rio(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var pez := _g(G_PEZ, {"X": AZUL_AGUA[0], "k": BLANCO}, 0.13, 3)
	var r := Node3D.new()
	var c := Kit.Cartel.new()
	c.add_child(pez)
	r.add_child(c)
	var hasta: Vector3 = ctx["punto"] + Vector3(0, 1.0, 0)
	var choque := func() -> void:
		Kit.estallido(_e(ctx), hasta, AZUL_AGUA + ESPUMA, 30, 4.0, 0.5, 0.14, 8.0, 0.8)
		Kit.anillo(_e(ctx), ctx["punto"], 0.3, 1.6, AZUL_AGUA, 0.4, 18, 0.14)
	Kit.proyectil(_e(ctx), r, _pecho(q, 1.1) + ctx["dir"] * 0.5, hasta, Lanzador.VEL_PROYECTIL, AZUL_AGUA + ESPUMA, choque, 0.6)


## Nube azul pequeña con gotas cuadradas; las gotas son verdes sobre los aliados.
static func lluvia_sanadora(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var p: Vector3 = ctx["punto"]
	var dur := float(ctx["mec"].get("duracion", 5))
	Kit.nube(_e(ctx), p + Vector3(0, 4.2, 0), 2.6, [Color(0.35, 0.55, 0.9), Color(0.5, 0.7, 1.0), Color(0.28, 0.45, 0.8)], dur, 0.6, 30, 0.6)
	var gota := func() -> Node3D: return Kit.cubo(Kit.al_azar(AZUL_AGUA), 0.1)
	Kit.lluvia(_e(ctx), p, 2.8, dur, 0.025, gota, 3.8, 10.0)
	var verde := func() -> Node3D: return Kit.cubo(Kit.al_azar(VERDE_CLARO), 0.1)
	var sobre := Kit.animado(q, q.global_position, dur)
	Kit.lluvia(sobre, q.global_position, 0.9, dur, 0.08, verde, 3.0, 9.0)


## Remolino de agua en el área que se levanta como ola y cae.
static func tormenta_del_espiritu(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var t := float(ctx["t_impacto"])
	var cubos := []
	var a := Kit.animado(_e(ctx), p, t + 0.25)
	for i in 60:
		var c := Kit.cubo(Kit.al_azar(AZUL_AGUA + ESPUMA), 0.22)
		a.add_child(c)
		cubos.append(c)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		for i in cubos.size():
			var k := float(i) / cubos.size()
			var ang := TAU * (f * 2.5 + k * 4.0)
			var sube := clampf(f * 1.3, 0.0, 1.0)
			var cae := clampf((f - 0.8) * 5.0, 0.0, 1.0)
			var r := 3.0 * (1.0 - 0.5 * k)
			(cubos[i] as Node3D).position = Vector3(cos(ang) * r, (0.2 + 3.5 * k * sube) * (1.0 - cae), sin(ang) * r)
	_tras(ctx, t, func() -> void:
		Kit.estallido(_e(ctx), p + Vector3(0, 0.3, 0), AZUL_AGUA + ESPUMA, 60, 6.0, 0.7, 0.18, 9.0, 0.7)
		Kit.anillo(_e(ctx), p, 0.6, 3.6, ESPUMA + AZUL_AGUA, 0.6, 36, 0.2, 1, 0.1, 0.4)
		Kit.chispas_suben(_e(ctx), (ctx["quien"] as Node3D).global_position, VERDE_CLARO, 10, 0.6, 2.0, 0.9))


## Raíces cafés de vóxeles que salen del suelo y amarran.
static func raices_atrapantes(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	for i in 12:
		var ang := randf() * TAU
		var r := sqrt(randf()) * 2.4
		var pos := p + Vector3(cos(ang) * r, 0, sin(ang) * r)
		var raiz := Kit.vox([[0, 0, 0, 1, 7, 1, MADERA[i % 3]], [1, 5, 0, 1, 3, 1, MADERA[1]], [-1, 3, 0, 1, 2, 1, MADERA[2]]], 0.12)
		raiz.rotation.y = randf() * TAU
		var a := Kit.animado(_e(ctx), pos, 2.3)
		a.add_child(raiz)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			raiz.scale = Vector3(1, clampf(f * 8.0, 0.01, 1.0) * clampf((1.0 - f) * 6.0, 0.01, 1.0), 1)
			raiz.rotation.z = 0.25 * sin(f * 12.0)
	Kit.estallido(_e(ctx), p + Vector3(0, 0.2, 0), TIERRA, 18, 3.0, 0.4, 0.14, 8.0, 0.8, true)


## Corteza café cubre el cuerpo en placas y salen hojitas.
static func piel_de_roble(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 6))
	_cubierta(q, Color(0.5, 0.33, 0.17, 0.6), dur, 1.06)
	Kit.aura(q, VERDE + VERDE_CLARO, dur, 0.6, 2.0, 0.12, 0.1)
	Kit.estallido(_e(ctx), _pecho(q, 1.0), MADERA, 16, 2.5, 0.4, 0.16, 4.0, 0.3)


## Brotan 3 arbolitos de vóxeles que mueven las ramas golpeando.
static func bosque_vivo(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var dur := float(ctx["mec"].get("duracion", 6)) + float(ctx["mec"].get("retraso", 0.6))
	var arboles := []
	for i in 3:
		var ang := TAU * i / 3.0
		var pos := p + Vector3(cos(ang), 0, sin(ang)) * 1.7
		var arbol := Kit.vox([[-1, 0, -1, 2, 8, 2, MADERA[0]], [-4, 8, -4, 8, 5, 8, VERDE[0]], [-3, 13, -3, 6, 2, 6, VERDE[1]],
				[-6, 7, 0, 3, 1, 1, MADERA[1]], [3, 7, 0, 3, 1, 1, MADERA[1]], [-2, 10, 4, 1, 1, 1, Color(0.1, 0.08, 0.05)],
				[1, 10, 4, 1, 1, 1, Color(0.1, 0.08, 0.05)]], 0.13)
		var a := Kit.animado(_e(ctx), pos, dur)
		a.add_child(arbol)
		arboles.append(arbol)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			arbol.scale = Vector3.ONE * clampf(f * dur * 2.0, 0.01, 1.0) * clampf((1.0 - f) * dur * 3.0, 0.01, 1.0)
			arbol.rotation.z = lerpf(arbol.rotation.z, 0.0, 0.1)
	ctx["al_golpe"] = func(obj: Node3D) -> void:
		for ar in arboles:
			if is_instance_valid(ar):
				(ar as Node3D).rotation.z = randf_range(-0.5, 0.5)
		Kit.estallido(_e(ctx), _pecho(obj, 1.2), VERDE + MADERA, 10, 3.0, 0.4, 0.12)
	Kit.estallido(_e(ctx), p + Vector3(0, 0.2, 0), TIERRA + VERDE, 20, 3.0, 0.5, 0.15, 8.0, 0.8)


# ================================================================== LABRADOR (BRUJO)

const SOMBRA := [Color(0.42, 0.16, 0.62), Color(0.58, 0.28, 0.82), Color(0.24, 0.08, 0.36)]
const VERDE_ALMA := [Color(0.42, 1.0, 0.5), Color(0.68, 1.0, 0.7), Color(0.25, 0.8, 0.35)]
const NEGRO_SOMBRA := [Color(0.1, 0.07, 0.14), Color(0.16, 0.1, 0.22), Color(0.06, 0.04, 0.08)]
const PIEDRA_C := [Color(0.58, 0.58, 0.6), Color(0.72, 0.72, 0.74), Color(0.44, 0.44, 0.47)]
const ESPECTRO := Color(0.62, 0.9, 1.0, 0.55)
const G_RUNA := ["X.X.X", ".XXX.", "XX.XX", ".XXX.", "X.X.X"]
const G_CALAVERA := [".XXX.", "XXXXX", "X.X.X", "XXXXX", ".X.X."]


## Esfera de cubitos morados con chispas verdes y estela de humo negro; al chocar, estallido morado.
static func orbe_sombrio(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var orbe := Kit.vox([[-1, -1, -1, 3, 3, 3, SOMBRA[0]], [-2, -1, -1, 1, 3, 3, SOMBRA[2]], [2, -1, -1, 1, 3, 3, SOMBRA[2]],
			[-1, 2, -1, 3, 1, 3, SOMBRA[1]], [-1, -2, -1, 3, 1, 3, SOMBRA[2]], [0, 0, 2, 1, 1, 1, VERDE_ALMA[0]],
			[0, 0, -2, 1, 1, 1, VERDE_ALMA[1]]], 0.11)
	var desde: Vector3 = _pecho(q, 1.3) + ctx["dir"] * 0.5
	var hasta: Vector3 = ctx["punto"] + Vector3(0, 1.0, 0)
	var al_llegar := func() -> void:
		Kit.estallido(_e(ctx), hasta, SOMBRA + VERDE_ALMA, 34, 5.0, 0.55, 0.16, 4.0)
		Kit.destello(_e(ctx), hasta, Color(0.6, 0.3, 0.9, 0.7), 2.0, 0.25)
		Kit.anillo(_e(ctx), hasta - Vector3(0, 0.9, 0), 0.3, 1.6, SOMBRA, 0.4, 20, 0.16)
	Kit.proyectil(_e(ctx), orbe, desde, hasta, Lanzador.VEL_PROYECTIL, NEGRO_SOMBRA + [VERDE_ALMA[0]], al_llegar, 0.0, Vector3(5, 7, 0), 0.15)


## Garras negras con borde morado salen del suelo en fila y se hunden.
static func garras_del_abismo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo := float(ctx["mec"].get("alcance", 5))
	var dir: Vector3 = ctx["dir"]
	var base: Vector3 = q.global_position
	for i in int(largo / 0.9):
		var pos: Vector3 = base + dir * (0.9 + i * 0.9)
		pos.y = (ctx["lanzador"] as Lanzador)._suelo(pos, base.y)
		_tras(ctx, 0.08 + i * 0.05, func() -> void:
			var garra := Kit.vox([[-1, 0, 0, 1, 5, 1, NEGRO_SOMBRA[0]], [-1, 5, 1, 1, 2, 1, SOMBRA[0]], [1, 0, 0, 1, 4, 1, NEGRO_SOMBRA[1]],
					[1, 4, 1, 1, 2, 1, SOMBRA[1]], [0, 0, -1, 1, 3, 1, NEGRO_SOMBRA[2]], [0, 3, 0, 1, 1, 1, VERDE_ALMA[0]]], 0.14)
			garra.rotation.y = atan2(dir.x, dir.z) + randf_range(-0.4, 0.4)
			var a := Kit.animado(_e(ctx), pos, 0.9)
			a.add_child(garra)
			a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
				garra.position.y = -0.9 + 0.9 * clampf(f * 6.0, 0.0, 1.0) - 1.0 * clampf((f - 0.6) * 2.5, 0.0, 1.0)
			Kit.marca_suelo(_e(ctx), pos, 0.45, Color(0.2, 0.05, 0.3, 0.8), 0.9, "cuadro", false)
			Kit.estallido(_e(ctx), pos + Vector3(0, 0.2, 0), NEGRO_SOMBRA + [SOMBRA[0]], 6, 2.0, 0.35, 0.1, 6.0, 0.8))


## Disco de sombra en el suelo, el área se oscurece y una luna negra con aro verde flota encima.
static func eclipse(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var dur: float = float(ctx["mec"].get("duracion", 6))
	var radio: float = float(ctx["mec"].get("radio", 4))
	Kit.marca_suelo(_e(ctx), p, radio, Color(0.08, 0.03, 0.12, 0.72), dur + 0.4, "circulo", true, 0.3)
	Kit.nube(_e(ctx), p + Vector3(0, 3.6, 0), radio * 0.9, NEGRO_SOMBRA + [SOMBRA[2]], dur, 0.9, 46, 0.6)
	var luna := Kit.glifo(G_LUNA, {"X": NEGRO_SOMBRA[0]}, 0.32, 2)
	var aro := Kit.glifo(["..XXX..", ".X...X.", "X.....X", "X.....X", "X.....X", ".X...X.", "..XXX.."], {"X": VERDE_ALMA[0]}, 0.36, 1)
	var c := Kit.Cartel.new()
	c.add_child(aro)
	c.add_child(luna)
	luna.position = Vector3(0.15, 0.15, 0.05)
	var a := Kit.animado(_e(ctx), p + Vector3(0, 6.5, 0), dur)
	a.add_child(c)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		c.scale = Vector3.ONE * clampf(f * dur * 3.0, 0.05, 1.0) * clampf((1.0 - f) * dur * 3.0, 0.05, 1.0)
	Kit.aura(Kit.animado(_e(ctx), p, dur), SOMBRA + VERDE_ALMA, dur, radio * 0.85, 2.0, 0.03, 0.12)
	ctx["al_golpe"] = func(obj: Node3D) -> void:
		Kit.estallido(_e(ctx), _pecho(obj, 1.0), SOMBRA, 5, 2.0, 0.3, 0.1, 0.0, 0.3)


## Nubecita de pulguitas verdes que salta sobre el enemigo y lo hace rascarse.
static func maldicion_de_pulgas(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var obj: Node3D = ctx["principal"]
	var hasta: Vector3 = _pecho(obj, 1.4) if obj else _pecho(q, 1.2) + ctx["dir"] * 5.0
	var nube := Node3D.new()
	for i in 9:
		var pul := Kit.cubo(VERDE[i % 3], 0.09)
		pul.position = Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), randf_range(-0.3, 0.3))
		nube.add_child(pul)
	Kit.proyectil(_e(ctx), nube, _pecho(q, 1.3), hasta, 12.0, [VERDE[1]], func() -> void:
		Kit.estallido(_e(ctx), hasta, VERDE + SOMBRA, 14, 2.5, 0.4, 0.08, 6.0, 1.2), 0.8, Vector3(0, 9, 0), 0.07)
	ctx["al_golpe"] = func(o: Node3D) -> void:
		var m := _modelo(o)
		if m == null:
			return
		var a := Kit.animado(o, o.global_position, 1.2)
		var giro0 := m.rotation.z
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			if is_instance_valid(m):
				m.rotation.z = giro0 + sin(f * 40.0) * 0.12 * (1.0 - f)


## Los ojos del brujo brillan verde y un rayo gris va al enemigo, que queda de piedra.
static func mirada_de_piedra(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var ojos: Vector3 = q.global_position + Vector3(0, 2.0, 0) + ctx["dir"] * 0.45
	Kit.destello(_e(ctx), ojos, Color(0.4, 1.0, 0.5, 0.9), 0.9, 0.35)
	var obj: Node3D = ctx["principal"]
	var hasta: Vector3 = _pecho(obj, 1.2) if obj else ojos + ctx["dir"] * 7.0
	_tras(ctx, float(ctx["t_impacto"]) * 0.6, func() -> void:
		Kit.rayo(_e(ctx), ojos, hasta, PIEDRA_C + [VERDE_ALMA[0]], 0.08, 0.35, 0.13)
		Kit.estallido(_e(ctx), hasta, PIEDRA_C, 16, 3.0, 0.4, 0.13, 6.0))


## Runas moradas giran en el suelo del área y suben calaveritas verdes de cada enemigo.
static func maldicion_ancestral(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var radio: float = float(ctx["mec"].get("radio", 3.5))
	Kit.marca_suelo(_e(ctx), p, radio, Color(0.45, 0.15, 0.65, 0.55), 1.6, "circulo", true, 1.2)
	for i in 6:
		var ang := TAU * i / 6.0
		var r := Kit.glifo(G_RUNA, {"X": SOMBRA[1]}, 0.12, 1)
		r.rotation = Vector3(-PI / 2.0, 0, 0)
		var a := Kit.animado(_e(ctx), p, 1.6)
		a.add_child(r)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			var g := ang + f * 3.0
			r.position = Vector3(cos(g) * radio * 0.75, 0.12, sin(g) * radio * 0.75)
	Kit.anillo(_e(ctx), p, 0.5, radio, SOMBRA + VERDE_ALMA, 0.7, 34, 0.18, 2, 0.1)
	ctx["al_golpe"] = func(obj: Node3D) -> void:
		var cal := Kit.glifo(G_CALAVERA, {"X": VERDE_ALMA[0]}, 0.09, 2)
		Kit.sobre_cabeza(obj, cal, 1.4, _alto(obj) + 0.5, 0.8)
		Kit.chispas_suben(_e(ctx), obj.global_position, SOMBRA + VERDE_ALMA, 12, 0.6, 2.2, 1.0, 0.1)


## Hueso translúcido celeste que salta de enemigo en enemigo dejando estela de espíritus.
static func hueso_fantasma(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	ctx["al_saltar"] = func(desde: Vector3, obj: Node3D, n: int) -> void:
		var a := desde + Vector3(0, 1.2, 0) if n > 0 else _pecho(q, 1.3)
		var h := _hueso(0.1)
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = Kit.mat_propio(ESPECTRO)
		Kit.proyectil(_e(ctx), h, a, _pecho(obj, 1.0), 26.0, CELESTE + [VERDE_ALMA[1]], func() -> void:
			Kit.estallido(_e(ctx), _pecho(obj, 1.0), CELESTE + [BLANCO], 12, 3.0, 0.35, 0.1, 0.0, 0.2), 0.3, Vector3(0, 18, 0), 0.1)
	if ctx["principal"] == null:
		Kit.estallido(_e(ctx), _pecho(q, 1.2) + ctx["dir"], CELESTE, 10, 2.0, 0.3, 0.1)


## Golpe del báculo al suelo: anillo de runas grises que estalla alrededor y deja a todos de piedra.
static func sello_de_piedra(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var c: Vector3 = q.global_position
	var radio: float = float(ctx["mec"].get("radio", 3))
	Kit.marca_suelo(_e(ctx), c, radio, Color(0.55, 0.55, 0.6, 0.6), 0.9, "circulo", true, 2.0)
	Kit.anillo(_e(ctx), c, 0.4, radio, PIEDRA_C, 0.45, 36, 0.24, 2, 0.1, 0.4)
	Kit.anillo(_e(ctx), c, 0.2, radio * 0.8, VERDE_ALMA, 0.35, 20, 0.12, 1, 0.3)
	for i in 8:
		var ang := TAU * i / 8.0
		var r := Kit.glifo(G_RUNA, {"X": PIEDRA_C[1]}, 0.1, 1)
		r.rotation = Vector3(-PI / 2.0, ang, 0)
		var a := Kit.animado(_e(ctx), c + Vector3(cos(ang) * radio, 0.1, sin(ang) * radio), 0.8)
		a.add_child(r)
	Kit.estallido(_e(ctx), c + Vector3(0, 0.3, 0), PIEDRA_C + TIERRA, 30, 4.5, 0.5, 0.16, 9.0, 0.9, true)
	Kit.destello(_e(ctx), _pecho(q, 1.0), Color(0.7, 1.0, 0.75, 0.6), 2.4, 0.2)


## Cuatro lobos de cubitos celestes translúcidos salen de un remolino verde y aúllan.
static func manada_espectral(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var c: Vector3 = q.global_position - ctx["dir"] * 1.5
	Kit.marca_suelo(_e(ctx), c, 1.6, Color(0.35, 0.95, 0.5, 0.55), 1.2, "circulo", true, 4.0)
	Kit.chispas_suben(_e(ctx), c, VERDE_ALMA + CELESTE, 30, 1.4, 2.6, 1.2, 0.12)
	ctx["crear_invocacion"] = func(i: int) -> Node3D:
		var raiz := Node3D.new()
		var lobo := _lobo_fantasma()
		raiz.add_child(lobo)
		_tras(ctx, 0.01, func() -> void:
			if is_instance_valid(raiz) and raiz.get_parent() is Node3D:
				(raiz.get_parent() as Node3D).global_position = c + Vector3(cos(i * 1.6) * 0.9, 0, sin(i * 1.6) * 0.9))
		return raiz
	ctx["golpe_invocacion"] = func(nodo: Node3D, obj: Node3D) -> void:
		Kit.estallido(_e(ctx), _pecho(obj, 0.8), CELESTE + [BLANCO], 8, 2.5, 0.3, 0.1)
		Kit.destello(_e(ctx), nodo.global_position + Vector3(0, 0.6, 0), Color(0.6, 0.95, 1.0, 0.5), 0.8, 0.15)


## Lobo de vóxeles celeste translúcido con ojos verdes (Manada espectral).
static func _lobo_fantasma() -> Node3D:
	var lobo := Kit.vox([[-2, 3, -4, 4, 4, 8, BLANCO], [-2, 6, 3, 4, 4, 4, BLANCO], [-1, 6, 7, 2, 2, 2, BLANCO],
			[-2, 10, 4, 1, 2, 1, BLANCO], [1, 10, 4, 1, 2, 1, BLANCO], [-2, 0, -3, 1, 3, 1, BLANCO], [1, 0, -3, 1, 3, 1, BLANCO],
			[-2, 0, 2, 1, 3, 1, BLANCO], [1, 0, 2, 1, 3, 1, BLANCO], [0, 5, -6, 1, 1, 3, BLANCO]], 0.11, false)
	for mi in lobo.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = Kit.mat_propio(ESPECTRO)
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [-0.15, 0.15]:
		var ojo := Kit.cubo(VERDE_ALMA[0], 0.08)
		ojo.position = Vector3(x, 0.95, 0.82)
		lobo.add_child(ojo)
	return lobo


# ================================================================== BEAGLE

## Virote con estela café y anillo de viento al salir.
static func virote_certero(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var desde: Vector3 = _pecho(q, 1.0) + ctx["dir"] * 0.6
	_anillo_vertical(_e(ctx), desde, ctx["dir"], 0.4, [BLANCO, Color(0.9, 0.92, 0.95)], 0.35, 2.2)
	var pega := func() -> void: Kit.estallido(_e(ctx), ctx["punto"] + Vector3(0, 1.0, 0), MADERA + [BLANCO], 10, 2.5, 0.3, 0.1)
	Kit.proyectil(_e(ctx), _virote(), desde, ctx["punto"] + Vector3(0, 1.0, 0), Lanzador.VEL_PROYECTIL, MADERA, pega)


## Cuatro virotes en fila rápida con chasquidos de la ballesta.
static func rafaga(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for i in 4:
		_tras(ctx, 0.15 + i * 0.15, func() -> void:
			if not is_instance_valid(q):
				return
			var desde: Vector3 = _pecho(q, 1.0) + ctx["dir"] * 0.6
			var obj: Node3D = ctx["principal"]
			var hasta: Vector3 = _pecho(obj, 1.0) if obj != null and is_instance_valid(obj) else desde + ctx["dir"] * 8.0
			Kit.estallido(_e(ctx), desde, [BLANCO, RAYO[0]], 5, 2.0, 0.15, 0.07, 0.0, 0.0)
			Kit.proyectil(_e(ctx), _virote(), desde, hasta, 22.0, MADERA))


## Virote gigante que brilla naranja y deja surco en el suelo.
static func disparo_de_caceria(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo := float(ctx["mec"].get("alcance", 12))
	Kit.aura(q, NARANJA, 0.3, 0.3, 1.2, 0.02, 0.12)
	_tras(ctx, 0.3, func() -> void:
		var desde: Vector3 = _pecho(q, 1.0) + ctx["dir"] * 0.6
		var v := _virote(2.6)
		var brillo := Kit.cubo(Color(1.0, 0.6, 0.2, 0.55), 0.6)
		brillo.position = Vector3(0, 0, 1.4)
		v.add_child(brillo)
		Kit.proyectil(_e(ctx), v, desde, desde + ctx["dir"] * largo, 26.0, NARANJA, Callable(), 0.0, Vector3.ZERO, 0.2)
		for i in int(largo / 0.4):
			var pos: Vector3 = q.global_position + ctx["dir"] * (0.8 + i * 0.4)
			_tras(ctx, (0.8 + i * 0.4) / 26.0, func() -> void:
				Kit.marca_suelo(_e(ctx), pos, 0.22, Color(0.3, 0.2, 0.12, 0.9), 2.5, "cuadro", false)))


## Mira roja de cubitos girando sobre la cabeza del enemigo (el estado "marcado").
static func marcar_presa(ctx: Dictionary) -> void:
	var obj: Node3D = ctx["principal"]
	if obj == null:
		return
	Kit.rayo(_e(ctx), _pecho(ctx["quien"], 1.2), _pecho(obj, 1.2), [Color(0.95, 0.2, 0.18, 0.6)], 0.0, 0.25, 0.06, 3.0)
	if ctx["solo_visual"]:
		Kit.sobre_cabeza(obj, _g(["..X..", ".XXX.", "XX.XX", ".XXX.", "..X.."], {"X": Color(0.95, 0.2, 0.18)}, 0.12, 1), 8.0, _alto(obj) + 0.6, 0.0)


## Ondas naranjas del aullido y huellas de patas que aparecen en el suelo.
static func aullido_de_caceria(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for i in 3:
		_tras(ctx, i * 0.2, func() -> void: Kit.anillo(_e(ctx), q.global_position, 0.5, 5.0, NARANJA, 0.7, 30, 0.16, 1, 1.8))
	for i in 10:
		var ang := randf() * TAU
		var r := randf_range(1.0, 4.5)
		var pos: Vector3 = q.global_position + Vector3(cos(ang) * r, 0, sin(ang) * r)
		_tras(ctx, 0.15 + i * 0.08, func() -> void: _huella(_e(ctx), pos, Color(0.85, 0.5, 0.2), ang, 2.0))


## Tres sabuesos de vóxeles salen corriendo desde detrás de unos arbustos.
static func jauria(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var detras: Vector3 = q.global_position - ctx["dir"] * 2.0
	var arbusto := Kit.vox([[-6, 0, -3, 12, 5, 6, VERDE[0]], [-4, 5, -2, 8, 3, 4, VERDE[1]], [-7, 1, -2, 2, 3, 4, VERDE[2]]], 0.12)
	var a := Kit.animado(_e(ctx), detras, 2.5)
	a.add_child(arbusto)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		arbusto.scale = Vector3.ONE * clampf(f * 10.0, 0.01, 1.0) * clampf((1.0 - f) * 4.0, 0.01, 1.0)
		arbusto.rotation.z = 0.08 * sin(f * 60.0) * float(f < 0.4)
	ctx["crear_invocacion"] = func(i: int) -> Node3D:
		var raiz := Node3D.new()
		var mods := Node3D.new()
		Razas.cargar_modelos("perro_beagle", mods)
		mods.scale = Vector3.ONE * 0.55
		raiz.add_child(mods)
		_tras(ctx, 0.01, func() -> void:
			if is_instance_valid(raiz) and raiz.get_parent() is Node3D:
				(raiz.get_parent() as Node3D).global_position = detras + Vector3((i - 1) * 0.6, 0, 0))
		return raiz
	ctx["golpe_invocacion"] = func(_nodo: Node3D, obj: Node3D) -> void:
		Kit.estallido(_e(ctx), _pecho(obj, 0.6), POLVO, 6, 2.0, 0.3, 0.1)
	Kit.estallido(_e(ctx), detras + Vector3(0, 0.6, 0), VERDE, 14, 2.5, 0.4, 0.12)


static func _cepo() -> Node3D:
	var raiz := Node3D.new()
	var base := Kit.vox([[-3, 0, -3, 7, 1, 7, HIERRO[0]], [-1, 1, -1, 3, 1, 3, HIERRO[2]]], 0.07)
	raiz.add_child(base)
	for lado in [-1, 1]:
		var quijada := Kit.vox([[-3, 0, 0, 7, 1, 1, HIERRO[1]], [-3, 1, 0, 1, 1, 1, HIERRO[1]], [-1, 1, 0, 1, 1, 1, HIERRO[1]],
				[1, 1, 0, 1, 1, 1, HIERRO[1]], [3, 1, 0, 1, 1, 1, HIERRO[1]]], 0.07)
		var pivote := Node3D.new()
		pivote.position = Vector3(0, 0.07, lado * 0.21)
		pivote.rotation.x = lado * 1.4
		pivote.add_child(quijada)
		pivote.name = "Quijada%d" % (lado + 1)
		raiz.add_child(pivote)
	return raiz


static func _cerrar_cepo(ctx: Dictionary, pos: Vector3, modelo: Node3D) -> void:
	var a := Kit.animado(modelo, pos, 0.12)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		for k in [0, 2]:
			var q := modelo.get_node_or_null("Quijada%d" % k)
			if q:
				(q as Node3D).rotation.x = (k - 1) * 1.4 * (1.0 - f)
	Kit.estallido(_e(ctx), pos + Vector3(0, 0.3, 0), RAYO + [BLANCO], 14, 3.5, 0.3, 0.08, 4.0)
	var clac := _g(G_CLAC, {"X": Color(1, 1, 1)}, 0.07, 2)
	var c := Kit.Cartel.new()
	c.add_child(clac)
	var b := Kit.animado(_e(ctx), pos + Vector3(0, 1.6, 0), 0.8)
	b.add_child(c)
	b.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: c.scale = Vector3.ONE * (0.6 + 0.6 * ease(minf(f * 4.0, 1.0), 0.3)) * clampf((1.0 - f) * 4.0, 0.0, 1.0)


## Trampa metálica escondida que se cierra con un "¡CLAC!" y chispas.
static func cepo(ctx: Dictionary) -> void:
	var m := _cepo()
	ctx["modelo_trampa"] = m
	ctx["al_activar_trampa"] = func(pos: Vector3, _obj: Node3D, modelo: Node3D) -> void: _cerrar_cepo(ctx, pos, modelo)
	Kit.estallido(_e(ctx), (ctx["quien"] as Node3D).global_position + ctx["dir"] * 2.0, TIERRA, 8, 1.5, 0.3, 0.1, 6.0)


## Red de cuerda cuadriculada que cae desde arriba.
static func red(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var cajas := []
	var cuerda := Color(0.78, 0.66, 0.45)
	for i in 9:
		cajas.append([i * 5 - 20, 0, -20, 1, 1, 41, cuerda])
		cajas.append([-20, 0, i * 5 - 20, 41, 1, 1, cuerda])
	var malla := Kit.vox(cajas, 0.06, false)
	var t := float(ctx["t_impacto"])
	var a := Kit.animado(_e(ctx), p + Vector3(0, 5, 0), t + 3.0)
	a.add_child(malla)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		var caida := clampf(f * (t + 3.0) / t, 0.0, 1.0)
		n.global_position = p + Vector3(0, 5.0 * (1.0 - ease(caida, 2.0)) + 0.25, 0)
		malla.scale = Vector3(1.0, 1.0, 1.0) * clampf((1.0 - f) * 8.0, 0.01, 1.0)
		malla.rotation.y = 0.3 * (1.0 - caida)


## Seis cepos aparecen alrededor con una nubecita de tierra cada uno.
static func campo_minado(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	ctx["crear_trampa"] = func(k: int) -> Node3D:
		var ang := TAU * k / 6.0
		var pos: Vector3 = q.global_position + Vector3(cos(ang), 0, sin(ang)) * 2.2
		_tras(ctx, k * 0.06, func() -> void: Kit.nube(_e(ctx), pos + Vector3(0, 0.15, 0), 0.4, POLVO + TIERRA, 0.6, 0.3, 8, 0.25))
		return _cepo()
	ctx["al_activar_trampa"] = func(pos: Vector3, _obj: Node3D, modelo: Node3D) -> void: _cerrar_cepo(ctx, pos, modelo)


# ================================================================== ROTTWEILER

## Dos cortes rojos oscuros en V.
static func doble_hachazo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 1.3, -1.0, 0.2, ROJO_OSC, 0.25, 1.2, 2, 0.15, 1.0)
	_tras(ctx, 0.2, func() -> void: Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 1.3, 1.0, -0.2, ROJO_OSC, 0.25, 1.2, 2, 0.15, -1.0))


## Remolino de hachas con chispas naranjas.
static func torbellino_de_hachas(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	var r0 := m.rotation.y
	var a := Kit.animado(q, q.global_position, 0.75)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: m.rotation.y = r0 + TAU * 3.0 * f
	a.al_final = func(_n: Kit.Animado) -> void: m.rotation.y = r0
	for i in 3:
		_tras(ctx, i * 0.25, func() -> void:
			Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 2.1, 0.0, TAU, [HIERRO[1], ROJO_OSC[1], HIERRO[0]], 0.3, 0.9, 2, 0.15)
			Kit.estallido(_e(ctx), _pecho(q, 0.9), NARANJA + [RAYO[0]], 12, 4.5, 0.3, 0.08, 4.0, 0.2, true))


## Las hachas se ponen rojas brillantes y bajan juntas con destello rojo.
static func ejecutar(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for lado in [-1, 1]:
		var a := Kit.aura(q, [Color(1.0, 0.2, 0.15), Color(1.0, 0.45, 0.3)], 0.3, 0.12, 0.6, 0.02, 0.1)
		a.get_child(0).position = Vector3(lado * 0.55, 1.2, 0.3)
	_tras(ctx, 0.22, func() -> void:
		Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 1.5, -1.6, 0.6, [Color(1.0, 0.25, 0.2), Color(1.0, 0.5, 0.4), BLANCO], 0.3, 0.9, 3, 0.17, PI / 2.0)
		var p: Vector3 = _pecho(ctx["principal"], 0.9) if ctx["principal"] != null and is_instance_valid(ctx["principal"]) else _pecho(q, 0.9) + ctx["dir"] * 1.3
		Kit.destello(_e(ctx), p, Color(1.0, 0.15, 0.1, 0.75), 2.2, 0.3)
		Kit.estallido(_e(ctx), p, ROJOS + [BLANCO], 20, 4.5, 0.4, 0.14))


## Ojos rojos brillantes, vapor rojo saliendo de las orejas y aura roja.
static func rabia(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 8))
	var ojos := Kit.vox([[-2, 0, 0, 1, 1, 1, Color(1.0, 0.1, 0.08)], [1, 0, 0, 1, 1, 1, Color(1.0, 0.1, 0.08)]], 0.09, false)
	var a := Kit.animado(q, q.global_position, dur)
	a.add_child(ojos)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		n.position = Vector3.ZERO
		var d := _frente(q)
		ojos.position = d * 0.48 + Vector3(0, 1.62, 0)
		ojos.rotation.y = atan2(d.x, d.z)
		ojos.scale = Vector3.ONE * (1.0 + 0.25 * sin(f * dur * 10.0))
	for lado in [-1, 1]:
		var v := Kit.aura(q, [Color(0.9, 0.25, 0.2, 1.0), Color(1.0, 0.45, 0.4)], dur, 0.05, 0.4, 0.07, 0.1)
		v.get_child(0).position = Vector3(lado * 0.4, 1.9, 0)
	Kit.aura(q, ROJOS, dur, 0.65, 1.8, 0.06, 0.12)


## Salto con estela roja y cráter de cubitos al caer.
static func salto_furioso(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var t := float(ctx["t_impacto"])
	Kit.estela(q, _e(ctx), ROJOS, t, 0.015, 1.4, 0.16, 0.45)
	_tras(ctx, t, func() -> void:
		var p: Vector3 = q.global_position + _frente(q) * 0.6
		Kit.anillo(_e(ctx), p, 0.4, 1.9, TIERRA, 0.5, 22, 0.25, 2, 0.1, 0.6)
		Kit.estallido(_e(ctx), p + Vector3(0, 0.2, 0), TIERRA + ROJOS, 24, 4.0, 0.5, 0.14, 9.0, 0.8))


## Aura roja que late como corazón y huellas rojas al caminar.
static func frenesi(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 10))
	var aura := Kit.aura(q, ROJOS, dur, 0.7, 1.8, 0.03, 0.13)
	var paso_a := aura.paso
	var ultimo := [q.global_position]
	aura.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		paso_a.call(n, f, dt)
		var latido := fmod(f * dur * 1.4, 1.0)
		n.scale = Vector3.ONE * (1.0 + 0.25 * maxf(0.0, sin(latido * TAU * 2.0)) * float(latido < 0.5))
		if is_instance_valid(q) and (q.global_position - ultimo[0]).length() > 0.6:
			var v: Vector3 = q.global_position - ultimo[0]
			ultimo[0] = q.global_position
			_huella(_e(ctx), q.global_position, Color(0.85, 0.15, 0.12), atan2(v.x, v.z), 1.5)


## Ondas oscuras desde la boca y los enemigos se encogen un poco.
static func grunido(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var oscuro := [Color(0.2, 0.15, 0.25), Color(0.3, 0.22, 0.35)]
	for i in 3:
		_tras(ctx, i * 0.15, func() -> void: Kit.anillo(_e(ctx), q.global_position + _frente(q) * 0.5, 0.3, 4.0, oscuro, 0.6, 26, 0.16, 1, 1.4))
	for o in (ctx["lanzador"] as Lanzador).en_circulo(q.global_position, 4.0, q):
		var vis := _modelo(o)
		var s0 := vis.scale
		var a := Kit.animado(o, o.global_position, 5.0)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			if is_instance_valid(vis):
				vis.scale = s0 * (1.0 - 0.15 * clampf(f * 20.0, 0.0, 1.0) * clampf((1.0 - f) * 10.0, 0.0, 1.0))
		a.al_final = func(_n: Kit.Animado) -> void:
			if is_instance_valid(vis):
				vis.scale = s0


## Gran respiro: aire blanco que entra y destello verde.
static func segundo_aire(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	_implosion(_e(ctx), _pecho(q, 1.3), [BLANCO, Color(0.9, 0.95, 1.0)], 40, 2.2, 0.45)
	_tras(ctx, 0.45, func() -> void:
		Kit.destello(_e(ctx), _pecho(q, 1.0), Color(0.4, 1.0, 0.45, 0.75), 2.4, 0.3)
		Kit.chispas_suben(_e(ctx), q.global_position, VERDE_CLARO, 14, 0.7, 2.2, 1.0))


## Armadura de cubos de hierro aparece sobre el cuerpo y pisadas que hacen temblar.
static func imparable(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 6))
	_cubierta(q, Color(0.55, 0.58, 0.64, 0.75), dur, 1.07)
	_implosion(_e(ctx), _pecho(q, 1.0), HIERRO, 40, 1.8, 0.35)
	var ultimo := [q.global_position]
	var a := Kit.animado(q, q.global_position, dur)
	a.paso = func(_n: Kit.Animado, _f: float, _dt: float) -> void:
		if is_instance_valid(q) and (q.global_position - ultimo[0]).length() > 0.8:
			ultimo[0] = q.global_position
			Kit.anillo(_e(ctx), q.global_position, 0.2, 1.2, POLVO, 0.35, 14, 0.12)


# ================================================================== PASTOR ALEMÁN

## Estela recta azul de la lanza con destello en la punta.
static func estocada(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var desde: Vector3 = _pecho(q, 1.0) + ctx["dir"] * 0.4
	var punta: Vector3 = desde + ctx["dir"] * 3.0
	Kit.rayo(_e(ctx), desde, punta, AZUL, 0.0, 0.3, 0.14, 7.0)
	Kit.destello(_e(ctx), punta, Color(0.6, 0.8, 1.0, 0.85), 0.9, 0.25)
	Kit.estallido(_e(ctx), punta, [BLANCO] + AZUL, 8, 2.5, 0.25, 0.08, 0.0, 0.0)


## Media luna azul en el suelo con polvo.
static func barrido(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 2.3, -PI / 2.0, PI / 2.0, AZUL, 0.35, 0.3, 3, 0.17)
	Kit.nube(_e(ctx), q.global_position + ctx["dir"] * 1.4, 1.4, POLVO, 0.7, 0.4, 14, 0.3)


## La lanza brilla blanca, vuela en línea y vuelve girando a la mano.
static func lanza_del_guardian(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo := float(ctx["mec"].get("alcance", 10))
	var lanza := Kit.vox([[0, 0, -6, 1, 1, 14, MADERA[0]], [-1, 0, 8, 3, 1, 1, ORO[0]], [0, 0, 9, 1, 1, 3, BLANCO]], 0.1)
	var brillo := Kit.aura(q, [BLANCO], 0.25, 0.4, 1.4, 0.02, 0.1)
	brillo.name = "Brillo"
	var desde: Vector3 = _pecho(q, 1.1)
	var hasta: Vector3 = desde + ctx["dir"] * largo
	var vuelta := func() -> void:
		var l2 := Kit.vox([[0, 0, -6, 1, 1, 14, MADERA[0]], [-1, 0, 8, 3, 1, 1, ORO[0]], [0, 0, 9, 1, 1, 3, BLANCO]], 0.1)
		var destino: Vector3 = _pecho(q, 1.1) if is_instance_valid(q) else desde
		Kit.proyectil(_e(ctx), l2, hasta, destino, 18.0, [BLANCO], Callable(), 0.0, Vector3(0, 16, 0))
	_tras(ctx, 0.2, func() -> void: Kit.proyectil(_e(ctx), lanza, desde, hasta, 24.0, [BLANCO, Color(0.9, 0.95, 1.0)], vuelta))


## Escudo azul translúcido une al pastor con el aliado con una línea de luz.
static func cubrir_aliado(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var obj: Node3D = ctx.get("aliado", null)
	if obj == null or obj == q:
		Kit.estallido(_e(ctx), _pecho(q, 1.0), AZUL, 10, 2.0, 0.3, 0.1)
		return
	var dur := float(ctx["mec"].get("duracion", 5))
	var a := Kit.animado(_e(ctx), Vector3.ZERO, dur)
	var cubos := []
	for i in 16:
		var c := Kit.cubo(Color(0.55, 0.75, 1.0, 0.9), 0.08)
		a.add_child(c)
		cubos.append(c)
	var escudo := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.1
	sm.height = 2.2
	escudo.mesh = sm
	escudo.material_override = Kit.mat(Color(0.35, 0.55, 1.0, 0.25))
	a.add_child(escudo)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		if not is_instance_valid(q) or not is_instance_valid(obj):
			return
		var p0 := _pecho(q, 1.1)
		var p1 := _pecho(obj, 1.1)
		for i in cubos.size():
			(cubos[i] as Node3D).global_position = p0.lerp(p1, float(i) / (cubos.size() - 1)) + Vector3(0, 0.05 * sin(f * 40.0 + i), 0)
		escudo.global_position = _pecho(obj, 1.0)


## Pared de escudos azules translúcidos al frente; las flechas rebotan.
static func muro_de_escudos(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 4))
	var cajas := []
	for i in 5:
		cajas.append([i * 5 - 12, 0, 0, 4, 6, 1, Color(0.35, 0.55, 1.0, 0.5)])
		cajas.append([i * 5 - 11, 2, -1, 2, 2, 1, Color(0.75, 0.85, 1.0, 0.7)])
	var muro := Kit.vox(cajas, 0.11, false)
	(muro.get_child(0) as MultiMeshInstance3D).material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var a := Kit.animado(q, q.global_position, dur)
	a.add_child(muro)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		var d := _frente(q)
		n.position = d * 1.0 + Vector3(0, 0.3, 0)
		n.rotation.y = atan2(d.x, d.z)
		n.scale = Vector3.ONE * clampf(f * dur * 6.0, 0.01, 1.0) * clampf((1.0 - f) * dur * 5.0, 0.01, 1.0)


## Bandera roja con huella de perro que se clava con un destello y ondea.
static func bandera_del_bando(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var dur := float(ctx["mec"].get("duracion", 10))
	var bandera := Kit.vox([[0, 0, 0, 1, 30, 1, MADERA[0]], [0, 30, 0, 1, 1, 1, ORO[0]]], 0.09)
	var tela := Kit.vox([[0, 0, 0, 12, 8, 1, Color(0.85, 0.18, 0.16)], [4, 2, -1, 1, 1, 1, Color(0.98, 0.92, 0.8)],
			[6, 2, -1, 1, 1, 1, Color(0.98, 0.92, 0.8)], [3, 4, -1, 1, 1, 1, Color(0.98, 0.92, 0.8)], [7, 4, -1, 1, 1, 1, Color(0.98, 0.92, 0.8)],
			[4, 5, -1, 3, 2, 1, Color(0.98, 0.92, 0.8)]], 0.09)
	tela.position = Vector3(0.09, 1.95, 0)
	bandera.add_child(tela)
	var a := Kit.animado(_e(ctx), p, dur)
	a.add_child(bandera)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		var t := f * dur
		bandera.position.y = 4.0 * maxf(0.0, 1.0 - t * 5.0)
		tela.rotation.y = 0.35 * sin(t * 4.0)
		tela.scale.x = 1.0 + 0.06 * sin(t * 7.0)
	_tras(ctx, 0.2, func() -> void:
		Kit.destello(_e(ctx), p + Vector3(0, 0.4, 0), Color(1.0, 0.85, 0.4, 0.8), 1.8, 0.3)
		Kit.anillo(_e(ctx), p, 0.3, 4.0, ORO + ROJOS, 0.6, 32, 0.16)
		Kit.marca_suelo(_e(ctx), p, 4.0, Color(1.0, 0.8, 0.3, 0.15), dur - 0.2, "circulo", true, 0.2))


## Silbato con notas musicales azules y estrellitas sobre el enemigo.
static func silbato(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var silb := Kit.vox([[0, 0, 0, 2, 2, 4, PLATA[0]], [0, 2, 1, 2, 1, 1, PLATA[2]], [-1, 0, -2, 1, 1, 2, Color(0.8, 0.2, 0.2)]], 0.07)
	Kit.sobre_cabeza(q, silb, 0.6, 1.6, 0.0)
	var obj: Node3D = ctx["principal"]
	var hasta: Vector3 = _pecho(obj, 1.6) if obj != null and is_instance_valid(obj) else _pecho(q, 1.5) + ctx["dir"] * 3.0
	for i in 4:
		_tras(ctx, i * 0.08, func() -> void:
			var nota := _g(G_NOTA, {"X": AZUL[i % 3]}, 0.07, 1)
			var c := Kit.Cartel.new()
			c.add_child(nota)
			Kit.proyectil(_e(ctx), c, _pecho(q, 1.5), hasta + Vector3(0, randf_range(-0.3, 0.3), 0), 9.0, [], Callable(), 0.5))
	if ctx["solo_visual"] and obj != null:
		Kit.sobre_cabeza(obj, _g(G_ESTRELLA, {"X": RAYO[0]}, 0.06, 1), 1.5, _alto(obj) + 0.4)


## Luces azul y roja intermitentes y líneas de velocidad.
static func persecucion(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var luces := Node3D.new()
	var azul := Kit.cubo(Color(0.25, 0.45, 1.0), 0.22)
	var roja := Kit.cubo(Color(1.0, 0.2, 0.15), 0.22)
	azul.position.x = -0.15
	roja.position.x = 0.15
	luces.add_child(azul)
	luces.add_child(roja)
	var s := Kit.sobre_cabeza(q, luces, 1.6, 2.4, 0.0)
	var paso_s := s.paso
	s.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		paso_s.call(n, f, dt)
		var on := fmod(f * 12.0, 1.0) < 0.5
		azul.visible = on
		roja.visible = not on
	var p := Kit.particulas(_e(ctx), Vector3.ZERO)
	p.girar = false
	p.mantener = true
	var a := Kit.animado(_e(ctx), Vector3.ZERO, 0.5)
	a.paso = func(_n: Kit.Animado, _f: float, _dt: float) -> void:
		if is_instance_valid(q):
			var lado := Vector3(ctx["dir"].z, 0, -ctx["dir"].x) * randf_range(-0.6, 0.6)
			p.agregar(q.global_position + lado + Vector3(0, randf_range(0.3, 1.8), 0) - p.global_position, -ctx["dir"] * 6.0,
					Color(1, 1, 1, 0.9), 0.08, 0.2)
	a.al_final = func(_n: Kit.Animado) -> void: p.mantener = false


## Esposas de luz azul alrededor del enemigo y un círculo azul en el suelo.
static func orden_de_arresto(ctx: Dictionary) -> void:
	var obj: Node3D = ctx["principal"]
	if obj == null:
		return
	var dur := float(ctx["mec"]["estado"]["s"])
	Kit.marca_suelo(_e(ctx), obj.global_position, 1.3, Color(0.3, 0.5, 1.0, 0.45), dur, "circulo", true, 1.0)
	var a := Kit.animado(obj, obj.global_position, dur)
	var aros := []
	for k in 2:
		var aro := Node3D.new()
		for i in 14:
			var c := Kit.cubo(Color(0.45, 0.7, 1.0), 0.1)
			var ang := TAU * i / 14.0
			c.position = Vector3(cos(ang) * 0.7, 0, sin(ang) * 0.7)
			aro.add_child(c)
		a.add_child(aro)
		aros.append(aro)
	var cadena := Kit.cubo(Color(0.6, 0.8, 1.0), 0.1)
	a.add_child(cadena)
	a.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		n.position = Vector3.ZERO
		for k in aros.size():
			(aros[k] as Node3D).position = Vector3(0, _alto(obj) * (0.4 + 0.25 * k), 0)
			(aros[k] as Node3D).rotation.y += dt * (2.0 if k == 0 else -2.0)
		cadena.position = Vector3(0, _alto(obj) * 0.52, 0.7)
		n.scale = Vector3.ONE * clampf(f * dur * 6.0, 0.01, 1.0)


# ================================================================== HUSKY SIBERIANO

## Golpe con chispas de hielo y trocitos de escarcha que saltan.
static func piolet(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 1.3, -1.2, 0.6, [HIELO[1], BLANCO], 0.22, 1.0, 2, 0.13, PI / 2.5)
	var p: Vector3 = _pecho(ctx["principal"], 1.0) if ctx["principal"] != null and is_instance_valid(ctx["principal"]) else _pecho(q, 1.0) + ctx["dir"] * 1.3
	_tras(ctx, 0.1, func() -> void: Kit.estallido(_e(ctx), p, HIELO + [BLANCO], 20, 4.0, 0.45, 0.1, 9.0, 0.7))


## Arco de salto con estela blanca y nieve que cae al aterrizar.
static func escalada(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var t := float(ctx["mec"].get("duracion", 0.6))
	Kit.estela(q, _e(ctx), [BLANCO, Color(0.92, 0.96, 1.0)], t, 0.015, 1.4, 0.13, 0.5)
	_tras(ctx, t, func() -> void:
		var copo := func() -> Node3D: return Kit.cubo(Kit.al_azar([BLANCO, HIELO[1]]), 0.09)
		Kit.lluvia(_e(ctx), q.global_position, 1.4, 0.8, 0.02, copo, 2.5, 4.0)
		Kit.estallido(_e(ctx), q.global_position + Vector3(0, 0.1, 0), [BLANCO] + HIELO, 18, 3.0, 0.4, 0.12, 6.0, 0.6, true))


## Grieta celeste que avanza en el suelo y suelta pinchos de hielo.
static func grieta_de_hielo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo := float(ctx["mec"].get("alcance", 8))
	var dir: Vector3 = ctx["dir"]
	var lado := Vector3(dir.z, 0, -dir.x)
	var t := float(ctx["t_impacto"])
	var n := int(largo / 0.3)
	for i in n:
		var pos: Vector3 = q.global_position + dir * (0.6 + i * 0.3) + lado * 0.18 * sin(i * 1.7)
		_tras(ctx, t * float(i) / n, func() -> void:
			Kit.marca_suelo(_e(ctx), pos, 0.14, Color(0.45, 0.85, 1.0, 0.95), 2.2, "cuadro", false)
			if i % 3 == 0:
				var pincho := Kit.vox([[0, 0, 0, 2, 6, 2, HIELO[0]], [0, 6, 0, 1, 3, 1, HIELO[1]], [1, 3, 1, 1, 2, 1, BLANCO]], 0.1)
				pincho.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
				var a := Kit.animado(_e(ctx), pos, 1.6)
				a.add_child(pincho)
				a.paso = func(_n2: Kit.Animado, f: float, _dt: float) -> void:
					pincho.scale = Vector3(1, clampf(f * 12.0, 0.01, 1.0) * clampf((1.0 - f) * 4.0, 0.01, 1.0), 1))


## Cono de vapor celeste con copos cuadrados.
static func aliento_helado(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var boca: Vector3 = _pecho(q, 1.45) + ctx["dir"] * 0.5
	_cono_particulas(_e(ctx), boca, ctx["dir"], 70.0, [Color(0.7, 0.9, 1.0, 1.0), Color(0.85, 0.95, 1.0)], 70, 7.0, 0.55, 0.2)
	for i in 6:
		var d: Vector3 = (ctx["dir"] as Vector3).rotated(Vector3.UP, deg_to_rad(randf_range(-30, 30)))
		var c := _g(G_COPO, {"X": BLANCO}, 0.07, 1)
		Kit.proyectil(_e(ctx), c, boca, boca + d * 3.5 - Vector3(0, 0.7, 0), 8.0, [], Callable(), 0.0, Vector3(0, 6, 3))


## Bola blanca que crece al rodar y estalla en nieve.
static func bola_de_nieve(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var bola := Kit.vox([[-2, -2, -1, 4, 4, 2, BLANCO], [-1, -2, -2, 2, 4, 4, BLANCO], [-2, -1, -2, 4, 2, 4, Color(0.93, 0.97, 1.0)]], 0.12)
	var raiz := Node3D.new()
	raiz.add_child(bola)
	var desde: Vector3 = q.global_position + ctx["dir"] * 0.8 + Vector3(0, 0.3, 0)
	var hasta: Vector3 = ctx["punto"] + Vector3(0, 0.3, 0)
	var dur := desde.distance_to(hasta) / Lanzador.VEL_PROYECTIL
	var crece := Kit.animado(raiz, Vector3.ZERO, maxf(0.05, dur))
	crece.paso = func(_n: Kit.Animado, f: float, dt: float) -> void:
		bola.scale = Vector3.ONE * lerpf(0.6, 1.6, f)
		bola.position.y = 0.2 * f
		bola.rotation.x += dt * 12.0
	var estalla := func() -> void: Kit.estallido(_e(ctx), hasta + Vector3(0, 0.3, 0), [BLANCO] + HIELO, 40, 4.5, 0.6, 0.14, 9.0, 0.8)
	Kit.proyectil(_e(ctx), raiz, desde, hasta, Lanzador.VEL_PROYECTIL, [BLANCO], estalla)


## Copos que giran en círculo alrededor del husky y el suelo se vuelve blanco.
static func tormenta_del_norte(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 6))
	var copos := []
	for i in 24:
		copos.append(_g(G_COPO, {"X": BLANCO if i % 3 else HIELO[1]}, 0.08, 1) if i % 2 else Kit.cubo(BLANCO, 0.12))
	_orbita(q, _e(ctx), copos, dur, 2.8, 0.6, 0.6, 1.2)
	var marca := Kit.marca_suelo(q, q.global_position, 3.5, Color(0.96, 0.98, 1.0, 0.7), dur, "circulo", false)
	var paso_m := marca.paso
	marca.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		paso_m.call(n, f, dt)
		n.position = Vector3.ZERO


## Líneas de velocidad y huellas en la nieve detrás.
static func carrera(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 4))
	var p := Kit.particulas(_e(ctx), Vector3.ZERO)
	p.girar = false
	p.mantener = true
	var ultimo := [q.global_position]
	var a := Kit.animado(_e(ctx), Vector3.ZERO, dur)
	a.paso = func(_n: Kit.Animado, _f: float, _dt: float) -> void:
		if not is_instance_valid(q):
			return
		var d := _frente(q)
		var lado := Vector3(d.z, 0, -d.x)
		p.agregar(q.global_position + lado * randf_range(-0.6, 0.6) + Vector3(0, randf_range(0.3, 1.8), 0) - p.global_position,
				-d * 7.0, Color(1, 1, 1, 0.9), 0.07, 0.15)
		if (q.global_position - ultimo[0]).length() > 0.55:
			var v: Vector3 = q.global_position - ultimo[0]
			ultimo[0] = q.global_position
			_huella(_e(ctx), q.global_position, Color(0.85, 0.9, 0.98), atan2(v.x, v.z), 2.0)
	a.al_final = func(_n: Kit.Animado) -> void: p.mantener = false
	Kit.anillo(_e(ctx), q.global_position, 0.2, 1.2, [BLANCO], 0.3, 14, 0.1)


## Luna fantasma celeste sobre la cabeza y ondas al aullar.
static func aullido_de_manada(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.sobre_cabeza(q, _g(G_LUNA, {"X": Color(0.7, 0.9, 1.0)}, 0.13, 2), 1.6, 3.0, 0.4)
	for i in 3:
		_tras(ctx, i * 0.2, func() -> void: Kit.anillo(_e(ctx), q.global_position, 0.5, 5.0, CELESTE, 0.7, 30, 0.15, 1, 2.2))


## Trineo de madera de vóxeles que aparece detrás y deja dos surcos en el suelo.
static func trineo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur := float(ctx["mec"].get("duracion", 5))
	var trineo_m := Kit.vox([[-4, 1, -6, 8, 1, 10, MADERA[0]], [-4, 2, -6, 1, 3, 10, MADERA[1]], [3, 2, -6, 1, 3, 10, MADERA[1]],
			[-4, 0, -7, 1, 1, 13, HIERRO[1]], [3, 0, -7, 1, 1, 13, HIERRO[1]], [-4, 1, 4, 8, 3, 1, MADERA[2]]], 0.1)
	var a := Kit.animado(q, q.global_position, dur)
	a.add_child(trineo_m)
	var ultimo := [q.global_position]
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		var d := _frente(q)
		n.position = Vector3.ZERO
		trineo_m.position = -d * 1.1
		trineo_m.rotation.y = atan2(d.x, d.z)
		trineo_m.scale = Vector3.ONE * clampf(f * dur * 6.0, 0.01, 1.0) * clampf((1.0 - f) * dur * 6.0, 0.01, 1.0)
		if is_instance_valid(q) and (q.global_position - ultimo[0]).length() > 0.25:
			ultimo[0] = q.global_position
			var lado := Vector3(d.z, 0, -d.x)
			for s in [-1, 1]:
				Kit.marca_suelo(_e(ctx), q.global_position - d * 1.1 + lado * s * 0.38, 0.08, Color(0.3, 0.25, 0.2, 0.85), 2.5, "cuadro", false)
	Kit.estallido(_e(ctx), q.global_position - _frente(q) * 1.1 + Vector3(0, 0.4, 0), MADERA + [BLANCO], 14, 2.5, 0.4, 0.12)
