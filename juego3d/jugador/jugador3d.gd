extends CharacterBody3D
## Jugador 3D: modelos de vóxeles de arte3d/personajes/<raza>/{quieto,camina1,camina2}.glb.
## Se mueve con el joystick del HUD o, en PC, con WASD / flechas (relativo a la cámara), gira suave hacia donde camina
## (8 direcciones). Caminando sube solo desniveles de 1 bloque (sube_caminando); para 2 o más hay que SALTAR
## (Espacio en PC, botón de salto en el celular): sube hasta valores()["salto"] bloques (según la raza y la agilidad).

signal golpe_dado(objetivo: Node, danio: int)
signal vida_cambiada(actual: int, maximo: int)
signal derrotado                   # la vida llegó a 0 por un monstruo

const CartasCombate := preload("res://juego3d/combate/cartas_combate.gd")
const Razas := preload("res://juego3d/jugador/razas.gd")
## Con preload (y no el class_name): así funciona aunque la caché de clases de .godot no esté al día.
const Ataque := preload("res://juego3d/combate/ataque_basico.gd")
const GolpeArma := preload("res://juego3d/habilidades/golpe_arma.gd")
const Son := preload("res://juego3d/audio/son.gd")
const Estrellas := preload("res://juego3d/combate/estrellas.gd")

const VELOCIDAD := 3.0            # bloques por segundo
const GRAVEDAD := 30.0
const GIRO := 14.0                # rapidez del giro suave
const SUAVIZADO_SUBIDA := 14.0    # el modelo sube el escalón suave aunque el cuerpo salte
const TIEMPO_PASO := 0.16
const ALCANCE_ATAQUE := 1.6
const ENFRIAMIENTO_ATAQUE := 1.0  # ~1 golpe por segundo; la velocidad de ataque (stats, equipo, habilidades) lo acorta
## Animación del ataque básico (cuadros ataque1 = preparación, ataque2 = golpe) al ritmo del enfriamiento:
## dura ANIM_ATAQUE del enfriamiento, el daño entra al pasar a ataque2 (PREPARACION de la animación).
const ANIM_ATAQUE := 0.8
const PREPARACION := 0.4
## Dos armas: el golpe derecho entra a esta fracción de la animación (cuadro ataque1) y el izquierdo a esta otra
## (cuadro ataque2, que empieza en CAMBIO_DOS_ARMAS).
const GOLPES_DOS_ARMAS := [0.18, 0.62]
const CAMBIO_DOS_ARMAS := 0.45
const DANIO_MIN := 60             # sin progresión (jugador remoto de prueba)
const DANIO_MAX := 80

@export var raza := "gato_maine_coon"
const SALTO_SIN_PROGRESO := 2.4  # bloques (jugador de prueba sin progresión)
var _pedir_salto := false
var _mirada_fija_hasta := 0.0
var _hab := [-100.0, 0.2, 1, 0.3]
var mundo: Node = null            # para saber qué suelo pisa (pasos)
var _critico := false             # el último daño tirado fue crítico (sonido de impacto crítico)    # animación de una habilidad de arma: [inicio s, golpe en s, veces, cada s]     # tras una habilidad que lo pone junto al objetivo: no se gira al caminar
var _en_el_aire := false

var entrada := Vector2.ZERO       # joystick (espacio de pantalla, largo 0..1)
var camara: Camera3D = null
var _modelos: Array[Node3D] = []
var _calidad_visual := 0                 # 0 máximo .. 3 celulares antiguos (lo pone CalidadAuto)
var _angulo := 0.0
var _moviendo := false
var _t_paso := 0.0
var _paso := 0
var _enfriamiento := 0.0
var _t_ataque := 0.0              # tiempo que queda de la animación de ataque
var _dur_ataque := 0.0
# --- aviso de ataque (avance 13 de Infinall) ---
var _mat_arma: ShaderMaterial = null    # material del arma equipada (brillo_extra)
var _brillo_arma_base := 0.6            # valor en reposo (razas.gd lo pone en 0.6)
var _brillo_arma := 0.6
var _impacto: Node3D = null       # objetivo que recibe el golpe al pasar a ataque2
var _danio_pendiente := 0
var _critico_pendiente := false
var cuadro_activo := 0           # cuadro que se ve (Razas.CUADROS): el arma en primera persona lo copia
var rarezas_equipo := {}          # {slot: rareza} puesto (para el arma en primera persona)


## Para el ataque básico: la raza si lleva arma; sin arma, "zarpazo" (todos rasguñan).
func raza_ataque() -> String:
	return raza if rarezas_equipo.has("arma") else Ataque.raza_sin_arma(raza)
var punto_ataque := Vector3.ZERO  # adonde va el último ataque (la red lo manda: los demás ven el proyectil)
var _soltar_pendiente := false
var _golpes_pendientes: Array = []   # dos armas: fracciones de la animación en que entra cada golpe
var golpes := 0                   # ataques hechos (la red lo manda para que los demás vean la animación)
var ko := false                   # KO: tumbado con estrellitas, no se mueve ni ataca
var _estrellas: Node3D = null
var progreso: Progresion = null   # stats del personaje (juego3d/progresion/progresion.gd)
var vida := -1.0                  # vida actual contra monstruos (-1 = llena al empezar)
var _sin_danio := 0.0
## Recuperación de vida: poca y fija según el nivel (no según la vida máxima, y sin el arranque rápido al salir de
## combate): REGENERA_BASE + REGENERA_POR_NIVEL × nivel por segundo; la mitad los REGENERA_TRAS s después de un golpe.
const REGENERA_TRAS := 4.0
const REGENERA_BASE := 1.0
const REGENERA_POR_NIVEL := 0.1          # nivel 1: 1,1/s · nivel 25: 3,5/s · nivel 50: 6/s
const REGENERA_EN_COMBATE := 0.5

# habilidades y efectos de estado (juego3d/habilidades/): los escriben Lanzador y Estados
var lanzador: Node = null         # Lanzador: maná, enfriamientos y mejoras activas
var mult_estados := 1.0           # frenado
var puede_mover_estados := true   # congelado, aturdido, derribado, enredado
var puede_atacar_estados := true
var mult_cadencia_estados := 1.0  # pulgas (Maldición de pulgas): ataca más lento
var fallo_estados := 0.0          # cegado: probabilidad de fallar el golpe
var control_externo := false      # una habilidad lo está moviendo (embestida, salto, teletransporte)
var invisible := false            # los monstruos no lo ven
var inderribable_hasta := 0.0
var inmune_hasta := 0.0           # no lo frenan, aturden ni derriban (Imparable)

@onready var modelo: Node3D = $Modelo


func _ready() -> void:
	_modelos = Razas.cargar_modelos(raza, modelo)
	poner_calidad_visual(_calidad_visual)
	# mirando hacia abajo-izquierda de la pantalla al empezar (como frente_izq)
	_angulo = 0.0
	modelo.rotation.y = _angulo


## Cambia la raza (los 3 modelos).
func poner_raza(r: String) -> void:
	raza = r
	for m in _modelos:
		m.queue_free()
	_modelos = Razas.cargar_modelos(raza, modelo)
	poner_calidad_visual(_calidad_visual)


var _efectos: Node3D = null


## Cambia la calidad visual de los materiales del personaje (0 máximo .. 3 casi plano).
## La llama CalidadAuto para celulares antiguos.
func poner_calidad_visual(nivel: int) -> void:
	_calidad_visual = clampi(nivel, 0, 3)
	for raiz in _modelos:
		if raiz == null or not is_instance_valid(raiz):
			continue
		for mi in raiz.find_children("*", "MeshInstance3D", true, false):
			# la sombra del personaje sigue la calidad: solo en 0 y 1 (en 2 y 3 el sol tampoco tiene sombras)
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _calidad_visual < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := (mi as MeshInstance3D).material_override as ShaderMaterial
			if mat != null:
				mat.set_shader_parameter("calidad", _calidad_visual)


## Viste al personaje con lo que lleva puesto ({slot: rareza}): cuerpo sin arma + piezas de equipo.
## Épico y legendario además sueltan partículas; el legendario lleva su propia luz.
func poner_equipo(rarezas: Dictionary) -> void:
	for m in _modelos:
		m.queue_free()
	rarezas_equipo = rarezas.duplicate()
	_modelos = Razas.cargar_modelos_equipo(raza, modelo, rarezas)
	poner_calidad_visual(_calidad_visual)
	_buscar_mat_arma()
	if _efectos != null:
		_efectos.queue_free()
		_efectos = null
	var leg := 0
	var epi := 0
	for s in rarezas:
		if rarezas[s] == "legendario":
			leg += 1
		elif rarezas[s] == "epico":
			epi += 1
	if leg + epi == 0:
		return
	_efectos = Node3D.new()
	modelo.add_child(_efectos)
	if leg > 0:
		_efectos.add_child(_particulas([Color8(255, 236, 150), Color8(255, 228, 140), Color.WHITE, Color8(130, 250, 255)], 10 + leg * 6, 0.05))
		_efectos.add_child(_particulas([Color.WHITE], 1 + leg, 0.09, true))      # plumitas
		var luz := OmniLight3D.new()
		luz.light_color = Color8(255, 214, 140)
		luz.light_energy = 0.6 + 0.3 * leg
		luz.omni_range = 3.5
		luz.position = Vector3(0, 1.2, 0)
		_efectos.add_child(luz)
	if epi > 0:
		_efectos.add_child(_particulas([Color8(214, 130, 255), Color8(255, 196, 255), Color8(170, 90, 255)], 6 + epi * 4, 0.045))


## Guarda el material del arma equipada (uno solo, compartido entre los cuadros) para animar su brillo.
## Sin arma (zarpazo) no hay nodo Arma: el aviso del arma no corre y el destello de habilidad sigue igual.
func _buscar_mat_arma() -> void:
	_mat_arma = null
	for raiz in _modelos:
		if not is_instance_valid(raiz):
			continue
		var arma := raiz.get_node_or_null("Arma")
		if arma == null:
			continue
		for mi in arma.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).material_override as ShaderMaterial
			if m != null:
				_mat_arma = m
				var b = m.get_shader_parameter("brillo_extra")
				_brillo_arma_base = float(b) if b != null else 0.6
				_brillo_arma = _brillo_arma_base
				return


## El arma se carga durante la preparación del ataque básico, pica en el golpe y luego baja.
func _aviso_arma(delta: float) -> void:
	if _mat_arma == null:
		return
	var objetivo := _brillo_arma_base
	if _t_ataque > 0.0 and _dur_ataque > 0.0 and _calidad_visual < 3:
		var p := clampf(1.0 - _t_ataque / _dur_ataque, 0.0, 1.0)
		var pico := 2.0 if _calidad_visual == 0 else (1.6 if _calidad_visual == 1 else 1.1)
		if p < PREPARACION:
			var t := p / maxf(PREPARACION, 0.001)
			objetivo = lerpf(_brillo_arma_base, pico, t * t)
		elif p < PREPARACION + 0.12:
			objetivo = pico
		else:
			var t2 := clampf((p - PREPARACION - 0.12) / maxf(1.0 - PREPARACION - 0.12, 0.001), 0.0, 1.0)
			objetivo = lerpf(pico, _brillo_arma_base, t2)
	_brillo_arma = lerpf(_brillo_arma, objetivo, clampf(delta * 18.0, 0.0, 1.0))
	_mat_arma.set_shader_parameter("brillo_extra", _brillo_arma)


## Destello breve del color de la habilidad al lanzarla (golpe_arma.empezar lo llama).
func destello_habilidad(color: Color = Color(1.0, 0.9, 0.6), fuerte := false) -> void:
	if _calidad_visual >= 3:
		return
	var escala := 1.6 if fuerte else 1.0
	var flash := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	esfera.radial_segments = 10
	esfera.rings = 6
	flash.mesh = esfera
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(color.r, color.g, color.b, 0.6)
	flash.material_override = m
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.position = Vector3(0, 1.0, 0)
	flash.scale = Vector3.ONE * 0.3 * escala
	modelo.add_child(flash)
	var luz: OmniLight3D = null
	if _calidad_visual < 2:
		luz = OmniLight3D.new()
		luz.light_color = color
		luz.light_energy = 3.5 * escala
		luz.omni_range = 4.0 * escala
		luz.position = Vector3(0, 1.0, 0)
		luz.shadow_enabled = false
		modelo.add_child(luz)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 1.6 * escala, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.28)
	if luz != null:
		tw.tween_property(luz, "light_energy", 0.0, 0.28)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(flash):
			flash.queue_free()
		if luz != null and is_instance_valid(luz):
			luz.queue_free()
	)


## Cubitos que suben alrededor del personaje y se apagan (estilo del juego: partículas cuadradas).
func _particulas(colores: Array, cantidad: int, tam: float, plumas := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(tam, tam * (0.5 if plumas else 1.0), tam * (1.6 if plumas else 1.0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	caja.material = mat
	p.mesh = caja
	p.amount = cantidad
	p.lifetime = 2.2 if plumas else 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.position = Vector3(0, 0.9, 0)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0, -0.15 if plumas else 0.0, 0)
	p.initial_velocity_min = 0.15 if plumas else 0.3
	p.initial_velocity_max = 0.35 if plumas else 0.7
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	var g := Gradient.new()
	g.set_color(0, colores[0])
	g.set_color(1, Color(colores[-1], 0.0))
	for i in range(1, colores.size() - 1):
		g.add_point(float(i) / colores.size(), colores[i])
	p.color_ramp = g
	return p


## KO: se tumba de espaldas y le salen estrellitas sobre la cabeza (sin sangre).
func poner_ko(valor: bool) -> void:
	if valor and not ko:
		Son.ef(sonido_voz("ko"), global_position + Vector3(0, 1, 0))
	ko = valor
	entrada = Vector2.ZERO
	modelo.rotation.x = -PI / 2.0 if ko else 0.0
	if ko and _estrellas == null:
		_estrellas = Estrellas.new()
		modelo.add_child(_estrellas)
	elif not ko and _estrellas != null:
		_estrellas.queue_free()
		_estrellas = null


func angulo() -> float:
	return _angulo


func caminando() -> bool:
	return _moviendo


func colocar(punto: Vector3) -> void:
	global_position = punto + Vector3(0, 0.05, 0)
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	_enfriamiento = maxf(0.0, _enfriamiento - delta)
	_avanzar_ataque(delta)
	_aviso_arma(delta)
	_regenerar(delta)
	if control_externo:
		_animar(delta)
		return
	var dir := Vector3.ZERO if ko or not puede_mover_estados else _direccion_mundo()
	_moviendo = dir != Vector3.ZERO
	var rapidez := VELOCIDAD * _mult_velocidad()
	velocity.x = dir.x * rapidez
	velocity.z = dir.z * rapidez
	var en_suelo := is_on_floor()
	if en_suelo:
		velocity.y = 0.0
	else:
		velocity.y -= GRAVEDAD * delta
	if _pedir_salto:
		_pedir_salto = false
		if en_suelo and not ko and puede_mover_estados:
			velocity.y = sqrt(2.0 * GRAVEDAD * (altura_salto() + 0.12))
			Son.ef("salto", global_position)
			modelo.scale = Vector3(1.15, 0.72, 1.15)          # se encoge al despegar
			en_suelo = false
	if _moviendo and Time.get_ticks_msec() / 1000.0 >= _mirada_fija_hasta:
		if mira_con_camara():
			_angulo = atan2(dir.x, dir.z)               # detrás: se gira suave hacia donde va (sin las 8 direcciones)
		else:
			_mirar_hacia(dir)
		if en_suelo:
			_subir_escalon(Vector3(velocity.x, 0, velocity.z) * delta)
	var y_antes := global_position.y
	move_and_slide()
	_animar_salto(delta)
	# el cuerpo puede saltar el escalón de golpe; el modelo lo sigue suave
	var salto := global_position.y - y_antes
	if salto > 0.3:
		modelo.position.y -= salto
	modelo.position.y = lerpf(modelo.position.y, 0.0, clampf(SUAVIZADO_SUBIDA * delta, 0.0, 1.0))
	if en_primera_persona():
		_angulo = atan2(vista().x, vista().z)        # mira (y lo ven mirar) hacia donde mira la cámara
	modelo.rotation.y = lerp_angle(modelo.rotation.y, _angulo, clampf(GIRO * delta, 0.0, 1.0))
	_animar(delta)


## Joystick (pantalla) o WASD / flechas -> dirección en el suelo según la cámara.
func _direccion_mundo() -> Vector3:
	var teclas := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
				- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
				- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var foco := get_viewport().gui_get_focus_owner()
	if foco is LineEdit or foco is TextEdit:         # escribiendo (chat, precio del mercado): las letras no mueven
		teclas = Vector2.ZERO
	var ent := entrada if teclas == Vector2.ZERO else teclas.normalized()
	var largo: float = minf(ent.length(), 1.0)
	if largo < 0.15 or camara == null:
		return Vector3.ZERO
	var derecha := camara.global_basis.x
	derecha.y = 0.0
	var abajo := camara.global_basis.z     # hacia la cámara = abajo en la pantalla
	abajo.y = 0.0
	var d := derecha.normalized() * ent.x + abajo.normalized() * ent.y
	return d.normalized() * largo


## 8 direcciones: el modelo mira al frente por +Z.
func _mirar_hacia(dir: Vector3) -> void:
	var a := atan2(dir.x, dir.z)
	_angulo = snappedf(a, PI / 4.0)


## Salto (Espacio / botón): sube hasta altura_salto() bloques.
func saltar() -> void:
	if not control_externo:
		_pedir_salto = true


func altura_salto() -> float:
	return SALTO_SIN_PROGRESO if progreso == null else float(progreso.valores()["salto"])


## Caminando: si choca con un desnivel de hasta 1 bloque (sube_caminando), lo sube sin saltar.
func _subir_escalon(mov: Vector3) -> void:
	if mov.length() < 0.0001 or not test_move(global_transform, mov.normalized() * 0.1):
		return
	var tope := (1.0 if progreso == null else float(progreso.valores()["sube_caminando"])) + 0.1   # + margen de contacto
	if test_move(global_transform, Vector3(0, tope, 0)):
		return   # techo encima
	var subir := -1.0
	for h in [0.35, 0.6, 0.85, tope]:
		if not test_move(global_transform.translated(Vector3(0, h, 0)), mov.normalized() * 0.4):
			subir = h
			break
	if subir < 0.0:
		return   # más alto que 1 bloque: hay que saltar
	var h := subir
	global_position.y += h
	modelo.position.y -= h               # el modelo lo sigue suave


## Encoge al despegar, se estira en el aire y se aplasta un poco al caer.
func _animar_salto(delta: float) -> void:
	var en_suelo := is_on_floor()
	var meta := Vector3.ONE
	if not en_suelo and velocity.y > 1.0:
		meta = Vector3(0.9, 1.14, 0.9)
	if en_suelo and _en_el_aire:
		modelo.scale = Vector3(1.14, 0.8, 1.14)          # aterriza
		Son.ef("chapuzon" if sonido_paso() == "paso_agua" else "aterrizar", global_position)
	_en_el_aire = not en_suelo
	modelo.scale = modelo.scale.lerp(meta, clampf(10.0 * delta, 0.0, 1.0))


func _animar(delta: float) -> void:
	if _moviendo:
		_t_paso += delta
		if _t_paso >= TIEMPO_PASO:
			_t_paso = 0.0
			_paso = 1 - _paso
			if is_on_floor() and _paso == 0:
				Son.ef(sonido_paso(), global_position, -4.0)
	else:
		_t_paso = 0.0
		_paso = 0
	var activo := 0 if not _moviendo else (1 if _paso == 0 else 2)
	if _t_ataque > 0.0 and _modelos.size() > Razas.CUADRO_ATAQUE2:
		var hecho := _dur_ataque - _t_ataque
		var cambio := CAMBIO_DOS_ARMAS if Ataque.dos_armas(raza_ataque()) else PREPARACION
		activo = Razas.CUADRO_ATAQUE1 if hecho < _dur_ataque * cambio else Razas.CUADRO_ATAQUE2
	var c_hab := GolpeArma.cuadro(Time.get_ticks_msec() / 1000.0 - float(_hab[0]), float(_hab[1]), int(_hab[2]),
			float(_hab[3]), Ataque.dos_armas(raza_ataque()))
	if c_hab >= 0 and _modelos.size() > Razas.CUADRO_ATAQUE2:
		activo = c_hab
	cuadro_activo = activo
	for i in _modelos.size():
		_modelos[i].visible = i == activo


# ------------------------------------------------------------------ primera persona

func en_primera_persona() -> bool:
	return camara != null and camara.get("primera_persona") == true


## "gato_herido" / "perro_ko"... según el bando de la raza.
func sonido_voz(que: String) -> String:
	return ("perro_" if raza.begins_with("perro_") else "gato_") + que


## Paso según el suelo: agua (o lava) / piedra (pueblo, puerto, montaña, fortaleza) / pasto (bosque, pantano).
func sonido_paso() -> String:
	if mundo == null or not mundo.has_method("celda_de"):
		return "paso_pasto"
	var c: Vector2i = mundo.celda_de(global_position)
	if mundo.has_method("es_agua_o_lava") and mundo.es_agua_o_lava(c):
		return "paso_agua"
	if mundo.has_method("zona_en") and mundo.get("zonas") is Array:
		var r: int = mundo.zona_en(c)
		if r >= 0 and r < mundo.zonas.size():
			var id := str(mundo.zonas[r].get("id", ""))
			for piedra in ["pueblo", "puerto", "montana", "fort"]:
				if id.begins_with(piedra):
					return "paso_piedra"
	return "paso_pasto"


## Habilidad de arma: anima `veces` golpes cada `cada` s, el golpe de cada uno a los `en` s (golpe_arma.gd).
func animar_golpe(en: float, veces := 1, cada := 0.3) -> void:
	_hab = [Time.get_ticks_msec() / 1000.0, en, veces, cada]


## Queda mirando justo hacia `punto` (habilidades que lo dejan junto al objetivo) y lo mantiene `fijar` segundos
## aunque siga caminando; en primera persona también gira la vista.
func mirar_a(punto: Vector3, fijar := 0.7) -> void:
	var h := punto - global_position
	h.y = 0.0
	if h.length() < 0.05:
		return
	_angulo = atan2(h.x, h.z)
	modelo.rotation.y = _angulo
	_mirada_fija_hasta = Time.get_ticks_msec() / 1000.0 + fijar
	if en_primera_persona():
		camara.mirar_giro = atan2(-h.x, -h.z)


## Vista detrás del personaje o primera persona: el ataque y las habilidades apuntan con la cámara.
func mira_con_camara() -> bool:
	return camara != null and (camara.get("primera_persona") == true or camara.get("detras") == true)


## Hacia dónde mira la cámara (en el suelo) en esas vistas; ZERO en la vista normal.
func vista() -> Vector3:
	return camara.frente_vista() if mira_con_camara() else Vector3.ZERO


## En primera persona el cuerpo se esconde (no tapa la vista); el arma la pone la cámara.
func poner_primera_persona(si: bool) -> void:
	modelo.visible = not si


## Enfriamiento del ataque básico ahora (1 s a velocidad normal, menos con velocidad de ataque).
func enfriamiento_ataque() -> float:
	var va := 1.0 if progreso == null else float(progreso.valores()["velocidad_ataque"])   # agilidad
	return ENFRIAMIENTO_ATAQUE * mult_cadencia_estados / (va * mult_estados * (lanzador.mult_ataque() if lanzador else 1.0))


## Ataque cuerpo a cuerpo: anima el golpe y le pega al objetivo más cercano dentro del alcance
## cuando el arma baja (cuadro ataque2).
func atacar() -> void:
	if _enfriamiento > 0.0 or ko or not puede_atacar_estados or control_externo:
		return
	_enfriamiento = enfriamiento_ataque()
	_dur_ataque = _enfriamiento * ANIM_ATAQUE
	_t_ataque = _dur_ataque
	_impacto = null
	_soltar_pendiente = true
	_golpes_pendientes = GOLPES_DOS_ARMAS.duplicate() if Ataque.dos_armas(raza_ataque()) else []
	golpes += 1
	var mejor := elegir_objetivo()
	var frente := frente_modelo()
	if mejor != null:
		var hacia := mejor.global_position - global_position
		hacia.y = 0.0
		if hacia.length() > 0.01 and not _moviendo and not en_primera_persona():
			_angulo = atan2(hacia.x, hacia.z)         # quieto: se gira hacia él (auto-giro)
			modelo.rotation.y = _angulo
		punto_ataque = mejor.global_position
	else:
		punto_ataque = global_position + frente * alcance_ataque()
	if mejor == null:
		return
	if not _golpes_pendientes.is_empty():
		_impacto = mejor                               # dos armas: cada golpe tira su daño al bajar su arma
		return
	var danio := _tirar_danio()
	if fallo_estados > 0.0 and randf() < fallo_estados:
		Kit.texto(get_tree().current_scene, mejor.global_position + Vector3(0, 2.2, 0), "Falló", Color(0.85, 0.85, 0.9), 48)
		return
	_impacto = mejor
	_danio_pendiente = danio
	_critico_pendiente = _critico


## Daño de un golpe básico (con su propia tirada de crítico).
func _tirar_danio() -> int:
	var danio := randi_range(DANIO_MIN, DANIO_MAX)
	if progreso != null:
		var v := progreso.valores()
		danio = randi_range(int(v["ataque_min"]), int(v["ataque_max"]))
		_critico = randf() < float(v["prob_critico"])
		if _critico:
			danio = int(danio * float(v["danio_critico"]))
	return danio


## ¿Sigue en pie para recibir golpes?
static func _vivo(o: Node3D) -> bool:
	return o != null and is_instance_valid(o) and o.is_in_group("objetivo_combate") and o.get("ko") != true \
			and (o.get("vida") == null or float(o.get("vida")) > 0.0)


## Dos armas: golpe con la mano que baja. Si el objetivo ya cayó, va al siguiente dentro del alcance (o se pierde).
func _golpe_mano() -> void:
	var obj := _impacto if _vivo(_impacto) and delante(_impacto, alcance_ataque() + 0.6) else elegir_objetivo()
	_impacto = obj
	if obj == null or ko:
		if obj == null:
			Son.ef("fallo", global_position + Vector3(0, 1, 0))
		return
	if fallo_estados > 0.0 and randf() < fallo_estados:
		Kit.texto(get_tree().current_scene, obj.global_position + Vector3(0, 2.2, 0), "Falló", Color(0.85, 0.85, 0.9), 48)
		return
	Son.arma(Ataque.arma(raza_ataque()), global_position + Vector3(0, 1, 0))     # dos armas: un sonido por mano
	var danio := maxi(1, int(round(_tirar_danio() * Ataque.DANIO_DOS_ARMAS)))
	if Ataque.es_zarpazo(raza_ataque()):
		Ataque.efecto_zarpazo(get_tree().current_scene, obj.global_position + Vector3(0, 0.9, 0), frente_modelo())
	Kit.estallido(get_tree().current_scene, obj.global_position + Vector3(0, 0.9, 0),
			[Color(1, 1, 0.85), Color(1, 0.85, 0.4), Color.WHITE], 10, 3.0, 0.3)   # chispa de impacto
	_golpear(obj, danio, false, _critico)


## Alcance del ataque básico: el del arma + Ojo de cazador (pasiva de raza del Mau, +2 con el arco)
## + mejoras de habilidades (Ojo del halcón: +4 por 8 s).
const PASIVAS_ALCANCE := {"mau_egipcio__ojo_de_cazador": 2.0}


func alcance_ataque() -> float:
	var a := Ataque.alcance(raza_ataque())
	if progreso != null:
		var ids: Array = [str(progreso.pasiva_raza().get("id", ""))] + Array(progreso.pasivas)
		for id in ids:
			a += float(PASIVAS_ALCANCE.get(str(id), 0.0))
	if lanzador != null and Ataque.a_distancia(raza_ataque()):
		a += lanzador.mejora_valor("alcance")
	return a


## Hacia dónde mira el modelo del personaje (en el suelo): para ahí salen el ataque básico y las habilidades.
func frente_modelo() -> Vector3:
	return Vector3(sin(_angulo), 0.0, cos(_angulo))


## ¿`o` está delante del personaje (cono frontal de CONO_FRONTAL) y dentro de `alcance`?
const CONO_FRONTAL := 0.5          # coseno del medio ángulo: 60° a cada lado (cono de 120°)


func delante(o: Node3D, alcance: float) -> bool:
	var v := o.global_position - global_position
	v.y = 0.0
	var d := v.length() - float(o.get("radio") if o.get("radio") != null else 0.0)
	if d > alcance:
		return false
	return v.length() < 0.35 or v.normalized().dot(frente_modelo()) >= CONO_FRONTAL


## El enemigo más cercano dentro del alcance y del cono frontal (hacia donde mira el MODELO, no la cámara).
## Si no hay y el jugador está quieto, el más cercano dentro del alcance (atacar() lo gira hacia él);
## si se está moviendo, no se gira: pega hacia donde camina.
func elegir_objetivo() -> Node3D:
	var alcance := alcance_ataque()
	var en_cono: Node3D = null
	var d_cono := alcance
	var cualquiera: Node3D = null
	var d_cual := alcance
	for o in get_tree().get_nodes_in_group("objetivo_combate"):
		if o.get("ko") == true:
			continue
		var v: Vector3 = (o as Node3D).global_position - global_position
		v.y = 0.0
		var d := v.length() - float(o.get("radio") if o.get("radio") != null else 0.0)
		if d > alcance:
			continue
		if delante(o, alcance) and d <= d_cono:
			en_cono = o
			d_cono = d
		if d <= d_cual:
			cualquiera = o
			d_cual = d
	if en_cono != null or _moviendo or en_primera_persona():
		return en_cono
	return cualquiera


## Lleva la animación del ataque. Al pasar a ataque2 suelta el golpe: cuerpo a cuerpo el daño entra ahí;
## a distancia sale el proyectil y el daño entra cuando llega.
func _avanzar_ataque(delta: float) -> void:
	if _t_ataque <= 0.0:
		return
	_t_ataque = maxf(0.0, _t_ataque - delta)
	if not _golpes_pendientes.is_empty():
		var hecho := _dur_ataque - _t_ataque
		while not _golpes_pendientes.is_empty() and hecho >= _dur_ataque * float(_golpes_pendientes[0]):
			_golpes_pendientes.pop_front()
			_golpe_mano()
		if _golpes_pendientes.is_empty():
			_soltar_pendiente = false
		return
	if not _soltar_pendiente or _dur_ataque - _t_ataque < _dur_ataque * PREPARACION:
		return
	_soltar_pendiente = false
	var mejor := _impacto
	_impacto = null
	if ko:
		return
	Son.arma(Ataque.arma(raza_ataque()), global_position + Vector3(0, 1, 0))
	if Ataque.a_distancia(raza_ataque()):
		var desde := global_position + Vector3(0, 1.0, 0) + Vector3(sin(_angulo), 0, cos(_angulo)) * 0.45
		var hasta := punto_ataque + Vector3(0, 0.9, 0)
		if mejor != null and is_instance_valid(mejor):
			hasta = mejor.global_position + Vector3(0, 0.9, 0)
		var danio := _danio_pendiente
		var crit := _critico_pendiente
		Ataque.disparar(get_tree().current_scene, raza_ataque(), str(rarezas_equipo.get("arma", "normal")), desde, hasta,
				func() -> void: _golpear(mejor, danio, true, crit))
	else:
		if Ataque.es_zarpazo(raza_ataque()):
			var p_garra := global_position + Vector3(0, 0.9, 0) + frente_modelo() * 0.8
			if mejor != null and is_instance_valid(mejor):
				p_garra = mejor.global_position + Vector3(0, 0.9, 0)
			Ataque.efecto_zarpazo(get_tree().current_scene, p_garra, frente_modelo())
		_golpear(mejor, _danio_pendiente, false, _critico_pendiente)


func _golpear(mejor: Node3D, danio: int, a_distancia := false, critico := false) -> void:
	if mejor == null or not is_instance_valid(mejor) or not mejor.is_in_group("objetivo_combate"):
		if not a_distancia:
			Son.ef("fallo", global_position + Vector3(0, 1, 0))
		return
	if not a_distancia and not delante(mejor, alcance_ataque() + 0.6):
		Son.ef("fallo", global_position + Vector3(0, 1, 0))
		return                                         # quedó detrás o lejos: el golpe falla al aire
	Son.ef("impacto_critico" if critico else Ataque.sonido_impacto(raza_ataque()), mejor.global_position + Vector3(0, 1, 0))
	if lanzador:
		danio = lanzador.al_atacar(mejor, danio)
	danio = CartasCombate.al_golpear(self, mejor, danio)        # cartas del equipo
	mejor.recibir_golpe(danio)
	golpe_dado.emit(mejor, danio)


func _mult_velocidad() -> float:
	var m := 1.0 if progreso == null else float(progreso.valores()["velocidad"])
	m *= mult_estados
	if lanzador:
		m *= lanzador.mult_movimiento()
	return m


# ------------------------------------------------------------------ vida contra monstruos

func vida_max() -> int:
	if progreso == null:
		return 600
	var v := int(progreso.valores()["vida_max"])
	return v


func recibir_danio(danio: int, de: Node = null) -> void:
	if ko:
		return
	if vida < 0.0:
		vida = vida_max()
	danio = CartasCombate.al_recibir(self, danio, de)          # cartas: esquivar, menos daño, espinas
	if danio <= 0:
		return
	if lanzador:
		danio = lanzador.al_recibir(danio)
		if danio <= 0:
			return
	var red := 0.0 if progreso == null else float(progreso.valores()["reduccion_golpes"])
	var final := maxi(1, int(round(danio * (1.0 - red))))
	vida = maxf(0.0, vida - final)
	_sin_danio = 0.0
	Son.ef(sonido_voz("herido"), global_position + Vector3(0, 1, 0))
	vida_cambiada.emit(int(vida), vida_max())
	if vida <= 0.0:
		poner_ko(true)
		derrotado.emit()
	else:
		CartasCombate.tras_recibir(self)


## Golpe de otro jugador (lo calculó el servidor): quita esa fracción de la vida máxima, sin volver a reducirlo.
## No llega a 0 aquí: el KO del PvP lo avisa el servidor.
func perder_vida_pvp(fraccion: float) -> void:
	if ko or fraccion <= 0.0:
		return
	if vida < 0.0:
		vida = vida_max()
	vida = maxf(1.0, vida - fraccion * vida_max())
	_sin_danio = 0.0
	vida_cambiada.emit(int(vida), vida_max())


## Curación de habilidades (no pasa de la vida máxima).
func curar(cantidad: int) -> void:
	if ko:
		return
	if vida < 0.0:
		vida = vida_max()
	vida = minf(vida_max(), vida + cantidad)
	vida_cambiada.emit(int(vida), vida_max())


func curar_todo() -> void:
	vida = vida_max()
	vida_cambiada.emit(int(vida), vida_max())


func _regenerar(delta: float) -> void:
	if ko or vida < 0.0:
		return
	_sin_danio += delta
	var m := vida_max()
	if vida < m:
		var antes := int(vida)
		vida = minf(m, vida + regenera_vida() * delta)
		if int(vida) != antes:
			vida_cambiada.emit(int(vida), m)


## Vida que recupera por segundo ahora (sube con el nivel; la mitad poco después de recibir daño).
func regenera_vida() -> float:
	var nivel := progreso.nivel if progreso != null else 1
	var r := REGENERA_BASE + REGENERA_POR_NIVEL * nivel
	if progreso != null:
		r *= float(progreso.efectos_cartas()["regeneracion"])      # carta del Dragón Esmeralda Anciano
	return r * (REGENERA_EN_COMBATE if _sin_danio < REGENERA_TRAS else 1.0)


## Estados sobre este jugador (estados.gd): 0 = inmune (cartas), si no multiplica la duración.
func mult_duracion_estado(tipo: String) -> float:
	if progreso == null:
		return 1.0
	var ef: Dictionary = progreso.efectos_cartas()
	if ef["inmune"].has(tipo):
		return 0.0
	return float(ef["duracion"].get(tipo, 1.0))


## Estados que aplica este jugador (quemaduras al doble con la carta del Dragón de Fuego Anciano).
func mult_duracion_que_aplica(tipo: String) -> float:
	if tipo == "quemado" and progreso != null and bool(progreso.efectos_cartas()["quemado_doble"]):
		return 2.0
	return 1.0
