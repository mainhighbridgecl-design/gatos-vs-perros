extends RefCounted
## Dibujos comunes del mapa del HUD (mapa.gd): pin, flecha y el frente de la cámara.

## Foto isométrica del mundo real (herramientas/foto_mapa.gd) y su proyección (plano_mundo.json).
## Se carga en tiempo de ejecución (no con preload): si la foto aún no está importada el script igual compila.
const RUTA_PLANO := "res://arte/hud/plano_mundo.webp"
static var _plano: Texture2D = null


static func plano() -> Texture2D:
	if _plano == null and ResourceLoader.exists(RUTA_PLANO):
		_plano = load(RUTA_PLANO) as Texture2D
	return _plano

const PROYECCION := "res://arte/hud/plano_mundo.json"
const ALTO_SUELO := 14.0             # altura del suelo que se supone donde no se sabe

static var _p := {}


static func _proy() -> Dictionary:
	if _p.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PROYECCION))
		var der := Vector3(d["derecha"][0], d["derecha"][1], d["derecha"][2])
		var arr := Vector3(d["arriba"][0], d["arriba"][1], d["arriba"][2])
		_p = {"k": float(d["pixeles"]), "r0": float(d["min_derecha"]), "u0": float(d["max_arriba"]),
				"der": der, "arr": arr, "atras": der.cross(arr), "celdas": Vector2(d["celdas"][0], d["celdas"][1])}
	return _p


## Píxel de la foto donde se ve el punto del mundo `p`.
static func a_pixel(p: Vector3) -> Vector2:
	var q := _proy()
	return Vector2(p.dot(q["der"]) - q["r0"], q["u0"] - p.dot(q["arr"])) * float(q["k"])


## Dirección en el suelo (x, z) -> dirección en la foto.
static func dir_pixel(d: Vector2) -> Vector2:
	var q := _proy()
	var v := Vector3(d.x, 0, d.y)
	return Vector2(v.dot(q["der"]), -v.dot(q["arr"]))


## Celda que se ve en el píxel `px` de la foto (con la altura del suelo de `mundo` si se puede).
static func celda_de_pixel(px: Vector2, mundo: Node = null) -> Vector2:
	var q := _proy()
	var r: float = px.x / float(q["k"]) + float(q["r0"])
	var u: float = float(q["u0"]) - px.y / float(q["k"])
	var der: Vector3 = q["der"]
	var arr: Vector3 = q["arr"]
	var atras: Vector3 = q["atras"]
	var y := ALTO_SUELO
	var c := Vector2.ZERO
	for i in 4:
		var b := (y - der.y * r - arr.y * u) / atras.y
		var p := der * r + arr * u + atras * b
		c = Vector2(p.x, p.z).floor()
		if mundo == null or not mundo.has_method("superficie"):
			break
		var y2 := float(mundo.superficie(Vector2i(c)))
		if absf(y2 - y) < 0.5:
			break
		y = y2
	if mundo == null or not mundo.has_method("superficie"):
		return c
	# de las celdas vecinas, la que de verdad se ve en ese píxel (el centro de su cara de arriba más cerca)
	var mejor := c
	var mejor_d := INF
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var cc := c + Vector2(dx, dz)
			var p := Vector3(cc.x + 0.5, float(mundo.superficie(Vector2i(cc))), cc.y + 0.5)
			var d := a_pixel(p).distance_squared_to(px)
			if d < mejor_d:
				mejor = cc
				mejor_d = d
	return mejor


static func celdas() -> Vector2:
	return _proy()["celdas"]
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
