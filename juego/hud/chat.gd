extends Control
## Chat: canales Global, Local (cerca), Party, Gremio y Comercio, más los avisos del sistema. Lo reparte el servidor
## (servidor/modulos/gatos_vs_perros.lua: OP_CHAT, OP_SOCIAL_ACCION); aquí se muestra y se escribe.
##   PC:      siempre a la vista abajo a la izquierda; Enter para escribir y mandar, Esc para dejar de escribir.
##   Celular: un botón "Chat" (con cuántos mensajes nuevos hay) abre el chat encima del juego; se cierra con X.
## En las pestañas Party y Gremio se ve quiénes son y están los botones para invitar, aceptar, crear y salir.
## Los arreglos de PC y de celular van por separado (uno no cambia al otro).

const CANALES := [["global", "Global"], ["local", "Local"], ["party", "Party"], ["gremio", "Gremio"], ["comercio", "Comercio"]]
const COLOR := {"global": Color(0.95, 0.93, 0.88), "local": Color(0.72, 0.95, 0.65), "party": Color(0.55, 0.78, 1.0),
	"gremio": Color(0.6, 1.0, 0.8), "comercio": Color(1.0, 0.75, 0.4), "sistema": Color(1.0, 0.88, 0.45)}
const MAX_MENSAJES := 120

var celular := false
var canal := "global"
var _mensajes: Array = []             # [{canal, nombre, bando, texto}]
var _invitacion := {}                 # la última invitación que llegó {tipo, de, nombre}
var _modo_texto := ""                 # "" chatear · "party_invitar" · "gremio_invitar" · "gremio_crear"
var _nuevos := 0

var _panel: Panel = null
var _pestanas := {}
var _info: Control = null
var _log: RichTextLabel = null
var _entrada: LineEdit = null
var _boton_abrir: Button = null


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_armar()
	Red.chat_msg.connect(_llego)
	Red.social.connect(func(_d) -> void: _armar_info())
	Red.invitacion.connect(_invitado)
	if not Red.en_mundo:
		_agregar({"canal": "sistema", "texto": "El chat necesita conexión al servidor."})


func _armar() -> void:
	_panel = Panel.new()
	_panel.name = "PanelChat"
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.08, 0.06, 0.08, 0.6 if celular else 0.38)
	fondo.border_color = Color(1.0, 0.82, 0.38, 0.7)
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(12)
	_panel.add_theme_stylebox_override("panel", fondo)
	if celular:
		_panel.position = Vector2(20, 330)              # bajo el reloj y sobre el joystick
		_panel.size = Vector2(720, 380)
		_panel.visible = false
	else:
		_panel.position = Vector2(20, 806)
		_panel.size = Vector2(540, 254)
	add_child(_panel)
	var tam_letra := 22 if celular else 16
	var x := 10.0
	for c in CANALES:
		var b := Button.new()
		b.text = c[1]
		b.name = "Canal_" + c[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", tam_letra)
		b.position = Vector2(x, 8)
		b.size = Vector2(118 if celular else 96, 44 if celular else 32)
		var clave: String = c[0]
		b.pressed.connect(func() -> void: _elegir(clave))
		_panel.add_child(b)
		_pestanas[clave] = b
		x += b.size.x + 6
	if celular:
		var cerrar := Button.new()
		cerrar.text = "X"
		cerrar.focus_mode = Control.FOCUS_NONE
		cerrar.add_theme_font_size_override("font_size", 26)
		cerrar.position = Vector2(_panel.size.x - 62, 8)
		cerrar.size = Vector2(52, 48)
		cerrar.pressed.connect(func() -> void: abrir(false))
		_panel.add_child(cerrar)
	var arriba := 64.0 if celular else 46.0
	var alto_info := 50.0 if celular else 34.0
	var alto_entrada := 48.0 if celular else 38.0
	_info = Control.new()
	_info.position = Vector2(10, arriba)
	_info.size = Vector2(_panel.size.x - 20, alto_info)
	_info.mouse_filter = MOUSE_FILTER_PASS
	_panel.add_child(_info)
	_log = RichTextLabel.new()
	_log.name = "Log"
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", tam_letra)
	_log.add_theme_font_size_override("bold_font_size", tam_letra)
	_log.position = Vector2(12, arriba + alto_info + 4)
	_log.size = Vector2(_panel.size.x - 24, _panel.size.y - arriba - alto_info - alto_entrada - 22)
	_log.mouse_filter = MOUSE_FILTER_PASS
	_panel.add_child(_log)
	_entrada = LineEdit.new()
	_entrada.name = "Entrada"
	_entrada.max_length = 140
	_entrada.add_theme_font_size_override("font_size", tam_letra)
	_entrada.position = Vector2(10, _panel.size.y - alto_entrada - 10)
	_entrada.size = Vector2(_panel.size.x - (150 if celular else 120), alto_entrada)
	_entrada.text_submitted.connect(func(_t) -> void: _enviar())
	_panel.add_child(_entrada)
	var env := Button.new()
	env.text = "Enviar"
	env.name = "Enviar"
	env.focus_mode = Control.FOCUS_NONE
	env.add_theme_font_size_override("font_size", tam_letra)
	env.position = Vector2(_panel.size.x - (132 if celular else 102), _panel.size.y - alto_entrada - 10)
	env.size = Vector2(122 if celular else 92, alto_entrada)
	env.pressed.connect(_enviar)
	_panel.add_child(env)
	if celular:
		_boton_abrir = Button.new()
		_boton_abrir.name = "AbrirChat"
		_boton_abrir.text = "Chat"
		_boton_abrir.focus_mode = Control.FOCUS_NONE
		_boton_abrir.add_theme_font_size_override("font_size", 24)
		_boton_abrir.position = Vector2(44, 380)      # bajo el reloj del mundo
		_boton_abrir.size = Vector2(110, 62)
		_boton_abrir.pressed.connect(func() -> void: abrir(not _panel.visible))
		add_child(_boton_abrir)
	_elegir("global")


func abrir(si: bool) -> void:
	_panel.visible = si
	if si:
		_nuevos = 0
	_contar()


func _contar() -> void:
	if _boton_abrir:
		_boton_abrir.text = "Chat" if _nuevos == 0 else "Chat (%d)" % mini(_nuevos, 99)


func _elegir(c: String) -> void:
	canal = c
	_modo_texto = ""
	for k in _pestanas:
		_pestanas[k].modulate = Color(1, 0.86, 0.45) if k == c else Color(0.75, 0.75, 0.78)
	_armar_info()
	_redibujar_log()
	_poner_ayuda()


func _poner_ayuda() -> void:
	var ayuda := {"": "Escribe en %s…" % _nombre_canal(canal), "party_invitar": "Nombre del jugador a invitar",
		"gremio_invitar": "Nombre del jugador a invitar", "gremio_crear": "Nombre del gremio (3 a 20 letras)"}
	_entrada.placeholder_text = ayuda.get(_modo_texto, "")


static func _nombre_canal(c: String) -> String:
	for x in CANALES:
		if x[0] == c:
			return str(x[1])
	return c


func _enviar() -> void:
	var t := _entrada.text.strip_edges()
	_entrada.text = ""
	if t == "":
		_entrada.release_focus()
		return
	if _modo_texto != "":
		Red.accion_social(_modo_texto, t)
		_modo_texto = ""
		_poner_ayuda()
		return
	if not Red.en_mundo:
		_agregar({"canal": "sistema", "texto": "Sin conexión: no se puede mandar."})
		return
	Red.chatear(canal, t)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or celular:
		return
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		_entrada.grab_focus()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and _entrada.has_focus():
		_entrada.release_focus()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ mensajes

func _llego(d: Dictionary) -> void:
	_agregar(d)


func _agregar(d: Dictionary) -> void:
	_mensajes.append(d)
	if _mensajes.size() > MAX_MENSAJES:
		_mensajes.pop_front()
	var c := str(d.get("canal", "sistema"))
	if c == canal or c == "sistema":
		_log.append_text(_linea(d) + "\n")
	if celular and not _panel.visible and c != "sistema":
		_nuevos += 1
		_contar()


func _redibujar_log() -> void:
	_log.clear()
	for d in _mensajes:
		var c := str(d.get("canal", "sistema"))
		if c == canal or c == "sistema":
			_log.append_text(_linea(d) + "\n")


static func _escapar(t: String) -> String:
	return t.replace("[", "[lb]")


func _linea(d: Dictionary) -> String:
	var c := str(d.get("canal", "sistema"))
	var col: Color = COLOR.get(c, Color.WHITE)
	if c == "sistema":
		return "[color=#%s]%s[/color]" % [col.to_html(false), _escapar(str(d.get("texto", "")))]
	var bando := str(d.get("bando", ""))
	var col_nombre := Color(0.91, 0.59, 0.28) if bando == "gatos" else Color(0.45, 0.65, 0.95)
	return "[color=#%s][b]%s:[/b][/color] [color=#%s]%s[/color]" % [col_nombre.to_html(false),
		_escapar(str(d.get("nombre", "?"))), col.to_html(false), _escapar(str(d.get("texto", "")))]


# ------------------------------------------------------------------ party y gremio

func _invitado(d: Dictionary) -> void:
	_invitacion = d
	var tipo := str(d.get("tipo", ""))
	var texto := "%s te invita a su party" % d.get("de", "?") if tipo == "party" else \
		"%s te invita al gremio %s" % [d.get("de", "?"), d.get("nombre", "")]
	_agregar({"canal": "sistema", "texto": texto + " (pestaña %s)" % ("Party" if tipo == "party" else "Gremio")})
	if celular and not _panel.visible:
		_nuevos += 1
		_contar()
	_armar_info()


func _armar_info() -> void:
	if _info == null:
		return
	for c in _info.get_children():
		c.queue_free()
	var x := 0.0
	var tam := 22 if celular else 18
	var linea := ""
	var botones := []
	if canal == "party":
		var p: Dictionary = Red.social_actual.get("party", {}) if Red.social_actual.get("party") is Dictionary else {}
		if p.is_empty():
			linea = "Sin party."
		else:
			var nombres := []
			for m in p.get("miembros", []):
				nombres.append(str(m["nombre"]) + ("" if m.get("aqui", true) else " (fuera)"))
			linea = "Party (%d/6): %s" % [nombres.size(), ", ".join(nombres)]
			botones.append(["Salir", func() -> void: Red.accion_social("party_salir")])
		botones.push_front(["Invitar", func() -> void: _pedir_texto("party_invitar")])
		if str(_invitacion.get("tipo", "")) == "party":
			botones.push_front(["Aceptar a %s" % _invitacion.get("de", ""), func() -> void:
				Red.accion_social("party_aceptar")
				_invitacion = {}
				_armar_info()])
	elif canal == "gremio":
		var g: Dictionary = Red.social_actual.get("gremio", {}) if Red.social_actual.get("gremio") is Dictionary else {}
		if g.is_empty():
			linea = "Sin gremio."
			botones.append(["Crear gremio", func() -> void: _pedir_texto("gremio_crear")])
			if str(_invitacion.get("tipo", "")) == "gremio":
				botones.push_front(["Entrar a %s" % _invitacion.get("nombre", ""), func() -> void:
					Red.accion_social("gremio_aceptar")
					_invitacion = {}
					_armar_info()])
		else:
			var aqui := (g.get("miembros", []) as Array).filter(func(m): return m.get("aqui", false)).size()
			linea = "%s · %d miembros (%d conectados)" % [g.get("nombre", ""), (g.get("miembros", []) as Array).size(), aqui]
			botones.append(["Invitar", func() -> void: _pedir_texto("gremio_invitar")])
			botones.append(["Salir", func() -> void: Red.accion_social("gremio_salir")])
	else:
		return
	var anchos := 0.0
	for b in botones:
		anchos += (12 + str(b[0]).length() * (tam * 0.55)) + 6
	var l := Label.new()
	l.text = linea
	l.clip_text = true
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", COLOR.get(canal, Color.WHITE))
	l.position = Vector2(4, 8)
	_info.add_child(l)
	l.size = Vector2(_info.size.x - anchos - 10, 34)
	x = _info.size.x - anchos
	for b in botones:
		var bt := Button.new()
		bt.text = str(b[0])
		bt.focus_mode = Control.FOCUS_NONE
		bt.add_theme_font_size_override("font_size", tam)
		bt.position = Vector2(x, 2)
		bt.size = Vector2(12 + str(b[0]).length() * (tam * 0.55), 42)
		bt.name = "Social_" + str(b[0]).split(" ")[0]
		bt.pressed.connect(b[1])
		_info.add_child(bt)
		x += bt.size.x + 6


func _pedir_texto(modo: String) -> void:
	_modo_texto = modo
	_poner_ayuda()
	_entrada.grab_focus()
