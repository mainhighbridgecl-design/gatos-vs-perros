extends Camera3D
## Cámara ortográfica orbital que sigue al jugador (misma proyección que el arte 2D al empezar:
## 45° de giro y 35.26° de inclinación). Gira libre a cualquier ángulo, suave.
##   Girar e inclinar: PC: arrastrar con clic derecho o medio; Q / E mantenidas giran continuo; R / F inclinan.
##                     Celular: arrastrar un dedo en una zona libre (no joystick ni botones);
##                     los dos botones de flecha giran mientras se mantienen apretados (girar_continuo()).
##   Zoom:    rueda del mouse, pellizco y trackpad.
##   Inclinación entre 35° y 60°.
## El jugador camina relativo a la cámara (jugador3d.gd usa global_basis de esta cámara).
## Con zoom 1 un bloque mide en pantalla lo mismo que en el arte (110.5 px de medio ancho).

const Hud := preload("res://juego/hud/hud.gd")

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
