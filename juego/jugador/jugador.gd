extends Node2D
## Maine Coon jugable. Se mueve en coordenadas de celda (x, z) usando la API de Mundo
## (Parte A): celda_a_pantalla, altura_suave, puede_pasar, orden_z.

signal golpe_dado(objetivo: Node, danio: int)

const RAZA := "gato_maine_coon"
const DIRECCIONES := ["frente_izq", "frente_der", "espalda_der", "espalda_izq"]
const VELOCIDAD := 3.0          # celdas por segundo
const TIEMPO_PASO := 0.16       # segundos entre camina1 y camina2
const ALCANCE_ATAQUE := 1.6     # celdas
const ENFRIAMIENTO_ATAQUE := 0.45
const DANIO_MIN := 60
const DANIO_MAX := 80
## Píxeles entre el borde inferior del sprite y el punto donde apoya los pies.
const APOYO_PIES := 34.0

var mundo: Node = null          # instancia de Mundo (sin tipar: la Parte A puede llegar después)
var pos := Vector2.ZERO         # posición en celdas: pos.x = x, pos.y = z
var alto := 0.0
var direccion := "frente_der"
var entrada := Vector2.ZERO     # vector del joystick en espacio de pantalla (largo 0..1)

var _texturas := {}
var _moviendo := false
var _t_paso := 0.0
var _paso := 0
var _enfriamiento := 0.0

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	for d in DIRECCIONES:
		for f in ["quieto", "camina1", "camina2"]:
			var ruta := "res://arte/personajes/%s/%s_%s_%s.png" % [RAZA, RAZA, d, f]
			_texturas[d + "_" + f] = load(ruta)
	_actualizar_sprite()


## Coloca al jugador en una celda (normalmente mundo.inicio).
func colocar(celda: Vector2i) -> void:
	pos = Vector2(celda.x, celda.y)
	_actualizar_posicion()


func _process(delta: float) -> void:
	_enfriamiento = max(0.0, _enfriamiento - delta)
	if mundo == null:
		return

	var largo: float = min(entrada.length(), 1.0)
	_moviendo = largo > 0.15
	if _moviendo:
		_elegir_direccion(entrada)
		var paso: Vector2 = _pantalla_a_celdas(entrada).normalized() * largo * VELOCIDAD * delta
		# Eje x y eje z por separado: así se desliza a lo largo de paredes y bordes.
		_intentar_mover(Vector2(pos.x + paso.x, pos.y))
		_intentar_mover(Vector2(pos.x, pos.y + paso.y))
		_t_paso += delta
		if _t_paso >= TIEMPO_PASO:
			_t_paso = 0.0
			_paso = 1 - _paso
	else:
		_t_paso = 0.0
		_paso = 0

	_actualizar_posicion()
	_actualizar_sprite()


## Celda que ocupa una posición (las celdas están centradas en coordenadas enteras,
## como celda_a_pantalla(x, z, alto) da el centro de la cara superior).
static func celda_de(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.y))


func _intentar_mover(nueva: Vector2) -> void:
	var desde := celda_de(pos)
	var hacia := celda_de(nueva)
	if desde == hacia:
		pos = nueva
		return
	# El muñeco (y otros objetivos) ocupan su celda: Mundo no los conoce.
	for o in get_tree().get_nodes_in_group("objetivo_combate"):
		if celda_de(o.pos) == hacia:
			return
	if mundo.puede_pasar(desde, hacia):
		pos = nueva


## Convierte una dirección de pantalla en una dirección en celdas, usando los ejes
## isométricos que entrega el propio Mundo.
func _pantalla_a_celdas(v: Vector2) -> Vector2:
	var o: Vector2 = mundo.celda_a_pantalla(0.0, 0.0, 0.0)
	var ex: Vector2 = mundo.celda_a_pantalla(1.0, 0.0, 0.0) - o
	var ez: Vector2 = mundo.celda_a_pantalla(0.0, 1.0, 0.0) - o
	var det := ex.x * ez.y - ez.x * ex.y
	if is_zero_approx(det):
		return Vector2.ZERO
	return Vector2((v.x * ez.y - ez.x * v.y) / det, (ex.x * v.y - v.x * ex.y) / det)


func _elegir_direccion(v: Vector2) -> void:
	var lado := "der" if v.x >= 0.0 else "izq"
	var frente := direccion.begins_with("frente")
	if absf(v.y) > 0.05:
		frente = v.y > 0.0
	direccion = ("frente_" if frente else "espalda_") + lado


func _actualizar_posicion() -> void:
	if mundo == null:
		return
	alto = mundo.altura_suave(pos.x, pos.y)
	position = mundo.celda_a_pantalla(pos.x, pos.y, alto)
	z_index = mundo.orden_z(pos.x, pos.y, alto)


func _actualizar_sprite() -> void:
	var cuadro := "quieto"
	if _moviendo:
		cuadro = "camina1" if _paso == 0 else "camina2"
	var tex: Texture2D = _texturas.get(direccion + "_" + cuadro)
	if tex == null:
		return
	sprite.texture = tex
	# Anclado abajo al centro: los cuadros tienen alturas distintas y así no "saltan".
	sprite.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height() + APOYO_PIES)


## Ataque cuerpo a cuerpo: golpea al objetivo más cercano dentro del alcance.
func atacar() -> void:
	if _enfriamiento > 0.0:
		return
	_enfriamiento = ENFRIAMIENTO_ATAQUE
	var mejor: Node = null
	var mejor_d := ALCANCE_ATAQUE
	for o in get_tree().get_nodes_in_group("objetivo_combate"):
		var d: float = pos.distance_to(o.pos)
		if d <= mejor_d:
			mejor = o
			mejor_d = d
	if mejor == null:
		return
	# Mira hacia el objetivo antes de golpear.
	if mundo != null:
		var a: Vector2 = mundo.celda_a_pantalla(pos.x, pos.y, 0.0)
		var b: Vector2 = mundo.celda_a_pantalla(mejor.pos.x, mejor.pos.y, 0.0)
		_elegir_direccion(b - a)
		_actualizar_sprite()
	var danio := randi_range(DANIO_MIN, DANIO_MAX)
	mejor.recibir_golpe(danio)
	golpe_dado.emit(mejor, danio)
