extends "res://juego/hud/boton_tactil.gd"
## Botón redondo de salto (solo celular; en PC es la tecla Espacio). Mismo dibujo que los botones de girar
## (boton_girar.gd): fondo violeta oscuro, borde dorado, brillo; el símbolo es una flecha hacia arriba sobre una raya.

const FONDO := Color8(70, 64, 84)
const FONDO_PRESIONADO := Color8(52, 47, 64)
const BORDE := Color8(236, 190, 72)
const SIMBOLO := Color8(200, 216, 200)
const BRILLO := Color(1, 1, 1, 0.16)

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
	var g := r * 0.15
	# raya del suelo y flecha hacia arriba
	draw_line(c + Vector2(-r * 0.42, r * 0.42), c + Vector2(r * 0.42, r * 0.42), SIMBOLO, g, true)
	draw_line(c + Vector2(0, r * 0.22), c + Vector2(0, -r * 0.2), SIMBOLO, g, true)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r * 0.55), c + Vector2(r * 0.34, -r * 0.14), c + Vector2(-r * 0.34, -r * 0.14),
	]), SIMBOLO)
