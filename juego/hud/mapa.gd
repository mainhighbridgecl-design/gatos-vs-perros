extends RefCounted
## Mapa del HUD: plano del mundo visto desde arriba (arte/hud/plano_mundo.png, 1 píxel = 1 celda; lo dibuja
## herramientas/plano_mundo.py) y un MARCADOR que pone el jugador.
##   Minimapa (dentro del marco de arriba a la derecha): el pedazo alrededor del jugador, girado para que "arriba" sea
##     hacia donde mira la cámara; el jugador es una flecha. El marcador se ve como un pin; si está fuera, una flecha
##     en el borde apunta hacia él. Tocar el minimapa abre el mapa completo.
##   Mapa completo (tecla M o tocar el minimapa): todo el mundo con los nombres de las zonas, el jugador y el
##     marcador. Tocar / hacer clic pone el marcador ahí; "Quitar marcador" lo saca; M, Esc o "Cerrar" cierran.
##   Indicador: con marcador puesto, un pin sobre el lugar en la pantalla (o una flecha en el borde si queda fuera
##     de la vista) con la distancia, y una columna de luz en el mundo. Al llegar (a 3 bloques) el marcador se quita.
## El marcador se guarda en user://ajustes.cfg.

const PLANO := preload("res://arte/hud/plano_mundo.png")
const AJUSTES := "user://ajustes.cfg"
const DORADO := Color8(236, 190, 72)
const CREMA := Color8(244, 232, 205)
const ROJO_PIN := Color8(235, 70, 60)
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
	## La máscara: dibuja el círculo y recorta a su hijo (Vista), que dibuja el plano, el marcador y el jugador.
	const D := preload("res://juego/hud/mapa_dibujo.gd")
	signal abrir_mapa
	var jugador: Node3D
	var camara: Camera3D
	var marcador = null              # Vector2 (celda) o null
	var escala := 1.7                # píxeles por celda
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
		draw_circle(size / 2.0, radio(), Color(0.1, 0.09, 0.13))


class VistaMini extends Control:
	const D := preload("res://juego/hud/mapa_dibujo.gd")
	var mini: Minimapa

	func _draw() -> void:
		var jugador := mini.jugador
		if jugador == null or not is_instance_valid(jugador):
			return
		var c := size / 2.0
		var radio := mini.radio()
		var escala := mini.escala
		var yo := Vector2(jugador.global_position.x, jugador.global_position.z)
		var f := D.frente_camara(mini.camara)
		var giro := -PI / 2.0 - f.angle()            # gira el mundo para que el frente de la cámara quede arriba
		var lado := radio / escala * 1.5
		var region := Rect2(yo - Vector2(lado, lado), Vector2(lado, lado) * 2.0)
		draw_set_transform(c, giro, Vector2(escala, escala))
		draw_texture_rect_region(D.PLANO, Rect2(region.position - yo, region.size), region)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_arc(c, radio - 1.5, 0, TAU, 64, Color(0.05, 0.04, 0.07), 3.0, true)
		if mini.marcador != null:
			var rel: Vector2 = ((mini.marcador as Vector2) + Vector2(0.5, 0.5) - yo).rotated(giro) * escala
			if rel.length() <= radio - 14.0:
				D.dibujar_pin(self, c + rel, 9.0)
			else:
				D.dibujar_flecha(self, c + rel.normalized() * (radio - 14.0), rel, 11.0, D.ROJO_PIN)
		var a: float = jugador.angulo() if jugador.has_method("angulo") else 0.0
		D.dibujar_flecha(self, c, Vector2(sin(a), cos(a)).rotated(giro), 11.0, D.DORADO)


## ------------------------------------------------------------------ mapa completo

class MapaCompleto extends Control:
	const D := preload("res://juego/hud/mapa_dibujo.gd")
	signal marcador_cambiado(m)      # Vector2 (celda) o null
	signal cerrado
	var jugador: Node3D
	var marcador = null
	var zonas: Array = []            # [{nombre, nivel, rect: Rect2}] (celdas)
	var _area := Rect2()             # dónde se dibuja el plano en la pantalla
	var _quitar: Button

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_STOP
		var ind = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mundo/indice.json"))
		if ind is Dictionary:
			for z in ind.get("zonas", []):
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
			marcador_cambiado.emit(null)
			queue_redraw())
		add_child(_quitar)
		resized.connect(_acomodar)
		_acomodar()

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
			e.content_margin_left = 24
			e.content_margin_right = 24
			b.add_theme_stylebox_override(estado, e)
		b.add_theme_color_override("font_color", D.CREMA)
		return b

	func _acomodar() -> void:
		var tam := size
		var lado := minf(tam.y - 140.0, tam.x - 120.0)
		_area = Rect2(Vector2((tam.x - lado) / 2.0, 100.0), Vector2(lado, lado))
		var cerrar := get_node_or_null("Cerrar") as Button
		if cerrar:
			cerrar.size = Vector2(200, 76)
			cerrar.position = Vector2(tam.x - 230, 14)
		if _quitar:
			_quitar.size = Vector2(320, 76)
			_quitar.position = Vector2(tam.x - 570, 14)

	func cerrar_mapa() -> void:
		cerrado.emit()

	func _unhandled_key_input(e: InputEvent) -> void:
		if e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:      # la M la maneja el HUD
			cerrar_mapa()
			get_viewport().set_input_as_handled()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _area.has_point(e.position):
			var celda: Vector2 = ((e.position - _area.position) / _area.size * Vector2(D.PLANO.get_size())).floor()
			marcador = celda
			marcador_cambiado.emit(celda)
			queue_redraw()
			accept_event()

	func _process(_d: float) -> void:
		queue_redraw()
		if _quitar:
			_quitar.visible = marcador != null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.06, 0.82))
		var t := ThemeDB.fallback_font
		draw_string(t, Vector2(40, 70), "Mapa", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, D.DORADO)
		draw_string(t, Vector2(200, 66), "Toca el mapa para poner un marcador", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, D.CREMA)
		draw_rect(_area.grow(6), D.DORADO)
		draw_texture_rect(D.PLANO, _area, false)
		var esc := _area.size / Vector2(D.PLANO.get_size())
		# nombres de las zonas
		for z in zonas:
			var r: Rect2 = z["rect"]
			var p := _area.position + (r.position + r.size / 2.0) * esc
			var txt := str(z["nombre"])
			var w := t.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			draw_string_outline(t, p - Vector2(w / 2.0, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color(0, 0, 0, 0.85))
			draw_string(t, p - Vector2(w / 2.0, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, D.CREMA)
			var niv := str(z["nivel"])
			var w2 := t.get_string_size(niv, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string_outline(t, p + Vector2(-w2 / 2.0, 26), niv, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.85))
			draw_string(t, p + Vector2(-w2 / 2.0, 26), niv, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, D.DORADO)
		# norte
		draw_string_outline(t, _area.position + Vector2(_area.size.x - 40, 40), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color.BLACK)
		draw_string(t, _area.position + Vector2(_area.size.x - 40, 40), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, D.CREMA)
		# marcador y jugador
		if marcador != null:
			D.dibujar_pin(self, _area.position + ((marcador as Vector2) + Vector2(0.5, 0.5)) * esc, 16.0)
		if jugador != null and is_instance_valid(jugador):
			var p := _area.position + Vector2(jugador.global_position.x, jugador.global_position.z) * esc
			var a: float = jugador.angulo() if jugador.has_method("angulo") else 0.0
			D.dibujar_flecha(self, p, Vector2(sin(a), cos(a)), 16.0, D.DORADO)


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
