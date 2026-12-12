extends RefCounted
## Dibujos comunes del mapa del HUD (mapa.gd): pin, flecha y el frente de la cámara.

## Foto isométrica del mundo real (herramientas/foto_mapa.gd) y su proyección (plano_mundo.json).
## El mundo completo es muy grande para una sola imagen en el celular: la foto va en BALDOSAS
## (arte/hud/plano/b_<columna>_<fila>.webp, se cargan solo las que se ven y se guardan las últimas) y una FOTO CHICA
## entera (plano_chico.webp) para el mapa alejado. Las baldosas que son solo mar no existen (se pinta el color del mar).
## Con una proyección vieja (sin "baldosa") se usa la imagen única plano_mundo.webp.
## Se carga en tiempo de ejecución (no con preload): si la foto aún no está importada el script igual compila.
const RUTA_PLANO := "res://arte/hud/plano_mundo.webp"
const CARPETA_BALDOSAS := "res://arte/hud/plano/"
const MAR := Color(0.2, 0.35, 0.62)
const MAX_BALDOSAS := 20             # cuántas baldosas quedan cargadas (las últimas usadas; 1024² c/u)
const ZOOM_CHICA := 0.5              # con menos zoom que esto (pantalla / foto) se usa la foto chica (1/3)
static var _plano: Texture2D = null
static var _chica: Texture2D = null
static var _baldosas := {}           # Vector2i -> Texture2D (o null si es solo mar)
static var _uso: Array = []          # orden de uso (la última al final)


static func plano() -> Texture2D:
	if _plano == null and ResourceLoader.exists(RUTA_PLANO):
		_plano = load(RUTA_PLANO) as Texture2D
	return _plano


## Color del mar de la foto (para el fondo del recuadro del mapa).
static func color_mar() -> Color:
	return _proy().get("mar", MAR)


## Tamaño de la foto completa en píxeles.
static func tam_foto() -> Vector2:
	var q := _proy()
	if q.has("tam"):
		return q["tam"]
	var f := plano()
	return Vector2(f.get_size()) if f != null else Vector2.ONE


## Dibuja en `ci` el pedazo `src` de la foto (en píxeles de la foto) dentro del recuadro `dest` de la pantalla.
static func dibujar_foto(ci: CanvasItem, dest: Rect2, src: Rect2) -> void:
	var q := _proy()
	if not q.has("baldosa"):
		var f := plano()
		if f != null:
			ci.draw_texture_rect_region(f, dest, src)
		return
	ci.draw_rect(dest, q.get("mar", MAR))
	var escala := dest.size / src.size
	if escala.x < ZOOM_CHICA:
		if _chica == null and ResourceLoader.exists(CARPETA_BALDOSAS + "plano_chico.webp"):
			_chica = load(CARPETA_BALDOSAS + "plano_chico.webp") as Texture2D
		if _chica != null:
			var k := Vector2(_chica.get_size()) / (q["tam"] as Vector2)
			ci.draw_texture_rect_region(_chica, dest, Rect2(src.position * k, src.size * k))
			return
	var b: int = q["baldosa"]
	var i0 := Vector2i((src.position / b).floor())
	var i1 := Vector2i((src.end / b).ceil())
	for iy in range(maxi(0, i0.y), i1.y):
		for ix in range(maxi(0, i0.x), i1.x):
			var t := _baldosa(Vector2i(ix, iy))
			if t == null:
				continue
			var caja := Rect2(Vector2(ix, iy) * b, Vector2(b, b)).intersection(src)
			if caja.size.x <= 0.0 or caja.size.y <= 0.0:
				continue
			ci.draw_texture_rect_region(t, Rect2(dest.position + (caja.position - src.position) * escala, caja.size * escala),
					Rect2(caja.position - Vector2(ix, iy) * b, caja.size))


static func _baldosa(i: Vector2i) -> Texture2D:
	if not _baldosas.has(i):
		var ruta := CARPETA_BALDOSAS + "b_%d_%d.webp" % [i.x, i.y]
		_baldosas[i] = load(ruta) as Texture2D if ResourceLoader.exists(ruta) else null
		if _baldosas.size() > MAX_BALDOSAS:
			for vieja in _uso.duplicate():
				if _baldosas.size() <= MAX_BALDOSAS:
					break
				if vieja != i:
					_baldosas.erase(vieja)
					_uso.erase(vieja)
	_uso.erase(i)
	_uso.append(i)
	return _baldosas[i]

const PROYECCION := "res://arte/hud/plano_mundo.json"
const ALTO_SUELO := 14.0             # altura del suelo que se supone donde no se sabe

static var _p := {}


static func _proy() -> Dictionary:
	if _p.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PROYECCION))
		var der := Vector3(d["derecha"][0], d["derecha"][1], d["derecha"][2])
		var arr := Vector3(d["arriba"][0], d["arriba"][1], d["arriba"][2])
		_p = {"k": float(d["pixeles"]), "r0": float(d["min_derecha"]), "u0": float(d["max_arriba"]),
				"der": der, "arr": arr, "atras": der.cross(arr), "celdas": Vector2(d["celdas"][0], d["celdas"][1]),
				"origen": Vector2(d.get("origen", [0, 0])[0], d.get("origen", [0, 0])[1])}
		if d.has("baldosa"):
			_p["baldosa"] = int(d["baldosa"])
			_p["tam"] = Vector2(float(d["ancho"]), float(d["alto"]))
			if d.has("mar"):
				_p["mar"] = Color(float(d["mar"][0]), float(d["mar"][1]), float(d["mar"][2]))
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


## Rectángulo del mundo (en celdas) que cubre la foto: con el continente central empieza en z negativa.
static func mundo_rect() -> Rect2:
	return Rect2(_proy()["origen"], _proy()["celdas"])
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


## ------------------------------------------------------------------ marcas: bases, mazmorras y jugadores

const RUTA_MARCAS := "res://arte/hud/marcas_mapa.json"   # la escribe herramientas/marcas_mapa.py
const COLOR_BANDO := {"gatos": Color8(250, 160, 60), "perros": Color8(90, 160, 240)}
const MORADO := Color8(170, 110, 230)
const OSCURO := Color(0.06, 0.05, 0.08)
static var _marcas: Array = []


## [{tipo: "base"|"mazmorra", nombre, nivel?, bando?, x, y, z}]
static func marcas() -> Array:
	if _marcas.is_empty() and FileAccess.file_exists(RUTA_MARCAS):
		var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_MARCAS))
		if d is Dictionary:
			_marcas = d.get("marcas", [])
	return _marcas


static func punto_marca(m: Dictionary) -> Vector3:
	return Vector3(float(m["x"]) + 0.5, float(m.get("y", ALTO_SUELO)), float(m["z"]) + 0.5)


## Base: escudo del color del bando con una casita.
static func dibujar_base(ci: CanvasItem, p: Vector2, tam: float, bando: String) -> void:
	var col: Color = COLOR_BANDO.get(bando, CREMA)
	var esc := PackedVector2Array([p + Vector2(-tam, -tam), p + Vector2(tam, -tam), p + Vector2(tam, tam * 0.2),
			p + Vector2(0, tam * 1.1), p + Vector2(-tam, tam * 0.2)])
	var borde := PackedVector2Array()
	for q in esc:
		borde.append(p + (q - p) * 1.25)
	ci.draw_colored_polygon(borde, OSCURO)
	ci.draw_colored_polygon(esc, col)
	var k := tam * 0.5
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-k, -k * 0.1), p + Vector2(0, -k * 1.1), p + Vector2(k, -k * 0.1)]), Color.WHITE)
	ci.draw_rect(Rect2(p + Vector2(-k * 0.7, -k * 0.1), Vector2(k * 1.4, k * 1.0)), Color.WHITE)


## Mazmorra: rombo morado con una puerta oscura.
static func dibujar_mazmorra(ci: CanvasItem, p: Vector2, tam: float) -> void:
	var rombo := PackedVector2Array([p + Vector2(0, -tam), p + Vector2(tam, 0), p + Vector2(0, tam), p + Vector2(-tam, 0)])
	var borde := PackedVector2Array()
	for q in rombo:
		borde.append(p + (q - p) * 1.3)
	ci.draw_colored_polygon(borde, OSCURO)
	ci.draw_colored_polygon(rombo, MORADO)
	var w := tam * 0.42
	ci.draw_rect(Rect2(p + Vector2(-w / 2.0, -w * 0.3), Vector2(w, w * 1.1)), OSCURO)
	ci.draw_circle(p + Vector2(0, -w * 0.3), w / 2.0, OSCURO)


## Otro jugador: punto con borde (su bando de color; los enemigos en rojo).
static func dibujar_jugador(ci: CanvasItem, p: Vector2, tam: float, aliado: bool, bando: String) -> void:
	ci.draw_circle(p, tam + 2.0, OSCURO)
	ci.draw_circle(p, tam, COLOR_BANDO.get(bando, CREMA) if aliado else ROJO_PIN)


## Texto con borde, centrado en x.
static func texto(ci: CanvasItem, p: Vector2, txt: String, tam: int, col: Color) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	ci.draw_string_outline(f, p - Vector2(w / 2.0, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, maxi(4, tam / 4), Color(0, 0, 0, 0.85))
	ci.draw_string(f, p - Vector2(w / 2.0, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, col)


## Otros jugadores conectados (los nodos JugadorRemoto): [{pos, aliado, bando}]
static func otros_jugadores(arbol: SceneTree) -> Array:
	var r := []
	for grupo in ["aliado_combate", "objetivo_combate"]:
		for n in arbol.get_nodes_in_group(grupo):
			var sc = n.get_script()
			if n is Node3D and sc != null and (sc as Script).resource_path.ends_with("jugador_remoto.gd") and n.visible:
				r.append({"pos": (n as Node3D).global_position, "aliado": grupo == "aliado_combate", "bando": str(n.get("bando"))})
	return r
