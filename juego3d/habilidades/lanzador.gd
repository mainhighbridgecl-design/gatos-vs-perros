extends Node
class_name Lanzador
## Lanza las habilidades activas del jugador (juego/datos/habilidades.json, campo "mecanica").
## - Maná (se recupera 2% por segundo; la Esfinge +10% de máximo y +1 por segundo), enfriamientos por habilidad.
## - Elige objetivos según la forma (círculo, cono, línea, proyectil, área, cadena...), aplica daño, estados,
##   curas, escudos, movimientos, mejoras, invocaciones y trampas, con los tiempos del efecto visual.
## - El aspecto lo pone la receta de cada habilidad (Recetas); este archivo solo hace la mecánica.
## - El mismo motor corre en modo "solo visual" para los lanzamientos de otros jugadores (lo que llega por red):
##   dibuja todo igual pero no hace daño ni mueve a nadie.
## Daño = % del texto × valores()["poder"] × mejora(id) (rango) × mejoras activas; crítico igual que el ataque.

const Elementos := preload("res://juego3d/combate/elementos.gd")

signal mana_cambiado(actual: int, maximo: int)
signal fallo(slot: int)                       # sin maná, en enfriamiento o sin objetivo: el slot tiembla
signal lanzada(id: String, datos: Dictionary)  # para la red: {x, z, dx, dz, px, pz}

const GolpeArma := preload("res://juego3d/habilidades/golpe_arma.gd")
const Son := preload("res://juego3d/audio/son.gd")
const VEL_PROYECTIL := 16.0
## MANÁ (para que sea un límite para todas las clases, también para los magos):
##   costo  = maná de la habilidad × (1 + nivel / 25)     (×1 a nivel 1, ×2 a nivel 25, ×3 a nivel 50)
##   regeneración = 3 + 0,12 × nivel por segundo (no depende del máximo: más maná es más reserva, no más recarga);
##   en combate (los últimos COMBATE s lanzó, pegó o le pegaron) regenera la mitad.
const REGEN_BASE := 3.0
const REGEN_POR_NIVEL := 0.12
const COMBATE := 4.0
const REGEN_EN_COMBATE := 0.5
const ANCHO_LINEA := 0.8
const RADIO_DEFECTO := 0.4

var jugador: Node3D = null                    # CharacterBody3D del jugador local
var progreso: Progresion = null
var mundo: Node = null                        # Mundo3D (suelo para teletransportes)
var _combate_hasta := 0.0                     # hasta cuándo cuenta como "en combate" (regenera menos maná)
var mana := -1.0
var enfriamientos := {}                       # id -> segundos que faltan
var enfriamiento_total := {}                  # id -> duración total (para el reloj del slot)
var mejoras := {}                             # clave -> {valor, hasta}
var _curas := []                              # [cantidad por segundo, hasta, acumulado]
var _invisible_nodo: Node3D = null


func _ahora() -> float:
	return Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	set_process(true)


# ------------------------------------------------------------------ maná y enfriamientos

func mana_max() -> float:
	if progreso == null:
		return 200.0
	return float(progreso.valores()["mana_max"])   # incluye el +10% de la Esfinge (Progresion.bonos_pasivas)


## Maná por segundo ahora (Energía sin fin ×1,15, Esfinge +1; la mitad en combate).
func regen_mana() -> float:
	var r := (REGEN_BASE + REGEN_POR_NIVEL * progreso.nivel) * (1.15 if _pasiva("energia_sin_fin") else 1.0)
	r += 1.0 if progreso.raza == "esfinge" else 0.0
	if Time.get_ticks_msec() / 1000.0 < _combate_hasta:
		r *= REGEN_EN_COMBATE
	return r


## Costo real de una habilidad (sube con el nivel).
const MULT_COSTO := 1.5      # el maná se gasta más rápido (pedido del dueño, dic 2026)


static func costo_mana(base: float, nivel: int) -> float:
	return roundf(base * MULT_COSTO * (1.0 + nivel / 25.0))


func en_combate() -> void:
	_combate_hasta = Time.get_ticks_msec() / 1000.0 + COMBATE


func _process(delta: float) -> void:
	if progreso == null:
		return
	var mm := mana_max()
	if mana < 0.0:
		mana = mm
	var antes := int(mana)
	var regen := regen_mana()
	mana = minf(mm, mana + regen * delta)
	if int(mana) != antes:
		mana_cambiado.emit(int(mana), int(mm))
	for id in enfriamientos.keys():
		enfriamientos[id] = float(enfriamientos[id]) - delta
		if float(enfriamientos[id]) <= 0.0:
			enfriamientos.erase(id)
	var ahora := _ahora()
	for k in mejoras.keys():
		if float(mejoras[k]["hasta"]) <= ahora:
			mejoras.erase(k)
			_fin_mejora(k)
	var i := _curas.size() - 1
	while i >= 0:
		var c: Array = _curas[i]
		c[2] = float(c[2]) + float(c[0]) * delta
		if float(c[2]) >= 1.0:
			var n := int(c[2])
			c[2] = float(c[2]) - n
			jugador.curar(n)
		if float(c[1]) <= ahora:
			_curas.remove_at(i)
		i -= 1


## [segundos que faltan, total] del enfriamiento de la activa del slot.
func enfriamiento_slot(slot: int) -> Array:
	var id: String = progreso.activas[slot] if progreso else ""
	if id == "" or not enfriamientos.has(id):
		return [0.0, 1.0]
	return [float(enfriamientos[id]), float(enfriamiento_total.get(id, 1.0))]


# ------------------------------------------------------------------ mejoras activas (buffs)

func mejora_valor(clave: String) -> float:
	if mejoras.has(clave) and float(mejoras[clave]["hasta"]) > _ahora():
		return float(mejoras[clave]["valor"])
	return 0.0


func mult_ataque() -> float:
	return 1.0 + mejora_valor("velocidad_ataque") / 100.0


func mult_movimiento() -> float:
	return 1.0 + mejora_valor("velocidad") / 100.0


func _poner_mejoras(m: Dictionary, s: float) -> void:
	for k in m:
		mejoras[k] = {"valor": float(m[k]), "hasta": _ahora() + s}
		match k:
			"invisible":
				_ponerse_invisible(true)
			"inderribable":
				jugador.inderribable_hasta = _ahora() + s
			"inmune":
				jugador.inmune_hasta = _ahora() + s


func _fin_mejora(k: String) -> void:
	if k == "invisible":
		_ponerse_invisible(false)


## El ataque básico pasa por aquí: mejoras de daño, primer golpe invisible, veneno, crítico seguro, 2º objetivo.
func al_atacar(obj: Node3D, danio: int) -> int:
	en_combate()
	var d := float(danio)
	d *= 1.0 + mejora_valor("danio") / 100.0
	if mejora_valor("critico") >= 100.0:
		d *= float(progreso.valores()["danio_critico"]) if progreso else 1.5
	if mejora_valor("primer_golpe") > 0.0:
		d *= 1.0 + mejora_valor("primer_golpe") / 100.0
		mejoras.erase("primer_golpe")
		mejoras.erase("invisible")
		_ponerse_invisible(false)
	if mejora_valor("veneno_golpes") > 0.0:
		var e := Estados.de(obj)
		if e:
			e.aplicar("veneno", 4.0, mejora_valor("veneno_golpes") / 100.0 * _poder())
		Kit.estallido(_escena(), obj.global_position + Vector3(0, 1.2, 0), [Color(0.45, 0.85, 0.3), Color(0.65, 0.95, 0.4)], 8, 1.5, 0.6, 0.12, 2.0, 0.6)
	if mejora_valor("objetivos_extra") > 0.0:
		var otro := _mas_cercano(obj.global_position, 2.5, [obj])
		if otro:
			_golpe_directo(otro, int(d))
	if mejoras.has("invisible"):
		mejoras.erase("invisible")
		_ponerse_invisible(false)
	if mejora_valor("cura_golpe") > 0.0:
		jugador.curar(int(jugador.vida_max() * mejora_valor("cura_golpe") / 100.0))
	var em := Estados.si_hay(obj)
	if em:
		d *= em.mult_danio_recibido()
		d *= _cazador_de_almas(em)
	return int(round(d))


## Pasiva de raza del Brujo (Labrador): +10% de daño a quien tenga un control de estado.
func _cazador_de_almas(est: Estados) -> float:
	if est == null or progreso == null or progreso.raza != "labrador" or not est.con_control():
		return 1.0
	_brilla_raza()
	return 1.1


## Brillo de la pasiva de raza (no está en los slots hexagonales).
func _brilla_raza() -> void:
	var ahora := _ahora()
	if float(_ultimo_brillo.get("__raza", 0.0)) > ahora - 1.0:
		return
	_ultimo_brillo["__raza"] = ahora
	Recetas.brillo_pasiva(jugador, str(progreso.pasiva_raza().get("icono", "")))


## ¿Es un hechizo de la rama Sombra? (Oscuridad profunda)
func _de_sombra(id: String) -> bool:
	return id in ["labrador__orbe_sombrio", "labrador__garras_del_abismo", "labrador__eclipse"]


## El daño que recibe el jugador pasa por aquí: invulnerable, esquive, bloqueo, defensa, escudo, sin KO.
func al_recibir(danio: int) -> int:
	en_combate()
	var d := float(danio)
	var cabeza := jugador.global_position + Vector3(0, 2.3, 0)
	if mejora_valor("invulnerable") > 0.0:
		return 0
	if mejora_valor("esquivar_proximo") > 0.0:
		mejoras.erase("esquivar_proximo")
		Kit.texto(_escena(), cabeza, "¡Esquivado!", Color(1, 1, 1), 48)
		Kit.destello(_escena(), jugador.global_position + Vector3(0, 1, 0), Color(1, 1, 1, 0.7), 1.4, 0.2)
		return 0
	if mejora_valor("esquivar") > 0.0 and randf() < mejora_valor("esquivar") / 100.0:
		Kit.texto(_escena(), cabeza, "¡Esquivado!", Color(1, 1, 1), 48)
		return 0
	if progreso and progreso.raza == "siames" and randf() < 0.08:
		Kit.texto(_escena(), cabeza, "¡Esquivado!", Color(1, 1, 1), 48)
		return 0
	d *= 1.0 - mejora_valor("bloqueo") / 100.0
	if _pasiva("bloqueo") and randf() < 0.2:
		d *= 0.5
		_brilla("bloqueo")
		Son.ef("bloqueo", jugador.global_position + Vector3(0, 1, 0))
	d *= 1.0 - mejora_valor("defensa") / 200.0
	if mejora_valor("bloqueo") > 0.0:
		Son.ef("bloqueo", jugador.global_position + Vector3(0, 1, 0))
		Kit.estallido(_escena(), jugador.global_position + Vector3(0, 1.2, 0) + _frente() * 0.9,
				[Color(1, 0.9, 0.5), Color(1, 1, 1)], 10, 3.0, 0.3, 0.1)
	var e := Estados.si_hay(jugador)
	if e:
		d = e.absorber(d)
	if mejora_valor("sin_ko") > 0.0 and jugador.vida >= 0.0 and d >= jugador.vida:
		d = maxf(0.0, jugador.vida - 1.0)
	return int(round(d))


func _ponerse_invisible(si: bool) -> void:
	jugador.invisible = si
	jugador.modelo.visible = not si
	if si:
		if is_instance_valid(_invisible_nodo):
			_invisible_nodo.queue_free()
		_invisible_nodo = Recetas.cuerpo_invisible(jugador)
	else:
		if is_instance_valid(_invisible_nodo):
			_invisible_nodo.queue_free()
		_invisible_nodo = null


# ------------------------------------------------------------------ pasivas equipadas (las que actúan en un momento)

var _hechizos := 0
var _ultimo_brillo := {}


func _pasiva(slug: String) -> bool:
	if progreso == null:
		return false
	for id in progreso.pasivas:
		if str(id).ends_with("__" + slug):
			return true
	return false


## La pasiva actuó: su icono hexagonal brilla un instante sobre la cabeza (como mucho una vez por segundo).
func _brilla(slug: String) -> void:
	var ahora := _ahora()
	if float(_ultimo_brillo.get(slug, 0.0)) > ahora - 1.0:
		return
	_ultimo_brillo[slug] = ahora
	for id in progreso.pasivas:
		if str(id).ends_with("__" + slug):
			Recetas.brillo_pasiva(jugador, str(progreso.habilidad(id).get("icono", "")))
			return


# ------------------------------------------------------------------ lanzar

## Lanza la activa del slot (0..3). Devuelve si se lanzó; si no, el slot tiembla.
func lanzar_slot(slot: int) -> bool:
	if progreso == null:
		return false
	var id: String = progreso.activas[slot]
	if id == "" or jugador.ko or jugador.control_externo or not jugador.puede_atacar_estados:
		fallo.emit(slot)
		Son.ef("ui_error")
		return false
	var h := progreso.habilidad(id)
	var mec: Dictionary = h.get("mecanica", {})
	var costo := costo_mana(float(h.get("mana", 0)), progreso.nivel)
	if enfriamientos.has(id) or mana < costo or mec.is_empty():
		fallo.emit(slot)
		Son.ef("ui_error")
		return false
	if mec.has("revive") and _aliado_ko(float(mec.get("alcance", 5))) == null:
		Kit.texto(_escena(), jugador.global_position + Vector3(0, 2.4, 0), "No hay aliados KO cerca", Color(1, 0.6, 0.55), 40)
		fallo.emit(slot)
		Son.ef("ui_error")
		return false
	en_combate()
	if _pasiva("sobrecarga"):
		_hechizos += 1
		if _hechizos > 5:
			_hechizos = 0
			costo = 0.0
			_brilla("sobrecarga")
	mana -= costo
	mana_cambiado.emit(int(mana), int(mana_max()))
	var enf := float(h.get("enfriamiento", 1))
	if _pasiva("siete_oficios"):
		enf *= 0.9
	if _pasiva("disciplina") and (id.ends_with("__silbato") or id.ends_with("__persecucion")):
		enf *= 0.85
		_brilla("disciplina")
	enfriamientos[id] = enf
	enfriamiento_total[id] = enf
	ejecutar(jugador, id, mec, false)
	return true


## Motor común: arma el contexto, llama a la receta visual y hace la mecánica (si no es solo_visual).
## quien = el que lanza (jugador local o remoto). dir_red / punto_red: lo que mandó el otro jugador.
func ejecutar(quien: Node3D, id: String, mec: Dictionary, solo_visual: bool, dir_red := Vector3.ZERO,
		punto_red := Vector3.INF) -> Dictionary:
	var desde := quien.global_position
	var forma := str(mec.get("forma", "propio"))
	var alcance := float(mec.get("alcance", 0.0))
	var radio := float(mec.get("radio", 0.0))
	# las habilidades salen hacia donde mira el MODELO del personaje (no la cámara) y solo eligen objetivos delante
	# (cono frontal); si el jugador está quieto y no hay nadie delante, se gira al más cercano dentro del alcance
	var es_jugador: bool = quien == jugador and jugador.has_method("frente_modelo")
	var frente: Vector3 = jugador.frente_modelo() if es_jugador else _frente_de(quien)
	var dir := dir_red if dir_red != Vector3.ZERO else frente
	var principal: Node3D = null
	var r_busca := maxf(alcance + radio, 2.0) + 0.5
	if not solo_visual and forma in ["proyectil", "linea", "cono", "area", "objetivo", "cadena", "carga", "muro", "trampa", "invocar"]:
		principal = _mas_cercano(desde, r_busca, [], quien, frente)
		if principal == null and es_jugador and not jugador._moviendo and not jugador.en_primera_persona():
			principal = _mas_cercano(desde, r_busca, [], quien)
		if principal:
			var hacia := principal.global_position - desde
			hacia.y = 0.0
			if hacia.length() > 0.05:
				dir = hacia.normalized()
				if es_jugador:
					jugador._angulo = atan2(dir.x, dir.z)
					jugador.modelo.rotation.y = jugador._angulo
	elif solo_visual:
		principal = _mas_cercano(desde, r_busca, [], quien, dir)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(0, 0, 1)
	var punto := desde + dir * alcance
	if punto_red != Vector3.INF:
		punto = punto_red
	elif principal and forma in ["area", "objetivo", "invocar"]:
		punto = principal.global_position
	if forma == "circulo" and not mec.has("mov"):
		punto = desde
	punto.y = _suelo(punto, desde.y)
	var ctx := {
		"id": id, "mec": mec, "quien": quien, "desde": desde, "dir": dir, "punto": punto, "principal": principal,
		"escena": _escena(), "solo_visual": solo_visual, "lanzador": self, "t_impacto": 0.0,
		"objetivos": [], "color": Color.WHITE,
	}
	# tiempo hasta el impacto (la receta lo usa para que el golpe coincida con lo que se ve)
	var retraso := float(mec.get("retraso", 0.0))
	match forma:
		"proyectil":
			var hasta := _impacto_linea(desde, dir, alcance, quien)
			ctx["punto"] = hasta[0]
			ctx["principal"] = hasta[1]
			ctx["t_impacto"] = retraso + desde.distance_to(hasta[0]) / VEL_PROYECTIL
		_:
			ctx["t_impacto"] = retraso
	if forma == "aliado":
		ctx["aliado"] = aliado_para(mec, quien)
		if ctx["aliado"] != null:
			ctx["punto"] = (ctx["aliado"] as Node3D).global_position
	if mec.get("mov", {}).get("tipo", "") == "detras" and principal:
		var v := _plano(principal.global_position - desde).normalized()
		ctx["destino"] = principal.global_position + v * (_radio(principal) + 0.9)
	if not solo_visual:
		# el aviso al servidor va antes que cualquier golpe (algunos son inmediatos)
		lanzada.emit(id, {"x": desde.x, "z": desde.z, "dx": ctx["dir"].x, "dz": ctx["dir"].z,
			"px": ctx["punto"].x, "pz": ctx["punto"].z})
	_sonidos_al_lanzar(quien, id, mec)
	# habilidades de arma: el personaje anima el golpe (o el lanzamiento) con el efecto en el arma, y la receta y el
	# daño esperan al cuadro del golpe (golpe_arma.gd); las que mueven al personaje ya llegan a tiempo
	var espera := GolpeArma.empezar(quien, id, mec, ctx)
	if espera > 0.0:
		_despues(espera, func() -> void:
			if is_instance_valid(quien):
				Recetas.dibujar(id, ctx)
				_mecanica(ctx))
	else:
		Recetas.dibujar(id, ctx)
		_mecanica(ctx)
	return ctx


# ------------------------------------------------------------------ mecánica por forma

func _mecanica(ctx: Dictionary) -> void:
	var mec: Dictionary = ctx["mec"]
	var quien: Node3D = ctx["quien"]
	var forma := str(mec.get("forma", "propio"))
	var solo = bool(ctx["solo_visual"])
	var dur := float(mec.get("duracion", 0.0))
	# movimiento del que lanza
	if mec.has("mov") and not solo:
		_mover(ctx)
	elif forma == "carga" and not solo:
		_dash(ctx["dir"], float(mec.get("alcance", 5)), 0.4, 0.0, ctx)
	# mejoras, curas, escudos, maná propios
	if not solo and forma in ["propio", "circulo", "aliado", "area"] and quien == jugador:
		if mec.has("mejora") and forma != "aliado":
			_poner_mejoras(mec["mejora"], maxf(dur, 0.5))
		if mec.has("escudo"):
			if ctx.has("color_escudo"):
				Estados.de(jugador).escudo(float(mec["escudo"]) / 100.0 * jugador.vida_max() * _mejora(ctx), dur, ctx["color_escudo"], ctx["borde_escudo"])
			else:
				Estados.de(jugador).escudo(float(mec["escudo"]) / 100.0 * jugador.vida_max() * _mejora(ctx), dur)
		if mec.has("cura_s") and forma == "propio":
			_curas.append([float(mec["cura_s"]) / 100.0 * jugador.vida_max() * _mejora(ctx), _ahora() + dur, 0.0])
		if mec.has("cura") and forma == "propio":
			var t_cura := float(mec.get("duracion", 0.0)) if mec.get("canaliza", false) else 0.0
			_despues(t_cura, func() -> void:
				jugador.curar(int(float(mec["cura"]) / 100.0 * jugador.vida_max() * _mejora(ctx)))
				if mec.has("mana"):
					mana = minf(mana_max(), mana + float(mec["mana"]) / 100.0 * mana_max())
				Kit.texto(_escena(), jugador.global_position + Vector3(0, 2.4, 0), "+%d" % int(float(mec["cura"]) / 100.0 * jugador.vida_max() * _mejora(ctx)), Color(0.5, 1.0, 0.5), 56))
			if mec.get("canaliza", false):
				jugador.control_externo = true
				_despues(t_cura, func() -> void: jugador.control_externo = false)
	match forma:
		"circulo":
			_golpes_en_zona(ctx, func() -> Vector3: return quien.global_position, float(mec.get("radio", 2.0)))
			if mec.get("aliados", false) and not solo:
				_zona_aliados(ctx, quien.global_position)
		"area":
			_golpes_en_zona(ctx, func() -> Vector3: return ctx["punto"], float(mec.get("radio", 2.0)))
			if mec.get("aliados", false) and not solo:
				_despues(float(mec.get("retraso", 0.0)), func() -> void: _zona_aliados(ctx, ctx["punto"]))
		"cono":
			_despues(float(ctx["t_impacto"]), func() -> void:
				var objs = _en_cono(quien.global_position, ctx["dir"], float(mec.get("alcance", 3)), float(mec.get("angulo", 90)), quien)
				_golpear_varios(ctx, objs, float(mec.get("pct", 0))))
		"linea":
			_despues(float(ctx["t_impacto"]), func() -> void:
				var objs = _en_linea(quien.global_position, ctx["dir"], float(mec.get("alcance", 6)), float(mec.get("ancho", ANCHO_LINEA)), quien)
				if not mec.get("perfora", false) and objs.size() > 1:
					objs = [objs[0]]
				_golpear_varios(ctx, objs, float(mec.get("pct", 0))))
		"proyectil":
			_despues(float(ctx["t_impacto"]), func() -> void:
				var objs := []
				if float(mec.get("radio", 0.0)) > 0.0:
					objs = _en_circulo(ctx["punto"], float(mec["radio"]), quien)
				elif ctx["principal"] != null and is_instance_valid(ctx["principal"]):
					objs = [ctx["principal"]]
				_golpear_varios(ctx, objs, float(mec.get("pct", 0))))
		"objetivo":
			var golpes := int(mec.get("golpes", 1))
			for g in golpes:
				_despues(float(ctx["t_impacto"]) + g * float(mec.get("cada", 0.15)), func() -> void:
					var obj: Node3D = ctx["principal"]
					var al := float(mec.get("alcance", 2)) + 0.6
					# solo pega delante del personaje: si el objetivo quedó atrás (se fue arrancando), busca otro delante
					if obj == null or not is_instance_valid(obj) or not obj.is_in_group("objetivo_combate") \
							or not _delante(quien, obj, al + 0.4):
						obj = _mas_cercano(quien.global_position, al, [], quien, _frente_de(quien))
					if obj:
						_golpear_varios(ctx, [obj], float(mec.get("pct", 0)), g == golpes - 1))
		"cadena":
			var golpeados := []
			var actual: Node3D = ctx["principal"]
			var desde_p := quien.global_position
			for k in int(mec.get("rebotes", 0)) + 1:
				if actual == null:
					break
				golpeados.append(actual)
				var obj := actual
				var de := desde_p
				_despues(0.12 + k * 0.18, func() -> void:
					if ctx.has("al_saltar"):
						(ctx["al_saltar"] as Callable).call(de, obj, k)
					_golpear_varios(ctx, [obj], float(mec.get("pct", 0))))
				desde_p = actual.global_position
				actual = _mas_cercano(actual.global_position, float(mec.get("alcance", 6)), golpeados, quien)
		"carga":
			pass                              # el golpe lo da _mover al chocar
		"muro":
			var centro: Vector3 = ctx["punto"]
			var lado = Vector3(ctx["dir"].z, 0, -ctx["dir"].x)
			var ticks := int(float(mec.get("duracion", 5)) / float(mec.get("cada", 1)))
			for k in ticks:
				_despues(0.3 + k * float(mec.get("cada", 1)), func() -> void:
					var objs := []
					for o in _enemigos(quien):
						var v: Vector3 = o.global_position - centro
						if absf(v.dot(lado)) <= float(mec.get("largo", 5)) / 2.0 + _radio(o) and absf(v.dot(ctx["dir"])) <= 0.9 + _radio(o):
							objs.append(o)
					_golpear_varios(ctx, objs, float(mec.get("pct", 0)), false))
		"trampa":
			if not solo:
				_trampa(ctx)
		"invocar":
			_invocar(ctx)
		"aliado":
			if not solo:
				_sobre_aliado(ctx)
		"propio":
			pass


## Golpes en una zona (círculo o área): uno, varios seguidos, o cada `cada` segundos durante `duracion`.
func _golpes_en_zona(ctx: Dictionary, centro: Callable, radio: float) -> void:
	var mec: Dictionary = ctx["mec"]
	var pct := float(mec.get("pct", 0))
	var tiene_efecto := pct > 0.0 or mec.has("estado")
	if not tiene_efecto:
		return
	var golpes := int(mec.get("golpes", 1))
	var cada := float(mec.get("cada", 0.0))
	if mec.has("duracion") and cada > 0.0 and not mec.has("golpes"):
		golpes = int(float(mec["duracion"]) / cada)
	var t0 = float(ctx["t_impacto"])
	for g in golpes:
		_despues(t0 + g * cada, func() -> void:
			var objs = _en_circulo(centro.call(), radio, ctx["quien"])
			if mec.get("reparte", false):
				objs = [objs.pick_random()] if not objs.is_empty() else []
			_golpear_varios(ctx, objs, pct, g == golpes - 1))


## Aplica el golpe a cada objetivo (daño, estado, robo de vida) y avisa a la receta (al_golpe).
func _golpear_varios(ctx: Dictionary, objs: Array, pct: float, ultimo := true) -> void:
	var mec: Dictionary = ctx["mec"]
	var quien: Node3D = ctx["quien"]
	for o in objs:
		if o == null or not is_instance_valid(o):
			continue
		if ctx.has("al_golpe"):
			(ctx["al_golpe"] as Callable).call(o)
		var solo: bool = ctx["solo_visual"]
		if solo and (o == jugador or _es_remoto(o)):
			continue                          # a los jugadores los estados les llegan por la red
		if pct > 0.0 and not solo:
			var d := _calcular(ctx, o, pct)
			_golpe_directo(o, d, str(ctx["id"]))
			if _pasiva("filo_dentado") and not _es_remoto(o):
				var ef := Estados.de(o)
				if ef:
					ef.aplicar("debilitado", 3.0, 10.0)
					_brilla("filo_dentado")
			if _pasiva("luz_que_pega") and quien == jugador:
				jugador.curar(int(d * 0.15))
				_brilla("luz_que_pega")
			if _pasiva("brasas") and str(progreso.habilidad(str(ctx["id"])).get("icono", "")) == "fuego" and not _es_remoto(o):
				var eb := Estados.de(o)
				if eb:
					eb.aplicar("quemado", 3.0, 0.3 * _poder())
					_brilla("brasas")
			if mec.has("robo") and quien == jugador:
				jugador.curar(int(d * float(mec["robo"]) / 100.0))
			if _pasiva("vinculo_de_almas") and quien == jugador:
				jugador.curar(maxi(1, int(d * 0.1)))
				_brilla("vinculo_de_almas")
		if mec.get("revela", false) and not solo and not _es_remoto(o):
			var er := Estados.de(o)
			if er:
				er._revelar()
		var est: Dictionary = mec.get("estado", {})
		if mec.has("estado_ultimo") and ultimo:
			est = mec["estado_ultimo"]
		if not est.is_empty() and not _es_remoto(o):
			var e := Estados.de(o)
			if e:
				var valor := float(est.get("valor", 0))
				if str(est["tipo"]) in ["quemado", "veneno", "maldito"]:
					valor = valor / 100.0 * _poder() * _mejora(ctx)
				e.aplicar(str(est["tipo"]), float(est["s"]) * _mejora(ctx), valor, quien.global_position, quien)
				if mec.has("estado2"):
					var e2: Dictionary = mec["estado2"]
					e.aplicar(str(e2["tipo"]), float(e2["s"]) * _mejora(ctx), float(e2.get("valor", 0)), quien.global_position, quien)
	ctx["objetivos"] = objs


func _poder() -> float:
	return float(progreso.valores()["poder"]) if progreso else 40.0


func _mejora(ctx: Dictionary) -> float:
	return progreso.mejora(str(ctx["id"])) if progreso else 1.0


## Daño de habilidad: % × poder × rango × mejoras; crítico como el ataque (o siempre, si la habilidad lo dice).
func _calcular(ctx: Dictionary, o: Node3D, pct: float) -> int:
	var mec: Dictionary = ctx["mec"]
	var d := pct / 100.0 * _poder() * _mejora(ctx)
	d *= 1.0 + mejora_valor("danio") / 100.0
	var datos = o.get("datos")
	if mec.has("jefes") and datos is Dictionary and str(datos.get("rango", "normal")) != "normal":
		d *= 1.0 + float(mec["jefes"]) / 100.0
	var est := Estados.si_hay(o)
	if est:
		d *= est.mult_danio_recibido()
	if mec.has("ejecuta"):
		var vida_o = o.get("vida")
		var max_o = o.get("vida_max") if o.get("vida_max") != null else o.get("VIDA_MAX")
		if vida_o != null and max_o != null and float(max_o) > 0.0 and float(vida_o) / float(max_o) < float(mec["ejecuta"]) / 100.0:
			d *= 2.0
	if est and (est.tiene("frenado") or est.tiene("congelado")) and _pasiva("escarcha"):
		d *= 1.15
		_brilla("escarcha")
	if est and (est.tiene("aturdido") or est.tiene("derribado")) and _pasiva("sin_reglas"):
		d *= 1.15
		_brilla("sin_reglas")
	if est and est.tiene("frenado") and _pasiva("frio_de_la_tundra"):
		d *= 1.15
		_brilla("frio_de_la_tundra")
	if est and est.tiene("marcado") and _pasiva("ojo_de_rastreador"):
		d *= 1.15
		_brilla("ojo_de_rastreador")
	d *= _cazador_de_almas(est)
	var icono := str(progreso.habilidad(str(ctx["id"])).get("icono", "")) if progreso else ""
	if icono == "naturaleza" and _pasiva("hermano_del_bosque"):
		d *= 1.1
		_brilla("hermano_del_bosque")
	if _pasiva("oscuridad_profunda") and _de_sombra(str(ctx["id"])):
		_brilla("oscuridad_profunda")
	if _pasiva("mientras_mas_duele") and jugador.vida >= 0.0:
		var falta: float = 1.0 - float(jugador.vida) / maxf(1.0, float(jugador.vida_max()))
		if falta > 0.1:
			d *= 1.0 + 0.4 * falta
			_brilla("mientras_mas_duele")
	if _pasiva("puntos_debiles") and _por_la_espalda(o):
		d *= 1.2
		_brilla("puntos_debiles")
	# elemento de la habilidad contra el del monstruo (juego3d/combate/elementos.gd); en PvP no cuenta
	var elem := str(progreso.habilidad(str(ctx["id"])).get("elemento", "")) if progreso else ""
	var m_elem := Elementos.multiplicador(elem, Elementos.de_objetivo(o)) if not _es_remoto(o) else 1.0
	if m_elem != 1.0:
		d *= m_elem
		Kit.texto(_escena(), o.global_position + Vector3(0, 3.1, 0), "¡Eficaz!" if m_elem > 1.0 else "Resiste",
				Elementos.color(elem) if m_elem > 1.0 else Color(0.7, 0.7, 0.72), 34, 0.7)
	var v := progreso.valores() if progreso else {"prob_critico": 0.05, "danio_critico": 1.5}
	var prob := float(v["prob_critico"]) + mejora_valor("critico") / 100.0
	if _pasiva("oscuridad_profunda") and _de_sombra(str(ctx["id"])):
		prob += 0.15
	if mec.get("critico", false) or randf() < prob:
		d *= float(v["danio_critico"])
		if _pasiva("filo_del_leon"):
			d *= 1.12
			_brilla("filo_del_leon")
		if _pasiva("sangre_fria"):
			for k in enfriamientos.keys():
				enfriamientos[k] = float(enfriamientos[k]) - 1.0
			_brilla("sangre_fria")
		Kit.texto(_escena(), o.global_position + Vector3(0, 2.6, 0), "¡Crítico!", Color(1.0, 0.85, 0.3), 40, 0.7)
	return maxi(1, int(round(d)))


## El objetivo mira hacia el otro lado (el que lanza está a su espalda).
func _por_la_espalda(o: Node3D) -> bool:
	var a = o.get("_angulo")
	if a == null:
		return false
	var frente := Vector3(sin(float(a)), 0, cos(float(a)))
	var hacia_mi := _plano(jugador.global_position - o.global_position).normalized()
	return frente.dot(hacia_mi) < -0.4


func _golpe_directo(o: Node3D, d: int, id := "") -> void:
	if _es_remoto(o):
		if not (o.get("ko") == true):
			Red.golpe_habilidad(id, str(o.get("id")))
		return
	o.recibir_golpe(d)


## Otro jugador de verdad (el golpe lo resuelve el servidor). Los bots (sin conexión) se golpean aquí mismo.
func _es_remoto(o: Node) -> bool:
	return o.has_method("cabeza") and o.get("id") != null and o != jugador and not o.has_method("recibir_golpe_bot")


# ------------------------------------------------------------------ aliados, curas en zona, revivir

func _aliados(quien: Node3D) -> Array:
	var r := [quien]
	for a in get_tree().get_nodes_in_group("aliado_combate"):
		if a != quien and is_instance_valid(a):
			r.append(a)
	return r


func _aliado_ko(alcance: float) -> Node3D:
	for a in get_tree().get_nodes_in_group("aliado_combate"):
		if is_instance_valid(a) and (a.get("ko") == true) and _plano(a.global_position - jugador.global_position).length() <= alcance + 0.5:
			return a
	return null


func _zona_aliados(ctx: Dictionary, centro: Vector3) -> void:
	var mec: Dictionary = ctx["mec"]
	var radio := float(mec.get("radio", 3))
	if mec.has("cura_s"):
		_curas.append([float(mec["cura_s"]) / 100.0 * jugador.vida_max() * _mejora(ctx), _ahora() + float(mec.get("duracion", 1)), 0.0])
	if mec.has("cura") and _plano(jugador.global_position - centro).length() <= radio:
		var n := int(float(mec["cura"]) / 100.0 * jugador.vida_max() * _mejora(ctx))
		jugador.curar(n)
		Kit.texto(_escena(), jugador.global_position + Vector3(0, 2.4, 0), "+%d" % n, Color(0.5, 1.0, 0.5), 56)
	if mec.has("mejora"):
		_poner_mejoras(mec["mejora"], float(mec.get("duracion", 1)))
	for a in _aliados(jugador):
		if a != jugador and _plano(a.global_position - centro).length() <= radio:
			Red.apoyo_habilidad(str(ctx["id"]), str(a.get("id")))


func _gracia() -> float:
	if _pasiva("gracia") and jugador.vida >= 0.0 and jugador.vida < jugador.vida_max() * 0.35:
		_brilla("gracia")
		return 1.2
	return 1.0


func _sobre_aliado(ctx: Dictionary) -> void:
	var mec: Dictionary = ctx["mec"]
	var obj: Node3D = ctx.get("aliado", jugador)
	if obj == jugador or obj == null:
		if mec.has("cura"):
			var n := int(float(mec["cura"]) / 100.0 * jugador.vida_max() * _mejora(ctx) * 1.1 * _gracia())
			jugador.curar(n)
			Kit.texto(_escena(), jugador.global_position + Vector3(0, 2.4, 0), "+%d" % n, Color(0.5, 1.0, 0.5), 56)
		if mec.get("quita_estados", false):
			var e := Estados.si_hay(jugador)
			if e:
				e.quitar_malos()
	else:
		var lista := [obj]
		if mec.get("todos", false):
			lista = []
			for a in get_tree().get_nodes_in_group("aliado_combate"):
				if is_instance_valid(a) and (a.get("ko") == true) and _plano(a.global_position - jugador.global_position).length() <= float(mec.get("alcance", 6)) + 0.5:
					lista.append(a)
		for a in lista:
			Red.apoyo_habilidad(str(ctx["id"]), str(a.get("id")))
			if mec.has("revive") and a.has_method("poner_ko"):
				a.poner_ko(false)


## El aliado al que apunta una habilidad de apoyo: el KO más cercano (revivir), el herido más cercano o uno mismo.
func aliado_para(mec: Dictionary, quien: Node3D) -> Node3D:
	if mec.has("revive"):
		return _aliado_ko(float(mec.get("alcance", 5)))
	var mejor: Node3D = quien
	var mejor_d := float(mec.get("alcance", 6)) + 0.5
	for a in get_tree().get_nodes_in_group("aliado_combate"):
		if is_instance_valid(a) and a != quien and not (a.get("ko") == true):
			var d := _plano(a.global_position - quien.global_position).length()
			if d < mejor_d:
				mejor = a
				mejor_d = d
	return mejor


# ------------------------------------------------------------------ movimiento del que lanza

func _mover(ctx: Dictionary) -> void:
	var mec: Dictionary = ctx["mec"]
	var mov: Dictionary = mec["mov"]
	var tipo := str(mov.get("tipo", "adelante"))
	var dist := float(mov.get("dist", 3))
	var dir: Vector3 = ctx["dir"]
	var inicio := jugador.global_position
	match tipo:
		"detras":
			var obj: Node3D = ctx["principal"]
			if obj == null:
				return
			var v := _plano(obj.global_position - inicio).normalized()
			var dest := obj.global_position + v * (_radio(obj) + 0.9)
			_despues(float(ctx.get("t_mov", 0.25)), func() -> void:
				_teletransportar(dest)
				jugador.mirar_a(obj.global_position if is_instance_valid(obj) else dest - v))
			ctx["t_impacto"] = float(ctx.get("t_mov", 0.25)) + 0.05
		"al_objetivo", "al_aliado":
			var obj2: Node3D = ctx["principal"] if tipo == "al_objetivo" else ctx.get("aliado")
			if obj2 == null or obj2 == jugador:
				return
			var v2 := _plano(obj2.global_position - inicio)
			var largo := maxf(0.0, v2.length() - _radio(obj2) - 0.8)
			ctx["mirar_al_final"] = obj2               # termina mirando al objetivo (o al aliado que cubre)
			_dash(v2.normalized(), largo, float(mec.get("retraso", 0.45)), 1.6 if tipo == "al_objetivo" else 1.0, ctx)
		"adelante", "atras", "salto":
			var d := dir if tipo != "atras" else -dir
			if mec.get("forma") == "carga":
				dist = float(mec.get("alcance", 5))
			var t = float(ctx.get("t_mov", 0.35 if tipo != "salto" else float(mec.get("retraso", 0.5))))
			var alto := 1.6 if tipo == "salto" else (0.8 if tipo == "atras" else 0.0)
			if mec.get("mejora", {}).has("invulnerable") and float(mec.get("duracion", 0)) < 0.5:
				pass
			if str(ctx["id"]).ends_with("teletransporte"):
				var destino := inicio + d * dist
				_despues(0.25, func() -> void: _teletransportar(destino))
				return
			_dash(d, dist, t, alto, ctx)


func _dash(d: Vector3, dist: float, t: float, alto: float, ctx: Dictionary) -> void:
	jugador.control_externo = true
	var recorrido := [0.0]
	var choco := [false]
	var carga = str(ctx["mec"].get("forma", "")) == "carga"
	var a := Kit.animado(_escena(), jugador.global_position, t)
	a.paso = func(_n: Kit.Animado, f: float, dt: float) -> void:
		if choco[0]:
			return
		var paso := d * (dist / t) * dt
		if carga:
			var obj := _mas_cercano(jugador.global_position, 1.1, [], jugador)
			if obj:
				choco[0] = true
				ctx["principal"] = obj
				ctx["punto"] = obj.global_position
				if ctx.has("al_chocar"):
					(ctx["al_chocar"] as Callable).call(obj)
				_golpear_varios(ctx, [obj], float(ctx["mec"].get("pct", 0)))
				return
		var col = (jugador as CharacterBody3D).move_and_collide(paso)
		if col:
			(jugador as CharacterBody3D).move_and_collide(Vector3(0, 1.0, 0))
			(jugador as CharacterBody3D).move_and_collide(paso)
		recorrido[0] += paso.length()
		jugador.modelo.position.y = sin(f * PI) * alto
	a.al_final = func(_n: Kit.Animado) -> void:
		jugador.modelo.position.y = 0.0
		jugador.control_externo = false
		jugador.velocity = Vector3.ZERO
		# termina mirando a quien chocó / al que fue a buscar (Embestida, Persecución, A buscar, Salto furioso, Cubrir aliado)
		var mira = ctx.get("mirar_al_final")
		if carga and choco[0]:
			mira = ctx.get("principal")
		if mira != null and is_instance_valid(mira) and mira != jugador:
			jugador.mirar_a((mira as Node3D).global_position)
		if carga and not choco[0] and ctx.has("al_chocar"):
			(ctx["al_chocar"] as Callable).call(null)


func _teletransportar(destino: Vector3) -> void:
	destino.y = _suelo(destino, jugador.global_position.y) + 0.05
	jugador.global_position = destino
	jugador.velocity = Vector3.ZERO


# ------------------------------------------------------------------ invocaciones y trampas

## Invocaciones (halcón, sombras, gatos callejeros): la receta da el modelo (ctx.crear_invocacion) y su
## llegada; aquí persiguen al enemigo más cercano y golpean cada `cada` s con pct% del ataque.
func _invocar(ctx: Dictionary) -> void:
	var mec: Dictionary = ctx["mec"]
	var inv: Dictionary = mec.get("invoca", {})
	var quien: Node3D = ctx["quien"]
	var dur := float(mec.get("duracion", 10))
	for i in int(inv.get("n", 1)):
		if not ctx.has("crear_invocacion"):
			return
		var nodo: Node3D = (ctx["crear_invocacion"] as Callable).call(i)
		var vuela := str(inv.get("tipo", "")) == "halcon"
		var fase := TAU * i / maxf(1.0, float(inv.get("n", 1)))
		var acum := [0.0, 0.8, false]          # tiempo, espera del próximo golpe, ya dio el primero
		var a := Kit.animado(_escena(), quien.global_position + (Vector3(0, 12, 0) if vuela else Vector3.ZERO), dur)
		a.add_child(nodo)
		a.paso = func(n: Kit.Animado, f: float, dt: float) -> void:
			if not is_instance_valid(quien):
				return
			var obj := _mas_cercano(quien.global_position, float(mec.get("alcance", 8)) + 2.0, [], quien)
			var centro: Vector3 = obj.global_position if obj else quien.global_position + Vector3(cos(fase), 0, sin(fase)) * 1.6
			acum[0] += dt
			if vuela:
				var ang: float = acum[0] * 2.0 + fase
				var meta := centro + Vector3(cos(ang) * 1.8, 3.0, sin(ang) * 1.8)
				if f < 0.08:
					meta = centro + Vector3(0, 3.0, 0)
				n.global_position = n.global_position.lerp(meta, clampf(6.0 * dt, 0.0, 1.0))
				nodo.rotation.y = ang + PI
			else:
				var meta2 := centro - _plano(centro - quien.global_position).normalized() * 0.9 + Vector3(cos(fase), 0, sin(fase)) * 0.5
				var v := _plano(meta2 - n.global_position)
				if v.length() > 0.2:
					n.global_position += v.normalized() * minf(5.0 * dt, v.length())
					nodo.rotation.y = atan2(v.x, v.z)
				n.global_position.y = _suelo(n.global_position, n.global_position.y)
			acum[1] -= dt
			if obj and acum[1] <= 0.0 and _plano(obj.global_position - n.global_position).length() < (4.5 if vuela else 1.6) + _radio(obj):
				acum[1] = float(inv.get("cada", 1))
				if ctx.has("golpe_invocacion"):
					(ctx["golpe_invocacion"] as Callable).call(nodo, obj)
				if inv.has("aterroriza") and not acum[2] and not ctx["solo_visual"] and not _es_remoto(obj):
					var et := Estados.de(obj)          # Manada espectral: el primer golpe de cada lobo aterroriza
					if et:
						et.aplicar("aterrorizado", float(inv["aterroriza"]), 2.0, n.global_position, quien)
				acum[2] = true
				if not ctx["solo_visual"]:
					var v2 := progreso.valores() if progreso else {"ataque_min": 40, "ataque_max": 55}
					var d := (float(v2["ataque_min"]) + float(v2["ataque_max"])) / 2.0 * float(inv.get("pct", 40)) / 100.0 * _mejora(ctx)
					_golpe_directo(obj, maxi(1, int(d)), str(ctx["id"]))
		a.al_final = func(n: Kit.Animado) -> void:
			Kit.estallido(_escena(), n.global_position + Vector3(0, 0.6, 0), [Color(0.6, 0.6, 0.65), Color(1, 1, 1)], 14, 2.0, 0.5)


## Trampa: la receta da el modelo (ctx.modelo_trampa) y lo que pasa al saltar (ctx.al_activar_trampa).
func _trampa(ctx: Dictionary) -> void:
	var mec: Dictionary = ctx["mec"]
	var n := int(mec.get("trampas", 1))
	for k in n:
		var pos: Vector3 = ctx["quien"].global_position + ctx["dir"] * float(mec.get("alcance", 2))
		if n > 1:
			var ang := TAU * k / n
			pos = ctx["quien"].global_position + Vector3(cos(ang), 0, sin(ang)) * 2.2
		pos.y = _suelo(pos, pos.y)
		var modelo: Node3D = (ctx["crear_trampa"] as Callable).call(k) if ctx.has("crear_trampa") else \
				(ctx["modelo_trampa"] if ctx.has("modelo_trampa") and k == 0 else Node3D.new())
		_una_trampa(ctx, pos, modelo)


func _una_trampa(ctx: Dictionary, pos: Vector3, nodo: Node3D) -> void:
	var mec: Dictionary = ctx["mec"]
	var a := Kit.animado(_escena(), pos, float(mec.get("duracion", 20)))
	a.add_child(nodo)
	var listo := [false]
	a.paso = func(n: Kit.Animado, _f: float, _dt: float) -> void:
		if listo[0]:
			return
		for o in _enemigos(ctx["quien"]):
			if _plano(o.global_position - n.global_position).length() <= float(mec.get("radio", 1)) + _radio(o):
				listo[0] = true
				if ctx.has("al_activar_trampa"):
					(ctx["al_activar_trampa"] as Callable).call(n.global_position, o, nodo)
				_golpear_varios(ctx, [o], float(mec.get("pct", 0)))
				n.dur = n.t + 1.0
				return


# ------------------------------------------------------------------ búsqueda de objetivos

func _enemigos(quien: Node3D) -> Array:
	var r := []
	for o in get_tree().get_nodes_in_group("objetivo_combate"):
		if o != quien and is_instance_valid(o) and not (o.get("ko") == true):
			r.append(o)
	return r


func _radio(o: Node) -> float:
	var r = o.get("radio")
	return float(r) if r != null else RADIO_DEFECTO


func _plano(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _mas_cercano(c: Vector3, alcance: float, excluir: Array = [], quien: Node3D = null, cono := Vector3.ZERO) -> Node3D:
	var mejor: Node3D = null
	var mejor_d := alcance
	for o in _enemigos(quien if quien else jugador):
		if o in excluir:
			continue
		var v := _plano(o.global_position - c)
		if cono != Vector3.ZERO and v.length() > 0.3 and v.normalized().dot(cono) < 0.5:
			continue                                   # detrás o al lado: fuera del cono frontal (120°)
		var d := v.length() - _radio(o)
		if d <= mejor_d:
			mejor = o
			mejor_d = d
	return mejor


func _en_circulo(c: Vector3, r: float, quien: Node3D) -> Array:
	var res := []
	for o in _enemigos(quien):
		if _plano(o.global_position - c).length() <= r + _radio(o):
			res.append(o)
	return res


## Enemigos dentro de un círculo (para recetas que marcan a cada uno).
func en_circulo(c: Vector3, r: float, quien: Node3D) -> Array:
	return _en_circulo(c, r, quien)


func _en_cono(c: Vector3, dir: Vector3, r: float, angulo: float, quien: Node3D) -> Array:
	var res := []
	for o in _enemigos(quien):
		var v := _plano(o.global_position - c)
		if v.length() <= r + _radio(o) and (v.length() < 0.6 or rad_to_deg(v.normalized().angle_to(dir)) <= angulo / 2.0 + 10.0):
			res.append(o)
	return res


## Enemigos en la línea, ordenados del más cercano al más lejano.
func _en_linea(c: Vector3, dir: Vector3, largo: float, ancho: float, quien: Node3D) -> Array:
	var res := []
	for o in _enemigos(quien):
		var v := _plano(o.global_position - c)
		var a := v.dot(dir)
		if a >= -0.3 and a <= largo + _radio(o) and (v - dir * a).length() <= ancho / 2.0 + _radio(o):
			res.append([a, o])
	res.sort_custom(func(x, y) -> bool: return x[0] < y[0])
	return res.map(func(x): return x[1])


## [punto de choque, enemigo o null]: el primero en la línea o el final del alcance.
func _impacto_linea(c: Vector3, dir: Vector3, alcance: float, quien: Node3D) -> Array:
	var objs := _en_linea(c, dir, alcance, ANCHO_LINEA, quien)
	if objs.is_empty():
		return [c + dir * alcance + Vector3(0, 0, 0), null]
	return [objs[0].global_position, objs[0]]


# ------------------------------------------------------------------ utilidades

func _escena() -> Node:
	return get_tree().current_scene


func _frente() -> Vector3:
	return _frente_de(jugador)


## Sonidos al lanzar (local y remotos): el de su icono (hab_fuego, hab_hielo...) y los de lo que hace
## (curar, mejora, invocar, trampa, carrera, cargar). El del arma lo pone golpe_arma.gd al bajar el arma.
static var _iconos := {}


func _sonidos_al_lanzar(quien: Node3D, id: String, mec: Dictionary) -> void:
	var pos := quien.global_position + Vector3(0, 1, 0)
	var icono := icono_de(id)
	# varias capas a la vez (icono + arma + impacto + estado): cada una un poco más baja para no saturar
	if icono != "":
		Son.ef("hab_" + icono, pos, -3.0)
	var forma := str(mec.get("forma", ""))
	if mec.has("cura") or mec.has("cura_s") or mec.has("revive"):
		Son.ef("hab_curar", pos, -3.0)
	if mec.has("mejora") and forma in ["propio", "aliado", "circulo"]:
		Son.ef("hab_mejora", pos, -3.0)
	if mec.has("invoca"):
		Son.ef("hab_invocar", pos, -3.0)
	if forma == "trampa":
		Son.ef("hab_trampa", pos, -3.0)
	if mec.has("mov") or forma == "carga":
		Son.ef("hab_carrera", pos, -4.0)
	if float(mec.get("retraso", 0.0)) >= 0.4 or mec.get("canaliza", false):
		Son.ef("hab_cargar", pos, -4.0)


## Icono de una habilidad por id (de juego/datos/habilidades.json; sirve también para los remotos).
static func icono_de(id: String) -> String:
	if _iconos.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/habilidades.json"))
		_juntar_iconos(d)
	return str(_iconos.get(id, ""))


static func _juntar_iconos(o) -> void:
	if o is Dictionary:
		if o.has("id") and o.has("icono"):
			_iconos[str(o["id"])] = str(o["icono"])
		for v in o.values():
			_juntar_iconos(v)
	elif o is Array:
		for v in o:
			_juntar_iconos(v)


## ¿`o` está delante de `q` (cono frontal de 120°) y a menos de `alcance`?
func _delante(q: Node3D, o: Node3D, alcance: float) -> bool:
	var v := _plano(o.global_position - q.global_position)
	if v.length() - _radio(o) > alcance:
		return false
	return v.length() < 0.35 or v.normalized().dot(_frente_de(q)) >= 0.5


func _frente_de(q: Node3D) -> Vector3:
	var a: float = q.angulo() if q.has_method("angulo") else (q.get("_angulo") if q.get("_angulo") != null else 0.0)
	return Vector3(sin(a), 0, cos(a))


func _suelo(p: Vector3, y_defecto: float) -> float:
	if mundo != null and mundo.has_method("celda_de") and mundo.has_method("superficie"):
		var h = mundo.superficie(mundo.celda_de(p))
		if h != null and float(h) > -100.0:
			return float(h)
	return y_defecto


func _despues(t: float, f: Callable) -> void:
	if t <= 0.0:
		f.call()
	else:
		get_tree().create_timer(t).timeout.connect(f)
