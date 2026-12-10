extends Control
## Pantalla de entrada (Fase 2): cuenta con usuario y contraseña en el servidor y, si aún no tiene,
## creación del personaje (bando y raza de su bando). Después entra al mundo (principal3d).
## "Jugar sin conexión" (siempre visible; resaltado si falla la conexión): el mismo personaje pero guardado en
## este equipo (user://personaje_local.json), sin servidor.
## Arte: paneles del HUD (arte/hud) y retratos de las razas (arte/personajes).

const Razas := preload("res://juego3d/jugador/razas.gd")
const Google := preload("res://juego3d/red/google.gd")
const MUNDO := "res://juego3d/escenas/principal3d.tscn"
const CREMA := Color(0.98, 0.92, 0.78)
const OSCURO := Color(0.12, 0.08, 0.1)

const Son := preload("res://juego3d/audio/son.gd")

var usuario: LineEdit
var clave: LineEdit
var mensaje: Label
var caja_cuenta: Control
var caja_personaje: Control
var texto_raza: Label
var mensaje_personaje: Label
var _botones: Array[BaseButton] = []
var _botones_raza := {}
var _botones_bando := {}
var _grilla: HBoxContainer
var bando := "gatos"
var raza := ""
var boton_gmail: Button               # "Entrar con Gmail" (mientras espera al navegador dice "Cancelar")
var _esperando_google := false


func _ready() -> void:
	Son.musica("titulo")
	var fondo := ColorRect.new()
	fondo.color = Color(0.2, 0.43, 0.72)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var titulo := _etiqueta("Gatos vs Perros", 72)
	titulo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	titulo.position = Vector2(-400, 70)
	titulo.size = Vector2(800, 100)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(titulo)
	_armar_cuenta()
	_armar_personaje()
	caja_personaje.visible = false


# ------------------------------------------------------------------ armado

func _panel(tam: Vector2) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = load("res://arte/hud/panel_grande.png")
	p.patch_margin_left = 24
	p.patch_margin_top = 24
	p.patch_margin_right = 24
	p.patch_margin_bottom = 24
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = -tam / 2.0 + Vector2(0, 60)
	p.size = tam
	return p


func _etiqueta(t: String, tam: int) -> Label:
	var l := Label.new()
	l.text = t
	var ls := LabelSettings.new()
	ls.font_size = tam
	ls.font_color = CREMA
	ls.outline_size = maxi(4, tam / 8)
	ls.outline_color = OSCURO
	l.label_settings = ls
	return l


func _estilo_panel_chico(brillo: float = 1.0) -> StyleBoxTexture:
	var e := StyleBoxTexture.new()
	e.texture = load("res://arte/hud/panel_chico.png")
	e.texture_margin_left = 18
	e.texture_margin_top = 18
	e.texture_margin_right = 18
	e.texture_margin_bottom = 18
	e.content_margin_left = 20
	e.content_margin_right = 20
	e.modulate_color = Color(brillo, brillo, brillo)
	return e


func _campo(secreto: bool) -> LineEdit:
	var c := LineEdit.new()
	c.secret = secreto
	c.custom_minimum_size = Vector2(520, 64)
	c.add_theme_stylebox_override("normal", _estilo_panel_chico())
	c.add_theme_stylebox_override("focus", _estilo_panel_chico(1.25))
	c.add_theme_font_size_override("font_size", 30)
	c.add_theme_color_override("font_color", CREMA)
	c.add_theme_color_override("caret_color", CREMA)
	return c


func _boton(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(250, 64)
	b.add_theme_stylebox_override("normal", _estilo_panel_chico())
	b.add_theme_stylebox_override("hover", _estilo_panel_chico(1.25))
	b.add_theme_stylebox_override("pressed", _estilo_panel_chico(0.8))
	b.add_theme_stylebox_override("disabled", _estilo_panel_chico(0.6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", CREMA)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	_botones.append(b)
	return b


func _armar_cuenta() -> void:
	caja_cuenta = _panel(Vector2(680, 660))
	add_child(caja_cuenta)
	var v := VBoxContainer.new()
	v.position = Vector2(80, 40)
	v.size = Vector2(520, 440)
	v.add_theme_constant_override("separation", 10)
	caja_cuenta.add_child(v)
	v.add_child(_etiqueta("Usuario", 28))
	usuario = _campo(false)
	v.add_child(usuario)
	v.add_child(_etiqueta("Contraseña", 28))
	clave = _campo(true)
	v.add_child(clave)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	var entrar := _boton("Entrar")
	var crear := _boton("Crear cuenta")
	entrar.pressed.connect(func() -> void: entrar_cuenta(false))
	crear.pressed.connect(func() -> void: entrar_cuenta(true))
	h.add_child(entrar)
	h.add_child(crear)
	v.add_child(Control.new())
	v.add_child(h)
	# Gmail (juego3d/red/google.gd): entrar, o unirlo a la cuenta de usuario y clave escrita arriba
	boton_gmail = _boton("Entrar con Gmail")
	boton_gmail.pressed.connect(entrar_gmail)
	v.add_child(boton_gmail)
	var unir := _boton("Unir Gmail a mi cuenta")
	unir.add_theme_font_size_override("font_size", 22)
	unir.tooltip_text = "Escribe tu usuario y contraseña arriba y toca aquí: después podrás entrar también con Gmail."
	unir.pressed.connect(unir_gmail)
	v.add_child(unir)
	mensaje = _etiqueta("", 22)
	mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mensaje.custom_minimum_size = Vector2(520, 70)
	v.add_child(mensaje)
	usuario.text_submitted.connect(func(_t: String) -> void: clave.grab_focus())
	clave.text_submitted.connect(func(_t: String) -> void: entrar_cuenta(false))


func _armar_personaje() -> void:
	caja_personaje = _panel(Vector2(1500, 700))
	add_child(caja_personaje)
	var v := VBoxContainer.new()
	v.position = Vector2(60, 36)
	v.size = Vector2(1380, 630)
	v.add_theme_constant_override("separation", 16)
	caja_personaje.add_child(v)
	v.add_child(_etiqueta("Elige tu bando", 34))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 30)
	for b in ["gatos", "perros"]:
		var bt := TextureButton.new()
		bt.texture_normal = load("res://arte/hud/panel_region_%s.png" % ("gato" if b == "gatos" else "perro"))
		bt.ignore_texture_size = true
		bt.stretch_mode = TextureButton.STRETCH_SCALE
		bt.custom_minimum_size = Vector2(360, 72)
		var l := _etiqueta("Gatos" if b == "gatos" else "Perros", 32)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bt.add_child(l)
		bt.pressed.connect(func() -> void: elegir_bando(b))
		hb.add_child(bt)
		_botones_bando[b] = bt
		_botones.append(bt)
	v.add_child(hb)
	v.add_child(_etiqueta("Elige tu raza", 34))
	_grilla = HBoxContainer.new()
	_grilla.add_theme_constant_override("separation", 14)
	_grilla.custom_minimum_size = Vector2(1380, 250)
	v.add_child(_grilla)
	texto_raza = _etiqueta("", 30)
	v.add_child(texto_raza)
	var crear := _boton("Crear personaje")
	crear.custom_minimum_size = Vector2(340, 64)
	crear.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	crear.pressed.connect(crear_personaje)
	v.add_child(crear)
	mensaje_personaje = _etiqueta("", 22)
	v.add_child(mensaje_personaje)
	elegir_bando("gatos")


func _llenar_razas() -> void:
	for n in _grilla.get_children():
		n.queue_free()
	_botones_raza.clear()
	for r in Razas.BANDOS[bando]:
		var caja := VBoxContainer.new()
		var bt := TextureButton.new()
		bt.texture_normal = Razas.retrato(r)
		bt.ignore_texture_size = true
		bt.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		bt.custom_minimum_size = Vector2(180, 200)
		bt.pressed.connect(func() -> void: elegir_raza(r))
		caja.add_child(bt)
		var l := _etiqueta(Razas.nombre(r), 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(180, 0)
		caja.add_child(l)
		_grilla.add_child(caja)
		_botones_raza[r] = bt
	elegir_raza(Razas.BANDOS[bando][0])


# ------------------------------------------------------------------ acciones

func elegir_bando(b: String) -> void:
	bando = b
	for k in _botones_bando:
		_botones_bando[k].modulate = Color.WHITE if k == b else Color(0.55, 0.55, 0.55)
	_llenar_razas()


func elegir_raza(r: String) -> void:
	raza = r
	for k in _botones_raza:
		_botones_raza[k].modulate = Color.WHITE if k == r else Color(0.5, 0.5, 0.5)
	texto_raza.text = "%s · %s" % [Razas.nombre(r), Razas.clase(r)]


func _ocupado(si: bool) -> void:
	for b in _botones:
		b.disabled = si


func entrar_cuenta(crear: bool) -> void:
	_ocupado(true)
	mensaje.text = "Conectando…"
	var err: String = await Red.entrar(usuario.text, clave.text, crear)
	if err == "":
		err = await Red.cargar_personaje()
	_ocupado(false)
	await _despues_de_entrar(err)


## Ya con sesión (usuario y clave, o Gmail): elegir personaje si no tiene, o al mundo.
func _despues_de_entrar(err: String) -> void:
	if err != "":
		mensaje.text = "No se pudo conectar al servidor. Revisa tu internet e inténtalo de nuevo." \
			if err.begins_with("No se pudo conectar") else err
		return
	if Red.personaje.is_empty():
		caja_cuenta.visible = false
		caja_personaje.visible = true
	else:
		await _al_mundo(mensaje)


func entrar_gmail() -> void:
	if _esperando_google:
		Google.cancelado = true
		return
	var t := await _token_google()
	if t == "":
		return
	_ocupado(true)
	mensaje.text = "Entrando con Gmail…"
	var err: String = await Red.entrar_google(t)
	if err == "":
		err = await Red.cargar_personaje()
	_ocupado(false)
	await _despues_de_entrar(err)


## Une Gmail a la cuenta de usuario y clave escrita arriba (y entra con ella).
func unir_gmail() -> void:
	if usuario.text.strip_edges() == "" or clave.text == "":
		mensaje.text = "Escribe tu usuario y contraseña arriba, y toca \"Unir Gmail a mi cuenta\"."
		return
	_ocupado(true)
	mensaje.text = "Revisando tu cuenta…"
	var err: String = await Red.entrar(usuario.text, clave.text, false)
	_ocupado(false)
	if err != "":
		mensaje.text = err
		return
	var t := await _token_google()
	if t == "":
		return
	_ocupado(true)
	err = await Red.unir_google(t)
	if err == "":
		err = await Red.cargar_personaje()
		if err == "":
			mensaje.text = "¡Listo! Tu cuenta ya está unida a Gmail."
	_ocupado(false)
	await _despues_de_entrar(err)


## Abre Google en el navegador y espera (el botón de Gmail sirve para cancelar). "" si no se pudo.
func _token_google() -> String:
	_esperando_google = true
	boton_gmail.text = "Cancelar"
	mensaje.text = "Termina en el navegador y vuelve al juego…"
	var r: Dictionary = await Google.pedir_token(self)
	_esperando_google = false
	boton_gmail.text = "Entrar con Gmail"
	if r.has("error"):
		mensaje.text = str(r["error"])
		return ""
	return str(r["id_token"])


func crear_personaje() -> void:
	_ocupado(true)
	mensaje_personaje.text = "Creando…"
	var err: String = await Red.crear_personaje(bando, raza)
	_ocupado(false)
	if err != "":
		mensaje_personaje.text = err
		return
	await _al_mundo(mensaje_personaje)


func _al_mundo(m: Label) -> void:
	_ocupado(true)
	m.text = "Entrando al mundo…"
	var err: String = await Red.unirse_mundo()
	if err != "":
		_ocupado(false)
		m.text = err
		return
	get_tree().change_scene_to_file(MUNDO)
