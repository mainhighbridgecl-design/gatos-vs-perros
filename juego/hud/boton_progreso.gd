extends Control
## Insignia redonda sobre la esquina del retrato: muestra el nivel y abre el panel de progreso (stats y árbol).
## Puntito rojo encima cuando hay puntos sin gastar. Mismos colores que los botones redondos del HUD
## (slot_habilidad_vacio.png: fondo violeta oscuro, borde dorado). Funciona con mouse y con dedo.

signal presionado

const FONDO := Color8(70, 64, 84)
const BORDE := Color8(236, 190, 72)
const TEXTO := Color(0.98, 0.92, 0.78)
const OSCURO := Color(0.12, 0.08, 0.1)
const AVISO := Color8(226, 52, 48)

var nivel := 1:
	set(v):
		nivel = v
		queue_redraw()
var solo_aviso := false            # sin la insignia del nivel: solo el puntito rojo (el nivel va en el nombre)
var aviso := false:                 # hay puntos libres
	set(v):
		aviso = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	tooltip_text = "Stats y habilidades"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		presionado.emit()
		accept_event()


func _draw() -> void:
	if solo_aviso:
		if aviso:
			var q := size / 2.0
			var rr := minf(size.x, size.y) / 2.0
			draw_circle(q, rr, Color.WHITE)
			draw_circle(q, rr * 0.8, AVISO)
		return
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	draw_circle(c + Vector2(0, r * 0.08), r, Color(0, 0, 0, 0.3))
	draw_circle(c, r, BORDE)
	draw_circle(c, r * 0.84, FONDO)
	draw_circle(c + Vector2(-r * 0.3, -r * 0.38), r * 0.28, Color(1, 1, 1, 0.14))
	var f := get_theme_default_font()
	var tam := int(r * (0.95 if nivel < 10 else 0.8))
	var t := str(nivel)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var base := c + Vector2(-w / 2.0, tam * 0.36)
	draw_string_outline(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, OSCURO)
	draw_string(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, TEXTO)
	if aviso:
		var p := c + Vector2(r * 0.72, -r * 0.72)
		draw_circle(p, r * 0.3, Color.WHITE)
		draw_circle(p, r * 0.24, AVISO)
