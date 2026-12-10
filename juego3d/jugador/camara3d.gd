extends Camera3D
## Cámara ortográfica orbital que sigue al jugador (misma proyección que el arte 2D al empezar:
## 45° de giro y 35.26° de inclinación). Gira libre a cualquier ángulo, suave.
##   Girar e inclinar: PC: arrastrar con clic derecho o medio; Q / E mantenidas giran continuo; R / F inclinan.
##                     Celular: arrastrar un dedo en una zona libre (no joystick ni botones);
##                     los dos botones de flecha giran mientras se mantienen apretados (girar_continuo()).
##   Zoom:    rueda del mouse, pellizco y trackpad.
##   Inclinación entre 35° y 60°.
## TRES VISTAS (tecla V o el botón del ojo del HUD las recorre: detrás -> primera persona -> normal -> detrás):
##   NORMAL: esta isométrica.   DETRÁS (la predeterminada): perspectiva FOV 70 detrás y por encima del hombro, a
##   3,5 bloques (rueda / pellizco: 2 a 6); si algo tapa al personaje, la cámara se acerca (raycast).
##   Se mira igual que en primera persona; el personaje camina relativo a la vista y se gira hacia donde va.
##   La última vista elegida se guarda en user://ajustes.cfg y se usa al volver a entrar.
## PRIMERA PERSONA: perspectiva (FOV 75) a la altura de los ojos, mirando hacia
## donde mira el personaje; su cuerpo se esconde y se ve el arma abajo a la derecha (se mueve con el golpe).
##   Mirar: PC: el mouse queda capturado (Esc lo suelta, clic en el mundo lo vuelve a tomar) o arrastrar con clic
##          derecho; celular: arrastrar un dedo en la zona libre. Vertical de -70° a +60°.
##   Al volver, la cámara de siempre con su último giro.
## El jugador camina relativo a la cámara (jugador3d.gd usa global_basis de esta cámara).
## Con zoom 1 un bloque mide en pantalla lo mismo que en el arte (110.5 px de medio ancho).

const Hud := preload("res://juego/hud/hud.gd")
const Razas := preload("res://juego3d/jugador/razas.gd")

signal primera_persona_cambiada(si: bool)
signal vista_cambiada(vista: int)

enum { VISTA_NORMAL, VISTA_DETRAS, VISTA_PRIMERA }
## Solo queda la vista detrás del personaje (las otras dos se quitaron del juego: ni el botón del ojo ni la V
## cambian de vista). El código de las otras queda por si se vuelven a usar.
const ORDEN_VISTAS := [VISTA_DETRAS]
const VISTA_PREDETERMINADA := VISTA_DETRAS
const AJUSTES := "user://ajustes.cfg"
const FOV_DETRAS := 62.0
const DIST_DETRAS := 3.0
const DIST_DETRAS_MIN := 1.8
const DIST_DETRAS_MAX := 5.2
const HOMBRO := Vector3(0.60, 1.35, 0.0)     # el pivote: sobre el hombro derecho (x en la vista, y sobre los pies)
const INCL_DETRAS := -9.0

const FOV_PP := 75.0
const OJOS := 1.3                      # altura de los ojos (bloques sobre los pies)
const MIRAR_MIN := -70.0
const MIRAR_MAX := 60.0
const MIRAR_POR_PIXEL := 0.18          # grados por px (mouse y dedo)
## Arma en primera persona: dónde queda la mano (espacio de la cámara) y el tamaño de las piezas.
const MANO_PP := Vector3(0.34, -0.44, -0.85)
const MANO_PP_DOS := Vector3(0.0, -0.44, -0.85)   # dos armas (dagas, hachas, puños): centradas
const ESCALA_ARMA_PP := 0.45

const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.6
const ZOOM_INICIAL := 0.6        # igual que la cámara 2D
const PASO_RUEDA := 1.1
const DISTANCIA := 40.0
const SUAVIZADO := 8.0
const GIRO_INICIAL := 45.0
const VELOCIDAD_GIRO := 10.0           # suavizado hacia el ángulo pedido
const GIRO_CONTINUO := 75.0            # grados por segundo con Q / E o los botones de flecha
const GIRO_POR_PIXEL := 0.3            # arrastre (mouse o dedo)
const INCLINACION_POR_PIXEL_ARRASTRE := 0.15
const INCLINACION_INICIAL := 35.264
const INCLINACION_MIN := 35.0
const INCLINACION_MAX := 60.0
const PASO_INCLINACION := 5.0    # por cada R / F
## Alto visible (en unidades del mundo) con zoom 1 en una pantalla de 1080 px de alto.
const TAMANO_ZOOM_1 := 1080.0 / (127.6 / 0.81649658)

var objetivo: Node3D = null
var zoom := ZOOM_INICIAL
var giro := GIRO_INICIAL                 # grados, el que se ve (va hacia giro_objetivo)
var giro_objetivo := GIRO_INICIAL
var inclinacion := INCLINACION_INICIAL   # grados
var inclinacion_objetivo := INCLINACION_INICIAL
var _dedos := {}
var _distancia_inicial := 0.0
var _zoom_inicial := 1.0
var _girando := 0                      # +1 / -1 mientras se mantiene un botón de flecha
var vista := VISTA_NORMAL
var primera_persona := false
var detras := false
var dist_detras := DIST_DETRAS
var _dist_vista := DIST_DETRAS       # la que se usa (más corta si algo tapa)
var _dist_dedos := 0.0
var _sacudida := 0.0                 # intensidad (bloques) de la sacudida que queda
var _sacudida_dur := 0.0
var mirar_giro := 0.0                  # radianes (giro de la vista en primera persona)
var mirar_incl := 0.0                  # grados (+ = hacia arriba)
var _arma_pp: Node3D = null            # arma frente a la cámara: un hijo por cuadro (Razas.CUADROS)
var _arma_cuadros: Array[Node3D] = []


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	near = 0.5
	far = 200.0
	_aplicar_rotacion()
	_fijar_zoom(ZOOM_INICIAL)
	make_current()
	if objetivo != null:
		global_position = _destino()


## Sacudida leve (golpes fuertes): se suma a la posición unos instantes.
func sacudir(intensidad: float, dur: float) -> void:
	_sacudida = maxf(_sacudida, intensidad)
	_sacudida_dur = maxf(_sacudida_dur, dur)


func _process(delta: float) -> void:
	_proceso_vista(delta)
	if _sacudida_dur > 0.0:
		_sacudida_dur -= delta
		var s := _sacudida * clampf(_sacudida_dur / 0.25, 0.0, 1.0)
		global_position += global_basis * Vector3(randf_range(-s, s), randf_range(-s, s), 0.0) * (1.0 if projection == PROJECTION_PERSPECTIVE else 6.0)
		if _sacudida_dur <= 0.0:
			_sacudida = 0.0


func _proceso_vista(delta: float) -> void:
	var sentido := _girando
	var foco := get_viewport().gui_get_focus_owner()
	var escribiendo := foco is LineEdit or foco is TextEdit   # chat o precio del mercado: Q y E son letras
	if Input.is_physical_key_pressed(KEY_Q) and not escribiendo:
		sentido += 1
	if Input.is_physical_key_pressed(KEY_E) and not escribiendo:
		sentido -= 1
	if vista != VISTA_NORMAL and objetivo != null:
		if sentido != 0:
			mirar_giro += deg_to_rad(GIRO_CONTINUO) * delta * signf(sentido)
		if primera_persona:
			_seguir_ojos()
		else:
			_seguir_detras(delta)
		return
	if sentido != 0:
		giro_objetivo += GIRO_CONTINUO * delta * signf(sentido)
	var t := clampf(VELOCIDAD_GIRO * delta, 0.0, 1.0)
	giro = lerpf(giro, giro_objetivo, t)
	inclinacion = lerpf(inclinacion, inclinacion_objetivo, t)
	if absf(giro - giro_objetivo) < 0.01:
		giro = giro_objetivo
	_aplicar_rotacion()
	if objetivo == null:
		return
	# la posición sigue al jugador con suavizado; al girar, el centro se mantiene en él
	var centro := global_position - global_basis.z * DISTANCIA
	var destino := objetivo.global_position + Vector3(0, 1.0, 0)
	centro = centro.lerp(destino, clampf(SUAVIZADO * delta, 0.0, 1.0))
	global_position = centro + global_basis.z * DISTANCIA


# ------------------------------------------------------------------ primera persona

## V / botón del ojo: detrás -> primera persona -> normal -> detrás.
func siguiente_vista() -> void:
	var i := ORDEN_VISTAS.find(vista)
	poner_vista(ORDEN_VISTAS[(i + 1) % ORDEN_VISTAS.size()])


func alternar_primera_persona() -> void:
	siguiente_vista()


func poner_primera_persona(si: bool) -> void:
	poner_vista(VISTA_PRIMERA if si else VISTA_NORMAL)


func poner_vista(v: int, guardar := true) -> void:
	if not v in ORDEN_VISTAS:
		v = VISTA_DETRAS                         # las vistas quitadas: siempre detrás del personaje
	if v == vista or objetivo == null:
		return
	var antes := vista
	if antes == VISTA_PRIMERA:
		if _arma_pp != null:
			_arma_pp.queue_free()
			_arma_pp = null
			_arma_cuadros.clear()
		if objetivo.has_method("poner_primera_persona"):
			objetivo.poner_primera_persona(false)
	vista = v
	primera_persona = v == VISTA_PRIMERA
	detras = v == VISTA_DETRAS
	if v == VISTA_NORMAL:
		projection = PROJECTION_ORTHOGONAL
		near = 0.5
		far = 200.0
		_fijar_zoom(zoom)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		giro = giro_objetivo                  # vuelve con su último giro
		_aplicar_rotacion()
		global_position = _destino()
	else:
		projection = PROJECTION_PERSPECTIVE
		fov = FOV_PP if primera_persona else FOV_DETRAS
		near = 0.05
		far = 160.0
		if antes == VISTA_NORMAL:
			# mira hacia donde mira el personaje (su frente es +Z del modelo; la cámara mira por -Z)
			var a: float = objetivo.angulo() if objetivo.has_method("angulo") else 0.0
			mirar_giro = a + PI
			mirar_incl = -8.0 if primera_persona else INCL_DETRAS
		if primera_persona:
			_armar_arma_pp()
			if objetivo.has_method("poner_primera_persona"):
				objetivo.poner_primera_persona(true)
		else:
			_dist_vista = dist_detras
			_seguir_detras(1.0)
		if not Hud.tactil():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	primera_persona_cambiada.emit(primera_persona)
	vista_cambiada.emit(v)
	if guardar:
		var cfg := ConfigFile.new()
		cfg.load(AJUSTES)
		cfg.set_value("camara", "vista", v)
		cfg.save(AJUSTES)


## La última vista elegida en este equipo (la predeterminada: detrás del personaje). Si la guardada es una de
## las quitadas, detrás del personaje.
static func vista_guardada() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(AJUSTES) != OK:
		return VISTA_PREDETERMINADA
	var v := int(cfg.get_value("camara", "vista", VISTA_PREDETERMINADA))
	return v if v in ORDEN_VISTAS else VISTA_PREDETERMINADA


## Detrás y por encima del hombro, mirando hacia mirar_giro; si algo tapa al personaje, se acerca.
func _seguir_detras(delta: float) -> void:
	rotation = Vector3(deg_to_rad(mirar_incl), mirar_giro, 0.0)
	var sube: float = objetivo.modelo.position.y if objetivo.get("modelo") != null else 0.0
	var pivote: Vector3 = objetivo.global_position + Vector3(0, HOMBRO.y + sube, 0) + global_basis.x * HOMBRO.x
	var quiere := dist_detras
	var espacio := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pivote, pivote + global_basis.z * (dist_detras + 0.3))
	if objetivo is CollisionObject3D:
		q.exclude = [(objetivo as CollisionObject3D).get_rid()]
	var hit := espacio.intersect_ray(q)
	if not hit.is_empty():
		quiere = maxf(0.4, pivote.distance_to(hit["position"]) - 0.3)
	# se acerca de una (para no quedar tapada) y se aleja suave
	_dist_vista = quiere if quiere < _dist_vista else lerpf(_dist_vista, quiere, clampf(6.0 * delta, 0.0, 1.0))
	global_position = pivote + global_basis.z * _dist_vista


func _zoom_detras(factor: float) -> void:
	dist_detras = clampf(dist_detras * factor, DIST_DETRAS_MIN, DIST_DETRAS_MAX)


## Frente de la vista en el suelo (para caminar, atacar y apuntar habilidades).
func frente_vista() -> Vector3:
	return Vector3(-sin(mirar_giro), 0.0, -cos(mirar_giro))


func mirar(rel: Vector2) -> void:
	mirar_giro -= deg_to_rad(rel.x * MIRAR_POR_PIXEL)
	mirar_incl = clampf(mirar_incl - rel.y * MIRAR_POR_PIXEL, MIRAR_MIN, MIRAR_MAX)


func _seguir_ojos() -> void:
	var sube: float = objetivo.modelo.position.y if objetivo.get("modelo") != null else 0.0
	global_position = objetivo.global_position + Vector3(0, OJOS + sube, 0)
	rotation = Vector3(deg_to_rad(mirar_incl), mirar_giro, 0.0)
	# el arma muestra el mismo cuadro que el cuerpo (quieto, caminando o el golpe)
	if _arma_pp != null:
		var activo: int = objetivo.get("cuadro_activo") if objetivo.get("cuadro_activo") != null else 0
		for i in _arma_cuadros.size():
			_arma_cuadros[i].visible = i == activo


## Las piezas arma_<rareza>_<cuadro>.glb del equipo, escaladas y espejadas frente a la cámara, abajo a la derecha.
func _armar_arma_pp() -> void:
	var raza: String = str(objetivo.get("raza"))
	var rarezas: Dictionary = objetivo.get("rarezas_equipo") if objetivo.get("rarezas_equipo") is Dictionary else {}
	var rareza := str(rarezas.get("arma", "normal"))
	var material := ShaderMaterial.new()
	material.shader = load("res://juego3d/materiales/voxel.gdshader")
	_arma_pp = Node3D.new()
	_arma_pp.name = "ArmaPrimeraPersona"
	add_child(_arma_pp)
	var caja := AABB()
	for cuadro in Razas.CUADROS:
		var ruta := "res://arte3d/equipo/%s/arma_%s_%s.glb" % [raza, rareza, cuadro]
		var n := Node3D.new()
		if ResourceLoader.exists(ruta):
			var m: Node3D = (load(ruta) as PackedScene).instantiate()
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = material
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if cuadro == "quieto":
					caja = (mi as MeshInstance3D).get_aabb() if caja.size == Vector3.ZERO else caja.merge((mi as MeshInstance3D).get_aabb())
			n.add_child(m)
		n.visible = cuadro == "quieto"
		_arma_pp.add_child(n)
		_arma_cuadros.append(n)
	# la mano: centro del arma en x / z, a la altura del puño (9 vóxeles de 1/24)
	var mano := Vector3(caja.get_center().x, 9.0 / 24.0, caja.get_center().z)
	var dos := caja.size.x > 0.6                           # una en cada mano
	# girada media vuelta (el frente del modelo es +Z y la cámara mira por -Z) y espejada para que quede a la derecha
	var b := Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(-ESCALA_ARMA_PP, ESCALA_ARMA_PP, ESCALA_ARMA_PP))
	b = Basis(Vector3.RIGHT, 0.12) * b                     # la punta se aleja un poco
	_arma_pp.transform = Transform3D(b, (MANO_PP_DOS if dos else MANO_PP) - b * mano)


func _aplicar_rotacion() -> void:
	rotation = Vector3(deg_to_rad(-inclinacion), deg_to_rad(giro), 0.0)


func _destino() -> Vector3:
	# apunta al cuerpo del jugador (un poco sobre los pies)
	return objetivo.global_position + Vector3(0, 1.0, 0) + global_basis.z * DISTANCIA


## Botones de flecha: +1 / -1 gira continuo mientras están apretados, 0 para.
func girar_continuo(sentido: int) -> void:
	_girando = sentido


func arrastrar(rel: Vector2) -> void:
	giro_objetivo -= rel.x * GIRO_POR_PIXEL
	inclinar(rel.y * INCLINACION_POR_PIXEL_ARRASTRE)


func inclinar(grados: float) -> void:
	inclinacion_objetivo = clampf(inclinacion_objetivo + grados, INCLINACION_MIN, INCLINACION_MAX)


## V: pasa a la vista siguiente (detrás -> primera persona -> normal). Se lee en _input, antes que la interfaz,
## para que ningún botón con foco se la quede; sirve la tecla física V y la letra V (otros teclados).
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.physical_keycode == KEY_V or event.keycode == KEY_V):
		var foco := get_viewport().gui_get_focus_owner()
		if foco is LineEdit or foco is TextEdit:
			return                                   # escribiendo texto: la V es una letra
		if ORDEN_VISTAS.size() < 2:
			return                                   # una sola vista: la V no hace nada
		siguiente_vista()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if vista != VISTA_NORMAL:
		_entrada_primera_persona(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R:
				inclinar(PASO_INCLINACION)
			KEY_F:
				inclinar(-PASO_INCLINACION)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_dedos[event.index] = event.position
		else:
			_dedos.erase(event.index)
		_reiniciar_pellizco()
	elif event is InputEventScreenDrag:
		if not _dedos.has(event.index):
			return
		_dedos[event.index] = event.position
		if _dedos.size() >= 2 and _distancia_inicial > 0.0:
			var p := _dedos.values()
			var a: Vector2 = p[0]
			var b: Vector2 = p[1]
			_fijar_zoom(_zoom_inicial * a.distance_to(b) / _distancia_inicial)
		elif _dedos.size() == 1 and Hud.tactil():   # en PC el clic izquierdo emula un dedo: ahí no gira
			# un dedo en zona libre (el joystick y los botones ya se quedaron con los suyos)
			arrastrar(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		arrastrar(event.relative)
	elif event is InputEventMagnifyGesture:
		_fijar_zoom(zoom * event.factor)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_fijar_zoom(zoom * PASO_RUEDA)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_fijar_zoom(zoom / PASO_RUEDA)


func _entrada_primera_persona(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			or event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE)):
		mirar(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not Hud.tactil():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if objetivo.has_method("atacar"):
				objetivo.atacar()                     # clic con el mouse capturado = ataque básico
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and detras and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_detras(1.0 / PASO_RUEDA if event.button_index == MOUSE_BUTTON_WHEEL_UP else PASO_RUEDA)
	elif event is InputEventMagnifyGesture and detras:
		_zoom_detras(1.0 / event.factor)
	elif event is InputEventScreenTouch and Hud.tactil():
		if event.pressed:
			_dedos[event.index] = event.position
		else:
			_dedos.erase(event.index)
		_dist_dedos = 0.0
	elif event is InputEventScreenDrag and Hud.tactil() and _dedos.has(event.index):
		_dedos[event.index] = event.position
		if _dedos.size() == 1:                        # un dedo en la zona libre mira
			mirar(event.relative)
		elif _dedos.size() >= 2 and detras:           # pellizco: acerca / aleja
			var p := _dedos.values()
			var d: float = (p[0] as Vector2).distance_to(p[1])
			if _dist_dedos > 0.0 and d > 0.0:
				_zoom_detras(_dist_dedos / d)
			_dist_dedos = d
		get_viewport().set_input_as_handled()


func _reiniciar_pellizco() -> void:
	if _dedos.size() >= 2:
		var p := _dedos.values()
		var a: Vector2 = p[0]
		var b: Vector2 = p[1]
		_distancia_inicial = a.distance_to(b)
		_zoom_inicial = zoom
	else:
		_distancia_inicial = 0.0


func _fijar_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	keep_aspect = KEEP_HEIGHT
	size = TAMANO_ZOOM_1 / zoom
