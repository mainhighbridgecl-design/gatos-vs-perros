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
##   petrificado        estatua de piedra gris (copia del modelo en la pose del momento); no se mueve, no ataca, no usa
##                      habilidades; si estaba invisible queda a la vista. Al terminar: INMUNE a petrificar 3 s.
##   maldito            nube de chispas moradas y verdes; daño cada 1 s (valor = daño total). Con la pasiva Contagio
##                      (Brujo), cada tic puede petrificar 1 s y, si el maldito cae, la maldición salta a otro cercano.
##   pulgas(valor %)    pulguitas verdes saltando; ataca ese % más lento (mult_cadencia_estados)
##   aterrorizado       carita de fantasma encima; huye (se aleja de `desde` valor bloques) y no ataca
##   eclipsado          no ve el minimapa (lo consulta el HUD del jugador)

const SonE := preload("res://juego3d/audio/son.gd")
const Estrellas := preload("res://juego3d/combate/estrellas.gd")
const BLOQUEAN_MOVER := ["congelado", "aturdido", "derribado", "enredado", "petrificado", "aterrorizado"]
const BLOQUEAN_ATAQUE := ["congelado", "aturdido", "derribado", "petrificado", "aterrorizado"]
const MALOS := ["frenado", "congelado", "aturdido", "derribado", "enredado", "quemado", "veneno", "cegado", "provocado",
		"debilitado", "marcado", "petrificado", "maldito", "pulgas", "aterrorizado", "eclipsado"]
const INMUNE_A := ["frenado", "congelado", "aturdido", "derribado", "enredado", "empujado", "atraido", "petrificado",
		"aterrorizado"]
## Control de estado (pasiva Cazador de almas del Brujo: +10% de daño a quien tenga alguno).
const CONTROL := ["aturdido", "congelado", "petrificado", "derribado", "enredado", "aterrorizado"]
const INMUNE_PETRIFICAR := 3.0       # al terminar una petrificación, no se puede volver a petrificar en 3 s
const PIEDRA := Color(0.58, 0.58, 0.6)
const COLORES_MALDICION := [Color(0.55, 0.25, 0.8), Color(0.4, 0.95, 0.45), Color(0.3, 0.12, 0.45)]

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
var _sin_petrificar_hasta := 0.0
var _salto_maldicion := false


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
	if objetivo.has_method("mult_duracion_estado"):         # cartas del jugador: inmunidades y estados más cortos
		s *= float(objetivo.mult_duracion_estado(tipo))
	if quien != null and is_instance_valid(quien) and quien.has_method("mult_duracion_que_aplica"):
		s *= float(quien.mult_duracion_que_aplica(tipo))
	if s <= 0.0:
		return
	if tipo in ["derribado", "empujado"] and objetivo.get("inderribable_hasta") != null and float(objetivo.get("inderribable_hasta")) > _ahora():
		return
	if tipo in INMUNE_A and objetivo.get("inmune_hasta") != null and float(objetivo.get("inmune_hasta")) > _ahora():
		return
	if tipo == "petrificado":
		if _ahora() < _sin_petrificar_hasta:
			Kit.texto(get_tree().current_scene, global_position + Vector3(0, _alto + 0.6, 0), "Inmune", Color(0.8, 0.8, 0.85), 34, 0.6)
			return
		_revelar()
		if not tiene("petrificado"):
			SonE.ef("impacto_contundente", global_position + Vector3(0, 1, 0), -4.0)
			Kit.estallido(get_tree().current_scene, global_position + Vector3(0, _alto * 0.5, 0),
					[PIEDRA, Color(0.45, 0.45, 0.48), Color(0.75, 0.75, 0.78)], 14, 2.5, 0.45, 0.14, 4.0)
	var hasta := _ahora() + s
	var d := {"hasta": hasta, "valor": valor, "desde": desde, "quien": quien, "t": 0.0, "dur": s}
	if activos.has(tipo) and tipo in ["quemado", "veneno"]:
		d["valor"] = valor + float(activos[tipo]["valor"]) * maxf(0.0, (float(activos[tipo]["hasta"]) - _ahora()) / float(activos[tipo]["dur"]))
	if tipo == "aturdido" and not activos.has("aturdido"):
		SonE.ef("hab_aturdido", global_position + Vector3(0, 1.5, 0), -3.0)
	if tipo == "maldito":
		if activos.has("maldito"):
			d["valor"] = valor + float(activos["maldito"]["valor"]) * maxf(0.0, (float(activos["maldito"]["hasta"]) - _ahora()) / float(activos["maldito"]["dur"]))
		var lz = quien.get("lanzador") if quien != null and is_instance_valid(quien) else null
		d["contagio"] = lz != null and lz.has_method("_pasiva") and lz._pasiva("contagio")
		d["lanzador"] = lz
		_salto_maldicion = false
	if tipo == "aterrorizado" and valor <= 0.0:
		d["valor"] = 2.0
	activos[tipo] = d
	_crear_visual(tipo)
	_sincronizar_objetivo()


func quitar_malos() -> void:
	for t in activos.keys():
		if t in MALOS:
			activos.erase(t)
			_quitar_visual(t)
			if t == "petrificado":
				_fin_petrificado()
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


## ¿Tiene algún control de estado? (Cazador de almas)
func con_control() -> bool:
	for t in CONTROL:
		if tiene(t):
			return true
	return false


## Ataca más lento (Maldición de pulgas): multiplica el tiempo entre ataques.
func mult_cadencia() -> float:
	return 1.0 + clampf(float(activos["pulgas"]["valor"]) / 100.0, 0.0, 2.0) if tiene("pulgas") else 1.0


## Petrificado: si estaba invisible o en sigilo, queda a la vista.
func _revelar() -> void:
	if objetivo.get("invisible") != true:
		return
	var lz = objetivo.get("lanzador")
	if lz != null and lz.has_method("_ponerse_invisible"):
		lz.mejoras.erase("invisible")
		lz.mejoras.erase("primer_golpe")
		lz._ponerse_invisible(false)
	else:
		objetivo.set("invisible", false)
		if _visual_obj != null:
			_visual_obj.visible = true
	Kit.texto(get_tree().current_scene, global_position + Vector3(0, _alto + 0.8, 0), "¡Revelado!", Color(0.85, 0.85, 0.9), 40)


## Se rompe la piedra: cubitos grises y 3 s sin poder volver a petrificarlo.
func _fin_petrificado() -> void:
	_sin_petrificar_hasta = _ahora() + INMUNE_PETRIFICAR
	if is_inside_tree():
		Kit.estallido(get_tree().current_scene, global_position + Vector3(0, _alto * 0.5, 0),
				[PIEDRA, Color(0.45, 0.45, 0.48), Color(0.8, 0.8, 0.82)], 22, 3.5, 0.55, 0.14, 6.0)


## El maldito cayó: con Contagio, la maldición que le quedaba salta al enemigo más cercano (5 bloques).
func _saltar_maldicion() -> void:
	if _salto_maldicion or not activos.has("maldito"):
		return
	_salto_maldicion = true
	var d: Dictionary = activos["maldito"]
	var lz = d.get("lanzador")
	var quien = d.get("quien")
	if not bool(d.get("contagio", false)) or lz == null or not is_instance_valid(lz) or quien == null or not is_instance_valid(quien):
		return
	var resto := maxf(0.0, float(d["hasta"]) - _ahora())
	if resto < 0.5:
		return
	var mejor: Node3D = null
	for o in lz.en_circulo(global_position, 5.0, quien):
		if o != objetivo and is_instance_valid(o) and o.get("ko") != true and (mejor == null or
				o.global_position.distance_to(global_position) < mejor.global_position.distance_to(global_position)):
			mejor = o
	if mejor == null:
		return
	var valor := float(d["valor"]) * resto / float(d["dur"])
	Kit.rayo(get_tree().current_scene, global_position + Vector3(0, 1, 0), mejor.global_position + Vector3(0, 1, 0), COLORES_MALDICION, 0.3, 0.4, 0.1)
	Estados.de(mejor).aplicar("maldito", resto, valor, global_position, quien)
	lz._brilla("contagio")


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
			if tipo == "petrificado":
				_fin_petrificado()
			cambio = true
			continue
		match tipo:
			"maldito":
				if objetivo.get("ko") == true or (objetivo.get("vida") != null and float(objetivo.get("vida")) <= 0.0):
					_saltar_maldicion()
					continue
				d["t"] = float(d["t"]) + delta
				if float(d["t"]) >= 1.0:
					d["t"] = 0.0
					var por_tic := float(d["valor"]) / maxf(1.0, float(d["dur"]))
					if por_tic >= 1.0 and objetivo.has_method("recibir_golpe"):
						objetivo.recibir_golpe(int(round(por_tic)))
					if bool(d.get("contagio", false)) and randf() < 0.15 and not tiene("petrificado"):
						aplicar("petrificado", 1.0, 0.0, Vector3(d["desde"]), d.get("quien"))
						var lz = d.get("lanzador")
						if lz != null and is_instance_valid(lz):
							lz._brilla("contagio")
					if objetivo.get("ko") == true or (objetivo.get("vida") != null and float(objetivo.get("vida")) <= 0.0):
						_saltar_maldicion()
			"quemado", "veneno":
				d["t"] = float(d["t"]) + delta
				if float(d["t"]) >= 0.5:
					d["t"] = 0.0
					var por_tick := float(d["valor"]) / maxf(1.0, float(d["dur"]) / 0.5)
					if por_tick >= 1.0 and objetivo.has_method("recibir_golpe"):
						objetivo.recibir_golpe(int(round(por_tick)))
			"empujado", "atraido", "aterrorizado":
				var v: Vector3 = objetivo.global_position - Vector3(d["desde"])
				v.y = 0.0
				if v.length() > 0.3:
					var signo := -1.0 if tipo == "atraido" else 1.0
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
	if objetivo.has_method("recibir_golpe_bot"):
		objetivo.set("_p", objetivo.get("_p") + paso)      # bot: se mueve por su posición
	elif objetivo is CharacterBody3D:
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
	if "mult_cadencia_estados" in objetivo:
		objetivo.set("mult_cadencia_estados", mult_cadencia())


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
		"petrificado":
			# estatua: copia opaca gris del modelo en la pose del momento, un poco más grande para taparlo
			n = Node3D.new()
			if _visual_obj != null and _visual_obj != objetivo:
				var est := Kit.silueta(_visual_obj, PIEDRA)
				var piedra := Kit.mat(PIEDRA)              # opaca: estatua, no fantasma
				for mi in est.get_children():
					(mi as MeshInstance3D).material_override = piedra
				est.scale = Vector3.ONE * 1.05
				est.position.y = -0.03
				_visual_obj.add_child(est)
				n.set_meta("estatua", est)
			for i in 8:
				var g := Kit.cubo([Color(0.42, 0.42, 0.45), Color(0.7, 0.7, 0.72)][i % 2], 0.12)
				var a := TAU * i / 8.0
				g.position = Vector3(cos(a) * 0.55, randf_range(0.1, _alto * 0.8), sin(a) * 0.55)
				n.add_child(g)
			add_child(n)
		"maldito":
			n = Kit.aura(self, COLORES_MALDICION, 600.0, 0.45, _alto, 0.1, 0.11)
		"pulgas":
			n = Kit.aura(self, [Color(0.35, 0.85, 0.3), Color(0.2, 0.55, 0.2)], 600.0, 0.35, 0.6, 0.06, 0.07)
			n.position.y = _alto - 0.7
		"aterrorizado":
			n = _sobre(Kit.glifo([".XXX.", "X.X.X", "XXXXX", "XXXXX", "X.X.X"], {"X": Color(0.75, 0.95, 1.0)}, 0.1, 2))
		"eclipsado":
			pass                              # lo dibuja la receta (Eclipse); el HUD esconde el minimapa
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
			if n.has_meta("estatua") and is_instance_valid(n.get_meta("estatua")):
				(n.get_meta("estatua") as Node).queue_free()
			n.queue_free()
		_visual.erase(tipo)
	if tipo == "derribado" and _visual_obj != null:
		_visual_obj.rotation.z = _rot_base.z


## Si el objetivo desaparece maldito (monstruo derrotado), la maldición alcanza a saltar (Contagio).
func _exit_tree() -> void:
	if activos.has("maldito") and not _salto_maldicion:
		var lz = activos["maldito"].get("lanzador")
		if lz != null and is_instance_valid(lz) and lz.is_inside_tree():
			_saltar_maldicion()
