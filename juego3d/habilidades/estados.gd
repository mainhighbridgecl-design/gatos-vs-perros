extends Node3D
class_name Estados
## Efectos de estado sobre cualquier objetivo (jugador, jugador remoto, monstruo o muñeco). Se cuelga como hijo
## "Estados" del objetivo con Estados.de(objetivo). Lleva el tiempo de cada estado, su aspecto (cubitos, sin sangre)
## y lo que el objetivo debe consultar: mult_velocidad(), puede_mover(), puede_atacar(), prob_fallo().
##
##   frenado(valor %)   cubitos de escarcha en los pies; camina más lento
##   congelado          cubo de hielo translúcido alrededor; no se mueve ni ataca
##   aturdido           estrellitas girando sobre la cabeza; no se mueve ni ataca
##   derribado          se tumba de lado; no se mueve ni ataca
##   enredado           enredaderas de cubitos verdes en las piernas; no se mueve (sí ataca)
##   quemado / veneno   llamitas naranjas / burbujas verdes que suben; daño cada 0,5 s (valor = daño total)
##   cegado(valor %)    "?" sobre la cabeza; falla ese % de sus golpes
##   provocado          (el "!" rojo lo dibuja la receta)
##   empujado / atraido se desliza (valor bloques) alejándose / acercándose a `desde`
##   debilitado(valor %) pega menos (flechita gris hacia abajo)   marcado(valor %) recibe más daño (mira roja)
##   escudo             burbuja que absorbe daño (ver escudo())

const SonE := preload("res://juego3d/audio/son.gd")
const Estrellas := preload("res://juego3d/combate/estrellas.gd")
const BLOQUEAN_MOVER := ["congelado", "aturdido", "derribado", "enredado"]
const BLOQUEAN_ATAQUE := ["congelado", "aturdido", "derribado"]
const MALOS := ["frenado", "congelado", "aturdido", "derribado", "enredado", "quemado", "veneno", "cegado", "provocado",
		"debilitado", "marcado"]
const INMUNE_A := ["frenado", "congelado", "aturdido", "derribado", "enredado", "empujado", "atraido"]

var objetivo: Node3D = null
var activos := {}            # tipo -> {hasta, valor, ...}
var _visual := {}            # tipo -> nodo
var _t := 0.0
var escudo_resto := 0.0
var _escudo_hasta := 0.0
var _escudo_nodo: Node3D = null
var _escudo_total := 0.0
var _alto := 2.0
var _rot_base := Vector3.ZERO
var _visual_obj: Node3D = null


static func de(obj: Node3D) -> Estados:
	if obj == null or not is_instance_valid(obj):
		return null
	var e := obj.get_node_or_null("Estados") as Estados
	if e == null:
		e = Estados.new()
		e.name = "Estados"
		e.objetivo = obj
		obj.add_child(e)
	return e


## El estado que tenga (o null) sin crear el nodo.
static func si_hay(obj: Node3D) -> Estados:
	return obj.get_node_or_null("Estados") as Estados if obj != null and is_instance_valid(obj) else null


func _ready() -> void:
	var a = objetivo.get("datos")
	if a is Dictionary and a.has("alto"):
		_alto = float(a["alto"])
	elif objetivo.has_method("cabeza"):
		_alto = objetivo.cabeza().y - objetivo.global_position.y
	_visual_obj = _nodo_visual()
	if _visual_obj != null:
		_rot_base = _visual_obj.rotation


func _ahora() -> float:
	return Time.get_ticks_msec() / 1000.0


func tiene(tipo: String) -> bool:
	return activos.has(tipo) and float(activos[tipo]["hasta"]) > _ahora()


## Aplica un estado `s` segundos. valor: % (frenado, cegado), daño total (quemado, veneno) o bloques (empujado).
func aplicar(tipo: String, s: float, valor := 0.0, desde := Vector3.ZERO, quien: Node = null) -> void:
	if s <= 0.0:
		return
	if tipo in ["derribado", "empujado"] and objetivo.get("inderribable_hasta") != null and float(objetivo.get("inderribable_hasta")) > _ahora():
		return
	if tipo in INMUNE_A and objetivo.get("inmune_hasta") != null and float(objetivo.get("inmune_hasta")) > _ahora():
		return
	var hasta := _ahora() + s
	var d := {"hasta": hasta, "valor": valor, "desde": desde, "quien": quien, "t": 0.0, "dur": s}
	if activos.has(tipo) and tipo in ["quemado", "veneno"]:
		d["valor"] = valor + float(activos[tipo]["valor"]) * maxf(0.0, (float(activos[tipo]["hasta"]) - _ahora()) / float(activos[tipo]["dur"]))
	if tipo == "aturdido" and not activos.has("aturdido"):
		SonE.ef("hab_aturdido", global_position + Vector3(0, 1.5, 0), -3.0)
	activos[tipo] = d
	_crear_visual(tipo)
	_sincronizar_objetivo()


func quitar_malos() -> void:
	for t in activos.keys():
		if t in MALOS:
			activos.erase(t)
			_quitar_visual(t)
	_sincronizar_objetivo()


func mult_velocidad() -> float:
	var m := 1.0
	if tiene("frenado"):
		m *= 1.0 - clampf(float(activos["frenado"]["valor"]) / 100.0, 0.0, 0.9)
	return m


func puede_mover() -> bool:
	for t in BLOQUEAN_MOVER:
		if tiene(t):
			return false
	return true


func puede_atacar() -> bool:
	for t in BLOQUEAN_ATAQUE:
		if tiene(t):
			return false
	return true


## Daño que hace el objetivo (debilitado) y que recibe (marcado).
func mult_danio_hecho() -> float:
	return 1.0 - clampf(float(activos["debilitado"]["valor"]) / 100.0, 0.0, 0.9) if tiene("debilitado") else 1.0


func mult_danio_recibido() -> float:
	return 1.0 + float(activos["marcado"]["valor"]) / 100.0 if tiene("marcado") else 1.0


func prob_fallo() -> float:
	return clampf(float(activos["cegado"]["valor"]) / 100.0, 0.0, 1.0) if tiene("cegado") else 0.0


## Escudo que absorbe `cantidad` de daño por `s` segundos. Burbuja translúcida del color pedido.
func escudo(cantidad: float, s: float, color := Color(1.0, 0.85, 0.35, 0.28), borde := Color(1.0, 0.92, 0.55)) -> void:
	escudo_resto = cantidad
	_escudo_total = cantidad
	_escudo_hasta = _ahora() + s
	if is_instance_valid(_escudo_nodo):
		_escudo_nodo.queue_free()
	_escudo_nodo = Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.25
	sm.height = 2.5
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = Kit.mat_propio(color)
	mi.position.y = _alto * 0.5
	_escudo_nodo.add_child(mi)
	for i in 16:
		var c := Kit.cubo(borde, 0.16)
		var a := TAU * i / 16.0
		c.position = Vector3(cos(a) * 1.25, _alto * 0.5 + sin(a * 2.0) * 0.4, sin(a) * 1.25)
		_escudo_nodo.add_child(c)
	add_child(_escudo_nodo)


## Pasa el daño por el escudo; devuelve lo que queda. Si se gasta, la burbuja se agrieta y desaparece.
func absorber(danio: float) -> float:
	if escudo_resto <= 0.0 or _ahora() > _escudo_hasta:
		return danio
	var usa := minf(escudo_resto, danio)
	escudo_resto -= usa
	if usa > 0.0:
		SonE.ef("bloqueo", global_position + Vector3(0, 1, 0))
	if is_instance_valid(_escudo_nodo):
		_grietas(_escudo_nodo)
		if escudo_resto <= 0.0:
			Kit.estallido(get_tree().current_scene, global_position + Vector3(0, _alto * 0.5, 0),
					[Color(1.0, 0.92, 0.55), Color(1, 1, 1)], 26, 4.0, 0.5)
			_escudo_nodo.queue_free()
	return danio - usa


func _grietas(n: Node3D) -> void:
	# la burbuja se agrieta según cuánto se gastó: se apagan cubos del borde
	var f := escudo_resto / maxf(1.0, _escudo_total)
	var cubos := n.get_children().slice(1)
	for i in cubos.size():
		(cubos[i] as Node3D).visible = float(i) / cubos.size() < f + 0.1


func _process(delta: float) -> void:
	_t += delta
	var ahora := _ahora()
	var cambio := false
	for tipo in activos.keys():
		var d: Dictionary = activos[tipo]
		if float(d["hasta"]) <= ahora:
			activos.erase(tipo)
			_quitar_visual(tipo)
			cambio = true
			continue
		match tipo:
			"quemado", "veneno":
				d["t"] = float(d["t"]) + delta
				if float(d["t"]) >= 0.5:
					d["t"] = 0.0
					var por_tick := float(d["valor"]) / maxf(1.0, float(d["dur"]) / 0.5)
					if por_tick >= 1.0 and objetivo.has_method("recibir_golpe"):
						objetivo.recibir_golpe(int(round(por_tick)))
			"empujado", "atraido":
				var v: Vector3 = objetivo.global_position - Vector3(d["desde"])
				v.y = 0.0
				if v.length() > 0.3:
					var signo := 1.0 if tipo == "empujado" else -1.0
					var paso := v.normalized() * signo * float(d["valor"]) / float(d["dur"]) * delta
					_mover_objetivo(paso)
	if _escudo_hasta > 0.0 and ahora > _escudo_hasta:
		_escudo_hasta = 0.0
		escudo_resto = 0.0
		if is_instance_valid(_escudo_nodo):
			_escudo_nodo.queue_free()
	if is_instance_valid(_escudo_nodo):
		_escudo_nodo.rotation.y += delta * 0.8
	# el hielo sigue al objetivo, el derribo inclina su modelo
	if _visual.has("derribado") and _visual_obj != null:
		_visual_obj.rotation.z = lerp_angle(_visual_obj.rotation.z, PI / 2.2, clampf(12.0 * delta, 0.0, 1.0))
	if cambio:
		_sincronizar_objetivo()


func _mover_objetivo(paso: Vector3) -> void:
	if objetivo is CharacterBody3D:
		(objetivo as CharacterBody3D).move_and_collide(paso)
	else:
		objetivo.global_position += paso


## Propiedades simples que el objetivo puede leer sin conocer esta clase.
func _sincronizar_objetivo() -> void:
	if "mult_estados" in objetivo:
		objetivo.set("mult_estados", mult_velocidad())
	if "puede_mover_estados" in objetivo:
		objetivo.set("puede_mover_estados", puede_mover())
	if "puede_atacar_estados" in objetivo:
		objetivo.set("puede_atacar_estados", puede_atacar())
	if "fallo_estados" in objetivo:
		objetivo.set("fallo_estados", prob_fallo())
	if "mult_danio_estados" in objetivo:
		objetivo.set("mult_danio_estados", mult_danio_hecho())


func _nodo_visual() -> Node3D:
	for p in ["modelo", "_modelo"]:
		var n = objetivo.get(p)
		if n is Node3D:
			return n
	return objetivo


# ------------------------------------------------------------------ aspecto de cada estado

func _crear_visual(tipo: String) -> void:
	if _visual.has(tipo) and is_instance_valid(_visual[tipo]):
		return
	var n: Node3D = null
	match tipo:
		"frenado":
			var a := Kit.aura(self, [Color(0.75, 0.92, 1.0), Color(1, 1, 1)], 600.0, 0.55, 0.4, 0.09, 0.1)
			n = a
		"congelado":
			n = Node3D.new()
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.5, _alto + 0.4, 1.5)
			mi.mesh = bm
			mi.material_override = Kit.mat(Color(0.6, 0.88, 1.0, 0.45))
			mi.position.y = (_alto + 0.4) / 2.0
			n.add_child(mi)
			for i in 10:
				var c := Kit.cubo(Color(0.9, 0.98, 1.0), 0.16)
				c.position = Vector3(randf_range(-0.75, 0.75), randf_range(0.1, _alto + 0.3), [-0.76, 0.76].pick_random())
				n.add_child(c)
			add_child(n)
		"aturdido":
			n = Node3D.new()
			n.position.y = _alto - 1.9
			add_child(n)
			n.add_child(Estrellas.new())
		"derribado":
			n = Node3D.new()
			add_child(n)
		"enredado":
			n = Node3D.new()
			var verdes := [Color(0.28, 0.62, 0.25), Color(0.4, 0.75, 0.3), Color(0.2, 0.48, 0.2)]
			for i in 34:
				var a := i * 0.62
				var c := Kit.cubo(verdes[i % 3], 0.17)
				c.position = Vector3(cos(a) * 0.55, 0.05 + i * 0.035, sin(a) * 0.55)
				n.add_child(c)
			for i in 5:
				var hoja := Kit.cubo(Color(0.5, 0.85, 0.35), 0.14)
				hoja.position = Vector3(cos(i * 1.3) * 0.7, 0.3 + i * 0.22, sin(i * 1.3) * 0.7)
				n.add_child(hoja)
			add_child(n)
		"quemado":
			n = Kit.aura(self, [Color(1.0, 0.55, 0.15), Color(1.0, 0.82, 0.25), Color(0.9, 0.25, 0.1)], 600.0, 0.4, _alto, 0.06, 0.12)
		"veneno":
			n = Kit.aura(self, [Color(0.45, 0.85, 0.3), Color(0.65, 0.95, 0.4), Color(0.3, 0.65, 0.25)], 600.0, 0.4, _alto, 0.08, 0.13)
		"cegado":
			n = _sobre(Kit.glifo(["XXX", "..X", ".XX", ".X.", "...", ".X."], {"X": Color(0.95, 0.95, 1.0)}, 0.11, 2))
		"debilitado":
			n = _sobre(Kit.glifo([".X.", ".X.", "XXX", ".X."], {"X": Color(0.55, 0.55, 0.62)}, 0.1, 2))
			n.position.y = _alto + 0.5
		"marcado":
			n = _sobre(Kit.glifo(["..X..", ".XXX.", "XX.XX", ".XXX.", "..X.."], {"X": Color(0.95, 0.2, 0.18)}, 0.12, 1))
			var gira := Kit.animado(n, n.global_position if n.is_inside_tree() else Vector3.ZERO, 600.0)
			gira.paso = func(_a: Kit.Animado, _f: float, dt: float) -> void: n.get_child(0).rotation.z += dt * 2.0
		"provocado":
			pass                              # el "!" rojo lo pone la receta (Grito de guerra, Provocar)
	if n != null:
		_visual[tipo] = n


func _sobre(g: Node3D) -> Node3D:
	var c := Kit.Cartel.new()
	c.add_child(g)
	c.position.y = _alto + 0.6
	add_child(c)
	return c


func _quitar_visual(tipo: String) -> void:
	if _visual.has(tipo):
		var n = _visual[tipo]
		if is_instance_valid(n):
			n.queue_free()
		_visual.erase(tipo)
	if tipo == "derribado" and _visual_obj != null:
		_visual_obj.rotation.z = _rot_base.z
