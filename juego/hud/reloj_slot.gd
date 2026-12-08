extends Control
## Enfriamiento sobre un slot de habilidad, como arte/hud/habilidad_en_enfriamiento_ejemplo.png:
## el icono se oscurece en violeta, una porción más clara avanza con el tiempo y al centro van los segundos.

const OSCURO := Color(0.17, 0.12, 0.3, 0.82)
const CLARO := Color(0.42, 0.32, 0.68, 0.72)
const TEXTO := Color(1, 1, 1)
const BORDE := Color(0.12, 0.08, 0.1)

var resto := 0.0
var total := 1.0


func poner(r: float, t: float) -> void:
	if absf(r - resto) > 0.02 or (r <= 0.0) != (resto <= 0.0):
		resto = r
		total = maxf(0.01, t)
		queue_redraw()


func _draw() -> void:
	if resto <= 0.0:
		return
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.43
	draw_circle(c, r, OSCURO)
	var hecho := clampf(1.0 - resto / total, 0.0, 1.0)
	if hecho > 0.0:
		var puntos := PackedVector2Array([c])
		var n := maxi(3, int(48 * hecho))
		for i in n + 1:
			var a := -PI / 2.0 - TAU * hecho * float(i) / n
			puntos.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(puntos, CLARO)
	var f := get_theme_default_font()
	var t := str(ceili(resto)) if resto >= 1.0 else "%.1f" % resto
	var tam := int(r * (0.95 if t.length() <= 1 else 0.75))
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var base := c + Vector2(-w / 2.0, tam * 0.36)
	draw_string_outline(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 10, BORDE)
	draw_string(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, TEXTO)
