extends "res://juego/hud/boton_tactil.gd"
## Botón redondo que pasa por las 3 vistas (también la tecla V en PC): detrás -> primera persona -> normal.
## Mismo dibujo que los botones de girar (boton_girar.gd): fondo violeta oscuro, borde dorado, brillo.
## El símbolo muestra la vista actual: normal = cubo isométrico, detrás = cabeza y hombros vistos de atrás,
## primera persona = ojo (con el fondo dorado oscuro).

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
var vista := 0:                    # camara3d: 0 normal, 1 detrás, 2 primera persona
	set(v):
		vista = v
		activo = v == 2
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
	if vista == 0:
		_cubo(c, r)
		return
	if vista == 1:
		_espalda(c, r)
		return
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


## Vista normal: un cubo isométrico (caras arriba, izquierda y derecha con distinto claro).
func _cubo(c: Vector2, r: float) -> void:
	var a := r * 0.42
	var arriba := c + Vector2(0, -a)
	var izq := c + Vector2(-a * 0.87, -a * 0.5)
	var der := c + Vector2(a * 0.87, -a * 0.5)
	var centro := c
	var abajo := c + Vector2(0, a)
	var izq_b := c + Vector2(-a * 0.87, a * 0.5)
	var der_b := c + Vector2(a * 0.87, a * 0.5)
	draw_colored_polygon(PackedVector2Array([arriba, der, centro, izq]), SIMBOLO)
	draw_colored_polygon(PackedVector2Array([izq, centro, abajo, izq_b]), SIMBOLO.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([centro, der, der_b, abajo]), SIMBOLO.darkened(0.38))


## Vista detrás: cabeza con orejas y hombros vistos desde atrás.
func _espalda(c: Vector2, r: float) -> void:
	var cab := r * 0.24
	var cc := c + Vector2(0, -r * 0.12)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.55, r * 0.55), c + Vector2(-r * 0.42, r * 0.18), c + Vector2(r * 0.42, r * 0.18),
		c + Vector2(r * 0.55, r * 0.55)]), SIMBOLO.darkened(0.15))
	draw_rect(Rect2(cc - Vector2(cab, cab), Vector2(cab, cab) * 2.0), SIMBOLO)
	for lado in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			cc + Vector2(lado * cab, -cab), cc + Vector2(lado * cab * 0.25, -cab),
			cc + Vector2(lado * cab * 0.75, -cab * 1.7)]), SIMBOLO)
