extends CanvasLayer
## HUD de la Fase 1 (arte de arte/hud/). Solo muestra datos y reenvía los controles;
## la lógica está en el Jugador.

signal movimiento(vector: Vector2)
signal ataque
signal saltar                         # botón de salto (solo celular; en PC la tecla Espacio)
signal primera_persona                # botón del ojo: pasa a la vista siguiente (detrás / primera persona / normal; en PC la V)
signal girar_camara(sentido: int)   # +1 / -1 mientras se mantiene un botón de flecha, 0 al soltar (solo celular)
signal habilidad(slot: int)         # tocó el slot 0..3 de habilidad (lanzar la activa equipada)

const BotonGirar := preload("res://juego/hud/boton_girar.gd")
const BotonOjo := preload("res://juego/hud/boton_ojo.gd")
const Son := preload("res://juego3d/audio/son.gd")
const BotonSalto := preload("res://juego/hud/boton_salto.gd")
const Mapa := preload("res://juego/hud/mapa.gd")
const BotonProgreso := preload("res://juego/hud/boton_progreso.gd")
const PanelProgreso := preload("res://juego/hud/panel_progreso.gd")
const RelojSlot := preload("res://juego/hud/reloj_slot.gd")
const TEX_SLOT_VACIO := preload("res://arte/hud/slot_habilidad_vacio.png")
const TEX_PASIVA_VACIA := preload("res://arte/hud/slot_pasiva_vacio.png")
## Los botones de girar la cámara son solo para pantallas táctiles (en PC se usa Q / E).
static var forzar_botones_celular := false

const TEX_DIA := preload("res://arte/hud/icono_dia.png")
const TEX_NOCHE := preload("res://arte/hud/icono_noche.png")

const Chat := preload("res://juego/hud/chat.gd")
const RelojMundo := preload("res://juego/hud/reloj_mundo.gd")
const Razas := preload("res://juego3d/jugador/razas.gd")
var reloj_mundo: Control = null
var chat: Control = null
@onready var joystick = $Raiz/Joystick
@onready var boton_ataque = $Raiz/BotonAtaque
@onready var nombre: Label = $Raiz/PanelJugador/Nombre
@onready var clase: Label = $Raiz/PanelJugador/Clase
@onready var barra_vida: TextureProgressBar = $Raiz/PanelJugador/BarraVida
@onready var texto_vida: Label = $Raiz/PanelJugador/TextoVida
@onready var barra_mana: TextureProgressBar = $Raiz/PanelJugador/BarraMana
@onready var barra_exp: TextureProgressBar = $Raiz/PanelJugador/BarraExp
@onready var texto_energia: Label = $Raiz/PanelEnergia/Texto
@onready var texto_monedas: Label = $Raiz/PanelMonedas/Texto
@onready var icono_dia_noche: TextureRect = $Raiz/PanelDiaNoche/Icono
@onready var texto_dia_noche: Label = $Raiz/PanelDiaNoche/Texto


func _ready() -> void:
	joystick.movido.connect(func(v: Vector2) -> void: movimiento.emit(v))
	boton_ataque.presionado.connect(func() -> void: ataque.emit())
	if tactil():
		_armar_botones_girar()
		_armar_boton_salto()
	else:
		# PC sin pantalla táctil: se mueve con WASD / flechas y gira con Q / E o el mouse
		joystick.visible = false
		joystick.set_process_input(false)
	_armar_boton_ojo()
	_armar_progreso()
	# HUD nuevo (dic 2026): fuera energía, oro (va en Equipo) y día/estación; en su lugar el reloj del mundo
	for n in ["PanelEnergia", "PanelMonedas", "PanelDiaNoche", "PanelEstacion"]:
		var nodo := $Raiz.get_node_or_null(n) as CanvasItem
		if nodo != null:
			nodo.visible = false
			nodo.set_process(false)
	reloj_mundo = Control.new()
	reloj_mundo.set_script(RelojMundo)
	reloj_mundo.name = "RelojMundo"
	reloj_mundo.position = Vector2(30, 168)
	reloj_mundo.size = Vector2(150, 200)
	$Raiz.add_child(reloj_mundo)
	chat = Chat.new()                       # chat: abajo a la izquierda en PC; botón "Chat" en celular
	chat.name = "Chat"
	chat.celular = tactil()
	$Raiz.add_child(chat)


## Botón de salto: a la derecha del joystick (fuera de su zona de toque).
func _armar_boton_salto() -> void:
	var b := TextureRect.new()
	b.set_script(BotonSalto)
	b.name = "Saltar"
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = 375.0
	b.offset_right = 495.0
	b.offset_top = -215.0
	b.offset_bottom = -95.0
	b.presionado.connect(func() -> void: saltar.emit())
	$Raiz.add_child(b)


## Botón del ojo (primera persona): bajo los de girar en celular; en PC en el mismo lugar (no hay botones de girar).
var boton_ojo: Control


func _armar_boton_ojo() -> void:
	var b := TextureRect.new()
	b.set_script(BotonOjo)
	b.name = "PrimeraPersona"
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_left = -178.0 if tactil() else -238.0
	b.offset_right = b.offset_left + 96.0
	b.offset_top = 372.0 if tactil() else 262.0
	b.offset_bottom = b.offset_top + 96.0
	b.presionado.connect(func() -> void: primera_persona.emit())
	b.visible = false                       # una sola vista (detrás del personaje): el botón del ojo no se muestra
	$Raiz.add_child(b)
	boton_ojo = b


## ¿Pantalla táctil (celular)? En PC sin táctil se esconden el joystick y los botones de girar.
## (is_touchscreen_available() da true en PC porque el proyecto emula toques con el mouse: se mira la plataforma.)
static func tactil() -> bool:
	if forzar_botones_celular or OS.has_feature("mobile"):
		return true
	return OS.has_feature("web") and OS.has_feature("web_android") or OS.has_feature("web_ios")


## Dos botones redondos bajo el minimapa: girar a la izquierda y a la derecha.
func _armar_botones_girar() -> void:
	for i in 2:
		var b := TextureRect.new()
		b.set_script(BotonGirar)
		b.name = "GirarIzquierda" if i == 0 else "GirarDerecha"
		b.sentido = 1 if i == 0 else -1
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.offset_left = -238.0 + i * 120.0
		b.offset_right = b.offset_left + 96.0
		b.offset_top = 262.0
		b.offset_bottom = 358.0
		var pasos := 1 if i == 0 else -1
		b.presionado.connect(func() -> void: girar_camara.emit(pasos))
		b.soltado.connect(func() -> void: girar_camara.emit(0))
		$Raiz.add_child(b)


# ------------------------------------------------------------------ progreso: botón, panel y slots

var progreso: Progresion = null
var _retrato_tex: Texture2D = null
var _raza_clase := ""
var _raza_juego := ""
var boton_progreso: Control
var panel_progreso: Control = null
const CAPA_PANEL := 20
var slots_activas: Array = []        # Slot1..Slot4 (alrededor del ataque)
var slots_pasivas: Array = []        # 2 hexágonos
var lanzador: Node = null            # Lanzador del jugador: enfriamientos de los slots
var _relojes: Array = []
var _base_slot := {}


# ------------------------------------------------------------------ mapa (minimapa, mapa completo con M, marcador)

var minimapa: Control                 # Mapa.Minimapa, dentro del marco de arriba a la derecha
var indicador: Control                # Mapa.Indicador: pin / flecha del marcador en la pantalla
var mapa_completo: Control = null     # Mapa.MapaCompleto mientras está abierto
var marcador = null                   # celda (Vector2) o null
var _jugador_mapa: Node3D
var _camara_mapa: Camera3D
var _mundo_mapa: Node
var _faro: Node3D = null
var _capa_mapa: CanvasLayer = null
var _mouse_antes := Input.MOUSE_MODE_VISIBLE


## La escena principal le pasa el jugador, la cámara y el mundo (para el minimapa, el marcador y su faro).
func poner_mundo(jugador_: Node3D, camara_: Camera3D, mundo_: Node) -> void:
	_jugador_mapa = jugador_
	_camara_mapa = camara_
	_mundo_mapa = mundo_
	var mini = Mapa.Minimapa.new()
	mini.name = "Mapa"
	mini.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mini.jugador = jugador_
	mini.camara = camara_
	mini.mundo = mundo_
	mini.abrir_mapa.connect(abrir_mapa)
	var marco := $Raiz/Minimapa as TextureRect
	marco.mouse_filter = Control.MOUSE_FILTER_PASS
	marco.add_child(mini)
	minimapa = mini
	var ind = Mapa.Indicador.new()
	ind.name = "IndicadorMarcador"
	ind.jugador = jugador_
	ind.camara = camara_
	$Raiz.add_child(ind)
	$Raiz.move_child(ind, 0)                  # debajo de los botones del HUD
	indicador = ind
	poner_marcador(Mapa.cargar_marcador(), false)


## Pone (Vector2 celda) o quita (null) el marcador: minimapa, indicador, faro y se guarda.
func poner_marcador(m, guardar := true) -> void:
	marcador = m
	if minimapa:
		minimapa.marcador = m
	if mapa_completo:
		mapa_completo.marcador = m
	if is_instance_valid(_faro):
		_faro.queue_free()
	_faro = null
	if m != null and _mundo_mapa != null:
		_faro = Mapa.Faro.new()
		_faro.name = "FaroMarcador"
		_mundo_mapa.get_parent().add_child(_faro)
		_faro.global_position = _punto_marcador()
	if indicador:
		indicador.activo = m != null
		if m != null:
			indicador.punto = _punto_marcador()
	if guardar:
		Mapa.guardar_marcador(m)


func _punto_marcador() -> Vector3:
	var c := Vector2i(int((marcador as Vector2).x), int((marcador as Vector2).y))
	var y := 0.0
	if _mundo_mapa != null and _mundo_mapa.has_method("superficie"):
		y = float(_mundo_mapa.superficie(c))
	return Vector3(c.x + 0.5, y, c.y + 0.5)


func abrir_mapa() -> void:
	if mapa_completo != null:
		return
	_capa_mapa = CanvasLayer.new()
	_capa_mapa.layer = 21
	add_child(_capa_mapa)
	var mc = Mapa.MapaCompleto.new()
	mc.name = "MapaCompleto"
	mc.jugador = _jugador_mapa
	mc.mundo = _mundo_mapa
	mc.marcador = marcador
	mc.marcador_cambiado.connect(func(m) -> void:
		poner_marcador(m)
		Son.ef("ui_confirmar" if m != null else "ui_cerrar"))
	mc.cerrado.connect(cerrar_mapa)
	_capa_mapa.add_child(mc)
	mapa_completo = mc
	_mouse_antes = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Son.ef("ui_abrir")


func cerrar_mapa() -> void:
	if mapa_completo == null:
		return
	mapa_completo = null
	_capa_mapa.queue_free()
	_capa_mapa = null
	Input.mouse_mode = _mouse_antes
	Son.ef("ui_cerrar")


## M: abre / cierra el mapa completo (no mientras se escribe).
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		var foco := get_viewport().gui_get_focus_owner()
		if foco is LineEdit or foco is TextEdit:
			return
		if mapa_completo != null:
			cerrar_mapa()
		else:
			abrir_mapa()
		get_viewport().set_input_as_handled()


func _revisar_llegada() -> void:
	if marcador == null or _jugador_mapa == null or not is_instance_valid(_jugador_mapa):
		return
	var p := _jugador_mapa.global_position
	var m: Vector2 = (marcador as Vector2) + Vector2(0.5, 0.5)
	if Vector2(p.x, p.z).distance_to(m) <= Mapa.LLEGADA:
		poner_marcador(null)
		Son.ef("ui_confirmar")


func _process(_delta: float) -> void:
	_revisar_llegada()
	_revisar_eclipse()
	if lanzador == null or progreso == null:
		return
	for i in _relojes.size():
		var e: Array = lanzador.enfriamiento_slot(i)
		_relojes[i].poner(float(e[0]), float(e[1]))


## Eclipse (Brujo): quien está dentro no ve el minimapa (se oscurece el marco).
func _revisar_eclipse() -> void:
	if minimapa == null or _jugador_mapa == null or not is_instance_valid(_jugador_mapa):
		return
	var est := _jugador_mapa.get_node_or_null("Estados")
	var oscuro: bool = est != null and est.has_method("tiene") and est.tiene("eclipsado")
	if minimapa.visible == oscuro:
		minimapa.visible = not oscuro
		($Raiz/Minimapa as TextureRect).self_modulate = Color(0.25, 0.15, 0.35) if oscuro else Color.WHITE


## El slot tiembla: sin maná, en enfriamiento o vacío.
func sacudir_slot(i: int) -> void:
	var s: Control = slots_activas[i]
	if not _base_slot.has(i):
		_base_slot[i] = s.position
	var base: Vector2 = _base_slot[i]
	var t := s.create_tween()
	for k in 6:
		t.tween_property(s, "position", base + Vector2(10.0 if k % 2 == 0 else -10.0, 0), 0.035)
	t.tween_property(s, "position", base, 0.035)
	s.modulate = Color(1.0, 0.6, 0.6)
	t.parallel().tween_property(s, "modulate", Color.WHITE, 0.25)


func _armar_progreso() -> void:
	# insignia con el nivel sobre la esquina del retrato; el retrato también abre el panel
	boton_progreso = Control.new()
	boton_progreso.set_script(BotonProgreso)
	boton_progreso.name = "BotonProgreso"
	boton_progreso.solo_aviso = true                 # el nivel ya va junto al nombre; aquí solo el aviso de puntos
	boton_progreso.position = Vector2(112, 6)
	boton_progreso.size = Vector2(24, 24)
	boton_progreso.presionado.connect(abrir_progreso)
	$Raiz/PanelJugador.add_child(boton_progreso)
	var ret: TextureRect = $Raiz/PanelJugador/Retrato
	ret.mouse_filter = Control.MOUSE_FILTER_STOP
	ret.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			abrir_progreso())
	slots_activas = [$Raiz/Slot1, $Raiz/Slot2, $Raiz/Slot3, $Raiz/Slot4]
	for i in slots_activas.size():
		var s: Control = slots_activas[i]
		s.pivot_offset = s.size / 2.0
		s.presionado.connect(func() -> void: habilidad.emit(i))
		var reloj := Control.new()
		reloj.set_script(RelojSlot)
		reloj.name = "Reloj"
		reloj.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reloj.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		s.add_child(reloj)
		_relojes.append(reloj)
	# 2 slots hexagonales de pasivas, a la izquierda de los de habilidades
	for i in 2:
		var h := TextureRect.new()
		h.name = "Pasiva%d" % (i + 1)
		h.texture = TEX_PASIVA_VACIA
		h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.anchor_left = 1.0
		h.anchor_top = 1.0
		h.anchor_right = 1.0
		h.anchor_bottom = 1.0
		h.offset_left = [-580.0, -560.0][i]
		h.offset_top = [-160.0, -268.0][i]
		h.offset_right = h.offset_left + 96.0
		h.offset_bottom = h.offset_top + 101.0
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$Raiz.add_child(h)
		slots_pasivas.append(h)
	if not tactil():
		_layout_pc()


## PC: barra de acción estilo MMO abajo al centro (pasivas · ataque · 4 habilidades), con la tecla de cada una.
## En celular se queda el botón grande de ataque con las habilidades alrededor, cómodo para el pulgar.
func _layout_pc() -> void:
	const ALTO := 92.0
	const PASIVA := 64.0
	const SEP := 10.0
	var piezas: Array = []                  # [nodo, ancho, alto, tecla]
	for h in slots_pasivas:
		piezas.append([h, PASIVA, PASIVA * 1.05, ""])
	piezas.append([boton_ataque, 108.0, 108.0, "Clic"])
	for i in slots_activas.size():
		piezas.append([slots_activas[i], ALTO, ALTO, str(i + 1)])
	var total := 0.0
	for pz in piezas:
		total += float(pz[1]) + SEP
	total -= SEP
	var x := -total / 2.0
	for pz in piezas:
		var n: Control = pz[0]
		var w: float = pz[1]
		var hgt: float = pz[2]
		n.anchor_left = 0.5
		n.anchor_right = 0.5
		n.anchor_top = 1.0
		n.anchor_bottom = 1.0
		n.offset_left = x
		n.offset_right = x + w
		n.offset_bottom = -22.0
		n.offset_top = -22.0 - hgt
		n.pivot_offset = Vector2(w, hgt) / 2.0
		if n is TextureRect:
			(n as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			(n as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if pz[3] != "":
			var l := Label.new()
			l.text = pz[3]
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_theme_font_size_override("font_size", 18)
			l.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
			l.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.08))
			l.add_theme_constant_override("outline_size", 6)
			l.position = Vector2(4, -2)
			if n == boton_ataque:              # "Clic" abajo al centro, sin pisar la huella
				l.add_theme_font_size_override("font_size", 15)
				l.position = Vector2(w / 2.0 - 14.0, hgt - 6.0)
			n.add_child(l)
		x += w + SEP
	# fondo de la barra
	var fondo := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.06, 0.1, 0.5)
	st.border_color = Color(1.0, 0.82, 0.38, 0.6)
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	fondo.add_theme_stylebox_override("panel", st)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.anchor_left = 0.5
	fondo.anchor_right = 0.5
	fondo.anchor_top = 1.0
	fondo.anchor_bottom = 1.0
	fondo.offset_left = -total / 2.0 - 14.0
	fondo.offset_right = total / 2.0 + 14.0
	fondo.offset_top = -22.0 - 108.0 - 12.0
	fondo.offset_bottom = -10.0
	$Raiz.add_child(fondo)
	$Raiz.move_child(fondo, 0)


## La UI de progreso usa este objeto (Red.progreso). retrato y raza_clase son para la pestaña de habilidades.
func poner_progreso(p: Progresion, retrato: Texture2D, raza_clase: String, raza_juego := "") -> void:
	progreso = p
	_raza_juego = raza_juego
	_retrato_tex = retrato
	_raza_clase = raza_clase
	p.cambio.connect(_al_cambiar_progreso)
	_al_cambiar_progreso()


func _al_cambiar_progreso() -> void:
	if progreso == null:
		return
	boton_progreso.nivel = progreso.nivel
	boton_progreso.aviso = progreso.puntos_stat > 0 or progreso.puntos_habilidad > 0
	# lo equipado en los slots (todavía no se lanzan: el lanzamiento y los efectos vienen después)
	for i in slots_activas.size():
		var id: String = progreso.activas[i]
		var tex: Texture2D = TEX_SLOT_VACIO
		if id != "":
			tex = PanelProgreso.icono(str(progreso.habilidad(id).get("icono", "")), "activa")
		slots_activas[i].textura_normal = tex
		slots_activas[i].texture = tex
	for i in slots_pasivas.size():
		var id: String = progreso.pasivas[i]
		slots_pasivas[i].texture = TEX_PASIVA_VACIA if id == "" else \
				PanelProgreso.icono(str(progreso.habilidad(id).get("icono", "")), "pasiva")


## Abre el panel (0 = stats, 1 = habilidades). Mientras está abierto, los controles del HUD no leen toques.
func abrir_progreso(pestana: int = -1) -> void:
	if progreso == null:
		return
	if is_instance_valid(panel_progreso):
		if pestana >= 0:
			panel_progreso.abrir(pestana)
		return
	panel_progreso = Control.new()
	panel_progreso.set_script(PanelProgreso)
	panel_progreso.name = "PanelProgreso"
	panel_progreso.progreso = progreso
	panel_progreso.retrato = _retrato_tex
	panel_progreso.raza_clase = _raza_clase
	panel_progreso.raza_juego = _raza_juego
	if pestana < 0:
		pestana = 1 if progreso.puntos_stat == 0 and progreso.puntos_habilidad > 0 else 0
	panel_progreso.abrir(pestana)
	panel_progreso.cerrado.connect(_controles_activos.bind(true))
	_controles_activos(false)
	movimiento.emit(Vector2.ZERO)
	# capa propia, por encima del HUD y de los avisos de región
	var capa := CanvasLayer.new()
	capa.name = "CapaProgreso"
	capa.layer = CAPA_PANEL
	add_child(capa)
	capa.add_child(panel_progreso)
	panel_progreso.cerrado.connect(capa.queue_free)
	Son.ef("ui_abrir")
	panel_progreso.cerrado.connect(func() -> void: Son.ef("ui_cerrar"))


func _controles_activos(si: bool) -> void:
	for n in $Raiz.get_children():
		if n == panel_progreso:
			continue
		n.set_process_input(si)
	joystick.set_process_input(si and tactil())
	if not si and joystick.has_method("_soltar"):
		joystick._soltar()


## Nombre y "Raza · Clase" en el panel. Si no caben juntos en la fila, achica la letra y, si aún no cabe,
## deja solo la clase (la raza ya se ve en el retrato).
const BORDE_DERECHO := 492.0        # px dentro del panel
const SEPARACION := 12.0


func poner_jugador(n: String, c: String) -> void:
	nombre.text = n
	var ls_n: LabelSettings = nombre.label_settings
	var ls_c: LabelSettings = clase.label_settings
	var ancho_nombre := _ancho(n, ls_n.font_size)
	var libre := BORDE_DERECHO - (nombre.position.x + ancho_nombre) - SEPARACION
	var texto := c
	var tam := 19
	while tam > 15 and _ancho(texto, tam) > libre:
		tam -= 1
	if _ancho(texto, tam) > libre and " · " in c:
		texto = c.get_slice(" · ", 1)
		tam = 19
		while tam > 15 and _ancho(texto, tam) > libre:
			tam -= 1
	var lc := ls_c.duplicate() as LabelSettings
	lc.font_size = tam
	clase.label_settings = lc
	clase.text = texto
	clase.size = Vector2(_ancho(texto, tam) + 2, clase.size.y)
	clase.position.x = BORDE_DERECHO - clase.size.x


func _ancho(t: String, tam: int) -> float:
	var f := nombre.get_theme_default_font()
	return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x


func poner_retrato(tex: Texture2D) -> void:
	$Raiz/PanelJugador/Retrato.texture = tex


var _vida_antes := -1


func poner_vida(actual: int, maximo: int) -> void:
	barra_vida.max_value = maximo
	if _vida_antes >= 0 and actual < _vida_antes:
		# golpe: destello rojo en la barra y el número
		var tw := barra_vida.create_tween()
		barra_vida.modulate = Color(1.6, 0.5, 0.5)
		tw.tween_property(barra_vida, "modulate", Color.WHITE, 0.35)
	_vida_antes = actual
	barra_vida.value = actual
	texto_vida.text = "%s / %s" % [_miles(actual), _miles(maximo)]


func poner_mana(actual: int, maximo: int) -> void:
	barra_mana.max_value = maximo
	barra_mana.value = actual


func poner_exp(actual: int, maximo: int) -> void:
	barra_exp.max_value = maximo
	barra_exp.value = actual


func poner_energia(actual: int, maximo: int) -> void:
	texto_energia.text = "%d/%d" % [actual, maximo]


var _monedas := -1


func poner_monedas(cantidad: int) -> void:
	if _monedas >= 0 and cantidad > _monedas:
		Son.ef("moneda")
	_monedas = cantidad
	texto_monedas.text = _miles(cantidad)


## Aviso chico de botín a la izquierda, bajo los paneles de energía y monedas: las líneas se apilan y se desvanecen.
const BOTIN_LINEAS := 5
var _botin: VBoxContainer = null


func avisar_botin(texto: String, color: Color) -> void:
	if _botin == null:
		_botin = VBoxContainer.new()
		_botin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_botin.position = Vector2(200, 176)         # a la derecha del reloj
		_botin.add_theme_constant_override("separation", 2)
		$Raiz.add_child(_botin)
	var l := Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05))
	l.add_theme_constant_override("outline_size", 6)
	_botin.add_child(l)
	while _botin.get_child_count() > BOTIN_LINEAS:
		var vieja := _botin.get_child(0)
		_botin.remove_child(vieja)
		vieja.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func poner_dia(es_de_dia: bool) -> void:
	icono_dia_noche.texture = TEX_DIA if es_de_dia else TEX_NOCHE
	texto_dia_noche.text = "Día" if es_de_dia else "Noche"
	if reloj_mundo != null:
		reloj_mundo.es_dia = es_de_dia
		reloj_mundo.queue_redraw()


## Retrato con el personaje tal como está equipado (desnudo si no lleva nada): un visor 3D pequeño.
var _visor_retrato: Node3D = null
var _vp_retrato: SubViewport = null


func poner_retrato_equipo(raza: String, rarezas: Dictionary) -> void:
	var ret: TextureRect = $Raiz/PanelJugador/Retrato
	if _vp_retrato == null:
		_vp_retrato = SubViewport.new()
		_vp_retrato.own_world_3d = true
		_vp_retrato.transparent_bg = true
		_vp_retrato.size = Vector2i(240, 240)
		_vp_retrato.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(_vp_retrato)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 1.6
		cam.position = Vector3(0.3, 1.58, 4.0)
		cam.rotation = Vector3(-0.12, 0.09, 0)
		_vp_retrato.add_child(cam)
		var luz := DirectionalLight3D.new()
		luz.rotation = Vector3(-0.6, 0.5, 0)
		_vp_retrato.add_child(luz)
		var amb := WorldEnvironment.new()
		amb.environment = Environment.new()
		amb.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		amb.environment.ambient_light_color = Color(0.75, 0.72, 0.8)
		amb.environment.ambient_light_energy = 0.8
		_vp_retrato.add_child(amb)
		_visor_retrato = Node3D.new()
		_visor_retrato.rotation.y = 0.45
		_vp_retrato.add_child(_visor_retrato)
	for h in _visor_retrato.get_children():
		h.queue_free()
	var cuadros := Razas.cargar_modelos_equipo(raza, _visor_retrato, rarezas)
	for i in cuadros.size():
		cuadros[i].visible = i == 0
	ret.texture = _vp_retrato.get_texture()
	_vp_retrato.render_target_update_mode = SubViewport.UPDATE_ONCE


## 1812 -> "1.812" (separador de miles como en la referencia).
static func _miles(n: int) -> String:
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = "." + s.substr(s.length() - 3) + r
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + r
