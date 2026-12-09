extends "res://juego/hud/boton_tactil.gd"
## Botón redondo para pasar a primera persona y volver (también la tecla V en PC). Mismo dibujo que los botones de
## girar (boton_girar.gd): fondo violeta oscuro, borde dorado, brillo; en vez de la flecha, un ojo.
## Encendido (en primera persona) el fondo queda dorado oscuro.

const FONDO := Color8(70, 64, 84)
const FONDO_PRESIONADO := Color8(52, 47, 64)
const FONDO_ACTIVO := Color8(120, 92, 40)
const BORDE := Color8(236, 190, 72)
const SIMBOLO := Color8(200, 216, 200)
const PUPILA := Color8(40, 36, 52)
const BRILLO := Color(1, 1, 1, 0.16)

var activo := false:
	set(v):
		activo = v
		queue_redraw()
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
	var fondo := FONDO_ACTIVO if activo else FONDO
	draw_circle(c, r * 0.88, FONDO_PRESIONADO if _apretado else fondo)
	draw_circle(c + Vector2(-r * 0.35, -r * 0.42), r * 0.3, BRILLO)
	# ojo: almendra (dos arcos), iris y pupila
	var ancho := r * 0.58
	var alto := r * 0.36
	var puntos := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		var x := lerpf(-ancho, ancho, t)
		puntos.append(c + Vector2(x, -alto * (1.0 - pow(x / ancho, 2.0))))
	for i in 25:
		var t := float(i) / 24.0
		var x := lerpf(ancho, -ancho, t)
		puntos.append(c + Vector2(x, alto * (1.0 - pow(x / ancho, 2.0))))
	draw_colored_polygon(puntos, SIMBOLO)
	draw_circle(c, alto * 0.78, BORDE)
	draw_circle(c, alto * 0.42, PUPILA)
	draw_circle(c + Vector2(-alto * 0.25, -alto * 0.25), alto * 0.16, Color(1, 1, 1, 0.8))
