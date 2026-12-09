extends "res://juego3d/red/jugador_remoto.gd"
## Bot: un gato o perro manejado por el juego (sin conexión). Se ve como cualquier otro jugador (su raza, equipo,
## animación de golpe, proyectiles) porque reusa jugador_remoto.gd: la IA arma cada momento el mismo diccionario
## que mandaría el servidor y llama a actualizar().
##   FARMEA: pasea por su zona y ataca a los monstruos que tiene cerca (lo que mata un bot no te da experiencia).
##   PELEA: si ve a alguien del bando contrario (otro bot o el jugador) a VISTA_ENEMIGO bloques, va y lo ataca.
##   KO: queda tumbado y reaparece en un punto de sus zonas después de REAPARECE s.
##   GRUPOS: si tiene `lider`, lo sigue (a su lado, con `hueco`) y pelea contra lo mismo que él; el líder y los que
##   andan solos recorren el mapa entero de sus zonas (viajes largos de un punto a otro).
##   RENDIMIENTO: solo los más cercanos al jugador (bots.gd decide: máx. LLENOS_MAX a menos de CERCA bloques) están
##   "llenos": modelo cargado, animación, nombre, IA completa. Los demás no tienen modelo ni se dibujan, y se mueven
##   por posición una vez por segundo (siguen a su líder o van hacia su rumbo; no pelean).
## Lo arma y lo mueve juego3d/bots/bots.gd.

const NumeroFlotante := preload("res://juego/combate/numero_flotante.gd")

const VISTA_ENEMIGO := 11.0
const VISTA_MONSTRUO := 9.0
const PERSIGUE_HASTA := 16.0
const RAPIDEZ := 3.4
const REAPARECE := 12.0
const PIENSA_CADA := 0.2
const LEJOS_CADA := 1.0            # lejos: se mueve por posición una vez por segundo

var nivel := 1
var vida_max := 500
var danio := 30
var zonas: Array = []              # [Rect2i] donde pasea
var mundo: Node = null
var jugador: Node3D = null
var capa: Control = null
var bots: Node = null              # bots.gd: los demás bots
var eq := {}                       # {slot: rareza}
var bando_jugador := ""
var lider: Node3D = null           # si anda en grupo y no es el líder
var hueco := Vector3.ZERO          # dónde va respecto del líder
var lleno := false                 # cerca del jugador: modelo, animación e IA completa (lo decide bots.gd)
var _t_lejos := 0.0
# lo que fijan los estados (juego3d/habilidades/estados.gd): petrificado, congelado, pulgas, frenado...
var mult_estados := 1.0
var puede_mover_estados := true
var puede_atacar_estados := true
var mult_danio_estados := 1.0
var mult_cadencia_estados := 1.0

var _p := Vector3.ZERO           # dónde está (la vista la sigue suave)
var _ang := 0.0
var _anda := false
var _objetivo: Node3D = null
var _rumbo := Vector3.ZERO
var _t_rumbo := 0.0
var _piensa := 0.0
var _enfriamiento := 0.0
var _g := 0                        # ataques hechos (para la animación)
var _punto := Vector3.ZERO
var _t_ko := 0.0
var _barra: ProgressBar


func preparar(d: Dictionary, mi_bando: String) -> void:
	vida = vida_max
	_p = Vector3(float(d["x"]), float(d["y"]), float(d["z"]))
	cargar_al_iniciar = false                        # el modelo se carga al acercarse (poner_lleno)
	_t_lejos = randf() * LEJOS_CADA                  # que no se muevan todos en el mismo cuadro
	iniciar(d, mi_bando, capa)
	visible = false
	add_to_group("bot")
	add_to_group("bot_" + bando)
	_etiqueta.text = "Nv %d  %s" % [nivel, nombre]
	var ls := _etiqueta.label_settings.duplicate() as LabelSettings
	ls.font_color = Color(0.75, 0.88, 1.0) if bando == "gatos" else Color(1.0, 0.8, 0.6)
	ls.font_size = 22
	_etiqueta.label_settings = ls
	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.size = Vector2(110, 9)
	_barra.max_value = vida_max
	_barra.value = vida
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.1, 0.08, 0.1, 0.85)
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = Color(0.85, 0.25, 0.2) if mi_bando != bando else Color(0.35, 0.8, 0.35)
	_barra.add_theme_stylebox_override("background", fondo)
	_barra.add_theme_stylebox_override("fill", lleno)
	capa.add_child(_barra)
	_etiqueta.visible = false
	_barra.visible = false
	_mandar()


## Cerca (todo) o lejos (sin modelo, movimiento simple). Lo llama bots.gd.
func poner_lleno(si: bool) -> void:
	if si == lleno:
		return
	lleno = si
	_equipo_txt = ""
	if si:
		var c := Vector2i(floori(_p.x), floori(_p.z))      # lejos no veía el suelo: se acomoda
		_p = bots.punto_cerca(_p) if bots.agua(c) else Vector3(_p.x, bots.suelo(c, _p.y), _p.z)
		global_position = _p
		_destino = _p
		_mandar()                                    # carga el modelo (_poner_equipo)
		visible = true
	else:
		for m in _modelos:
			m.queue_free()
		_modelos.clear()
		visible = false
		if _etiqueta:
			_etiqueta.visible = false
		if _barra:
			_barra.visible = false
		if _objetivo != null and _objetivo != jugador:
			_objetivo = null


## Activo o no según la calidad (bots.gd: Alta 39, Media 20, Baja 10, Muy baja 0).
func activar(si: bool) -> void:
	if not si:
		poner_lleno(false)
	process_mode = Node.PROCESS_MODE_INHERIT if si else Node.PROCESS_MODE_DISABLED
	for g in ["bot", "bot_" + bando, "objetivo_combate" if bando != bando_jugador else "aliado_combate"]:
		if si and not is_in_group(g):
			add_to_group(g)
		elif not si and is_in_group(g):
			remove_from_group(g)


## El modelo solo se arma una vez (y solo cerca); el equipo de un bot no cambia.
func _poner_equipo(e) -> void:
	if not lleno or not _modelos.is_empty():
		return
	super._poner_equipo(e)


## Lo que vería la red: la vista (jugador_remoto) se mueve con esto.
func _mandar() -> void:
	actualizar({"x": _p.x, "y": _p.y, "z": _p.z, "a": _ang, "m": _anda, "g": _g, "gd": 0.8,
		"gx": _punto.x, "gz": _punto.z, "vida": vida, "ko": ko, "eq": eq})


func _process(delta: float) -> void:
	if not lleno:
		_t_lejos -= delta
		if _t_lejos > 0.0:
			return
		var dt := LEJOS_CADA - _t_lejos
		_t_lejos = LEJOS_CADA
		_paso_lejos(dt)
		return
	super._process(delta)
	_enfriamiento = maxf(0.0, _enfriamiento - delta)
	if ko:
		_t_ko -= delta
		if _t_ko <= 0.0:
			_reaparecer()
	else:
		_piensa -= delta
		if _piensa <= 0.0:
			_piensa = PIENSA_CADA
			_pensar()
		_mover(delta)
	_mandar()
	if _barra and _etiqueta:
		_barra.visible = _etiqueta.visible and not ko
		_barra.position = _etiqueta.position + Vector2((_etiqueta.size.x - _barra.size.x) / 2.0, _etiqueta.size.y)


## Lejos del jugador: sin pelear, sin modelo; sigue a su líder o avanza hacia su rumbo de una vez.
func _paso_lejos(dt: float) -> void:
	_enfriamiento = 0.0
	if ko:
		_t_ko -= dt
		if _t_ko <= 0.0:
			_reaparecer()
		return
	_objetivo = null
	_anda = false
	if lider != null and is_instance_valid(lider) and not lider.ko and lider.process_mode != Node.PROCESS_MODE_DISABLED:
		var junto: Vector3 = lider._p + hueco
		var c := Vector2i(floori(junto.x), floori(junto.z))
		_p = Vector3(junto.x, bots.suelo(c, _p.y), junto.z) if not bots.agua(c) else lider._p
	else:
		_t_rumbo -= dt
		var v := _plano(_rumbo - _p)
		if _t_rumbo <= 0.0 or v.length() < 1.0:
			_nuevo_rumbo()
			v = _plano(_rumbo - _p)
		var sig := _p + v.normalized() * minf(RAPIDEZ * dt, v.length())
		var c := Vector2i(floori(sig.x), floori(sig.z))
		if bots.agua(c):
			_t_rumbo = 0.0
		else:
			_p = Vector3(sig.x, bots.suelo(c, _p.y), sig.z)
			_ang = atan2(v.x, v.z)
	global_position = _p
	_destino = _p


func _cerca_del_jugador(d: float) -> bool:
	return jugador != null and is_instance_valid(jugador) and _plano(jugador.global_position - _p).length() < d


func _plano(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


# ------------------------------------------------------------------ IA

func _pensar() -> void:
	if _objetivo != null and (not _vivo(_objetivo) or _plano(_objetivo.global_position - _p).length() > PERSIGUE_HASTA):
		_objetivo = null
	if _objetivo == null or _objetivo.get("datos") != null:      # un enemigo a la vista va antes que un monstruo
		var enemigo := _enemigo_cerca()
		if enemigo != null:
			_objetivo = enemigo
	var con_lider: bool = lider != null and is_instance_valid(lider) and not lider.ko
	if _objetivo == null and con_lider and lider._objetivo != null and _vivo(lider._objetivo):
		_objetivo = lider._objetivo                   # el grupo pelea junto
	if _objetivo == null:
		_objetivo = _monstruo_cerca()
	if _objetivo == null:
		if con_lider:
			# sigue al líder; si quedó muy lejos (reapareció en otra parte), se le junta de una
			var junto: Vector3 = lider._p + hueco
			if _plano(junto - _p).length() > 60.0:
				_p = bots.punto_cerca(junto)
			_rumbo = junto
			return
		_t_rumbo -= PIENSA_CADA
		if _t_rumbo <= 0.0 or _plano(_rumbo - _p).length() < 1.0:
			_nuevo_rumbo()


func _vivo(o: Node3D) -> bool:
	if not is_instance_valid(o) or o.get("ko") == true:
		return false
	if o.get("_estado") == "ko":
		return false
	if o.get("invisible") == true:
		return false
	return true


## El enemigo (bot del otro bando o el jugador si es del otro bando) más cercano que ve.
func _enemigo_cerca() -> Node3D:
	var mejor: Node3D = null
	var md := VISTA_ENEMIGO
	var lista: Array = get_tree().get_nodes_in_group("bot_" + ("perros" if bando == "gatos" else "gatos"))
	if jugador != null and is_instance_valid(jugador) and bando_jugador != bando:
		lista.append(jugador)
	for o in lista:
		if not _vivo(o):
			continue
		var d := _plano(o.global_position - _p).length()
		if d < md:
			md = d
			mejor = o
	return mejor


func _monstruo_cerca() -> Node3D:
	var mejor: Node3D = null
	var md := VISTA_MONSTRUO
	for o in get_tree().get_nodes_in_group("objetivo_combate"):
		if o.get("datos") == null or not _vivo(o):       # solo monstruos (no el muñeco ni jugadores)
			continue
		var d := _plano(o.global_position - _p).length()
		if d < md:
			md = d
			mejor = o
	return mejor


## Rumbo nuevo: a veces un paseo corto por donde está, a veces un viaje largo a otro punto de sus zonas
## (así recorren todo el mapa).
func _nuevo_rumbo() -> void:
	var viaje := randf() < 0.45
	_t_rumbo = randf_range(40.0, 70.0) if viaje else randf_range(5.0, 10.0)
	for intento in 8:
		var r: Rect2i = zonas[randi() % zonas.size()] if viaje else _zona_actual()
		var c := Vector2i(_p.x + randf_range(-14, 14), _p.z + randf_range(-14, 14))
		if viaje or not r.has_point(c):
			c = Vector2i(randi_range(r.position.x + 4, r.end.x - 5), randi_range(r.position.y + 4, r.end.y - 5))
		if not bots.agua(c):
			_rumbo = Vector3(c.x + 0.5, 0, c.y + 0.5)
			return


func _zona_actual() -> Rect2i:
	for r in zonas:
		if (r as Rect2i).has_point(Vector2i(_p.x, _p.z)):
			return r
	return zonas[0]


func _mover(delta: float) -> void:
	var meta := _rumbo
	var alcance := 0.6
	if _objetivo != null:
		meta = _objetivo.global_position
		alcance = Ataque.alcance(raza) + float(_objetivo.get("radio") if _objetivo.get("radio") != null else 0.0) - 0.3
	var v := _plano(meta - _p)
	if _objetivo != null and v.length() <= alcance:
		_anda = false
		if v.length() > 0.05 and puede_mover_estados:
			_ang = atan2(v.x, v.z)
		if _enfriamiento <= 0.0 and puede_atacar_estados:
			_atacar(_objetivo)
		return
	if v.length() < 0.3 or not puede_mover_estados:
		_anda = false
		return
	var paso := v.normalized() * minf(RAPIDEZ * mult_estados * delta, v.length())
	var sig := _p + paso
	var c := Vector2i(floori(sig.x), floori(sig.z))
	if bots.agua(c):
		_anda = false
		_t_rumbo = 0.0
		if _objetivo != null and _objetivo.get("datos") != null:
			_objetivo = null                         # el monstruo está al otro lado del agua
		return
	_p = sig
	_p.y = bots.suelo(c, _p.y)
	_ang = atan2(v.x, v.z)
	_anda = true


func _atacar(o: Node3D) -> void:
	_enfriamiento = (1.0 + randf_range(0.0, 0.25)) * mult_cadencia_estados
	_g += 1
	_punto = o.global_position
	var golpe := randi_range(int(danio * 0.85 * mult_danio_estados), int(danio * 1.15 * mult_danio_estados))
	var critico := randf() < 0.08
	if critico:
		golpe = int(golpe * 1.6)
	# el daño entra con el golpe (a distancia, cuando llega el proyectil)
	var espera := 0.32 + (_plano(o.global_position - _p).length() / 20.0 if Ataque.a_distancia(raza) else 0.0)
	get_tree().create_timer(espera).timeout.connect(func() -> void:
		if ko or not _vivo(o):
			return
		if o == jugador:
			if o.has_method("recibir_danio"):
				o.recibir_danio(golpe)
		elif o.has_method("recibir_golpe_bot"):
			o.recibir_golpe_bot(golpe, self)
		elif o.get("datos") != null:
			o.recibir_golpe(golpe, true)              # monstruo: lo que mata un bot no da experiencia
		if _cerca_del_jugador(40.0):
			Son.ef(Ataque.sonido_impacto(raza), o.global_position + Vector3(0, 1, 0), -6.0))


# ------------------------------------------------------------------ recibir daño

## Golpe de otro bot.
func recibir_golpe_bot(d: int, de: Node3D) -> void:
	_recibir(d)
	if not ko and (_objetivo == null or _objetivo.get("datos") != null):
		_objetivo = de


## Golpe del jugador (ataque básico o habilidad).
func recibir_golpe(d: int) -> void:
	_recibir(d)
	if not ko and jugador != null:
		_objetivo = jugador
	if ko and Red.progreso != null:
		Red.progreso.sumar_exp(8 + nivel * 6)          # botín de pelea: un poco de experiencia


func _recibir(d: int) -> void:
	if ko:
		return
	vida = maxi(0, vida - d)
	if _barra:
		_barra.value = vida
	if capa and _cerca_del_jugador(70.0):
		var cam := get_viewport().get_camera_3d()
		if cam != null and not cam.is_position_behind(cabeza()):
			NumeroFlotante.crear(capa, cam.unproject_position(cabeza()), d)
	if vida <= 0:
		_caer()


func _caer() -> void:
	ko = false                                       # poner_ko (vía actualizar) lo tumba y suena
	_anda = false
	_objetivo = null
	_t_ko = REAPARECE
	vida = 0
	_mandar_ko()


func _mandar_ko() -> void:
	actualizar({"x": _p.x, "y": _p.y, "z": _p.z, "a": _ang, "m": false, "g": _g, "gd": 0.8,
		"gx": _punto.x, "gz": _punto.z, "vida": 0, "ko": true, "eq": eq})


func _reaparecer() -> void:
	vida = vida_max
	if _barra:
		_barra.value = vida
	var p: Vector3 = bots.punto_de_aparicion(zonas)
	if lider != null and is_instance_valid(lider) and not lider.ko:
		p = bots.punto_cerca(lider._p + hueco)       # vuelve con su grupo
	_p = p
	global_position = p
	_destino = p
	_rumbo = p
	actualizar({"x": _p.x, "y": _p.y, "z": _p.z, "a": _ang, "m": false, "g": _g, "gd": 0.8,
		"gx": _punto.x, "gz": _punto.z, "vida": vida, "ko": false, "eq": eq})


func _exit_tree() -> void:
	super._exit_tree()
	if _barra != null:
		_barra.queue_free()
