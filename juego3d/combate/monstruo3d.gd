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


func preparar(d: Dictionary, punto: Vector3) -> void:
	datos = d
	vida_max = float(d["vida"])
	vida = vida_max
	radio = float(d.get("radio", 0.5))
	origen = punto
	global_position = punto
	_destino = punto
	add_to_group("objetivo_combate")
	var material := ShaderMaterial.new()
	material.shader = load("res://juego3d/materiales/voxel.gdshader")
	if d.has("tinte"):
		var t: Array = d["tinte"]
		material.set_shader_parameter("luz_calida", Color(float(t[0]), float(t[1]), float(t[2])))
	_modelo = (load("res://arte3d/monstruos/%s/modelo.glb" % str(d.get("modelo", d["id"]))) as PackedScene).instantiate()
	_escala = float(d.get("escala", 1.0))
	_modelo.scale = Vector3.ONE * _escala
	for mi in _modelo.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = material
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_modelo)
	_angulo = randf() * TAU
	_modelo.rotation.y = _angulo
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
	_modelo.scale = Vector3(1.15, 0.85, 1.15) * _escala   # se aplasta un instante al recibir el golpe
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


func _atacar() -> void:
	_enfriamiento = float(datos["enfriamiento"]) * mult_cadencia_estados
	var base := float(datos["ataque"])
	var danio := int(round(randf_range(base * 0.85, base * 1.15) * mult_danio_estados))
	_modelo.position += _adelante() * 0.25              # embestida corta
	Son.ef("blandir_punos", global_position, -4.0, _tono_voz())
	if fallo_estados > 0.0 and randf() < fallo_estados:
		return
	if jugador.has_method("recibir_danio"):
		jugador.recibir_danio(danio)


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
				if _enfriamiento <= 0.0 and puede_atacar_estados:
					_atacar()
				return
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


func _adelante() -> Vector3:
	return Vector3(sin(_angulo), 0, cos(_angulo))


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
