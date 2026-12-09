extends RefCounted
class_name Recetas
## Cómo se ve cada habilidad activa, compuesta con el Kit (juego3d/habilidades/kit.gd), siguiendo su campo
## "efecto" de juego/datos/habilidades.json. Una función por habilidad (nombre = parte del id tras "__").
## Recibe ctx (Lanzador.ejecutar): quien, desde, dir, punto, principal, aliado, destino, t_impacto, mec, escena,
## solo_visual. Puede dejar en ctx funciones que el motor llama en el momento justo:
##   al_golpe(obj)  al_saltar(desde, obj, n)  al_chocar(obj)  crear_invocacion(i) -> Node3D
##   golpe_invocacion(nodo, obj)  modelo_trampa / crear_trampa(k)  al_activar_trampa(pos, obj, modelo)
## Las recetas de los perros están en recetas_perros.gd.

const Razas := preload("res://juego3d/jugador/razas.gd")
static var _yo: Recetas = null

# colores por elemento (planos, como los personajes)
const BLANCO := Color(1, 1, 1)
const PLATA := [Color(0.86, 0.88, 0.93), Color(1, 1, 1), Color(0.7, 0.73, 0.8)]
const ORO := [Color(1.0, 0.82, 0.3), Color(1.0, 0.92, 0.55), Color(0.93, 0.7, 0.2)]
const FUEGO := [Color(1.0, 0.55, 0.12), Color(1.0, 0.82, 0.22), Color(0.95, 0.3, 0.1)]
const ROJOS := [Color(0.92, 0.2, 0.15), Color(0.75, 0.12, 0.1), Color(1.0, 0.4, 0.2)]
const HIELO := [Color(0.62, 0.88, 1.0), Color(0.85, 0.96, 1.0), Color(0.45, 0.75, 0.95)]
const RAYO := [Color(1.0, 0.95, 0.3), Color(1.0, 1.0, 0.7), Color(1.0, 0.85, 0.2)]
const AZUL_CHISPA := [Color(0.4, 0.65, 1.0), Color(0.7, 0.85, 1.0)]
const VIOLETA := [Color(0.6, 0.3, 0.85), Color(0.78, 0.5, 1.0), Color(0.45, 0.2, 0.7)]
const VIOLETA_OSC := [Color(0.38, 0.15, 0.55), Color(0.5, 0.22, 0.7), Color(0.28, 0.1, 0.42)]
const VERDE := [Color(0.35, 0.72, 0.3), Color(0.5, 0.85, 0.38), Color(0.25, 0.55, 0.22)]
const VERDE_CLARO := [Color(0.62, 0.95, 0.55), Color(0.78, 1.0, 0.68)]
const POLVO := [Color(0.78, 0.68, 0.52), Color(0.66, 0.56, 0.42), Color(0.86, 0.78, 0.64)]
const TIERRA := [Color(0.55, 0.38, 0.22), Color(0.42, 0.28, 0.16), Color(0.62, 0.46, 0.28)]
const GRISES := [Color(0.55, 0.55, 0.58), Color(0.7, 0.7, 0.72), Color(0.42, 0.42, 0.46)]
const HUMO := [Color(0.42, 0.4, 0.42), Color(0.55, 0.53, 0.55), Color(0.32, 0.3, 0.33)]
const NARANJA := [Color(1.0, 0.6, 0.2), Color(1.0, 0.72, 0.3), Color(0.95, 0.48, 0.12)]
const CELESTE := [Color(0.55, 0.85, 1.0), Color(0.75, 0.93, 1.0)]
const AZUL := [Color(0.3, 0.5, 1.0), Color(0.5, 0.7, 1.0), Color(0.22, 0.38, 0.9)]
const BEIGE := [Color(0.92, 0.84, 0.66), Color(0.85, 0.75, 0.55), Color(0.97, 0.9, 0.75)]

# glifos de pixel art (X = color principal, o = secundario, w = blanco, k = negro)
const G_CRUZ := [".X.", "XXX", ".X."]
const G_ESTRELLA := ["..X..", ".XXX.", "XXXXX", ".XXX.", "X...X"]
const G_CORAZON := [".X.X.", "XXXXX", "XXXXX", ".XXX.", "..X.."]
const G_MONEDA := [".XX.", "XooX", "XooX", ".XX."]
const G_EXCLAMA := ["X", "X", "X", ".", "X"]
const G_PREGUNTA := ["XXX", "..X", ".XX", ".X.", "...", ".X."]
const G_HOJA := [".XX", "XXX", "XX."]
const G_PLUMA := ["..X", ".XX", ".X.", "X.."]
const G_COPO := ["X.X", ".X.", "X.X"]
const G_CORONA := ["X.X.X", "XXXXX", "XoXoX", "XXXXX"]
const G_OJO := ["..XXXXX..", ".XwwwwwX.", "XwwoookwX", "XwwokkowX", "XwwoookwX", ".XwwwwwX.", "..XXXXX.."]
const G_PALMA := [".X.X.X.", ".X.X.X.", "XXXXXX.", "XXXXXXX", "XXXXXX.", ".XXXX..", ".XXXX.."]
const G_PUNO := [".XXXX", "XXXXX", "XXXXX", "XXXX.", ".XX.."]
const G_LEON := ["..ooooooo..", ".ooXXXXXoo.", "ooXXXXXXXoo", "oXkXXXXXkXo", "oXXXXXXXXXo", "oXXXwwwXXXo",
		"ooXXwkwXXoo", ".ooXwwwXoo.", "..oo.w.oo..", "...ooooo..."]
const G_TREBOL := [".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "XXXXXXX", "XXX.XXX", ".X.o.X.", "...o...", "..o...."]
const G_PEZ := ["..XXX..X", ".XXXXXXX", "XkXXXXX.", ".XXXXXXX", "..XXX..X"]
const G_POW := ["XXX..XX..X...X", "X..X.X..X.X...X", "XXX.X..X.X.X.X", "X...X..X.X.X.X", "X....XX...X.X."]
const G_NOTA := ["..XX", "..X.", "..X.", "XXX.", "XX.."]
const G_ALA := ["....XX", "...XXX", "..XXXX", ".XXXXX", "XXXXX.", "XXXX..", "XX...."]
const G_GATO_SUERTE := ["X.....X.", "XX...XX.", "XXXXXXX.", "XkXXXkX.", "XXXoXXX.", "XXXXXXX.", ".XXXXX..",
		"XXoXXXX.", "XXXXXXX.", ".XX.XX.."]
const G_GATO_SUERTE_2 := ["X.....X.X", "XX...XXXX", "XXXXXXX.X", "XkXXXkX..", "XXXoXXX..", "XXXXXXX..",
		".XXXXX...", "XXoXXXX..", "XXXXXXX..", ".XX.XX..."]


# ------------------------------------------------------------------ entrada

static func dibujar(id: String, ctx: Dictionary) -> void:
	var nombre := id.get_slice("__", 1)
	if _yo == null:
		_yo = Recetas.new()
	var perros = RecetasPerros.new()
	if _yo.has_method(nombre):
		_yo.call(nombre, ctx)
	elif perros.has_method(nombre):
		perros.call(nombre, ctx)
	else:
		Kit.estallido(_e(ctx), _pecho(ctx["quien"]), PLATA, 12, 3.0, 0.4)


# ------------------------------------------------------------------ ayudas

static func _e(ctx: Dictionary) -> Node:
	return ctx["escena"]


static func _pecho(n: Node3D, alto := 1.1) -> Vector3:
	# justo después del lanzamiento con arma, lo que sale "del pecho" sale de la punta del arma (golpe_arma.gd)
	if alto >= 0.9 and n.has_meta("origen_arma") and float(n.get_meta("origen_arma_hasta", 0.0)) > Time.get_ticks_msec() / 1000.0:
		return n.get_meta("origen_arma")
	return n.global_position + Vector3(0, alto, 0)


static func _modelo(n: Node3D) -> Node3D:
	for p in ["modelo", "_modelo"]:
		var m = n.get(p)
		if m is Node3D:
			return m
	return n


static func _tras(ctx: Dictionary, t: float, f: Callable) -> void:
	if t <= 0.0:
		f.call()
	else:
		(ctx["escena"] as Node).get_tree().create_timer(t).timeout.connect(f)


static func _alto(n: Node3D) -> float:
	var d = n.get("datos")
	if d is Dictionary and d.has("alto"):
		return float(d["alto"])
	return 1.9


static func _g(patron: Array, colores: Dictionary, tam := 0.1, grosor := 2) -> Node3D:
	return Kit.glifo(patron, colores, tam, grosor)


static func _flecha(colores := [Color(0.55, 0.38, 0.22)], punta := Color(0.85, 0.88, 0.95), plumas := Color(0.95, 0.95, 0.95)) -> Node3D:
	var c: Color = colores[0]
	return Kit.vox([[0, 0, 0, 1, 1, 9, c], [0, 0, 9, 1, 1, 2, punta], [-1, 0, 0, 3, 1, 2, plumas]], 0.09)


static func _orbita(nodo: Node3D, escena: Node, cosas: Array, dur: float, radio: float, alto: float, vueltas := 1.0,
		sube := 0.0) -> Kit.Animado:
	var a := Kit.animado(nodo, nodo.global_position, dur)
	for c in cosas:
		a.add_child(c)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		n.position = Vector3.ZERO
		for i in cosas.size():
			var ang := TAU * (f * vueltas * dur + float(i) / cosas.size())
			(cosas[i] as Node3D).position = Vector3(cos(ang) * radio, alto + sube * f + 0.15 * sin(ang * 2.0 + i), sin(ang) * radio)
			(cosas[i] as Node3D).rotation.y = -ang
	return a


## Cubos que llegan desde todos lados al centro (rearmarse).
static func _implosion(escena: Node, centro: Vector3, colores: Array, n := 30, radio := 1.4, dur := 0.35) -> void:
	var a := Kit.animado(escena, centro, dur)
	var cubos := []
	for i in n:
		var c := Kit.cubo(Kit.al_azar(colores), 0.14)
		var desde := Vector3(randf_range(-1, 1), randf_range(-0.6, 1.2), randf_range(-1, 1)).normalized() * radio
		a.add_child(c)
		cubos.append([c, desde])
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		for it in cubos:
			(it[0] as Node3D).position = (it[1] as Vector3) * (1.0 - ease(f, 0.4))


## Anillo vertical (perpendicular a dir): túneles de luz, anillos de viento.
static func _anillo_vertical(escena: Node, centro: Vector3, dir: Vector3, radio: float, colores: Array, dur := 0.5,
		crece := 1.6) -> void:
	var a := Kit.animado(escena, centro, dur)
	a.rotation.y = atan2(dir.x, dir.z)
	var cubos := []
	for i in 16:
		var c := Kit.cubo(Kit.al_azar(colores), 0.13)
		a.add_child(c)
		cubos.append([c, TAU * i / 16.0])
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		var r := radio * lerpf(1.0, crece, f)
		for it in cubos:
			(it[0] as Node3D).position = Vector3(cos(it[1]) * r, sin(it[1]) * r, 0)
			(it[0] as Node3D).scale = Vector3.ONE * 0.13 * (1.0 - f)


## Cúpula de cubos translúcidos (fortaleza, santuario).
static func _cupula(nodo_o_pos, escena: Node, radio: float, color: Color, borde: Color, dur: float, n := 60) -> Kit.Animado:
	var pos: Vector3 = nodo_o_pos.global_position if nodo_o_pos is Node3D else nodo_o_pos
	var a := Kit.animado(nodo_o_pos if nodo_o_pos is Node3D else escena, pos, dur)
	var cubos := []
	for i in n:
		var ang := randf() * TAU
		var el := acos(randf())
		var p := Vector3(cos(ang) * sin(el), cos(el), sin(ang) * sin(el)) * radio
		var c := Kit.cubo(color if i % 4 else borde, 0.45 if i % 4 else 0.2)
		c.position = p
		c.rotation = Vector3(randf(), randf(), randf())
		a.add_child(c)
		cubos.append(c)
	a.paso = func(n2: Kit.Animado, f: float, dt: float) -> void:
		if nodo_o_pos is Node3D:
			n2.position = Vector3.ZERO
		var s := clampf(f * 10.0, 0.0, 1.0) * clampf((1.0 - f) * 8.0, 0.0, 1.0)
		n2.scale = Vector3.ONE * maxf(0.01, s)
		n2.rotation.y += dt * 0.3
	return a


## Pasiva que actúa: su icono hexagonal (arte/hud/pasiva_<icono>.png) brilla un instante sobre la cabeza.
static func brillo_pasiva(q: Node3D, icono: String) -> void:
	var ruta := "res://arte/hud/pasiva_%s.png" % icono
	if not ResourceLoader.exists(ruta):
		return
	var sp := Sprite3D.new()
	sp.texture = load(ruta)
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.pixel_size = 0.006
	sp.shaded = false
	var a := Kit.animado(q, q.global_position, 0.9)
	a.add_child(sp)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		n.position = Vector3(0.9, 2.5 + 0.3 * f, 0)
		var s := clampf(f * 8.0, 0.0, 1.0)
		sp.scale = Vector3.ONE * (0.6 + 0.5 * s + 0.15 * sin(f * 25.0))
		sp.modulate = Color(1.3, 1.3, 1.1, clampf((1.0 - f) * 3.0, 0.0, 1.0))


# ================================================================== MAINE COON

## Media luna plateada que da una vuelta completa alrededor del gato, con chispitas blancas.
static func tajo_giratorio(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 2.0, 0.0, TAU, PLATA, 0.45, 0.9, 3, 0.17)
	var m := _modelo(q)
	var r0 := m.rotation.y
	var a := Kit.animado(q, q.global_position, 0.35)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: m.rotation.y = r0 + TAU * f
	for i in 8:
		var ang := TAU * i / 8.0
		_tras(ctx, 0.05 * i, func() -> void:
			Kit.estallido(_e(ctx), q.global_position + Vector3(cos(ang) * 2.0, 0.9, sin(ang) * 2.0), [BLANCO], 4, 1.5, 0.35, 0.09, 2.0))


## Estela de cubitos de polvo detrás y un destello dorado al chocar.
static func embestida(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.estela(q, _e(ctx), POLVO, 0.4, 0.02, 0.35, 0.16, 0.6)
	ctx["al_chocar"] = func(obj) -> void:
		var p: Vector3 = _pecho(obj) if obj else _pecho(q) + ctx["dir"] * 0.8
		Kit.destello(_e(ctx), p, Color(1.0, 0.85, 0.3, 0.8), 1.6, 0.3)
		Kit.estallido(_e(ctx), p, ORO, 18, 4.5, 0.45)
	if ctx["solo_visual"]:
		_tras(ctx, 0.35, func() -> void: (ctx["al_chocar"] as Callable).call(ctx["principal"]))


## La espada brilla dorada, deja un abanico de luz gigante y una corona de cubitos dorados sobre la cabeza.
static func corte_del_rey(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.aura(q, ORO, 0.45, 0.5, 1.6, 0.02, 0.13)
	_tras(ctx, 0.2, func() -> void:
		for k in 4:
			Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 1.3 + k * 0.9, -0.95, 0.95,
					[ORO[0], ORO[1], BLANCO] if k < 3 else [BLANCO], 0.55, 0.6 + k * 0.08, 2, 0.2)
		Kit.estallido(_e(ctx), q.global_position + ctx["dir"] * 3.0 + Vector3(0, 0.8, 0), ORO, 22, 3.0, 0.6))
	Kit.sobre_cabeza(q, _g(G_CORONA, {"X": ORO[0], "o": Color(0.95, 0.25, 0.25)}, 0.11, 2), 1.4, 2.5, 0.2)


## Onda roja que sale del pecho en anillo y un signo de exclamación rojo sobre cada enemigo.
static func grito_de_guerra(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.anillo(_e(ctx), q.global_position, 0.4, 5.0, ROJOS, 0.55, 36, 0.2, 1, 1.2)
	Kit.anillo(_e(ctx), q.global_position, 0.2, 3.5, ROJOS, 0.45, 26, 0.15, 1, 1.0)
	for o in (ctx["lanzador"] as Lanzador).en_circulo(q.global_position, 5.0, q):
		Kit.sobre_cabeza(o, _g(G_EXCLAMA, {"X": Color(0.95, 0.15, 0.12)}, 0.14, 2), 4.0, _alto(o) + 0.7, 0.1, 0.15)


## Escudo cuadrado de placas grises translúcidas frente al gato; chispas al recibir golpes.
static func muro_de_acero(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var placas := []
	for x in 3:
		for y in 4:
			placas.append([x * 4 - 6, y * 4, 0, 4, 4, 1, Color(0.62, 0.65, 0.72, 0.55) if (x + y) % 2 else Color(0.72, 0.75, 0.82, 0.55)])
	var muro := Kit.vox(placas, 0.1, false)
	(muro.get_child(0) as MultiMeshInstance3D).material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var a := Kit.animado(q, q.global_position, 3.0)
	a.add_child(muro)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		var d := Vector3(sin(_modelo(q).rotation.y), 0, cos(_modelo(q).rotation.y))
		n.global_position = q.global_position + d * 0.9 + Vector3(0, 0.25, 0)
		n.rotation.y = _modelo(q).rotation.y
		n.scale = Vector3.ONE * clampf(f * 12.0, 0.01, 1.0) * clampf((1.0 - f) * 10.0, 0.01, 1.0)
	Kit.estallido(_e(ctx), _pecho(q) + ctx["dir"] * 0.9, GRISES, 10, 2.5, 0.3)


## Cúpula de bloques de piedra transparentes y cubitos verdes que suben mientras cura.
static func fortaleza(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	_cupula(q, _e(ctx), 1.7, Color(0.6, 0.6, 0.62, 0.35), Color(0.75, 0.75, 0.78, 0.6), 6.0, 70)
	Kit.aura(q, VERDE_CLARO + [Color(0.4, 0.9, 0.4)], 6.0, 0.7, 2.0, 0.05, 0.12)


## Cabeza de león hecha de cubitos naranjas que ruge y se desarma; aura naranja que titila.
static func rugido(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var leon := _g(G_LEON, {"X": Color(1.0, 0.62, 0.2), "o": Color(0.85, 0.42, 0.12), "k": Color(0.15, 0.08, 0.05), "w": Color(1, 0.95, 0.85)}, 0.14, 2)
	var pos: Vector3 = q.global_position + ctx["dir"] * 0.6 + Vector3(0, 3.2, 0)
	var a := Kit.animado(_e(ctx), pos, 0.9)
	var c := Kit.Cartel.new()
	c.add_child(leon)
	a.add_child(c)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		c.scale = Vector3.ONE * (0.4 + 0.8 * ease(minf(f * 2.0, 1.0), 0.3) + 0.08 * sin(f * 40.0))
	a.al_final = func(_n: Kit.Animado) -> void:
		Kit.estallido(_e(ctx), pos, NARANJA, 50, 3.5, 0.8, 0.15, 6.0, 0.2)
	Kit.anillo(_e(ctx), q.global_position, 0.5, 2.5, NARANJA, 0.4, 20, 0.15, 1, 2.6)
	var aura := Kit.aura(q, NARANJA, 6.0, 0.6, 1.8, 0.05, 0.12)
	var paso_aura := aura.paso
	aura.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		paso_aura.call(n, f, dt)
		n.visible = fmod(f * 6.0 * 8.0, 2.0) < 1.4


## Sombra que crece en el suelo y al caer un anillo de bloques de tierra que saltan y se hunden.
static func salto_aplastante(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var t: float = float(ctx["t_impacto"])
	var caida: Vector3 = q.global_position + ctx["dir"] * 2.0
	var sombra := Kit.marca_suelo(_e(ctx), caida, 1.0, Color(0.05, 0.05, 0.08, 0.55), t + 0.1, "circulo", false)
	var paso_s := sombra.paso
	sombra.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		paso_s.call(n, f, dt)
		n.scale = Vector3.ONE * lerpf(0.3, 1.4, f)
	_tras(ctx, t, func() -> void:
		var p := q.global_position
		Kit.anillo(_e(ctx), p, 0.6, 2.6, TIERRA, 0.7, 26, 0.35, 2, 0.1, 0.9)
		Kit.estallido(_e(ctx), p, TIERRA + POLVO, 26, 4.0, 0.6, 0.18, 12.0, 0.8))


## Melena en llamas naranjas, hojas verdes girando alrededor y el arma con borde de fuego.
static func furia_del_bosque(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var melena := Kit.aura(q, FUEGO, 10.0, 0.45, 0.6, 0.03, 0.13)
	melena.get_child(0).position.y = 1.4
	var hojas := []
	for i in 6:
		hojas.append(_g(G_HOJA, {"X": VERDE[i % 3]}, 0.09, 1))
	_orbita(q, _e(ctx), hojas, 10.0, 1.1, 1.0, 0.25)
	var arma := Kit.aura(q, FUEGO, 10.0, 0.15, 1.4, 0.04, 0.1)
	arma.get_child(0).position = Vector3(0.55, 0.3, 0.4)


# ================================================================== ESFINGE

## Esfera de cubitos naranjas y amarillos con cola de humo; al chocar, estallido de cubos rojos.
static func bola_de_fuego(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var bola := Kit.vox([[-1, -1, -1, 3, 3, 3, FUEGO[0]], [-2, -1, -1, 1, 3, 3, FUEGO[1]], [2, -1, -1, 1, 3, 3, FUEGO[1]],
			[-1, -2, -1, 3, 1, 3, FUEGO[1]], [-1, 2, -1, 3, 1, 3, FUEGO[2]], [-1, -1, -2, 3, 3, 1, FUEGO[1]], [-1, -1, 2, 3, 3, 1, FUEGO[0]]], 0.11)
	var desde: Vector3 = _pecho(q, 1.2) + ctx["dir"] * 0.5
	var hasta: Vector3 = ctx["punto"] + Vector3(0, 1.0, 0)
	var al_llegar := func() -> void:
		Kit.estallido(_e(ctx), hasta, ROJOS + [FUEGO[0]], 36, 5.0, 0.55, 0.18, 6.0)
		Kit.destello(_e(ctx), hasta, Color(1.0, 0.6, 0.2, 0.7), 2.0, 0.25)
	Kit.proyectil(_e(ctx), bola, desde, hasta, Lanzador.VEL_PROYECTIL, HUMO, al_llegar, 0.0, Vector3(4, 6, 0), 0.16)


## Fila de 5 columnas de fuego de vóxeles que suben y bajan como olas.
static func muro_de_llamas(ctx: Dictionary) -> void:
	var centro: Vector3 = ctx["punto"]
	var lado: Vector3 = Vector3(ctx["dir"].z, 0, -ctx["dir"].x)
	var dur: float = float(ctx["mec"].get("duracion", 5))
	var a := Kit.animado(_e(ctx), centro, dur)
	var columnas := []
	for i in 5:
		var col := []
		for k in 8:
			var c := Kit.cubo(FUEGO[k % 3] if k < 6 else FUEGO[1], 0.45 - k * 0.03)
			c.position = lado * (i - 2) + Vector3(0, 0.2 + k * 0.38, 0)
			a.add_child(c)
			col.append(c)
		columnas.append(col)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		var t := f * dur
		var apagar := clampf((1.0 - f) * dur * 2.0, 0.0, 1.0) * clampf(f * dur * 4.0, 0.0, 1.0)
		for i in columnas.size():
			var alto := int((5.0 + 3.0 * sin(t * 5.0 - i * 1.1)) * apagar)
			for k in columnas[i].size():
				var c: Node3D = columnas[i][k]
				c.visible = k < alto
				c.position.x = (lado * (i - 2)).x + sin(t * 9.0 + k) * 0.05
	Kit.estallido(_e(ctx), centro + Vector3(0, 0.3, 0), FUEGO, 24, 3.0, 0.5, 0.15, 4.0, 1.0)


## Círculo rojo de aviso en el suelo; cae una roca de lava con estela y deja un cráter brillante que se apaga.
static func meteoro(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var t: float = float(ctx["t_impacto"])
	Kit.marca_suelo(_e(ctx), p, 3.0, Color(0.95, 0.15, 0.1, 0.4), t + 0.1, "circulo", true, 1.5)
	var roca := Kit.vox([[-2, -2, -2, 4, 4, 4, Color(0.35, 0.12, 0.08)], [-1, -1, -3, 2, 2, 1, Color(1.0, 0.45, 0.1)],
			[-3, -1, -1, 1, 2, 2, Color(0.95, 0.3, 0.08)], [1, 2, -1, 1, 1, 2, Color(1.0, 0.6, 0.15)]], 0.22)
	var desde := p + Vector3(-5, 16, -5)
	var vel := desde.distance_to(p) / maxf(0.2, t - 0.05)
	var choque := func() -> void:
		Kit.estallido(_e(ctx), p + Vector3(0, 0.5, 0), FUEGO + ROJOS + TIERRA, 60, 8.0, 0.8, 0.25, 10.0, 0.6)
		Kit.anillo(_e(ctx), p, 0.5, 3.2, TIERRA, 0.6, 30, 0.3, 1, 0.1, 0.5)
		Kit.marca_suelo(_e(ctx), p, 1.6, Color(1.0, 0.45, 0.1, 0.8), 2.5, "circulo", true)
		Kit.aura(Kit.animado(_e(ctx), p, 2.5), FUEGO, 2.5, 1.2, 0.6, 0.06, 0.12)
	_tras(ctx, 0.05, func() -> void:
		Kit.proyectil(_e(ctx), roca, desde, p + Vector3(0, 0.4, 0), vel, FUEGO + [HUMO[0]], choque, 0.0, Vector3(3, 2, 0), 0.3))


## Carámbano celeste largo que atraviesa en línea dejando escarcha blanca en el suelo.
static func lanza_de_hielo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo: float = float(ctx["mec"].get("alcance", 8))
	var lanza := Kit.vox([[-1, -1, 0, 2, 2, 10, HIELO[0]], [0, 0, 10, 1, 1, 3, HIELO[1]], [-1, -1, -2, 2, 2, 2, HIELO[2]]], 0.1)
	var desde: Vector3 = _pecho(q, 1.1) + ctx["dir"] * 0.5
	var hasta: Vector3 = desde + ctx["dir"] * largo
	Kit.proyectil(_e(ctx), lanza, desde, hasta, 24.0, [BLANCO, HIELO[1]], Callable(), 0.0, Vector3.ZERO, 0.1)
	for i in int(largo / 0.7):
		var pos: Vector3 = q.global_position + ctx["dir"] * (0.8 + i * 0.7) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
		_tras(ctx, i * 0.7 / 24.0, func() -> void:
			Kit.marca_suelo(_e(ctx), pos, 0.28, Color(0.92, 0.97, 1.0, 0.85), 1.8, "cuadro", false))


## Anillo de cristales de hielo que se expande; los enemigos quedan dentro de un cubo de hielo.
static func nova_helada(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.anillo(_e(ctx), q.global_position, 0.4, 3.2, HIELO, 0.55, 30, 0.22, 3, 0.1)
	Kit.anillo(_e(ctx), q.global_position, 0.2, 2.4, [BLANCO], 0.45, 18, 0.14, 1, 0.3)
	Kit.estallido(_e(ctx), _pecho(q, 0.5), HIELO, 20, 4.0, 0.5, 0.13, 3.0, 0.2, true)


## Nube gris sobre el área, copos cuadrados que caen en diagonal y el suelo se pinta blanco.
static func ventisca(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var dur: float = float(ctx["mec"].get("duracion", 6))
	Kit.nube(_e(ctx), p + Vector3(0, 4.5, 0), 3.2, [Color(0.55, 0.57, 0.62), Color(0.68, 0.7, 0.74), Color(0.45, 0.47, 0.52)], dur, 0.8, 40, 0.7)
	Kit.marca_suelo(_e(ctx), p, 3.0, Color(0.96, 0.98, 1.0, 0.75), dur, "circulo", false)
	var copo := func() -> Node3D: return Kit.cubo(Kit.al_azar([BLANCO, HIELO[1]]), 0.12)
	Kit.lluvia(_e(ctx), p, 3.0, dur, 0.03, copo, 4.2, 7.0, Vector3(0.6, 0, 0.3))


## Rayo amarillo en zigzag que salta de enemigo en enemigo con un chasquido azul.
static func chispa(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	ctx["al_saltar"] = func(desde: Vector3, obj: Node3D, n: int) -> void:
		var a := desde + Vector3(0, 1.2, 0) if n > 0 else _pecho(q, 1.2)
		Kit.rayo(_e(ctx), a, _pecho(obj, 1.0), RAYO, 0.3, 0.3, 0.12)
		Kit.estallido(_e(ctx), _pecho(obj, 1.0), AZUL_CHISPA + [BLANCO], 12, 3.5, 0.25, 0.1, 0.0, 0.0)
		Kit.destello(_e(ctx), _pecho(obj, 1.0), Color(0.5, 0.7, 1.0, 0.7), 0.9, 0.15)
	if ctx["principal"] == null:
		Kit.rayo(_e(ctx), _pecho(q, 1.2), _pecho(q, 1.2) + ctx["dir"] * 4.0, RAYO, 0.3, 0.3, 0.12)


## El gato se deshace en cubitos violetas y se rearma en el destino con un destello.
static func teletransporte(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	Kit.estallido(_e(ctx), _pecho(q, 0.9), VIOLETA, 50, 2.5, 0.5, 0.14, -1.0, 0.3)
	m.visible = false
	var destino: Vector3 = q.global_position + ctx["dir"] * float(ctx["mec"]["mov"]["dist"])
	_tras(ctx, 0.2, func() -> void: _implosion(_e(ctx), destino + Vector3(0, 0.9, 0), VIOLETA, 45, 1.6, 0.3))
	_tras(ctx, 0.5, func() -> void:
		m.visible = true
		Kit.destello(_e(ctx), _pecho(q, 0.9), Color(0.85, 0.65, 1.0, 0.8), 2.0, 0.25))


## Nubes negras chicas sobre cada enemigo y rayos verticales amarillos con destello blanco.
static func tormenta_electrica(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for o in (ctx["lanzador"] as Lanzador).en_circulo(q.global_position, 6.0, q):
		Kit.nube(_e(ctx), o.global_position + Vector3(0, _alto(o) + 2.6, 0), 0.9,
				[Color(0.15, 0.15, 0.2), Color(0.25, 0.25, 0.3)], 2.3, 0.3, 12, 0.45)
	ctx["al_golpe"] = func(obj: Node3D) -> void:
		var arriba := obj.global_position + Vector3(0, _alto(obj) + 2.6, 0)
		Kit.nube(_e(ctx), arriba, 0.8, [Color(0.15, 0.15, 0.2), Color(0.25, 0.25, 0.3)], 0.6, 0.3, 8, 0.4)
		Kit.rayo(_e(ctx), arriba, obj.global_position + Vector3(0, 0.3, 0), RAYO, 0.18, 0.25, 0.16)
		Kit.destello(_e(ctx), _pecho(obj, 0.8), Color(1, 1, 1, 0.8), 1.4, 0.2)
		Kit.estallido(_e(ctx), obj.global_position + Vector3(0, 0.2, 0), RAYO + [BLANCO], 10, 3.0, 0.3, 0.1, 6.0)


# ================================================================== MAU EGIPCIO

## Flecha que brilla cada vez más mientras carga; sale con estela verde y anillo de viento.
static func disparo_cargado(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var carga: float = float(ctx["mec"].get("retraso", 1.0))
	var flecha := _flecha()
	var brillo := Kit.cubo(Color(0.6, 1.0, 0.55, 0.6), 0.3)
	var a := Kit.animado(q, q.global_position, carga)
	a.add_child(flecha)
	a.add_child(brillo)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		var d: Vector3 = ctx["dir"]
		n.global_position = _pecho(q, 1.1) + d * 0.6
		n.rotation.y = atan2(d.x, d.z)
		brillo.position = Vector3(0, 0, 0.9)
		brillo.scale = Vector3.ONE * (0.15 + 0.45 * f + 0.05 * sin(f * 50.0))
		(brillo.material_override as StandardMaterial3D).albedo_color = Color(0.6, 1.0, 0.55, 0.3 + 0.5 * f)
	Kit.chispas_suben(_e(ctx), _pecho(q, 0.6) + ctx["dir"] * 0.6, VERDE_CLARO, 14, 0.4, 1.0, carga)
	_tras(ctx, carga, func() -> void:
		var desde: Vector3 = _pecho(q, 1.1) + ctx["dir"] * 0.6
		_anillo_vertical(_e(ctx), desde, ctx["dir"], 0.5, [BLANCO, VERDE_CLARO[0]], 0.4, 2.2)
		var pega = func() -> void: Kit.estallido(_e(ctx), ctx["punto"] + Vector3(0, 1.0, 0), VERDE_CLARO + [BLANCO], 16, 3.5, 0.35)
		Kit.proyectil(_e(ctx), _flecha(), desde, ctx["punto"] + Vector3(0, 1.0, 0), Lanzador.VEL_PROYECTIL, VERDE_CLARO + VERDE, pega))


## Flecha con punta de luz que deja un túnel de anillos blancos en su camino.
static func flecha_perforante(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo: float = float(ctx["mec"].get("alcance", 10))
	var desde: Vector3 = _pecho(q, 1.1) + ctx["dir"] * 0.5
	var flecha := _flecha([Color(0.55, 0.38, 0.22)], Color(1, 1, 0.85))
	var luz := Kit.cubo(Color(1, 1, 0.85, 0.7), 0.3)
	luz.position = Vector3(0, 0, 1.0)
	flecha.add_child(luz)
	Kit.proyectil(_e(ctx), flecha, desde, desde + ctx["dir"] * largo, 22.0, [BLANCO])
	for i in int(largo / 1.0):
		var c = desde + ctx["dir"] * (0.8 + i)
		_tras(ctx, (0.8 + i) / 22.0, func() -> void: _anillo_vertical(_e(ctx), c, ctx["dir"], 0.45, [BLANCO, Color(0.92, 0.96, 1.0)], 0.7, 1.2))


## Ojo dorado gigante sobre el gato por un instante; flechas con estela dorada todo el rato.
static func ojo_del_halcon(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.sobre_cabeza(q, _g(G_OJO, {"X": ORO[2], "w": Color(1, 0.95, 0.7), "o": ORO[0], "k": Color(0.1, 0.07, 0.05)}, 0.16, 2), 1.0, 3.0, 0.2)
	Kit.aura(q, ORO, float(ctx["mec"].get("duracion", 8)), 0.5, 1.2, 0.08, 0.1)


## Abanico de 5 flechas con estelas verdes claras.
static func flecha_multiple(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var desde: Vector3 = _pecho(q, 1.1) + ctx["dir"] * 0.5
	for i in 5:
		var d: Vector3 = (ctx["dir"] as Vector3).rotated(Vector3.UP, deg_to_rad(-30.0 + i * 15.0))
		Kit.proyectil(_e(ctx), _flecha(), desde, desde + d * float(ctx["mec"].get("alcance", 8)), 18.0, VERDE_CLARO)


## Remolino de hojas en el lugar donde estaba y flecha que sale en el aire.
static func salto_atras(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var donde := q.global_position
	var hojas := []
	for i in 10:
		hojas.append(_g(G_HOJA, {"X": VERDE[i % 3]}, 0.09, 1))
	var marca := Kit.animado(_e(ctx), donde, 1.0)
	_orbita(marca, _e(ctx), hojas, 1.0, 0.8, 0.3, 1.5, 1.5)
	_tras(ctx, 0.18, func() -> void:
		var desde := _pecho(q, 1.6)
		var hasta: Vector3 = ctx["principal"].global_position + Vector3(0, 1.0, 0) if ctx["principal"] != null and is_instance_valid(ctx["principal"]) else desde + ctx["dir"] * 8.0
		Kit.proyectil(_e(ctx), _flecha(), desde, hasta, Lanzador.VEL_PROYECTIL, VERDE_CLARO, func() -> void:
			Kit.estallido(_e(ctx), hasta, VERDE_CLARO, 10, 2.5, 0.3)))


## Flechas que suben al cielo y caen como lluvia en un círculo marcado en verde.
static func lluvia_de_flechas(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var p: Vector3 = ctx["punto"]
	var dur: float = float(ctx["mec"].get("duracion", 5))
	for i in 5:
		var f := _flecha()
		f.rotation.x = -PI / 2.0
		var raiz := Node3D.new()
		raiz.add_child(f)
		Kit.proyectil(_e(ctx), raiz, _pecho(q, 1.3), _pecho(q, 1.3) + Vector3(randf_range(-0.5, 0.5), 9, randf_range(-0.5, 0.5)), 22.0, VERDE_CLARO)
	Kit.marca_suelo(_e(ctx), p, 3.0, Color(0.3, 0.85, 0.3, 0.35), dur, "circulo", true, 0.5)
	var crear := func() -> Node3D:
		var r := Node3D.new()
		var fl := _flecha()
		fl.rotation.x = PI / 2.0
		r.add_child(fl)
		return r
	var al_caer := func(pos: Vector3) -> void:
		Kit.estallido(_e(ctx), pos + Vector3(0, 0.1, 0), POLVO, 3, 1.5, 0.25, 0.08, 6.0)
	_tras(ctx, 0.4, func() -> void: Kit.lluvia(_e(ctx), p, 3.0, dur - 0.4, 0.06, crear, 8.0, 20.0, Vector3.ZERO, al_caer))


## Flecha con hojas; al pegar brotan enredaderas de cubitos verdes que amarran al enemigo.
static func flecha_de_enredadera(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var flecha := _flecha([Color(0.4, 0.3, 0.15)], VERDE[0], VERDE[1])
	for i in 3:
		var h := _g(G_HOJA, {"X": VERDE[i]}, 0.06, 1)
		h.position = Vector3(0.12 * (i - 1), 0.1, 0.25 * i)
		flecha.add_child(h)
	var desde: Vector3 = _pecho(q, 1.1) + ctx["dir"] * 0.5
	var hasta: Vector3 = ctx["punto"] + Vector3(0, 1.0, 0)
	Kit.proyectil(_e(ctx), flecha, desde, hasta, Lanzador.VEL_PROYECTIL, VERDE, func() -> void:
		Kit.estallido(_e(ctx), hasta, VERDE + VERDE_CLARO, 22, 3.0, 0.5, 0.13, 4.0, 0.6))


## Flor de espinas escondida en el pasto que se abre de golpe con espinas marrones.
static func trampa_de_espinas(ctx: Dictionary) -> void:
	var flor := Kit.vox([[-1, 0, -1, 3, 1, 3, VERDE[2]], [0, 1, 0, 1, 1, 1, Color(0.85, 0.35, 0.45)], [-2, 0, 0, 1, 1, 1, VERDE[0]],
			[2, 0, 0, 1, 1, 1, VERDE[0]], [0, 0, -2, 1, 1, 1, VERDE[0]], [0, 0, 2, 1, 1, 1, VERDE[0]]], 0.1)
	ctx["modelo_trampa"] = flor
	ctx["al_activar_trampa"] = func(pos: Vector3, _obj: Node3D, _modelo_t: Node3D) -> void:
		flor.visible = false
		var espinas := []
		for i in 10:
			var ang := TAU * i / 10.0
			espinas.append([int(round(cos(ang) * 4)), 0, int(round(sin(ang) * 4)), 1, 6, 1, TIERRA[i % 2]])
			espinas.append([int(round(cos(ang) * 6)), 0, int(round(sin(ang) * 6)), 1, 3, 1, TIERRA[1]])
		var e := Kit.vox(espinas, 0.12)
		var a := Kit.animado(_e(ctx), pos, 1.2)
		a.add_child(e)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			e.scale = Vector3(1, clampf(f * 10.0, 0.05, 1.0) * clampf((1.0 - f) * 4.0, 0.05, 1.0), 1)
		Kit.estallido(_e(ctx), pos + Vector3(0, 0.3, 0), VERDE + TIERRA, 20, 3.5, 0.5)
	Kit.estallido(_e(ctx), ctx["quien"].global_position + ctx["dir"] * 2.0, VERDE, 8, 1.5, 0.3, 0.1, 4.0)


## Halcón de vóxeles que baja en picada del cielo y vuela en círculos sobre el objetivo.
static func halcon_companero(ctx: Dictionary) -> void:
	ctx["crear_invocacion"] = func(_i: int) -> Node3D:
		var cafe := Color(0.5, 0.33, 0.18)
		var h := Kit.vox([[-1, 0, -2, 3, 2, 5, cafe], [-1, 1, 3, 3, 2, 2, Color(0.95, 0.92, 0.85)], [0, 1, 5, 1, 1, 1, ORO[0]],
				[-6, 1, -1, 5, 1, 3, Color(0.42, 0.28, 0.15)], [2, 1, -1, 5, 1, 3, Color(0.42, 0.28, 0.15)],
				[-1, 0, -4, 3, 1, 2, Color(0.35, 0.22, 0.12)], [0, 2, 4, 1, 1, 1, Color(0.1, 0.08, 0.05)]], 0.11)
		var raiz := Node3D.new()
		raiz.add_child(h)
		var a := Kit.animado(raiz, Vector3.ZERO, 15.0)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			h.scale.x = 1.0 + 0.25 * sin(f * 15.0 * 14.0)       # aleteo
		return raiz
	ctx["golpe_invocacion"] = func(nodo: Node3D, obj: Node3D) -> void:
		var a := Kit.animado(nodo, nodo.global_position, 0.35)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			nodo.get_child(0).position.y = -2.2 * sin(f * PI)
		Kit.estallido(_e(ctx), _pecho(obj, 1.2), [Color(0.95, 0.92, 0.85), Color(0.6, 0.42, 0.25)], 8, 2.5, 0.4, 0.1, 2.0)


# ================================================================== ANGORA

## Columna de luz dorada suave sobre el aliado y cruces doradas chicas que suben.
static func luz_curativa(ctx: Dictionary) -> void:
	var obj: Node3D = ctx.get("aliado", ctx["quien"])
	if obj == null:
		obj = ctx["quien"]
	Kit.columna(_e(ctx), obj.global_position, Color(1.0, 0.88, 0.45, 0.4), 0.7, 7.0, 1.1)
	for i in 6:
		_tras(ctx, i * 0.12, func() -> void:
			var c := _g(G_CRUZ, {"X": ORO[i % 2]}, 0.09, 1)
			var ang := randf() * TAU
			Kit.proyectil(_e(ctx), c, obj.global_position + Vector3(cos(ang) * 0.6, 0.4, sin(ang) * 0.6),
					obj.global_position + Vector3(cos(ang) * 0.6, 2.6, sin(ang) * 0.6), 2.6))


## Círculo dorado en el suelo con runas cuadradas que giran y chispitas que suben.
static func circulo_de_luz(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["quien"].global_position
	var dur: float = float(ctx["mec"].get("duracion", 6))
	Kit.marca_suelo(_e(ctx), p, 3.0, Color(1.0, 0.85, 0.35, 0.35), dur, "circulo", true, 0.6)
	var runas := Kit.marca_suelo(_e(ctx), p, 2.0, Color(1.0, 0.9, 0.5, 0.0), dur, "cuadro", true, -0.9)
	runas.scale = Vector3.ONE
	var a := Kit.animado(_e(ctx), p, dur)
	var acum := [0.0]
	a.paso = func(n: Kit.Animado, _f: float, dt: float) -> void:
		acum[0] += dt
		if acum[0] > 0.35:
			acum[0] = 0.0
			Kit.chispas_suben(_e(ctx), n.global_position, ORO + [BLANCO], 5, 2.8, 2.0, 1.0, 0.1)


## Alas de luz blancas que envuelven al aliado KO; las estrellitas de KO se vuelven doradas y se elevan.
static func renacer(ctx: Dictionary) -> void:
	var obj: Node3D = ctx.get("aliado", null)
	if obj == null:
		return
	for lado in [-1, 1]:
		var ala := _g(G_ALA, {"X": Color(1, 1, 1, 1)}, 0.16, 1)
		if lado < 0:
			ala.scale.x = -1
		var a := Kit.animado(obj, obj.global_position, 1.4)
		var c := Kit.Cartel.new()
		c.add_child(ala)
		a.add_child(c)
		a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
			n.position = Vector3(0, 1.2, 0)
			ala.position.x = lado * lerpf(1.4, 0.35, ease(minf(f * 1.8, 1.0), 0.5))
			ala.rotation.z = lado * (0.6 - 0.5 * f)
			c.scale = Vector3.ONE * clampf((1.0 - f) * 4.0, 0.01, 1.0)
	for i in 3:
		var e := _g(G_ESTRELLA, {"X": ORO[0]}, 0.08, 1)
		Kit.proyectil(_e(ctx), e, obj.global_position + Vector3(cos(i * 2.1) * 0.6, 1.4, sin(i * 2.1) * 0.6),
				obj.global_position + Vector3(cos(i * 2.1) * 0.6, 4.0, sin(i * 2.1) * 0.6), 2.2, ORO, Callable(), 0.0, Vector3(0, 3, 0))
	Kit.columna(_e(ctx), obj.global_position, Color(1, 1, 1, 0.35), 0.8, 6.0, 1.2, false)


## Burbuja dorada transparente con borde de cubitos brillantes que se agrieta al gastarse (Estados.escudo).
static func escudo_de_luz(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.estallido(_e(ctx), _pecho(q, 1.0), ORO + [BLANCO], 20, 2.5, 0.4, 0.12, 0.0, 0.0)
	if ctx["solo_visual"]:
		Estados.de(q).escudo(1.0, float(ctx["mec"].get("duracion", 6)))


## Gotas de agua celeste que caen y lavan; los efectos malos salen como humito gris.
static func purificar(ctx: Dictionary) -> void:
	var obj: Node3D = ctx.get("aliado", ctx["quien"])
	if obj == null:
		obj = ctx["quien"]
	var a := Kit.animado(obj, obj.global_position, 0.9)
	var gota := func() -> Node3D: return Kit.cubo(Kit.al_azar(CELESTE), 0.1)
	Kit.lluvia(a, obj.global_position, 0.8, 0.8, 0.03, gota, 3.5, 9.0)
	_tras(ctx, 0.5, func() -> void:
		Kit.nube(_e(ctx), obj.global_position + Vector3(0, 1.8, 0), 0.6, HUMO, 1.0, 1.2, 10, 0.25)
		Kit.chispas_suben(_e(ctx), obj.global_position, [HUMO[1], HUMO[0]], 10, 0.5, 2.5, 1.0, 0.14))


## Gran cúpula blanca con un pilar de luz al centro; plumas blancas cayendo.
static func santuario(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["quien"].global_position
	var dur: float = float(ctx["mec"].get("duracion", 5))
	_cupula(p, _e(ctx), 4.0, Color(1, 1, 1, 0.22), Color(1, 1, 0.9, 0.6), dur, 110)
	Kit.columna(_e(ctx), p, Color(1, 1, 0.92, 0.45), 0.6, 10.0, dur, true)
	var pluma := func() -> Node3D:
		var pl := _g(G_PLUMA, {"X": BLANCO}, 0.08, 1)
		pl.rotation = Vector3(randf(), randf(), randf())
		return pl
	Kit.lluvia(_e(ctx), p, 3.8, dur, 0.18, pluma, 5.0, 2.2, Vector3(0.3, 0, 0))


## Rayo blanco y dorado recto desde el bastón, con destello en forma de estrella al pegar.
static func rayo_sagrado(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var desde: Vector3 = q.global_position + Vector3(0, 1.6, 0) + ctx["dir"] * 0.5
	var hasta: Vector3 = _pecho(ctx["principal"], 1.0) if ctx["principal"] != null and is_instance_valid(ctx["principal"]) else desde + ctx["dir"] * 8.0
	Kit.rayo(_e(ctx), desde, hasta, [BLANCO], 0.0, 0.35, 0.22)
	Kit.rayo(_e(ctx), desde + Vector3(0, 0.12, 0), hasta + Vector3(0, 0.12, 0), [ORO[1]], 0.0, 0.35, 0.12)
	var e := _g(G_ESTRELLA, {"X": ORO[1]}, 0.16, 2)
	var c := Kit.Cartel.new()
	c.add_child(e)
	var a := Kit.animado(_e(ctx), hasta, 0.45)
	a.add_child(c)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		c.scale = Vector3.ONE * (0.3 + 1.2 * ease(f, 0.3)) * clampf((1.0 - f) * 3.0, 0.0, 1.0)
		e.rotation.z = f * 2.0


## Martillo dorado de luz que baja del cielo y golpea el suelo con onda dorada.
static func martillo_de_luz(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	var t: float = float(ctx["t_impacto"])
	var martillo := Kit.vox([[-1, 0, -1, 2, 9, 2, ORO[2]], [-4, 9, -2, 8, 4, 4, ORO[0]], [-4, 10, -2, 1, 2, 4, ORO[1]]], 0.14)
	martillo.rotation.x = PI
	var raiz := Node3D.new()
	raiz.add_child(martillo)
	Kit.proyectil(_e(ctx), raiz, p + Vector3(0, 10, 0), p + Vector3(0, 1.8, 0), 8.2 / maxf(0.1, t), ORO, func() -> void:
		Kit.anillo(_e(ctx), p, 0.4, 2.8, ORO + [BLANCO], 0.5, 30, 0.2, 2, 0.1, 0.4)
		Kit.destello(_e(ctx), p + Vector3(0, 0.5, 0), Color(1, 0.88, 0.4, 0.8), 2.2, 0.25)
		Kit.estallido(_e(ctx), p + Vector3(0, 0.2, 0), ORO, 20, 3.5, 0.4, 0.13, 8.0, 0.6))


## Columna gigante de luz blanca desde el cielo y anillo dorado que sana a los aliados.
static func juicio(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	Kit.marca_suelo(_e(ctx), p, 3.0, Color(1, 1, 0.9, 0.3), float(ctx["t_impacto"]) + 0.2, "circulo", true, 1.0)
	_tras(ctx, float(ctx["t_impacto"]) - 0.15, func() -> void:
		Kit.columna(_e(ctx), p, Color(1, 1, 1, 0.6), 1.6, 16.0, 1.1, true)
		_tras(ctx, 0.15, func() -> void:
			Kit.anillo(_e(ctx), p, 0.6, 4.0, ORO, 0.7, 36, 0.22, 1, 0.15)
			Kit.estallido(_e(ctx), p + Vector3(0, 0.4, 0), [BLANCO] + ORO, 36, 5.0, 0.6, 0.15, 6.0, 0.6)
			for i in 5:
				var c := _g(G_CRUZ, {"X": Color(0.5, 1.0, 0.5)}, 0.09, 1)
				var ang := TAU * i / 5.0
				Kit.proyectil(_e(ctx), c, p + Vector3(cos(ang) * 2.5, 0.4, sin(ang) * 2.5), p + Vector3(cos(ang) * 2.5, 2.4, sin(ang) * 2.5), 2.5)))


# ================================================================== GATO NEGRO

## Dos cortes cruzados en X de color violeta oscuro.
static func doble_punalada(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var centro: Vector3 = ctx["principal"].global_position if ctx["principal"] != null and is_instance_valid(ctx["principal"]) else q.global_position + ctx["dir"] * 1.2
	var base: Vector3 = centro - ctx["dir"] * 1.1
	Kit.corte_arco(_e(ctx), base, ctx["dir"], 1.1, -0.8, 0.8, VIOLETA_OSC, 0.3, 1.0, 2, 0.13, 0.75)
	_tras(ctx, 0.15, func() -> void:
		Kit.corte_arco(_e(ctx), base, ctx["dir"], 1.1, 0.8, -0.8, VIOLETA_OSC, 0.3, 1.0, 2, 0.13, -0.75))


## Seis dagas plateadas que salen en estrella girando.
static func abanico_de_dagas(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for i in 6:
		var ang := TAU * i / 6.0
		var d := Vector3(cos(ang), 0, sin(ang))
		var daga := Kit.vox([[0, 0, 0, 1, 1, 5, PLATA[0]], [-1, 0, -1, 3, 1, 1, Color(0.75, 0.6, 0.25)], [0, 0, -3, 1, 1, 2, Color(0.35, 0.22, 0.15)]], 0.1)
		Kit.proyectil(_e(ctx), daga, _pecho(q, 1.0) + d * 0.4, _pecho(q, 1.0) + d * 4.2, 14.0, [Color(0.8, 0.82, 0.9, 0.7)], Callable(), 0.0, Vector3(0, 18, 0), 0.08)


## El gato se vuelve una silueta negra que salta entre enemigos dejando cortes violetas.
static func danza_de_cuchillas(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	var dur: float = float(ctx["mec"].get("golpes", 10)) * float(ctx["mec"].get("cada", 0.3)) + 0.2
	var sil := Kit.silueta(m, Color(0.06, 0.04, 0.09, 0.92))
	var ojos := Kit.vox([[-2, 0, 0, 1, 1, 1, Color(1, 0.9, 0.2)], [1, 0, 0, 1, 1, 1, Color(1, 0.9, 0.2)]], 0.08, false)
	ojos.position = Vector3(0, 1.55, 0.42)
	sil.add_child(ojos)
	var a := Kit.animado(_e(ctx), q.global_position, dur)
	a.add_child(sil)
	sil.rotation.y = m.rotation.y
	m.visible = false
	var meta := [q.global_position, sil]       # la silueta va en la lista: puede borrarse antes del último golpe
	ctx["al_golpe"] = func(obj: Node3D) -> void:
		if not is_instance_valid(meta[1]) or not is_instance_valid(obj):
			return
		var lado := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		meta[0] = obj.global_position + lado * (0.9 + float(obj.get("radio") if obj.get("radio") != null else 0.3))
		(meta[1] as Node3D).rotation.y = atan2(-lado.x, -lado.z)
		Kit.corte_arco(_e(ctx), obj.global_position, -lado, 0.9, -0.9, 0.9, VIOLETA, 0.25, 1.0, 2, 0.12, randf_range(-0.9, 0.9))
	a.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		n.global_position = n.global_position.lerp(meta[0], clampf(18.0 * dt, 0.0, 1.0))
		sil.position.y = absf(sin(f * dur * 10.0)) * 0.6
	a.al_final = func(_n: Kit.Animado) -> void:
		m.visible = true
		Kit.estallido(_e(ctx), _pecho(q, 0.9), VIOLETA_OSC, 16, 2.5, 0.4)
	if ctx["solo_visual"] and ctx["principal"] != null:
		for i in 6:
			_tras(ctx, i * 0.4, func() -> void:
				if is_instance_valid(ctx["principal"]):
					(ctx["al_golpe"] as Callable).call(ctx["principal"]))


## Charco negro bajo el gato, desaparece y sale del charco que aparece detrás del enemigo.
static func paso_sombrio(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	Kit.marca_suelo(_e(ctx), q.global_position, 0.8, Color(0.05, 0.03, 0.08, 0.85), 0.7, "circulo", false)
	var y0 := m.position.y
	var baja := Kit.animado(q, q.global_position, 0.22)
	baja.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: m.position.y = y0 - 2.0 * f
	var destino: Vector3 = ctx.get("destino", q.global_position + ctx["dir"] * 3.0)
	_tras(ctx, 0.15, func() -> void:
		Kit.marca_suelo(_e(ctx), destino, 0.8, Color(0.05, 0.03, 0.08, 0.85), 0.8, "circulo", false))
	_tras(ctx, 0.26, func() -> void:
		var sube := Kit.animado(q, q.global_position, 0.25)
		sube.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: m.position.y = -2.0 * (1.0 - f)
		sube.al_final = func(_n: Kit.Animado) -> void: m.position.y = 0.0
		Kit.estallido(_e(ctx), q.global_position + Vector3(0, 0.2, 0), VIOLETA_OSC + [Color(0.05, 0.03, 0.08)], 14, 2.0, 0.4, 0.12, 2.0))


## El gato se vuelve casi transparente con borde violeta; solo se ven sus ojos amarillos.
static func invisible(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.estallido(_e(ctx), _pecho(q, 0.9), VIOLETA, 16, 2.0, 0.4, 0.1, 0.0, 0.1)
	if ctx["solo_visual"]:
		var m := _modelo(q)
		m.visible = false
		var cuerpo := cuerpo_invisible(q)
		_tras(ctx, float(ctx["mec"].get("duracion", 5)), func() -> void:
			m.visible = true
			if is_instance_valid(cuerpo):
				cuerpo.queue_free())


## Cuerpo casi transparente con borde violeta y ojos amarillos (Invisible). Lo usa también el Lanzador.
static func cuerpo_invisible(q: Node3D) -> Node3D:
	var m := _modelo(q)
	var vis := m.visible
	m.visible = true
	var raiz := Node3D.new()
	var borde := Kit.silueta(m, Color(0.65, 0.35, 0.95, 0.22))
	borde.scale = Vector3.ONE * 1.05
	raiz.add_child(borde)
	var cuerpo := Kit.silueta(m, Color(0.85, 0.8, 0.95, 0.08))
	raiz.add_child(cuerpo)
	var ojos := Kit.vox([[-2, 0, 0, 1, 1, 1, Color(1, 0.9, 0.2)], [1, 0, 0, 1, 1, 1, Color(1, 0.9, 0.2)]], 0.08, false)
	ojos.position = Vector3(0.04, 1.55, 0.42)
	raiz.add_child(ojos)
	m.visible = vis
	var seguidor := Kit.animado(q, q.global_position, 3600.0)
	seguidor.add_child(raiz)
	seguidor.paso = func(n: Kit.Animado, _f: float, _dt: float) -> void:
		n.position = Vector3.ZERO
		raiz.rotation.y = m.rotation.y
	return seguidor


## Tres copias negras con ojos amarillos que se despegan de su sombra.
static func mil_sombras(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	ctx["crear_invocacion"] = func(_i: int) -> Node3D:
		var sil := Kit.silueta(m, Color(0.05, 0.03, 0.08, 0.95))
		var ojos := Kit.vox([[-2, 0, 0, 1, 1, 1, Color(1, 0.9, 0.2)], [1, 0, 0, 1, 1, 1, Color(1, 0.9, 0.2)]], 0.08, false)
		ojos.position = Vector3(0.04, 1.55, 0.42)
		sil.add_child(ojos)
		var raiz := Node3D.new()
		raiz.add_child(sil)
		var a := Kit.animado(raiz, Vector3.ZERO, 0.6)
		a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			sil.position.y = -1.6 * (1.0 - ease(f, 0.4))
			sil.scale = Vector3(1, maxf(0.05, f), 1)
		return raiz
	ctx["golpe_invocacion"] = func(nodo: Node3D, obj: Node3D) -> void:
		Kit.corte_arco(_e(ctx), obj.global_position, (obj.global_position - nodo.global_position).normalized(), 0.7, -0.7, 0.7, VIOLETA_OSC, 0.25, 1.0, 1, 0.1)
	Kit.marca_suelo(_e(ctx), q.global_position, 1.4, Color(0.05, 0.03, 0.08, 0.7), 0.8, "circulo", false)


## Las dagas gotean cubitos verdes y dejan burbujas verdes en el enemigo.
static func dagas_envenenadas(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur: float = float(ctx["mec"].get("duracion", 8))
	for lado in [-1, 1]:
		var a := Kit.animado(q, q.global_position, dur)
		var p := Kit.Particulas.new()
		p.gravedad = 6.0
		p.mantener = true
		a.add_child(p)
		var acum := [0.0]
		a.paso = func(n: Kit.Animado, _f: float, dt: float) -> void:
			n.position = Vector3.ZERO
			acum[0] += dt
			if acum[0] > 0.12:
				acum[0] = 0.0
				var r := _modelo(q).rotation.y
				var mano := Vector3(lado * 0.55, 0.75, 0.25).rotated(Vector3.UP, r)
				p.agregar(mano, Vector3(0, -0.5, 0), Kit.al_azar(VERDE_CLARO + [VERDE[0]]), 0.09, 0.5)
	Kit.estallido(_e(ctx), _pecho(q, 0.8), VERDE + VERDE_CLARO, 14, 2.0, 0.4)


## Nube gris de cubos que se infla; adentro los enemigos tienen signos de pregunta.
static func bomba_de_humo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	Kit.nube(_e(ctx), q.global_position, 3.0, HUMO + [Color(0.62, 0.6, 0.62)], float(ctx["mec"].get("duracion", 4)), 2.2, 55, 0.75)
	Kit.estallido(_e(ctx), q.global_position + Vector3(0, 0.3, 0), HUMO, 20, 3.0, 0.5, 0.25, 0.0, 0.2, true)


## Trébol de cuatro hojas dorado que aparece y estalla en monedas.
static func golpe_de_suerte(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var obj: Node3D = ctx["principal"] if ctx["principal"] != null and is_instance_valid(ctx["principal"]) else null
	var p: Vector3 = (obj.global_position + Vector3(0, _alto(obj) + 0.9, 0)) if obj else _pecho(q, 2.6) + ctx["dir"] * 1.2
	var trebol := _g(G_TREBOL, {"X": ORO[0], "o": ORO[2]}, 0.12, 2)
	var c := Kit.Cartel.new()
	c.add_child(trebol)
	var a := Kit.animado(_e(ctx), p, 0.55)
	a.add_child(c)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		c.scale = Vector3.ONE * (0.2 + ease(f, 0.3)) * (1.0 + 0.1 * sin(f * 40.0))
	a.al_final = func(_n: Kit.Animado) -> void:
		var pm := Kit.particulas(_e(ctx), p, 9.0, 0.5)
		for i in 16:
			var mon := _g(G_MONEDA, {"X": ORO[2], "o": ORO[1]}, 0.06, 1)
			var raiz := Kit.Animado.new()
			raiz.dur = 1.0
			raiz.add_child(mon)
			var v := Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1)) * 3.5
			_e(ctx).add_child(raiz)
			raiz.global_position = p
			raiz.paso = func(n: Kit.Animado, _f: float, dt: float) -> void:
				v.y -= 9.0 * dt
				n.global_position += v * dt
				mon.rotation.y += dt * 9.0
		pm.queue_free()


# ================================================================== SIAMÉS

## Muchos puños fantasma naranjas al frente, uno tras otro.
static func rafaga_de_punos(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for i in int(ctx["mec"].get("golpes", 5)) + 2:
		_tras(ctx, i * 0.08, func() -> void:
			var puno := _g(G_PUNO, {"X": Color(1.0, 0.6, 0.2, 1.0)}, 0.09, 2)
			var lado: Vector3 = Vector3(ctx["dir"].z, 0, -ctx["dir"].x) * randf_range(-0.45, 0.45)
			var desde: Vector3 = _pecho(q, 1.0 + randf_range(-0.2, 0.3)) + lado + ctx["dir"] * 0.3
			Kit.proyectil(_e(ctx), puno, desde, desde + ctx["dir"] * 1.6, 9.0, [Color(1.0, 0.7, 0.35)], func() -> void:
				Kit.estallido(_e(ctx), desde + ctx["dir"] * 1.6, NARANJA + [BLANCO], 5, 2.0, 0.2, 0.08, 0.0, 0.0)))


## Estela naranja en arco y círculo de impacto con cubitos blancos.
static func patada_voladora(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var t: float = float(ctx["t_impacto"])
	Kit.estela(q, _e(ctx), NARANJA, t, 0.015, 1.4, 0.16, 0.45)
	_tras(ctx, t, func() -> void:
		Kit.anillo(_e(ctx), q.global_position + ctx["dir"] * 0.6, 0.3, 1.8, NARANJA, 0.4, 22, 0.18, 1, 0.12)
		Kit.estallido(_e(ctx), q.global_position + ctx["dir"] * 0.6 + Vector3(0, 0.5, 0), [BLANCO], 22, 4.0, 0.4, 0.12, 6.0, 0.6))


## Dragón chino de cubitos naranjas que sale del puño y avanza en línea.
static func puno_del_dragon(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo: float = float(ctx["mec"].get("alcance", 10))
	var desde: Vector3 = _pecho(q, 1.0) + ctx["dir"] * 0.5
	var lado: Vector3 = Vector3(ctx["dir"].z, 0, -ctx["dir"].x)
	var dur := 0.9
	var a := Kit.animado(_e(ctx), desde, dur + 0.4)
	var cabeza := Kit.vox([[-2, -1, 0, 4, 3, 4, NARANJA[0]], [-2, -1, 4, 4, 2, 2, NARANJA[1]], [-2, 2, 1, 1, 2, 1, Color(1, 0.9, 0.4)],
			[1, 2, 1, 1, 2, 1, Color(1, 0.9, 0.4)], [-2, 1, 3, 1, 1, 1, Color(0.1, 0.05, 0.02)], [1, 1, 3, 1, 1, 1, Color(0.1, 0.05, 0.02)],
			[-3, -1, 4, 1, 1, 2, Color(1, 0.85, 0.3)], [2, -1, 4, 1, 1, 2, Color(1, 0.85, 0.3)]], 0.12)
	cabeza.rotation.y = atan2(ctx["dir"].x, ctx["dir"].z)
	a.add_child(cabeza)
	var cuerpo := []
	for i in 14:
		var c := Kit.cubo(NARANJA[i % 3] if i % 4 else Color(1, 0.85, 0.3), 0.32 - i * 0.012)
		a.add_child(c)
		cuerpo.append(c)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		var avance := clampf(f * (dur + 0.4) / dur, 0.0, 1.0) * largo
		for i in cuerpo.size():
			var d := maxf(0.0, avance - (i + 1) * 0.35)
			(cuerpo[i] as Node3D).position = ctx["dir"] * d + lado * sin(d * 1.6) * 0.45 + Vector3(0, cos(d * 1.6) * 0.25, 0)
			(cuerpo[i] as Node3D).visible = avance > (i + 1) * 0.35 and f < 0.97
		cabeza.position = ctx["dir"] * avance + lado * sin(avance * 1.6) * 0.45 + Vector3(0, cos(avance * 1.6) * 0.25, 0)
		cabeza.visible = f < 0.97
	a.al_final = func(_n: Kit.Animado) -> void:
		Kit.estallido(_e(ctx), desde + ctx["dir"] * largo, NARANJA, 26, 3.5, 0.5)


## Remolino de viento blanco con hojas que gira alrededor del monje.
static func torbellino(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur: float = float(ctx["mec"].get("duracion", 2))
	var cosas := []
	for i in 24:
		cosas.append(Kit.cubo(Color(1, 1, 1, 0.85) if i % 4 else Color(0.92, 0.96, 1.0), 0.15))
	for i in 6:
		cosas.append(_g(G_HOJA, {"X": VERDE[i % 3]}, 0.08, 1))
	var a := Kit.animado(q, q.global_position, dur)
	for c in cosas:
		a.add_child(c)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		n.position = Vector3.ZERO
		for i in cosas.size():
			var k := float(i) / cosas.size()
			var ang := TAU * (f * dur * 2.2 + k * 3.0)
			var r := 1.2 + 1.6 * fmod(k * 3.0, 1.0)
			(cosas[i] as Node3D).position = Vector3(cos(ang) * r, 0.2 + 2.0 * k, sin(ang) * r)
		n.scale = Vector3.ONE * clampf((1.0 - f) * 6.0, 0.05, 1.0)


## El monje deja copias transparentes celestes detrás al correr.
static func paso_del_viento(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	for i in 6:
		_tras(ctx, i * 0.06, func() -> void:
			var sil := Kit.silueta(m, Color(0.55, 0.85, 1.0, 0.45))
			sil.rotation.y = m.rotation.y
			var a := Kit.animado(_e(ctx), q.global_position, 0.5)
			a.add_child(sil)
			var mat: StandardMaterial3D = sil.get_meta("material")
			a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: mat.albedo_color.a = 0.45 * (1.0 - f))
	Kit.estela(q, _e(ctx), CELESTE + [BLANCO], 0.4, 0.03, 0.3, 0.1, 0.4)


## Tornado alto de cubitos grises y blancos que avanza levantando a los enemigos.
static func tornado(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var largo: float = float(ctx["mec"].get("alcance", 10))
	var dur := 1.6
	var a = Kit.animado(_e(ctx), q.global_position + ctx["dir"] * 0.8, dur)
	var cubos := []
	for i in 70:
		var c := Kit.cubo(GRISES[i % 3] if i % 3 else Color(0.95, 0.95, 0.97), 0.2)
		a.add_child(c)
		cubos.append(c)
	var inicio: Vector3 = q.global_position + ctx["dir"] * 0.8
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		n.global_position = inicio + ctx["dir"] * largo * f
		for i in cubos.size():
			var k := float(i) / cubos.size()
			var ang := TAU * (f * 6.0 + k * 7.0)
			var r := 0.3 + 1.3 * k
			(cubos[i] as Node3D).position = Vector3(cos(ang) * r, k * 4.2, sin(ang) * r)
		n.scale = Vector3.ONE * clampf(f * 8.0, 0.1, 1.0) * clampf((1.0 - f) * 6.0, 0.1, 1.0)
	ctx["al_golpe"] = func(obj: Node3D) -> void:
		var vis := _modelo(obj)
		var y0 := vis.position.y
		var sube := Kit.animado(obj, obj.global_position, 0.9)
		sube.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			vis.position.y = y0 + 1.8 * sin(f * PI)
			vis.rotation.y += 0.3
	ctx["t_impacto"] = 0.4


## El monje flota en posición de loto con aura celeste y círculos de agua bajo él.
static func meditacion(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur: float = float(ctx["mec"].get("duracion", 2))
	var m := _modelo(q)
	var a := Kit.animado(q, q.global_position, dur)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		m.position.y = 0.55 * clampf(f * 6.0, 0.0, 1.0) * clampf((1.0 - f) * 6.0, 0.0, 1.0) + 0.06 * sin(f * 20.0)
	a.al_final = func(_n: Kit.Animado) -> void: m.position.y = 0.0
	Kit.aura(q, CELESTE + [BLANCO], dur, 0.7, 2.0, 0.04, 0.12)
	for i in 4:
		_tras(ctx, i * dur / 4.0, func() -> void:
			Kit.anillo(_e(ctx), q.global_position, 0.3, 1.8, [Color(0.4, 0.7, 1.0), Color(0.6, 0.85, 1.0)], 0.7, 20, 0.12, 1, 0.08))


## Huella de una palma azul que atraviesa al enemigo y sale por detrás.
static func palma_interior(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var palma := _g(G_PALMA, {"X": Color(0.35, 0.55, 1.0)}, 0.11, 1)
	var desde: Vector3 = _pecho(q, 1.0) + ctx["dir"] * 0.4
	var hasta: Vector3 = desde + ctx["dir"] * 4.0
	var raiz := Node3D.new()
	raiz.add_child(palma)
	Kit.proyectil(_e(ctx), raiz, desde, hasta, 12.0, AZUL, func() -> void:
		Kit.estallido(_e(ctx), hasta, AZUL, 10, 2.0, 0.3))


## Lluvia de palmas azules que caen desde arriba sobre el área.
static func mil_palmas(ctx: Dictionary) -> void:
	var p: Vector3 = ctx["punto"]
	Kit.marca_suelo(_e(ctx), p, 3.0, Color(0.3, 0.5, 1.0, 0.25), 1.8, "circulo", true)
	var palma := func() -> Node3D:
		var pa := _g(G_PALMA, {"X": Kit.al_azar(AZUL)}, 0.1, 1)
		pa.rotation.x = -PI / 2.0
		var r := Node3D.new()
		r.add_child(pa)
		return r
	var al_caer := func(pos: Vector3) -> void:
		Kit.estallido(_e(ctx), pos + Vector3(0, 0.1, 0), AZUL, 5, 2.0, 0.25, 0.1, 4.0)
	Kit.lluvia(_e(ctx), p, 2.6, 1.6, 0.09, palma, 6.0, 16.0, Vector3.ZERO, al_caer)


# ================================================================== GATO RUBIO

## Estrellitas amarillas girando sobre la cabeza del enemigo aturdido.
## (El golpe, la energía del garrote, la estela, la onda de polvo y las grietas los pone golpe_arma.gd.)
static func garrotazo(ctx: Dictionary) -> void:
	var obj = ctx["principal"]
	if obj == null or not is_instance_valid(obj):
		return
	Kit.estallido(_e(ctx), _pecho(obj, 1.2), RAYO, 16, 3.5, 0.35, 0.12)
	# estrellitas de aturdido girando sobre la cabeza (en el propio juego y en los demás)
	for i in 3:
		var estrella := _g(G_ESTRELLA, {"X": RAYO[i % RAYO.size()]}, 0.07, 1)
		Kit.sobre_cabeza(obj, estrella, 1.6, _alto(obj) + 0.35 + 0.05 * i, 0.0, 0.4)


## Tres golpes con nubecitas de polvo y un "¡POW!" de cubitos en el último.
static func golpe_de_pandilla(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	for i in 3:
		_tras(ctx, i * 0.3, func() -> void:
			var obj: Node3D = ctx["principal"]
			var p: Vector3 = obj.global_position if obj != null and is_instance_valid(obj) else q.global_position + ctx["dir"] * 1.2
			Kit.corte_arco(_e(ctx), q.global_position, ctx["dir"], 1.1, -0.9, 0.9, [Color(0.6, 0.42, 0.22)], 0.18, 1.0, 1, 0.13, [0.9, -0.9, 0.0][i])
			Kit.nube(_e(ctx), p + Vector3(0, 0.6, 0), 0.6, POLVO, 0.5, 0.6, 8, 0.3)
			if i == 2:
				var pow := _g(G_POW, {"X": Color(1.0, 0.85, 0.2)}, 0.09, 2)
				Kit.sobre_cabeza(obj if obj != null and is_instance_valid(obj) else q, pow, 0.9, 2.4, 0.4))


## El garrote deja un círculo de polvo café y hojas de diario volando.
static func remolino_callejero(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur: float = float(ctx["mec"].get("duracion", 4))
	var m := _modelo(q)
	var r0 := m.rotation.y
	var giro := Kit.animado(q, q.global_position, dur)
	giro.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void: m.rotation.y = r0 + TAU * f * dur * 1.5
	giro.al_final = func(_n: Kit.Animado) -> void: m.rotation.y = r0
	var a := Kit.animado(q, q.global_position, dur)
	var acum := [0.0]
	a.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		n.position = Vector3.ZERO
		acum[0] += dt
		if acum[0] > 0.12:
			acum[0] = 0.0
			Kit.corte_arco(_e(ctx), q.global_position, Vector3(sin(f * 40.0), 0, cos(f * 40.0)), 2.0, 0.0, 1.6, [Color(0.6, 0.42, 0.22), POLVO[1]], 0.3, 0.7, 2, 0.15)
	Kit.marca_suelo(_e(ctx), q.global_position, 2.4, Color(0.55, 0.4, 0.25, 0.45), dur, "circulo", false)
	var hojas := []
	for i in 7:
		var hoja := Kit.vox([[0, 0, 0, 4, 5, 1, Color(0.93, 0.92, 0.86)], [1, 3, 0, 2, 1, 1, Color(0.4, 0.4, 0.42)], [1, 1, 0, 2, 1, 1, Color(0.55, 0.55, 0.57)]], 0.06, false)
		hojas.append(hoja)
	_orbita(q, _e(ctx), hojas, dur, 1.9, 1.0, 0.8, 0.5)


## Puñado de arena de cubitos beige que se esparce en la cara del enemigo.
static func arena_a_los_ojos(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var obj: Node3D = ctx["principal"]
	var cara: Vector3 = obj.global_position + Vector3(0, _alto(obj) * 0.8, 0) if obj != null and is_instance_valid(obj) else _pecho(q, 1.3) + ctx["dir"] * 2.5
	var p := Kit.particulas(_e(ctx), _pecho(q, 1.0) + ctx["dir"] * 0.4, 3.0, 0.5)
	for i in 30:
		var v := (cara - p.global_position) * randf_range(2.0, 2.8) + Vector3(randf_range(-1, 1), randf_range(0, 1.5), randf_range(-1, 1))
		p.agregar(Vector3.ZERO, v, Kit.al_azar(BEIGE), 0.09, 0.45)
	_tras(ctx, 0.35, func() -> void: Kit.estallido(_e(ctx), cara, BEIGE, 26, 2.5, 0.7, 0.09, 1.0, 0.1))


## Lata plateada que rebota haciendo chispas y suelta sardinitas al final.
static func lata_de_sardinas(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var total: int = int(ctx["mec"].get("rebotes", 2)) + 1
	var cuenta := [0]
	ctx["al_saltar"] = func(desde: Vector3, obj: Node3D, n: int) -> void:
		var a := desde + Vector3(0, 1.0, 0) if n > 0 else _pecho(q, 1.0)
		var lata := Kit.vox([[-1, 0, -1, 3, 3, 3, PLATA[0]], [-1, 3, -1, 3, 1, 3, PLATA[2]], [-1, 1, -1, 3, 1, 3, Color(0.35, 0.55, 0.85)]], 0.09)
		var rebote := func() -> void:
			Kit.estallido(_e(ctx), _pecho(obj, 1.0), RAYO + [BLANCO], 10, 3.0, 0.25, 0.08, 4.0)
			cuenta[0] += 1
			if cuenta[0] >= total or n == total - 1:
				for i in 5:
					var pez := _g(G_PEZ, {"X": PLATA[0], "k": Color(0.1, 0.1, 0.15)}, 0.05, 1)
					Kit.proyectil(_e(ctx), pez, _pecho(obj, 1.0), obj.global_position + Vector3(randf_range(-1.2, 1.2), 0.1, randf_range(-1.2, 1.2)), 5.0, [], Callable(), 0.9, Vector3(0, 0, 8))
		Kit.proyectil(_e(ctx), lata, a, _pecho(obj, 1.0), 18.0, [], rebote, 0.8, Vector3(10, 0, 6))
	if ctx["principal"] == null:
		var lata2 := Kit.vox([[-1, 0, -1, 3, 3, 3, PLATA[0]], [-1, 1, -1, 3, 1, 3, Color(0.35, 0.55, 0.85)]], 0.09)
		Kit.proyectil(_e(ctx), lata2, _pecho(q, 1.0), q.global_position + ctx["dir"] * 5.0, 14.0, [], Callable(), 1.0, Vector3(10, 0, 6))


## Dos gatos callejeros de vóxeles que saltan desde un tarro de basura.
static func pandilla(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var tarro_pos: Vector3 = q.global_position - ctx["dir"] * 1.2 + Vector3(ctx["dir"].z, 0, -ctx["dir"].x) * 1.0
	var gris := Color(0.5, 0.55, 0.52)
	var tarro := Kit.vox([[-3, 0, -3, 6, 8, 6, gris], [-3, 2, -3, 6, 1, 6, gris.darkened(0.2)], [-3, 5, -3, 6, 1, 6, gris.darkened(0.2)]], 0.1)
	var tapa := Kit.vox([[-4, 0, -4, 8, 1, 8, gris.lightened(0.15)], [-1, 1, -1, 2, 1, 2, gris]], 0.1)
	var a := Kit.animado(_e(ctx), tarro_pos, 3.0)
	a.add_child(tarro)
	a.add_child(tapa)
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		var t := f * 3.0
		tapa.position = Vector3(0.3 * sin(t * 30.0) * float(t < 0.3), 0.8 + (maxf(0.0, t - 0.3) * 6.0 - 9.0 * pow(maxf(0.0, t - 0.3), 2.0)), 0)
		tapa.rotation.z = maxf(0.0, t - 0.3) * 5.0
		var s := clampf(t * 8.0, 0.0, 1.0) * clampf((3.0 - t) * 3.0, 0.0, 1.0)
		tarro.scale = Vector3.ONE * maxf(0.01, s)
		tapa.visible = t < 1.4
	ctx["crear_invocacion"] = func(i: int) -> Node3D:
		var raiz := Node3D.new()
		var mods := Node3D.new()
		Razas.cargar_modelos("gato_gato_rubio" if i == 0 else "gato_gato_negro", mods)
		mods.scale = Vector3.ONE * 0.65
		raiz.add_child(mods)
		var b := Kit.animado(raiz, Vector3.ZERO, 0.7)
		b.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
			mods.position = Vector3(0, 1.6 * sin(f * PI) + 0.8 * (1.0 - f), 0)
		_tras(ctx, 0.01, func() -> void:
			if is_instance_valid(raiz) and raiz.get_parent() is Node3D:
				(raiz.get_parent() as Node3D).global_position = tarro_pos)
		return raiz
	ctx["golpe_invocacion"] = func(_nodo: Node3D, obj: Node3D) -> void:
		Kit.nube(_e(ctx), obj.global_position + Vector3(0, 0.5, 0), 0.5, POLVO, 0.4, 0.4, 6, 0.25)


## Rodada con nubecita de polvo y un brillo blanco en el último momento.
static func esquive(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var m := _modelo(q)
	var a := Kit.animado(q, q.global_position, 0.35)
	var eje = Vector3(ctx["dir"].z, 0, -ctx["dir"].x).normalized()
	a.paso = func(_n: Kit.Animado, f: float, _dt: float) -> void:
		m.rotation.x = TAU * f
	a.al_final = func(_n: Kit.Animado) -> void:
		m.rotation.x = 0.0
		Kit.destello(_e(ctx), _pecho(q, 0.9), Color(1, 1, 1, 0.8), 1.4, 0.2)
		Kit.estallido(_e(ctx), _pecho(q, 0.9), [BLANCO], 10, 3.0, 0.25, 0.08, 0.0, 0.0)
	Kit.nube(_e(ctx), q.global_position + Vector3(0, 0.3, 0), 0.7, POLVO, 0.6, 0.4, 10, 0.3)
	Kit.estela(q, _e(ctx), POLVO, 0.35, 0.03, 0.3, 0.18, 0.4)


## Pescado de vóxeles que se come en tres mordiscos; corazones verdes suben.
static func bocadillo(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur: float = float(ctx["mec"].get("duracion", 3))
	var pez := _g(G_PEZ, {"X": Color(0.55, 0.7, 0.85), "k": Color(0.1, 0.1, 0.15)}, 0.1, 2)
	var a := Kit.animado(q, q.global_position, dur)
	var c := Kit.Cartel.new()
	c.add_child(pez)
	a.add_child(c)
	a.paso = func(n: Kit.Animado, f: float, _dt: float) -> void:
		n.position = Vector3(0, 1.45, 0) + Vector3(sin(_modelo(q).rotation.y), 0, cos(_modelo(q).rotation.y)) * 0.55
		var mordiscos := mini(3, int(f * 3.6))
		pez.scale = Vector3(1.0 - mordiscos * 0.3, 1, 1)
		pez.position.x = -0.15 * mordiscos
		c.visible = mordiscos < 3
	for i in 3:
		_tras(ctx, 0.3 + i * dur / 3.6, func() -> void:
			Kit.estallido(_e(ctx), _pecho(q, 1.45), [Color(0.55, 0.7, 0.85), BLANCO], 6, 1.5, 0.3, 0.07, 6.0))
	for i in 7:
		_tras(ctx, i * dur / 7.0, func() -> void:
			var cor := _g(G_CORAZON, {"X": Color(0.45, 0.95, 0.45)}, 0.07, 1)
			var ang := randf() * TAU
			var b := q.global_position + Vector3(cos(ang) * 0.6, 1.0, sin(ang) * 0.6)
			var r := Kit.Cartel.new()
			r.add_child(cor)
			Kit.proyectil(_e(ctx), r, b, b + Vector3(0, 1.8, 0), 1.8))


## Gato de la suerte dorado que saluda sobre la cabeza y monedas girando alrededor.
static func gato_con_suerte(ctx: Dictionary) -> void:
	var q: Node3D = ctx["quien"]
	var dur: float = float(ctx["mec"].get("duracion", 10))
	var col := {"X": ORO[0], "k": Color(0.15, 0.1, 0.05), "o": Color(0.95, 0.3, 0.25)}
	var g1 := _g(G_GATO_SUERTE, col, 0.08, 2)
	var g2 := _g(G_GATO_SUERTE_2, col, 0.08, 2)
	var r := Node3D.new()
	r.add_child(g1)
	r.add_child(g2)
	var s := Kit.sobre_cabeza(q, r, dur, 2.75, 0.0)
	var paso_s := s.paso
	s.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
		paso_s.call(n, f, dt)
		var saluda := fmod(f * dur * 3.0, 1.0) < 0.5
		g1.visible = not saluda
		g2.visible = saluda
	var monedas := []
	for i in 6:
		monedas.append(_g(G_MONEDA, {"X": ORO[2], "o": ORO[1]}, 0.07, 1))
	_orbita(q, _e(ctx), monedas, dur, 1.0, 1.0, 0.6)
