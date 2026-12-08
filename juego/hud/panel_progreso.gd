extends Control
## Panel de progreso (se abre desde el botón del retrato en el HUD). Dos pestañas:
##   STATS:       nivel, barra de experiencia, puntos libres y las 7 stats con su botón +.
##   HABILIDADES: retrato y pasiva de raza arriba, las 3 ramas de la raza como árbol (4 nodos cada una)
##                y, abajo, la ficha de la habilidad tocada: textos, Desbloquear / Mejorar y slots para equiparla.
## Solo muestra y llama a la API de Progresion (juego3d/progresion/progresion.gd); las reglas están allá.
## Arte de arte/hud: panel_grande, panel_chico, iconos habilidad_* / pasiva_*, slots, marcos y barras.
## Todo está medido en la pantalla de diseño (1920x1080) con blancos grandes para el dedo.

signal cerrado

const TAM := Vector2(1640, 990)
const ALTO_NODO := 94.0
const PASO_NODO := 100.0
const CREMA := Color(0.98, 0.92, 0.78)
const OSCURO := Color(0.12, 0.08, 0.1)
const DORADO := Color(1.0, 0.82, 0.38)
const GRIS := Color(0.68, 0.66, 0.7)
const ROJO := Color(1.0, 0.42, 0.38)
const VERDE := Color(0.56, 0.9, 0.5)

const TEX_PANEL_GRANDE := preload("res://arte/hud/panel_grande.png")
const TEX_PANEL_CHICO := preload("res://arte/hud/panel_chico.png")
const TEX_MAS := preload("res://arte/hud/slot_habilidad_vacio.png")
const TEX_CANDADO := preload("res://arte/hud/slot_habilidad_bloqueado.png")
const TEX_SLOT_VACIO := preload("res://arte/hud/slot_habilidad_vacio.png")
const TEX_PASIVA_VACIA := preload("res://arte/hud/slot_pasiva_vacio.png")
const TEX_MARCO := preload("res://arte/hud/marco_objeto_comun.png")
const TEX_BARRA_VACIA := preload("res://arte/hud/barra_vacia.png")
const TEX_BARRA_EXP := preload("res://arte/hud/barra_experiencia_llena.png")

var progreso: Progresion = null
var retrato: Texture2D = null
var raza_clase := ""

var _pestana := 0                   # 0 stats, 1 habilidades
var _seleccion := ""                # id de la habilidad mostrada en la ficha
var _contenido: Control
var _botones_pestana: Array[Button] = []


## Icono de una habilidad ("garras" + tipo) desde arte/hud.
static func icono(nombre: String, tipo: String) -> Texture2D:
	var ruta := "res://arte/hud/%s_%s.png" % ["pasiva" if tipo == "pasiva" else "habilidad", nombre]
	if ResourceLoader.exists(ruta):
		return load(ruta)
	return TEX_PASIVA_VACIA if tipo == "pasiva" else TEX_SLOT_VACIO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.55)
	fondo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fondo.mouse_filter = MOUSE_FILTER_STOP
	add_child(fondo)

	var panel := NinePatchRect.new()
	panel.texture = TEX_PANEL_GRANDE
	for m in ["patch_margin_left", "patch_margin_top", "patch_margin_right", "patch_margin_bottom"]:
		panel.set(m, 28)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -TAM.x / 2.0
	panel.offset_right = TAM.x / 2.0
	panel.offset_top = -TAM.y / 2.0
	panel.offset_bottom = TAM.y / 2.0
	panel.name = "Panel"
	add_child(panel)

	for i in 2:
		var b := _boton(["Stats", "Habilidades"][i], 34)
		b.position = Vector2(40 + i * 330, 28)
		b.size = Vector2(310, 88)
		b.pressed.connect(_elegir_pestana.bind(i))
		panel.add_child(b)
		_botones_pestana.append(b)
	var cerrar := _boton("Cerrar", 30)
	cerrar.position = Vector2(TAM.x - 240, 28)
	cerrar.size = Vector2(200, 88)
	cerrar.pressed.connect(cerrar_panel)
	panel.add_child(cerrar)

	_contenido = Control.new()
	_contenido.position = Vector2(40, 132)
	_contenido.size = TAM - Vector2(80, 160)
	_contenido.mouse_filter = MOUSE_FILTER_PASS
	panel.add_child(_contenido)

	if progreso != null:
		progreso.cambio.connect(_redibujar)
	_elegir_pestana(_pestana)


func abrir(pestana: int) -> void:
	_pestana = pestana
	if is_node_ready():
		_elegir_pestana(pestana)


func cerrar_panel() -> void:
	cerrado.emit()
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and (event.keycode == KEY_ESCAPE):
		cerrar_panel()
		get_viewport().set_input_as_handled()


func _elegir_pestana(i: int) -> void:
	_pestana = i
	for j in _botones_pestana.size():
		var activa := j == i
		_botones_pestana[j].add_theme_stylebox_override("normal", _estilo(1.35 if activa else 0.8))
		_botones_pestana[j].add_theme_color_override("font_color", DORADO if activa else GRIS)
	_redibujar()


func _redibujar() -> void:
	if not is_instance_valid(_contenido):
		return
	for c in _contenido.get_children():
		_contenido.remove_child(c)
		c.queue_free()
	if progreso == null:
		return
	if _pestana == 0:
		_armar_stats()
	else:
		_armar_habilidades()


# ------------------------------------------------------------------ pestaña STATS

func _armar_stats() -> void:
	var p := progreso
	var ancho := _contenido.size.x
	var titulo := _etiqueta("Nivel %d" % p.nivel, 48, DORADO)
	titulo.position = Vector2(10, 4)
	_contenido.add_child(titulo)

	var barra := TextureProgressBar.new()
	barra.texture_under = TEX_BARRA_VACIA
	barra.texture_progress = TEX_BARRA_EXP
	barra.nine_patch_stretch = true
	for m in ["stretch_margin_left", "stretch_margin_right"]:
		barra.set(m, 13)
	barra.position = Vector2(250, 22)
	barra.size = Vector2(700, 36)
	barra.max_value = maxi(1, p.exp_para_subir())
	barra.value = barra.max_value if p.en_nivel_max() else p.experiencia
	_contenido.add_child(barra)
	var texto_exp := "Nivel máximo" if p.en_nivel_max() else "%d / %d de experiencia" % [p.experiencia, p.exp_para_subir()]
	var le := _etiqueta(texto_exp, 24)
	le.position = Vector2(250, 62)
	_contenido.add_child(le)

	var libres := _etiqueta("Puntos libres: %d" % p.puntos_stat, 38, DORADO if p.puntos_stat > 0 else GRIS)
	libres.position = Vector2(ancho - 380, 16)
	libres.size = Vector2(370, 50)
	libres.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_contenido.add_child(libres)

	var v := p.valores()
	var y := 112.0
	for s in Progresion.STATS:
		var fila := Panel.new()
		fila.add_theme_stylebox_override("panel", _estilo(1.0))
		fila.position = Vector2(0, y)
		fila.size = Vector2(ancho, 92)
		fila.mouse_filter = MOUSE_FILTER_IGNORE
		_contenido.add_child(fila)
		var n := _etiqueta(Progresion.NOMBRE_STAT[s], 34)
		n.position = Vector2(28, 18)
		fila.add_child(n)
		var pts := _etiqueta(str(int(p.stats.get(s, 0))), 38, DORADO)
		pts.position = Vector2(250, 14)
		pts.size = Vector2(70, 50)
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fila.add_child(pts)
		var val := _etiqueta(_valor_stat(s, v), 28, CREMA)
		val.position = Vector2(360, 22)
		fila.add_child(val)
		var txt := _etiqueta("Cada punto: " + Progresion.TEXTO_STAT[s], 24, GRIS)
		txt.position = Vector2(760, 26)
		fila.add_child(txt)
		var mas := _boton_textura(TEX_MAS, Vector2(84, 88))
		mas.position = Vector2(ancho - 110, 2)
		mas.disabled = p.puntos_stat <= 0
		mas.modulate = Color(1, 1, 1) if p.puntos_stat > 0 else Color(0.45, 0.45, 0.48, 0.85)
		mas.pressed.connect(func() -> void: progreso.subir_stat(s))
		mas.name = "Mas_" + s
		fila.add_child(mas)
		y += 102.0


func _valor_stat(s: String, v: Dictionary) -> String:
	match s:
		"vida":
			return "%d de vida máxima" % int(v["vida_max"])
		"fuerza":
			return "%d–%d de ataque" % [int(v["ataque_min"]), int(v["ataque_max"])]
		"habilidad":
			return "%d de poder · %d de maná" % [int(v["poder"]), int(v["mana_max"])]
		"defensa":
			return "-%d%% daño de golpes" % roundi(float(v["reduccion_golpes"]) * 100.0)
		"resistencia":
			return "-%d%% daño de habilidades" % roundi(float(v["reduccion_habilidades"]) * 100.0)
		"velocidad":
			return "%d%% de velocidad" % roundi(float(v["velocidad"]) * 100.0)
		"critico":
			return "%d%% de crítico" % roundi(float(v["prob_critico"]) * 100.0)
	return ""


# ------------------------------------------------------------------ pestaña HABILIDADES

func _armar_habilidades() -> void:
	var p := progreso
	var ancho := _contenido.size.x
	var arbol := p.arbol()
	var ramas: Array = arbol.get("ramas", [])
	if _seleccion == "" or p.habilidad(_seleccion).is_empty():
		_seleccion = _primera_sugerida(ramas)

	# --- arriba: retrato, raza y pasiva de raza
	var marco := TextureRect.new()
	marco.texture = TEX_MARCO
	marco.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marco.position = Vector2(0, 0)
	marco.size = Vector2(118, 118)
	_contenido.add_child(marco)
	var ret := TextureRect.new()
	ret.texture = retrato
	ret.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ret.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ret.position = Vector2(8, 6)
	ret.size = Vector2(102, 104)
	_contenido.add_child(ret)
	var nr := _etiqueta(raza_clase, 32)
	nr.position = Vector2(136, 4)
	_contenido.add_child(nr)
	var nv := _etiqueta("Nivel %d" % p.nivel, 26, GRIS)
	nv.position = Vector2(136, 50)
	_contenido.add_child(nv)

	var pr := p.pasiva_raza()
	var hex := TextureRect.new()
	hex.texture = icono(str(pr.get("icono", "")), "pasiva")
	hex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hex.position = Vector2(560, 2)
	hex.size = Vector2(104, 110)
	_contenido.add_child(hex)
	var pn := _etiqueta(str(pr.get("nombre", "")), 30, DORADO)
	pn.position = Vector2(680, 2)
	_contenido.add_child(pn)
	var ps := _etiqueta("Pasiva de raza · siempre activa", 22, GRIS)
	ps.position = Vector2(680, 42)
	_contenido.add_child(ps)
	var pt := _etiqueta(str(pr.get("texto", "")), 24)
	pt.position = Vector2(680, 72)
	_contenido.add_child(pt)

	var libres := _etiqueta("Puntos de habilidad: %d" % p.puntos_habilidad, 32, DORADO if p.puntos_habilidad > 0 else GRIS)
	libres.position = Vector2(ancho - 440, 4)
	libres.size = Vector2(430, 44)
	libres.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_contenido.add_child(libres)

	# --- árbol: 3 ramas en columnas, 4 nodos unidos por líneas
	var arbol_y := 130.0
	var col_w := ancho / 3.0
	var lineas := _Lineas.new()
	lineas.position = Vector2.ZERO
	lineas.size = _contenido.size
	lineas.mouse_filter = MOUSE_FILTER_IGNORE
	_contenido.add_child(lineas)
	for i in ramas.size():
		var rama: Dictionary = ramas[i]
		var x0 := i * col_w
		var cab := _etiqueta(str(rama.get("nombre", "")), 30, DORADO)
		cab.position = Vector2(x0 + 24, arbol_y)
		cab.size = Vector2(col_w - 48, 40)
		_contenido.add_child(cab)
		var lista: Array = rama["habilidades"]
		var centro_previo := Vector2.INF
		for j in lista.size():
			var h: Dictionary = lista[j]
			var y := arbol_y + 46 + j * PASO_NODO
			var nodo := _nodo(h, Vector2(col_w - 30, ALTO_NODO))
			nodo.position = Vector2(x0 + 14, y)
			_contenido.add_child(nodo)
			var centro := Vector2(x0 + 14 + 10 + 43, y + ALTO_NODO / 2.0)
			if centro_previo != Vector2.INF:
				lineas.tramos.append([centro_previo + Vector2(0, 45), centro - Vector2(0, 45), p.desbloqueada(h["id"])])
			centro_previo = centro
	lineas.queue_redraw()

	# --- ficha de la habilidad elegida
	var ficha_y := arbol_y + 46 + 4 * PASO_NODO + 4
	_armar_ficha(Vector2(0, ficha_y), Vector2(ancho, _contenido.size.y - ficha_y))


func _primera_sugerida(ramas: Array) -> String:
	for r in ramas:
		for h in r["habilidades"]:
			if progreso.motivo_no_desbloquear(h["id"]) == "" and not progreso.desbloqueada(h["id"]):
				return h["id"]
	return ramas[0]["habilidades"][0]["id"] if ramas.size() > 0 else ""


## Un nodo del árbol: icono, nombre, nivel que pide y rango (puntitos). Bloqueado: gris con candado.
func _nodo(h: Dictionary, tam: Vector2) -> Control:
	var id: String = h["id"]
	var rango := progreso.rango(id)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.size = tam
	b.name = "Nodo_" + id
	var sel := id == _seleccion
	var fondo := StyleBoxTexture.new()
	fondo.texture = TEX_PANEL_CHICO
	for m in ["texture_margin_left", "texture_margin_top", "texture_margin_right", "texture_margin_bottom"]:
		fondo.set(m, 18)
	fondo.modulate_color = Color(1.4, 1.25, 0.9) if sel else Color(0.95, 0.95, 0.95, 0.9)
	for est in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(est, fondo)
	b.pressed.connect(func() -> void:
		_seleccion = id
		_redibujar())

	var tipo := str(h["tipo"])
	var ic := TextureRect.new()
	ic.texture = icono(str(h.get("icono", "")), tipo)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(10, 3)
	ic.size = Vector2(86, 88)
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	if rango == 0:
		ic.modulate = Color(0.42, 0.42, 0.45)
	b.add_child(ic)
	if rango == 0:
		var cand := TextureRect.new()
		cand.texture = TEX_CANDADO
		cand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cand.position = Vector2(60, 50)
		cand.size = Vector2(44, 46)
		cand.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(cand)
	var nombre := _etiqueta(str(h["nombre"]), 27, CREMA if rango > 0 else GRIS)
	nombre.position = Vector2(110, 4)
	nombre.size = Vector2(tam.x - 124, 36)
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(nombre)
	var clase := "definitiva" if h.get("definitiva", false) else tipo
	var nv := _etiqueta("Nv %d · %s" % [int(h["nivel"]), clase], 22,
			DORADO if h.get("definitiva", false) else GRIS)
	nv.position = Vector2(110, 38)
	b.add_child(nv)
	var puntos := _Puntitos.new()
	puntos.rango = rango
	puntos.position = Vector2(112, 68)
	puntos.size = Vector2(90, 20)
	puntos.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(puntos)
	var equipada := progreso.activas.find(id) if tipo == "activa" else progreso.pasivas.find(id)
	if equipada >= 0:
		var e := _etiqueta("Slot %d" % (equipada + 1), 20, VERDE)
		e.position = Vector2(tam.x - 90, 62)
		b.add_child(e)
	return b


func _armar_ficha(pos: Vector2, tam: Vector2) -> void:
	var h := progreso.habilidad(_seleccion)
	if h.is_empty():
		return
	var caja := Panel.new()
	caja.add_theme_stylebox_override("panel", _estilo(1.1))
	caja.position = pos
	caja.size = tam
	caja.mouse_filter = MOUSE_FILTER_IGNORE
	caja.name = "Ficha"
	_contenido.add_child(caja)
	var id: String = h["id"]
	var tipo := str(h["tipo"])
	var rango := progreso.rango(id)

	var ic := TextureRect.new()
	ic.texture = icono(str(h.get("icono", "")), tipo)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(20, 18)
	ic.size = Vector2(120, 126)
	if rango == 0:
		ic.modulate = Color(0.42, 0.42, 0.45)
	caja.add_child(ic)

	var izq := 160.0
	var nombre := _etiqueta(str(h["nombre"]), 32, DORADO)
	nombre.position = Vector2(izq, 12)
	caja.add_child(nombre)
	var clase := "Definitiva" if h.get("definitiva", false) else ("Activa" if tipo == "activa" else "Pasiva")
	var datos := "%s · pide nivel %d · rango %d/%d" % [clase, int(h["nivel"]), rango, Progresion.RANGO_MAX]
	if tipo == "activa":
		datos += " · %d de maná · %s s de enfriamiento" % [int(h.get("mana", 0)), _numero(float(h.get("enfriamiento", 0)))]
	var ld := _etiqueta(datos, 22, GRIS)
	ld.position = Vector2(izq, 54)
	caja.add_child(ld)
	var ancho_texto := tam.x - izq - 470
	var lt := _etiqueta(str(h.get("texto", "")), 24)
	lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lt.position = Vector2(izq, 84)
	lt.size = Vector2(ancho_texto, 64)
	caja.add_child(lt)
	if h.has("efecto"):
		var lf := _etiqueta("Se ve: " + str(h["efecto"]), 21, GRIS)
		lf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lf.position = Vector2(izq, 154)
		lf.size = Vector2(ancho_texto, 60)
		caja.add_child(lf)

	# derecha: Desbloquear / Mejorar (o el motivo) y los slots
	var der := tam.x - 450
	var motivo := progreso.motivo_no_desbloquear(id)
	if motivo == "":
		var b := _boton("Desbloquear" if rango == 0 else "Mejorar (rango %d)" % (rango + 1), 30)
		b.position = Vector2(der, 16)
		b.size = Vector2(430, 82)
		b.name = "BotonDesbloquear"
		b.add_theme_color_override("font_color", DORADO)
		b.pressed.connect(func() -> void: progreso.desbloquear(id))
		caja.add_child(b)
	else:
		var lm := _etiqueta(motivo, 24, ROJO)
		lm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lm.custom_minimum_size = Vector2(430, 0)
		lm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lm.position = Vector2(der, 12)
		lm.size = Vector2(430, 86)
		lm.name = "Motivo"
		caja.add_child(lm)
	if rango > 0:
		var n := Progresion.SLOTS_ACTIVAS if tipo == "activa" else Progresion.SLOTS_PASIVAS
		var lista: Array = progreso.activas if tipo == "activa" else progreso.pasivas
		var lsl := _etiqueta("Poner en slot (tocar de nuevo para quitar):", 20, GRIS)
		lsl.position = Vector2(der, 104)
		caja.add_child(lsl)
		for k in n:
			var en_este: bool = lista[k] == id
			var otra := str(lista[k])
			var tex: Texture2D = icono(str(progreso.habilidad(otra).get("icono", "")), tipo) if otra != "" \
					else (TEX_SLOT_VACIO if tipo == "activa" else TEX_PASIVA_VACIA)
			var sb := _boton_textura(tex, Vector2(80, 84))
			sb.position = Vector2(der + k * 104, 136)
			sb.name = "Slot%d" % (k + 1)
			sb.tooltip_text = "Quitar del slot" if en_este else "Poner en el slot %d" % (k + 1)
			if en_este:
				var marca := _Borde.new()
				marca.position = Vector2(-6, -6)
				marca.size = Vector2(92, 96)
				marca.mouse_filter = MOUSE_FILTER_IGNORE
				sb.add_child(marca)
			var num := _etiqueta(str(k + 1), 22, DORADO if en_este else CREMA)
			num.position = Vector2(84, 50)
			sb.add_child(num)
			sb.pressed.connect(func() -> void:
				if en_este:
					progreso.quitar(tipo, k)
				else:
					progreso.equipar(id, k))
			caja.add_child(sb)


# ------------------------------------------------------------------ piezas

## 6.0 -> "6", 2.5 -> "2,5"
static func _numero(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else str(x).replace(".", ",")


func _estilo(brillo: float) -> StyleBoxTexture:
	var e := StyleBoxTexture.new()
	e.texture = TEX_PANEL_CHICO
	for m in ["texture_margin_left", "texture_margin_top", "texture_margin_right", "texture_margin_bottom"]:
		e.set(m, 18)
	e.content_margin_left = 20
	e.content_margin_right = 20
	e.modulate_color = Color(brillo, brillo, brillo)
	return e


func _boton(t: String, tam: int) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _estilo(1.0))
	b.add_theme_stylebox_override("hover", _estilo(1.25))
	b.add_theme_stylebox_override("pressed", _estilo(0.8))
	b.add_theme_stylebox_override("disabled", _estilo(0.6))
	b.add_theme_font_size_override("font_size", tam)
	b.add_theme_color_override("font_color", CREMA)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", DORADO)
	return b


func _boton_textura(tex: Texture2D, tam: Vector2) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	return b


func _etiqueta(t: String, tam: int, color: Color = CREMA) -> Label:
	var l := Label.new()
	l.text = t
	var ls := LabelSettings.new()
	ls.font_size = tam
	ls.font_color = color
	ls.outline_size = maxi(4, tam / 8)
	ls.outline_color = OSCURO
	l.label_settings = ls
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


## Líneas del árbol entre nodos de una rama: doradas si el de abajo está desbloqueado, grises si no.
class _Lineas extends Control:
	var tramos: Array = []

	func _draw() -> void:
		for t in tramos:
			var c: Color = Color(1.0, 0.82, 0.38) if t[2] else Color(0.36, 0.34, 0.4)
			draw_line(t[0], t[1], OSCURO, 12.0)
			draw_line(t[0], t[1], c, 6.0)


## Borde dorado del slot donde está la habilidad elegida.
class _Borde extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, OSCURO, false, 8.0)
		draw_rect(r.grow(-2), Color(1.0, 0.82, 0.38), false, 4.0)


## Rango de una habilidad: 3 puntitos, llenos hasta el rango.
class _Puntitos extends Control:
	var rango := 0

	func _draw() -> void:
		for i in Progresion.RANGO_MAX:
			var c := Vector2(10 + i * 26, 10)
			draw_circle(c, 10, OSCURO)
			draw_circle(c, 7, Color(1.0, 0.82, 0.38) if i < rango else Color(0.3, 0.28, 0.34))
