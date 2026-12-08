extends "res://juego/hud/boton_tactil.gd"
## Botón redondo para girar la cámara (solo celular). No hay arte de flecha en arte/hud, así que se dibuja
## con los colores de los botones redondos del HUD (slot_habilidad_vacio.png): fondo violeta oscuro,
## borde dorado, brillo arriba a la izquierda y el símbolo en el mismo claro que su "+".

const FONDO := Color8(70, 64, 84)
const FONDO_PRESIONADO := Color8(52, 47, 64)
const BORDE := Color8(236, 190, 72)
const SIMBOLO := Color8(200, 216, 200)
const BRILLO := Color(1, 1, 1, 0.16)

@export var sentido := 1          # 1: flecha hacia la izquierda (antihorario), -1: hacia la derecha

var _apretado := false


func _ready() -> void:
	super._ready()
	presionado.connect(func() -> void: _apretado = true; queue_redraw())
	soltado.connect(func() -> void: _apretado = false; queue_redraw())


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	draw_circle(c + Vector2(0, r * 0.06), r, Color(0, 0, 0, 0.25))          # sombra
	draw_circle(c, r, BORDE)
	draw_circle(c, r * 0.88, FONDO_PRESIONADO if _apretado else FONDO)
	draw_circle(c + Vector2(-r * 0.35, -r * 0.42), r * 0.3, BRILLO)
	# arco de 3/4 de vuelta con punta de flecha
	var ra := r * 0.42
	var grosor := r * 0.15
	var desde := -PI * 0.75 if sentido == 1 else -PI * 0.25
	var hasta := desde + (PI * 1.5) * (-1.0 if sentido == 1 else 1.0)
	draw_arc(c, ra, minf(desde, hasta), maxf(desde, hasta), 32, SIMBOLO, grosor, true)
	var a := desde
	var punta := c + Vector2(cos(a), sin(a)) * ra
	var tang := Vector2(-sin(a), cos(a)) * (1.0 if sentido == 1 else -1.0)
	var normal := Vector2(cos(a), sin(a))
	var largo := r * 0.32
	draw_colored_polygon(PackedVector2Array([
		punta - tang * largo * 0.9,
		punta + normal * largo * 0.75 + tang * largo * 0.35,
		punta - normal * largo * 0.75 + tang * largo * 0.35,
	]), SIMBOLO)
