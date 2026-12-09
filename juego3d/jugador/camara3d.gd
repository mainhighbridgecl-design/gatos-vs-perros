extends Camera3D
## Cámara ortográfica orbital que sigue al jugador (misma proyección que el arte 2D al empezar:
## 45° de giro y 35.26° de inclinación). Gira libre a cualquier ángulo, suave.
##   Girar e inclinar: PC: arrastrar con clic derecho o medio; Q / E mantenidas giran continuo; R / F inclinan.
##                     Celular: arrastrar un dedo en una zona libre (no joystick ni botones);
##                     los dos botones de flecha giran mientras se mantienen apretados (girar_continuo()).
##   Zoom:    rueda del mouse, pellizco y trackpad.
##   Inclinación entre 35° y 60°.
## PRIMERA PERSONA (tecla V o el botón del ojo del HUD): perspectiva (FOV 75) a la altura de los ojos, mirando hacia
## donde mira el personaje; su cuerpo se esconde y se ve el arma abajo a la derecha (se mueve con el golpe).
##   Mirar: PC: el mouse queda capturado (Esc lo suelta, clic en el mundo lo vuelve a tomar) o arrastrar con clic
##          derecho; celular: arrastrar un dedo en la zona libre. Vertical de -70° a +60°.
##   Al volver, la cámara de siempre con su último giro.
## El jugador camina relativo a la cámara (jugador3d.gd usa global_basis de esta cámara).
## Con zoom 1 un bloque mide en pantalla lo mismo que en el arte (110.5 px de medio ancho).

const Hud := preload("res://juego/hud/hud.gd")
const Razas := preload("res://juego3d/jugador/razas.gd")

signal primera_persona_cambiada(si: bool)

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
var primera_persona := false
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


func _process(delta: float) -> void:
	var sentido := _girando
	if Input.is_physical_key_pressed(KEY_Q):
		sentido += 1
	if Input.is_physical_key_pressed(KEY_E):
		sentido -= 1
	if primera_persona:
		if sentido != 0:
			mirar_giro += deg_to_rad(GIRO_CONTINUO) * delta * signf(sentido)
		_seguir_ojos()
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

func alternar_primera_persona() -> void:
	poner_primera_persona(not primera_persona)


func poner_primera_persona(si: bool) -> void:
	if si == primera_persona or objetivo == null:
		return
	primera_persona = si
	if si:
		projection = PROJECTION_PERSPECTIVE
		fov = FOV_PP
		near = 0.05
		far = 160.0
		# mira hacia donde mira el personaje (su frente es +Z del modelo; la cámara mira por -Z)
		var a: float = objetivo.angulo() if objetivo.has_method("angulo") else 0.0
		mirar_giro = a + PI
		mirar_incl = -8.0
		_armar_arma_pp()
		if not Hud.tactil():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		projection = PROJECTION_ORTHOGONAL
		near = 0.5
		far = 200.0
		_fijar_zoom(zoom)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _arma_pp != null:
			_arma_pp.queue_free()
			_arma_pp = null
			_arma_cuadros.clear()
		giro = giro_objetivo                  # vuelve con su último giro
		_aplicar_rotacion()
		global_position = _destino()
	if objetivo.has_method("poner_primera_persona"):
		objetivo.poner_primera_persona(si)
	primera_persona_cambiada.emit(si)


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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		alternar_primera_persona()
		get_viewport().set_input_as_handled()
		return
	if primera_persona:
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
	elif event is InputEventScreenTouch and Hud.tactil():
		if event.pressed:
			_dedos[event.index] = event.position
		else:
			_dedos.erase(event.index)
	elif event is InputEventScreenDrag and Hud.tactil() and _dedos.has(event.index):
		if _dedos.size() == 1:                        # un dedo en la zona libre mira
			mirar(event.relative)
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
