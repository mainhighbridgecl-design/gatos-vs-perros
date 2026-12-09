extends RefCounted
## Dibujos comunes del mapa del HUD (mapa.gd): pin, flecha y el frente de la cámara.

## Foto del mundo real desde arriba (herramientas/foto_mapa.gd): PIXELES_CELDA píxeles por celda.
const PLANO := preload("res://arte/hud/plano_mundo.webp")
const PIXELES_CELDA := 6.0
const DORADO := Color8(236, 190, 72)
const CREMA := Color8(244, 232, 205)
const ROJO_PIN := Color8(235, 70, 60)


## Hacia dónde mira la cámara en el suelo (x, z): "arriba" del minimapa.
static func frente_camara(cam: Camera3D) -> Vector2:
	if cam == null:
		return Vector2(0, -1)
	var f := -cam.global_basis.z
	var v := Vector2(f.x, f.z)
	if v.length() < 0.01:
		var u := cam.global_basis.y
		v = Vector2(u.x, u.z)
	return v.normalized() if v.length() > 0.01 else Vector2(0, -1)


## Pin (gota roja con punto) con la punta en `p`.
static func dibujar_pin(ci: CanvasItem, p: Vector2, tam: float) -> void:
	var c := p - Vector2(0, tam * 1.15)
	ci.draw_colored_polygon(PackedVector2Array([p, c + Vector2(-tam * 0.62, tam * 0.35), c + Vector2(tam * 0.62, tam * 0.35)]), ROJO_PIN)
	ci.draw_circle(c, tam * 0.72, Color.WHITE)
	ci.draw_circle(c, tam * 0.6, ROJO_PIN)
	ci.draw_circle(c, tam * 0.25, Color.WHITE)


## Flecha (triángulo con borde) en `p` apuntando a `dir`.
static func dibujar_flecha(ci: CanvasItem, p: Vector2, dir: Vector2, tam: float, col: Color) -> void:
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	var pts := PackedVector2Array([p + d * tam, p - d * tam * 0.6 + n * tam * 0.7, p - d * tam * 0.25, p - d * tam * 0.6 - n * tam * 0.7])
	var borde := PackedVector2Array()
	for q in pts:
		borde.append(p + (q - p) * 1.28)
	ci.draw_colored_polygon(borde, Color(0.08, 0.06, 0.1))
	ci.draw_colored_polygon(pts, col)
