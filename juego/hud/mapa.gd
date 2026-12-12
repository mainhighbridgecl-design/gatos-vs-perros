extends RefCounted
## Mapa del HUD con el MUNDO REAL (los mismos bloques del juego, con su cuadrícula) y un MARCADOR que pone el jugador.
##   La foto: el mundo entero visto con la cámara isométrica del juego (arte/hud/plano_mundo.webp, la saca
##     herramientas/foto_mapa.gd, con su proyección en plano_mundo.json).
##   Minimapa (dentro del marco de arriba a la derecha): esa foto muy acercada alrededor del jugador (flecha dorada).
##     El marcador se ve como un pin; si está fuera, una flecha en el borde apunta hacia él. Tocarlo abre el mapa.
##   Mapa completo (tecla M o tocar el minimapa): la foto entera con los nombres de las zonas, el jugador y el
##     marcador. Rueda / pellizco / botones + y - para acercar, arrastrar para moverse, tocar sin arrastrar pone el
##     marcador; "Quitar marcador" lo saca; M, Esc o "Cerrar" cierran.
##   Indicador: con marcador puesto, un pin sobre el lugar en la pantalla (o una flecha en el borde si queda fuera
##     de la vista) con la distancia, y una columna de luz en el mundo. Al llegar (a 3 bloques) el marcador se quita.
## El marcador se guarda en user://ajustes.cfg.

const AJUSTES := "user://ajustes.cfg"
const LLEGADA := 3.0                  # bloques: al llegar, el marcador se quita solo


## El marcador guardado (celda) o null.
static func cargar_marcador():
	var cfg := ConfigFile.new()
	if cfg.load(AJUSTES) != OK or not cfg.has_section_key("mapa", "marcador"):
		return null
	var v = cfg.get_value("mapa", "marcador")
	return v if v is Vector2 else null


static func guardar_marcador(m) -> void:
	var cfg := ConfigFile.new()
	cfg.load(AJUSTES)
	if m == null:
		if cfg.has_section_key("mapa", "marcador"):
			cfg.erase_section_key("mapa", "marcador")
	else:
		cfg.set_value("mapa", "marcador", m)
	cfg.save(AJUSTES)


## ------------------------------------------------------------------ minimapa

class Minimapa extends Control:
	## La máscara: dibuja el círculo y recorta a su hijo (VistaMini), que dibuja la foto isométrica muy acercada
	## alrededor del jugador, el marcador y la flecha del jugador.
	const D := preload("res://juego/hud/mapa_dibujo.gd")
	const ZOOM := 1.6                # píxeles del minimapa por píxel de la foto (la foto: 5 por bloque): unos 24 bloques
	signal abrir_mapa
	var jugador: Node3D
	var camara: Camera3D
	var marcador = null              # Vector2 (celda) o null
	var mundo: Node = null
	var _vista: Control

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		_vista = VistaMini.new()
		_vista.mini = self
		_vista.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_vista.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_vista)

	func radio() -> float:
		return minf(size.x, size.y) * 0.43

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			abrir_mapa.emit()
			accept_event()

	func _process(_d: float) -> void:
		_vista.queue_redraw()

	func _draw() -> void:
		draw_circle(size / 2.0, radio(), Color(0.2, 0.35, 0.62))


class VistaMini extends Control:
	const D := preload("res://juego/hud/mapa_dibujo.gd")
	var mini: Minimapa

	func _draw() -> void:
		var jugador := mini.jugador
		if jugador == null or not is_instance_valid(jugador):
			return
		var c := size / 2.0
		var radio := mini.radio()
		var z := Minimapa.ZOOM
		var yo := D.a_pixel(jugador.global_position)
		var medio := Vector2(radio, radio) / z
		var region := Rect2(yo - medio, medio * 2.0)
		D.dibujar_foto(self, Rect2(c - medio * z, medio * 2.0 * z), region)
		draw_arc(c, radio - 1.5, 0, TAU, 64, Color(0.05, 0.04, 0.07), 3.0, true)
		for m in D.marcas():
			var rm := (D.a_pixel(D.punto_marca(m)) - yo) * z
			if rm.length() <= radio - 10.0:
				if str(m["tipo"]) == "base":
					D.dibujar_base(self, c + rm, 8.0, str(m.get("bando", "")))
				else:
					D.dibujar_mazmorra(self, c + rm, 8.0)
		for o in D.otros_jugadores(get_tree()):
			var ro := (D.a_pixel(o["pos"]) - yo) * z
			if ro.length() <= radio - 6.0:
				D.dibujar_jugador(self, c + ro, 4.0, o["aliado"], o["bando"])
		if mini.marcador != null:
			var m: Vector2 = mini.marcador
			var y := D.ALTO_SUELO
			if mini.mundo != null and mini.mundo.has_method("superficie"):
				y = float(mini.mundo.superficie(Vector2i(m)))
			var rel := (D.a_pixel(Vector3(m.x + 0.5, y, m.y + 0.5)) - yo) * z
			if rel.length() <= radio - 14.0:
				D.dibujar_pin(self, c + rel, 9.0)
			else:
				D.dibujar_flecha(self, c + rel.normalized() * (radio - 14.0), rel, 11.0, D.ROJO_PIN)
		var a: float = jugador.angulo() if jugador.has_method("angulo") else 0.0
		D.dibujar_flecha(self, c, D.dir_pixel(Vector2(sin(a), cos(a))), 9.0, D.DORADO)


class MapaCompleto extends Control:
	const D := preload("res://juego/hud/mapa_dibujo.gd")
	const MAX_ZOOM := 4.0            # zoom máximo: píxeles de pantalla por píxel de la foto
	signal marcador_cambiado(m)      # Vector2 (celda) o null
	signal cerrado
	var jugador: Node3D
	var marcador = null
	var zonas: Array = []            # [{nombre, nivel, rect: Rect2}] (celdas)
	var mundo: Node = null           # para la altura del suelo al tocar
	var _foto := Vector2.ZERO        # tamaño de la foto en píxeles
	var _area := Rect2()             # recuadro de la pantalla donde se ve el mapa
	var _px := 1.0                   # píxeles de pantalla por píxel de la foto (zoom)
	var _centro := Vector2.ZERO      # píxel de la foto que queda al centro del recuadro
	var _quitar: Button
	var _arrastre := false
	var _movido := 0.0
	var _dedos := {}
	var _dist_dedos := 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_STOP
		_foto = D.tam_foto()
		var ind = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mundo/indice.json"))
		if ind is Dictionary:
			for z in ind.get("zonas", []):
				if str(z["id"]).begins_with("c_paso") or str(z.get("bando", "")) == "arena":   # pasos y arenas del Battleground: sin nombre
					continue                 # los pasos (istmos y puentes) son angostos: su nombre tapaba a los vecinos
				zonas.append({"nombre": str(z["nombre"]), "nivel": str(z.get("nivel", "")),
						"rect": Rect2(float(z["origen"]["x"]), float(z["origen"]["z"]), float(z["ancho"]), float(z["largo"]))})
		var cerrar := _boton("Cerrar")
		cerrar.pressed.connect(cerrar_mapa)
		cerrar.name = "Cerrar"
		add_child(cerrar)
		_quitar = _boton("Quitar marcador")
		_quitar.name = "QuitarMarcador"
		_quitar.pressed.connect(func() -> void:
			marcador = null
			marcador_cambiado.emit(null))
		add_child(_quitar)
		for par in [["+", 1.5], ["-", 1.0 / 1.5]]:
			var b := _boton(par[0])
			b.name = "Zoom" + ("Mas" if par[0] == "+" else "Menos")
			b.add_theme_font_size_override("font_size", 44)
			var f: float = par[1]
			b.pressed.connect(func() -> void: _zoom(f, _area.get_center()))
			add_child(b)
		resized.connect(_acomodar)
		_acomodar()
		# empieza viendo el mundo entero
		_px = _px_min()
		_centro = _foto / 2.0

	func _boton(texto: String) -> Button:
		var b := Button.new()
		b.text = texto
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 30)
		for estado in ["normal", "hover", "pressed"]:
			var e := StyleBoxFlat.new()
			e.bg_color = Color(0.13, 0.11, 0.17, 0.95) if estado != "pressed" else Color(0.22, 0.18, 0.1)
			e.border_color = D.DORADO
			e.set_border_width_all(3)
			e.set_corner_radius_all(14)
			e.content_margin_left = 20
			e.content_margin_right = 20
			b.add_theme_stylebox_override(estado, e)
		b.add_theme_color_override("font_color", D.CREMA)
		return b

	func _acomodar() -> void:
		var tam := size
		_area = Rect2(Vector2(30, 100), tam - Vector2(60, 130))
		var cerrar := get_node_or_null("Cerrar") as Button
		if cerrar:
			cerrar.size = Vector2(200, 76)
			cerrar.position = Vector2(tam.x - 230, 14)
		if _quitar:
			_quitar.size = Vector2(320, 76)
			_quitar.position = Vector2(tam.x - 570, 14)
		var mas := get_node_or_null("ZoomMas") as Button
		var menos := get_node_or_null("ZoomMenos") as Button
		if mas and menos:
			mas.size = Vector2(90, 90)
			menos.size = Vector2(90, 90)
			mas.position = Vector2(tam.x - 140, tam.y - 230)
			menos.position = Vector2(tam.x - 140, tam.y - 130)
		_limitar()

	func _px_min() -> float:
		return minf(_area.size.x / _foto.x, _area.size.y / _foto.y)

	func _zoom(f: float, en: Vector2) -> void:
		var antes := _a_foto(en)
		_px = clampf(_px * f, _px_min(), MAX_ZOOM)
		_centro += antes - _a_foto(en)        # lo que está bajo el dedo / mouse se queda ahí
		_limitar()

	func _limitar() -> void:
		var medio := _area.size / 2.0 / maxf(_px, 0.001)
		_centro.x = _foto.x / 2.0 if medio.x * 2.0 >= _foto.x else clampf(_centro.x, medio.x, _foto.x - medio.x)
		_centro.y = _foto.y / 2.0 if medio.y * 2.0 >= _foto.y else clampf(_centro.y, medio.y, _foto.y - medio.y)

	## Píxel de la foto bajo un punto de la pantalla, y al revés.
	func _a_foto(p: Vector2) -> Vector2:
		return _centro + (p - _area.get_center()) / _px

	func _a_pantalla(px: Vector2) -> Vector2:
		return _area.get_center() + (px - _centro) * _px

	## Punto del mundo -> pantalla.
	func _mundo_a_pantalla(p: Vector3) -> Vector2:
		return _a_pantalla(D.a_pixel(p))

	func _alto(c: Vector2) -> float:
		if mundo != null and mundo.has_method("superficie"):
			return float(mundo.superficie(Vector2i(c)))
		return D.ALTO_SUELO

	func cerrar_mapa() -> void:
		cerrado.emit()

	func _unhandled_key_input(e: InputEvent) -> void:
		if e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:      # la M la maneja el HUD
			cerrar_mapa()
			get_viewport().set_input_as_handled()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			if e.pressed:
				_dedos[e.index] = e.position
			else:
				_dedos.erase(e.index)
			_dist_dedos = 0.0
			return
		if e is InputEventScreenDrag and _dedos.size() >= 2:
			_dedos[e.index] = e.position
			var p := _dedos.values()
			var d: float = (p[0] as Vector2).distance_to(p[1])
			if _dist_dedos > 0.0:
				_zoom(d / _dist_dedos, ((p[0] as Vector2) + (p[1] as Vector2)) / 2.0)
			_dist_dedos = d
			_movido = 999.0                     # un pellizco no pone marcador
			accept_event()
			return
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
				_zoom(1.2, e.position)
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
				_zoom(1.0 / 1.2, e.position)
			elif e.button_index == MOUSE_BUTTON_LEFT:
				if e.pressed:
					_arrastre = _area.has_point(e.position)
					_movido = 0.0
				else:
					# soltar sin haber arrastrado = poner el marcador
					if _arrastre and _movido < 12.0 and _area.has_point(e.position):
						var celda := D.celda_de_pixel(_a_foto(e.position), mundo)
						if D.mundo_rect().has_point(celda):
							marcador = celda
							marcador_cambiado.emit(celda)
					_arrastre = false
			accept_event()
		elif e is InputEventMouseMotion and _arrastre and _dedos.size() < 2:
			_movido += e.relative.length()
			if _movido >= 12.0:
				_centro -= e.relative / _px
				_limitar()
			accept_event()

	func _process(_d: float) -> void:
		queue_redraw()
		if _quitar:
			_quitar.visible = marcador != null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.06, 0.88))
		var t := ThemeDB.fallback_font
		draw_string(t, Vector2(40, 70), "Mapa", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, D.DORADO)
		draw_string(t, Vector2(200, 66), "Toca para poner un marcador · arrastra para moverte · rueda o pellizco para acercar",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 24, D.CREMA)
		draw_rect(_area.grow(4), D.DORADO)
		draw_rect(_area, D.color_mar())
		# la foto: solo el pedazo que cae en el recuadro
		var f0 := _a_foto(_area.position).max(Vector2.ZERO)
		var f1 := _a_foto(_area.end).min(_foto)
		if f1.x > f0.x and f1.y > f0.y:
			D.dibujar_foto(self, Rect2(_a_pantalla(f0), (f1 - f0) * _px), Rect2(f0, f1 - f0))
		# nombres de las zonas (si una etiqueta pisa a otra ya puesta, baja hasta quedar libre)
		var puestas: Array[Rect2] = []
		for z in zonas:
			var r: Rect2 = z["rect"]
			var cz := r.position + r.size / 2.0
			var p := _mundo_a_pantalla(Vector3(cz.x, D.ALTO_SUELO + 6.0, cz.y))
			if not _area.has_point(p):
				continue
			var txt := str(z["nombre"])
			var w := t.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			var base := Rect2(p + Vector2(-w / 2.0, -24), Vector2(w, 52))
			var caja := base
			for dy in [0.0, -30.0, 30.0, -60.0, 60.0]:     # si pisa a otra ya puesta, se corre un poco arriba o abajo
				caja = base
				caja.position.y += dy
				var choca := false
				for o in puestas:
					if o.intersects(caja):
						choca = true
						break
				if not choca:
					break
				caja = base
			puestas.append(caja)
			p = caja.position + Vector2(w / 2.0, 24)
			D.texto(self, p, txt, 30, D.CREMA)
			D.texto(self, p + Vector2(0, 30), str(z["nivel"]), 22, D.DORADO)
		# bases y mazmorras (con nombre si hay zoom)
		var tam_icono := clampf(_px * 40.0, 11.0, 22.0)
		for m in D.marcas():
			var pm := _mundo_a_pantalla(D.punto_marca(m))
			if not _area.has_point(pm):
				continue
			if str(m["tipo"]) == "base":
				D.dibujar_base(self, pm, tam_icono, str(m.get("bando", "")))
			else:
				D.dibujar_mazmorra(self, pm, tam_icono)
			if _px >= 0.35:
				var etiqueta := str(m["nombre"]) + ("  " + str(m["nivel"]) if str(m.get("nivel", "")) != "" else "")
				D.texto(self, pm + Vector2(0, tam_icono + 24.0), etiqueta, 20,
						Color(0.93, 0.86, 1.0) if str(m["tipo"]) == "mazmorra" else D.CREMA)
		# otros jugadores conectados
		for o in D.otros_jugadores(get_tree()):
			var po := _mundo_a_pantalla(o["pos"])
			if _area.has_point(po):
				D.dibujar_jugador(self, po, 6.0, o["aliado"], o["bando"])
		# marcador y jugador
		if marcador != null:
			var m: Vector2 = marcador
			var pm := _mundo_a_pantalla(Vector3(m.x + 0.5, _alto(m), m.y + 0.5))
			if _area.has_point(pm):
				D.dibujar_pin(self, pm, 16.0)
		if jugador != null and is_instance_valid(jugador):
			var pj := _mundo_a_pantalla(jugador.global_position)
			if _area.has_point(pj):
				var a: float = jugador.angulo() if jugador.has_method("angulo") else 0.0
				D.dibujar_flecha(self, pj, D.dir_pixel(Vector2(sin(a), cos(a))), 16.0, D.DORADO)


## ------------------------------------------------------------------ indicador en la pantalla

## Pin sobre el marcador en la pantalla (o flecha en el borde si queda fuera de la vista) con la distancia.
class Indicador extends Control:
	const D := preload("res://juego/hud/mapa_dibujo.gd")
	var jugador: Node3D
	var camara: Camera3D
	var punto := Vector3.ZERO        # el marcador en el mundo
	var activo := false

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not activo or camara == null or jugador == null or not is_instance_valid(jugador):
			return
		var t := ThemeDB.fallback_font
		var d := Vector2(punto.x - jugador.global_position.x, punto.z - jugador.global_position.z).length()
		var txt := "%d m" % roundi(d)
		var arriba := punto + Vector3(0, 2.5, 0)
		var margen := 70.0
		var area := Rect2(Vector2(margen, margen), size - Vector2(margen, margen) * 2.0)
		var p := camara.unproject_position(arriba)
		var detras := camara.is_position_behind(arriba)
		if not detras and area.has_point(p):
			D.dibujar_pin(self, p, 18.0)
			_texto(t, p + Vector2(0, 24), txt)
			return
		# fuera de la vista: flecha en el borde, hacia el marcador
		var centro := size / 2.0
		var dir := p - centro
		if detras:
			dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, -1)
		var k := INF
		if absf(dir.x) > 0.001:
			k = minf(k, (area.size.x / 2.0) / absf(dir.x))
		if absf(dir.y) > 0.001:
			k = minf(k, (area.size.y / 2.0) / absf(dir.y))
		var borde := centro + dir * k
		D.dibujar_flecha(self, borde, dir, 22.0, D.ROJO_PIN)
		_texto(t, borde - dir.normalized() * 48.0, txt)

	func _texto(t: Font, p: Vector2, txt: String) -> void:
		var w := t.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string_outline(t, p - Vector2(w / 2.0, -10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 8, Color(0, 0, 0, 0.9))
		draw_string(t, p - Vector2(w / 2.0, -10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, D.CREMA)


## ------------------------------------------------------------------ columna de luz en el mundo

## Columna de luz dorada sobre el marcador (se ve de lejos) con un anillo que late en el suelo.
class Faro extends Node3D:
	var _t := 0.0
	var _anillo: MeshInstance3D

	func _ready() -> void:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(1.0, 0.45, 0.35, 0.55)
		var col := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.18
		cil.bottom_radius = 0.32
		cil.height = 40.0
		col.mesh = cil
		col.material_override = m
		col.position.y = 20.0
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(col)
		_anillo = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.75
		t.outer_radius = 0.95
		_anillo.mesh = t
		var m2 := m.duplicate() as StandardMaterial3D
		m2.albedo_color = Color(1.0, 0.75, 0.3, 0.8)
		_anillo.material_override = m2
		_anillo.position.y = 0.1
		_anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_anillo)

	func _process(d: float) -> void:
		_t += d
		var s := 1.0 + 0.35 * (0.5 + 0.5 * sin(_t * 4.0))
		_anillo.scale = Vector3(s, 1.0, s)
