extends Node3D
## Un monstruo para farmear (datos en juego/datos/monstruos.json, modelo en arte3d/monstruos/<id>/modelo.glb).
## Las variantes del continente central usan el modelo de otro ("modelo"), más grande ("escala") y con otro tono ("tinte").
## Pasea cerca de su punto de aparición; si es agresivo y ve al jugador (o si le pegan) lo persigue y lo ataca.
## Camina sobre el mundo por columnas (sube o baja hasta 1 bloque del mapa, no pisa agua ni lava) y no se
## aleja más de LARGO_CORREA de su punto: si se aleja, vuelve a casa y se cura.
## Al quedar sin vida queda KO con estrellitas (sin sangre), da experiencia y reaparece después de "reaparece" s.
## Está en el grupo "objetivo_combate": el ataque del jugador lo encuentra igual que al muñeco.

signal derrotado(m: Node3D)

const NumeroFlotante := preload("res://juego/combate/numero_flotante.gd")
const Estrellas := preload("res://juego3d/combate/estrellas.gd")
const Son := preload("res://juego3d/audio/son.gd")
const TEX_VACIA := preload("res://arte/hud/barra_vacia.png")
const TEX_LLENA := preload("res://arte/hud/barra_vida_enemigo_llena.png")

const RADIO_PASEO := 6.0          # bloques alrededor del punto de aparición
const VISTA := 6.0                # a qué distancia ve al jugador (agresivos)
const LARGO_CORREA := 16.0        # más lejos que esto de su punto: vuelve
## Alcance en altura: el golpe llega si el jugador no está más arriba que la cabeza del monstruo + ALCANCE_ARRIBA ni
## más abajo que ALCANCE_ABAJO (si no, en la copa de un árbol te pegaban desde abajo). Si no lo alcanza por
## RENDIRSE segundos, se rinde y vuelve a su lugar.
const ALCANCE_ARRIBA := 0.9
const ALCANCE_ABAJO := 1.8
const RENDIRSE := 4.0
const SUBE_MAX := 3.2             # 1 bloque del mapa
const ALTO_BLOQUE_PX := 127.6
const TIEMPO_KO := 2.5            # segundos tumbado antes de desaparecer

var datos := {}
var mundo: Node = null
var jugador: Node3D = null
var capa: Control = null          # superposición en pantalla (barras y números)
var origen := Vector3.ZERO
var vida := 1.0
var vida_max := 1.0
var radio := 0.5                  # para que el ataque del jugador alcance a los grandes
# efectos de estado de las habilidades (juego3d/habilidades/estados.gd)
var mult_estados := 1.0
var puede_mover_estados := true
var puede_atacar_estados := true
var fallo_estados := 0.0
var mult_danio_estados := 1.0     # debilitado
var mult_cadencia_estados := 1.0  # pulgas: ataca más lento

var _modelo: Node3D = null
# --- avance 10 (Infinall): material propio, sombra según calidad, jefes con brillo y luz ---
static var calidad_actual := 2      # la última que pidió CalidadAuto (los que aparecen después la toman)
var _mat: ShaderMaterial = null
var _mallas: Array[MeshInstance3D] = []
var _luz_jefe: OmniLight3D = null
# --- avance 11 (Infinall): animación procedural sobre un pivote que envuelve al modelo ---
var _pivote: Node3D = null          # respira, se estira/aplasta y se inclina; _modelo (dentro) gira hacia donde mira
var _t_anim := 0.0
var _fase := 0.0                    # desfase por monstruo, para que no respiren sincronizados
var _pos_previa := Vector3.ZERO
var _vel_suave := Vector3.ZERO
var _anim_activa := true
var _salto_previo := 0.0
# --- avance 12 (Infinall): telégrafo de ataque. El golpe llega después del aviso, así se puede esquivar ---
var _t_telegr := -1.0               # < 0 = apagado; 0..1 = progreso
var _dur_telegr := 0.0
var _golpe_pendiente := false       # el daño se aplica al empezar la fase de golpe (55 %)
var _luz_telegr: OmniLight3D = null
# --- avance 14 (Infinall): destello de impacto al recibir un golpe ---
var _t_flash := -1.0
var _dur_flash := 0.14
var _flash_inicial := 0.0
var _escala_golpe := Vector3.ONE    # _animar_vida multiplica la escala del pivote por esto
var _estado := "paseo"            # paseo | caza | vuelta | ko
var _destino := Vector3.ZERO
var _espera := 0.0
var _enfriamiento := 0.0
var _t := 0.0
var _t_ko := 0.0
var _angulo := 0.0
var _barra: TextureProgressBar = null
var _nombre: Label = null
var _estrellas: Node3D = null
var _escala := 1.0                # variantes del continente central: más grandes
var _sin_alcance := 0.0           # segundos con el jugador cerca pero fuera de su alcance en altura


func preparar(d: Dictionary, punto: Vector3) -> void:
	datos = d
	vida_max = float(d["vida"])
	vida = vida_max
	radio = float(d.get("radio", 0.5))
	origen = punto
	global_position = punto
	_destino = punto
	add_to_group("objetivo_combate")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://juego3d/materiales/voxel.gdshader")
	if d.has("tinte"):                                    # variantes del continente central: otro tono
		var t: Array = d["tinte"]
		_mat.set_shader_parameter("luz_calida", Color(float(t[0]), float(t[1]), float(t[2])))
	if _es_jefe():
		_mat.set_shader_parameter("brillo_extra", 0.35)   # los jefes relucen un poco siempre
		_mat.set_shader_parameter("fuerza_rim", 0.75)     # y se recortan más del fondo
	_escala = float(d.get("escala", 1.0))
	_pivote = Node3D.new()
	add_child(_pivote)
	_poner_modelo("res://arte3d/monstruos/%s/modelo.glb" % _id_modelo(), false)
	add_to_group("monstruos")                             # CalidadAuto les baja la calidad en celulares viejos
	if _es_jefe():
		_luz_jefe = OmniLight3D.new()                     # aura cálida que anuncia al jefe
		_luz_jefe.position = Vector3(0, float(d.get("alto", 2.0)) * 0.6, 0)
		_luz_jefe.light_color = Color(1.0, 0.72, 0.42)
		_luz_jefe.light_energy = 3.0
		_luz_jefe.omni_range = float(d.get("radio", 1.5)) * 6.0 + 6.0
		_luz_jefe.shadow_enabled = false
		add_child(_luz_jefe)
	_luz_telegr = OmniLight3D.new()                       # luz del aviso: apagada hasta que va a atacar
	_luz_telegr.position = Vector3(0.0, float(d.get("alto", 1.5)) * 0.75, 0.0)
	_luz_telegr.light_color = Color(1.0, 0.45, 0.12)
	_luz_telegr.light_energy = 0.0
	_luz_telegr.omni_range = float(d.get("radio", 1.0)) * 3.5 + 2.0
	_luz_telegr.shadow_enabled = false
	add_child(_luz_telegr)
	_angulo = randf() * TAU
	_modelo.rotation.y = _angulo
	_pos_previa = punto
	_fase = float(hash(str(d.get("id", "")) + str(get_instance_id())) % 1000) / 1000.0 * TAU
	poner_calidad(calidad_actual)
	if capa != null:
		_barra = TextureProgressBar.new()
		_barra.texture_under = TEX_VACIA
		_barra.texture_progress = TEX_LLENA
		_barra.max_value = vida_max
		_barra.value = vida
		_barra.scale = Vector2.ONE * 0.3
		capa.add_child(_barra)
		_nombre = Label.new()
		_nombre.text = "Nv %d  %s" % [int(d["nivel"]), str(d["nombre"])]
		_nombre.add_theme_font_size_override("font_size", 22 if d["rango"] == "normal" else 28)
		_nombre.add_theme_color_override("font_color", Color(1, 0.86, 0.5) if d["rango"] != "normal" else Color.WHITE)
		_nombre.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.1))
		_nombre.add_theme_constant_override("outline_size", 8)
		capa.add_child(_nombre)


## Carga el modelo dentro del pivote con el material del monstruo (normal o ligero).
func _poner_modelo(ruta: String, es_bajo: bool) -> void:
	var rot := Vector3.ZERO
	if _modelo != null and is_instance_valid(_modelo):
		rot = _modelo.rotation
		_modelo.queue_free()
	_modelo = (load(ruta) as PackedScene).instantiate()
	_modelo.rotation = rot
	_modelo.scale = Vector3.ONE * _escala
	_modelo.set_meta("es_bajo", es_bajo)
	_mallas.clear()
	for mi in _modelo.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi as MeshInstance3D
		mesh.material_override = _mat
		_mallas.append(mesh)
	_pivote.add_child(_modelo)


## Las variantes del centro usan el modelo de otro monstruo ("modelo" en monstruos.json).
func _id_modelo() -> String:
	return str(datos.get("modelo", datos.get("id", "")))


## CalidadAuto lo llama (grupo "monstruos"). 0-1 = sombra y animación · 2 = sin sombra ·
## 3 = sin sombra, sin aura, sin animación y modelo ligero.
func poner_calidad(n: int) -> void:
	calidad_actual = n
	_anim_activa = n < 3
	if not _anim_activa and _pivote != null:
		_pivote.scale = Vector3.ONE
		_pivote.position = Vector3.ZERO
		_pivote.rotation = Vector3.ZERO
	if _mat != null:
		_mat.set_shader_parameter("calidad", n)
	var ruta_bajo := "res://arte3d/monstruos_bajo/%s/modelo.glb" % _id_modelo()
	if _modelo != null and is_instance_valid(_modelo):
		var es_bajo: bool = _modelo.get_meta("es_bajo", false)
		if n >= 3 and not es_bajo and ResourceLoader.exists(ruta_bajo):
			_poner_modelo(ruta_bajo, true)
		elif n < 3 and es_bajo:
			_poner_modelo("res://arte3d/monstruos/%s/modelo.glb" % _id_modelo(), false)
	for mi in _mallas:
		if is_instance_valid(mi):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if n < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _luz_jefe != null and is_instance_valid(_luz_jefe):
		_luz_jefe.visible = n < 3


func _exit_tree() -> void:
	if _es_jefe():
		Son.jefe_suelta(self)
	if is_instance_valid(_barra):
		_barra.queue_free()
	if is_instance_valid(_nombre):
		_nombre.queue_free()


# ------------------------------------------------------------------ combate

## de_bot: el golpe es de un bot (juego3d/bots): si es el que lo derrota, el jugador no gana experiencia ni botín.
var ultimo_de_bot := false


func recibir_golpe(danio: int, de_bot := false) -> void:
	if _estado == "ko":
		return
	ultimo_de_bot = de_bot
	vida = maxf(0.0, vida - danio)
	if _barra:
		_barra.value = vida
	if capa:
		NumeroFlotante.crear(capa, _en_pantalla(float(datos["alto"]) * ALTO_BLOQUE_PX + 30.0), danio)
	var fuerte := float(danio) >= vida_max * 0.12           # golpes grandes: destello más largo
	if _anim_activa:
		var desde := Vector3.ZERO
		if not de_bot and jugador != null and is_instance_valid(jugador):
			desde = jugador.global_position
		flash_impacto(fuerte, desde)
	else:
		_modelo.scale = Vector3(1.15, 0.85, 1.15) * _escala   # celulares viejos: el aplastón simple de antes
		flash_impacto(fuerte)
	if vida <= 0.0:
		_caer()
	else:
		if randf() < 0.5:
			Son.ef("monstruo_herido", global_position, 0.0, _tono_voz())
		_empezar_caza()


func _caer() -> void:
	_estado = "ko"
	_t_ko = TIEMPO_KO
	Son.ef("monstruo_muere", global_position)
	if _es_jefe():
		Son.ef("victoria_jefe")
		Son.jefe_suelta(self)
	remove_from_group("objetivo_combate")
	_modelo.rotation.z = PI / 2.0                       # tumbado de lado
	var soporte := Node3D.new()
	soporte.position.y = float(datos["alto"]) - 1.9
	add_child(soporte)
	_estrellas = Estrellas.new()
	soporte.add_child(_estrellas)
	derrotado.emit(self)


## Empieza el ataque: primero el aviso (brillo, carga hacia atrás, luz naranja) y el golpe llega después.
func _atacar() -> void:
	_enfriamiento = float(datos["enfriamiento"]) * mult_cadencia_estados
	_t_telegr = 0.0
	_dur_telegr = 0.75 if _es_jefe() else 0.45
	_golpe_pendiente = true


## El golpe de verdad (al pasar la carga del aviso). Si el jugador se alejó a tiempo, lo esquiva.
func _golpear() -> void:
	_golpe_pendiente = false
	if _estado == "ko" or not puede_atacar_estados or jugador == null or not is_instance_valid(jugador):
		return
	if _plano(jugador.global_position - global_position).length() > float(datos["alcance"]) * 1.25 \
			or not _alcanza_altura():
		Son.ef("blandir_punos", global_position, -6.0, _tono_voz())
		return
	var base := float(datos["ataque"])
	var danio := int(round(randf_range(base * 0.85, base * 1.15) * mult_danio_estados))
	_modelo.position += _adelante() * 0.25              # embestida corta
	Son.ef("blandir_punos", global_position, -4.0, _tono_voz())
	if fallo_estados > 0.0 and randf() < fallo_estados:
		return
	if jugador.has_method("recibir_danio"):
		jugador.recibir_danio(danio, self)


## Pasa a perseguir al jugador (sonido de alerta la primera vez; los jefes rugen y cambian la música).
func _empezar_caza() -> void:
	if _estado == "caza":
		return
	_estado = "caza"
	if _es_jefe():
		Son.ef("jefe_rugido", global_position)
		Son.jefe_caza(self)
	else:
		Son.ef("monstruo_alerta", global_position, 0.0, _tono_voz())


func _es_jefe() -> bool:
	return str(datos.get("rango", "normal")) == "jefe"


## Los monstruos grandes suenan más graves.
func _tono_voz() -> float:
	return clampf(1.5 - float(datos.get("alto", 1.0)) * 0.12, 0.6, 1.4)


# ------------------------------------------------------------------ movimiento

func _process(delta: float) -> void:
	_t += delta
	_modelo.scale = _modelo.scale.lerp(Vector3.ONE * _escala, clampf(10.0 * delta, 0.0, 1.0))
	_modelo.position = _modelo.position.lerp(Vector3.ZERO, clampf(8.0 * delta, 0.0, 1.0))
	_actualizar_barra()
	_animar_vida(delta)
	if _estado == "ko":
		_t_ko -= delta
		if _t_ko <= 0.0:
			queue_free()
		return
	_enfriamiento = maxf(0.0, _enfriamiento - delta)
	var jug_ok: bool = jugador != null and is_instance_valid(jugador) and not (jugador.get("ko") == true) \
			and not (jugador.get("invisible") == true)
	var dist_jug := _plano(jugador.global_position - global_position).length() if jug_ok else INF
	var lejos_casa := _plano(global_position - origen).length()

	if _estado == "paseo" and jug_ok and bool(datos["agresivo"]) and dist_jug < VISTA:
		_empezar_caza()
	if _estado == "caza" and (not jug_ok or lejos_casa > LARGO_CORREA):
		_estado = "vuelta"
		if _es_jefe():
			Son.jefe_suelta(self)

	var objetivo := global_position
	var rapidez := float(datos["velocidad"]) * mult_estados
	match _estado:
		"caza":
			if dist_jug <= float(datos["alcance"]):
				_mirar(_plano(jugador.global_position - global_position))
				if not _alcanza_altura():
					# arriba de un árbol o de un muro: no llega; después de un rato se rinde y vuelve
					_sin_alcance += delta
					if _sin_alcance >= RENDIRSE:
						_sin_alcance = 0.0
						_estado = "vuelta"
						if _es_jefe():
							Son.jefe_suelta(self)
					_animar(false)
					return
				_sin_alcance = 0.0
				if _enfriamiento <= 0.0 and puede_atacar_estados:
					_atacar()
				return
			_sin_alcance = 0.0
			objetivo = jugador.global_position
		"vuelta":
			objetivo = origen
			rapidez *= 1.6
			vida = minf(vida_max, vida + vida_max * 0.5 * delta)
			if _plano(origen - global_position).length() < 0.6:
				_estado = "paseo"
				_espera = 1.0
		"paseo":
			_espera -= delta
			if _espera > 0.0:
				_animar(false)
				return
			if _plano(_destino - global_position).length() < 0.4:
				var a := randf() * TAU
				var r := randf() * RADIO_PASEO
				_destino = origen + Vector3(cos(a) * r, 0, sin(a) * r)
				_espera = randf_range(1.5, 4.0)
				return
			objetivo = _destino
			rapidez *= 0.5
	if not puede_mover_estados:
		_animar(false)
		return
	_caminar(objetivo, rapidez, delta)


func _caminar(objetivo: Vector3, rapidez: float, delta: float) -> void:
	var d := _plano(objetivo - global_position)
	if d.length() < 0.05:
		_animar(false)
		return
	var paso := d.normalized() * minf(rapidez * delta, d.length())
	var nueva := global_position + paso
	var c0: Vector2i = mundo.celda_de(global_position)
	var c1: Vector2i = mundo.celda_de(nueva)
	if c1 != c0:
		var h0: float = mundo.superficie(c0)
		var h1: float = mundo.superficie(c1)
		if absf(h1 - h0) > SUBE_MAX or mundo.es_agua_o_lava(c1):
			_destino = global_position                    # no puede pasar: busca otro lado
			if _estado == "caza":
				_estado = "vuelta"
			_animar(false)
			return
	global_position.x = nueva.x
	global_position.z = nueva.z
	var suelo: float = mundo.superficie(c1)
	global_position.y = lerpf(global_position.y, suelo, clampf(12.0 * delta, 0.0, 1.0))
	_mirar(d)
	_animar(true)


func _mirar(dir: Vector3) -> void:
	if dir.length() > 0.01:
		_angulo = atan2(dir.x, dir.z)
	_modelo.rotation.y = lerp_angle(_modelo.rotation.y, _angulo, 0.2)


## Saltitos al caminar (todos los modelos son de una pieza).
func _animar(moviendo: bool) -> void:
	var salto := absf(sin(_t * 9.0)) * 0.12 if moviendo else 0.0
	_modelo.position.y = maxf(_modelo.position.y, salto)


## Avance 11: respiración, estirar/aplastar con los saltitos e inclinación hacia donde corre.
## Mueve solo el pivote (escala, altura, inclinación): no toca vértices ni colisiones.
func _animar_vida(delta: float) -> void:
	if _pivote == null:
		return
	_actualizar_telegr(delta)
	_actualizar_flash(delta)
	if not _anim_activa or _estado == "ko":
		_pivote.scale = _pivote.scale.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
		_pivote.rotation = Vector3.ZERO
		_pos_previa = global_position
		return
	_t_anim += delta
	var v := (global_position - _pos_previa) / maxf(delta, 0.0001)
	_pos_previa = global_position
	_vel_suave = _vel_suave.lerp(v, clampf(delta * 6.0, 0.0, 1.0))
	var rapidez := Vector2(_vel_suave.x, _vel_suave.z).length()
	# respiración: más rápida cuanto más se mueve
	var ritmo := 1.6 + rapidez * 0.6
	var resp := sin((_t_anim + _fase) * ritmo) * 0.03
	# estira al subir en el saltito y aplasta al bajar (conserva el volumen)
	var vy := (_modelo.position.y - _salto_previo) / maxf(delta, 0.0001)
	_salto_previo = _modelo.position.y
	var est := resp + clampf(vy * 0.08, -0.14, 0.14)
	_pivote.scale = Vector3(1.0 - est * 0.5, 1.0 + est, 1.0 - est * 0.5) * _escala_golpe
	# se echa hacia donde avanza
	var k := clampf(delta * 6.0, 0.0, 1.0)
	_pivote.rotation.x = lerp_angle(_pivote.rotation.x, clampf(_vel_suave.z * 0.05, -0.25, 0.25), k)
	_pivote.rotation.z = lerp_angle(_pivote.rotation.z, clampf(-_vel_suave.x * 0.05, -0.25, 0.25), k)


## Avance 12: tres fases. 0–55 % carga (brillo sube, se echa atrás, la luz parpadea),
## 55–80 % golpe (aquí llega el daño; se lanza adelante, brillo al máximo), 80–100 % vuelve al reposo.
func _actualizar_telegr(delta: float) -> void:
	if _t_telegr < 0.0:
		return
	if _estado == "ko":
		_terminar_telegr()
		return
	_t_telegr += delta / maxf(_dur_telegr, 0.001)
	var tt := clampf(_t_telegr, 0.0, 1.0)
	if _golpe_pendiente and tt >= 0.55:
		_golpear()
	var carga := smoothstep(0.0, 0.55, tt) * (1.0 - smoothstep(0.55, 0.80, tt))
	var golpe := smoothstep(0.55, 0.80, tt) * (1.0 - smoothstep(0.80, 1.0, tt))
	if _anim_activa:
		if _mat != null:
			var b := carga * 0.55 + golpe * 1.6
			if _es_jefe():
				b = maxf(b * 1.6, 0.35)
			_mat.set_shader_parameter("brillo_extra", b)
		var dz := -carga * 0.18 + golpe * 0.28           # atrás al cargar, adelante al golpear
		_pivote.position = _pivote.position.lerp(_adelante() * dz, clampf(delta * 18.0, 0.0, 1.0))
		if _luz_telegr != null and calidad_actual < 2:
			var parpadeo := absf(sin(_t_telegr * TAU * 3.5)) if tt < 0.55 else 1.0
			_luz_telegr.light_energy = clampf(carga + golpe, 0.0, 1.0) * parpadeo * (5.0 if _es_jefe() else 2.8)
	if _t_telegr >= 1.0:
		_terminar_telegr()


## Destello blanco y aplastón hacia los lados según de dónde vino el golpe (fuerte = más largo y grande).
func flash_impacto(fuerte := false, pos_atacante := Vector3.ZERO) -> void:
	_t_flash = 0.0
	_dur_flash = 0.22 if fuerte else 0.14
	_flash_inicial = 0.88 if fuerte else 0.68
	if _mat != null and calidad_actual < 3:
		_mat.set_shader_parameter("flash_blanco", _flash_inicial)
	if _anim_activa:
		var c := 0.30 if fuerte else 0.18
		var sx := 1.0 + c * 0.40
		var sz := 1.0 + c * 0.40
		var dir := global_position - pos_atacante
		dir.y = 0.0
		if pos_atacante != Vector3.ZERO and dir.length_squared() > 0.001:
			var ld := dir.normalized()                        # el pivote no gira: el eje del mundo sirve
			sx = 1.0 + (absf(ld.z) * 0.6 - absf(ld.x) * 0.2) * c
			sz = 1.0 + (absf(ld.x) * 0.6 - absf(ld.z) * 0.2) * c
		_escala_golpe = Vector3(sx, 1.0 - c * 0.5, sz)


func _actualizar_flash(delta: float) -> void:
	if _t_flash < 0.0:
		return
	_t_flash += delta / maxf(_dur_flash, 0.001)
	var tt := clampf(_t_flash, 0.0, 1.0)
	if _mat != null and calidad_actual < 3:
		_mat.set_shader_parameter("flash_blanco", _flash_inicial * (1.0 - tt) * (1.0 - tt))
	_escala_golpe = _escala_golpe.lerp(Vector3.ONE, clampf(delta * 14.0, 0.0, 1.0))
	if _t_flash >= 1.0:
		_t_flash = -1.0
		_escala_golpe = Vector3.ONE
		if _mat != null:
			_mat.set_shader_parameter("flash_blanco", 0.0)


func _terminar_telegr() -> void:
	_t_telegr = -1.0
	_golpe_pendiente = false
	if _mat != null:
		_mat.set_shader_parameter("brillo_extra", 0.35 if _es_jefe() else 0.0)
	if _luz_telegr != null:
		_luz_telegr.light_energy = 0.0
	if _pivote != null:
		_pivote.position = Vector3.ZERO


func _adelante() -> Vector3:
	return Vector3(sin(_angulo), 0, cos(_angulo))


## ¿Le llega el golpe en altura? (su cabeza + ALCANCE_ARRIBA hacia arriba, ALCANCE_ABAJO hacia abajo)
func _alcanza_altura() -> bool:
	if jugador == null or not is_instance_valid(jugador):
		return false
	var dy := jugador.global_position.y - global_position.y
	var alto := float(datos.get("alto", 1.0)) * _escala
	return dy <= alto + ALCANCE_ARRIBA and dy >= -ALCANCE_ABAJO


func _plano(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


# ------------------------------------------------------------------ barra y nombre en pantalla

func _en_pantalla(sobre_px: float) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2.ZERO
	var p0 := cam.unproject_position(global_position)
	var p1 := cam.unproject_position(global_position + Vector3.UP)
	var escala := p0.distance_to(p1) / ALTO_BLOQUE_PX
	return p0 + Vector2(0, -sobre_px) * escala


func _actualizar_barra() -> void:
	if _barra == null:
		return
	var cam := get_viewport().get_camera_3d()
	var visible_ := cam != null and not cam.is_position_behind(global_position) and _estado != "ko"
	_barra.visible = visible_
	_nombre.visible = visible_
	if not visible_:
		return
	var arriba := _en_pantalla(float(datos["alto"]) * ALTO_BLOQUE_PX + 24.0)
	_barra.value = vida
	_barra.position = arriba - Vector2(_barra.texture_under.get_width() * _barra.scale.x / 2.0, 0)
	_nombre.position = arriba - Vector2(_nombre.size.x / 2.0, _nombre.size.y + 2.0)
