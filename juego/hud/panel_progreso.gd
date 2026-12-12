extends Control

const Elementos := preload("res://juego3d/combate/elementos.gd")
const Razas := preload("res://juego3d/jugador/razas.gd")
const Son := preload("res://juego3d/audio/son.gd")
const LanzadorH := preload("res://juego3d/habilidades/lanzador.gd")
const BotsH := preload("res://juego3d/bots/bots.gd")

## Panel de progreso (se abre desde el botón del retrato en el HUD). Dos pestañas:
##   STATS:       nivel, barra de experiencia, puntos libres y las 7 stats con su botón +.
##   HABILIDADES: retrato y pasiva de raza arriba, las 3 ramas de la raza como árbol (4 nodos cada una)
##                y, abajo, la ficha de la habilidad tocada: textos, Desbloquear / Mejorar y slots para equiparla.
##   EQUIPO:      el personaje en 3D con lo puesto y sus 5 slots alrededor (marco según rareza), el inventario
##                en grilla y la ficha del objeto tocado: rareza, nivel, bonos, comparación y Equipar / Quitar / Tirar.
##   MERCADO:     entre jugadores, con oro: a la izquierda lo publicado (filtros, páginas, Comprar / Retirar);
##                a la derecha tus cosas para vender (cantidad, precio, Publicar) y cuántas publicaciones tienes.
##   BATALLA:     Battleground: los 4 modos con su cola (gatos contra perros, mínimo 3 por equipo) y la tienda
##                (monedas de batalla): equipo de batalla (fuerte contra jugadores) y consumibles.
##   FORJA:       los 8 tramos arriba; las piezas de la raza en el tramo (5 slots x 4 rarezas); la receta de la
##                tocada (tienes / pide) con Forjar; abajo la bolsa: materiales del tramo y usables con Usar.
##                Tocar un material (en la receta o en la bolsa) abre "Dónde conseguirlo": qué monstruos lo sueltan,
##                con qué probabilidad por derrota y en qué zonas viven; "Marcar" pone el marcador del mapa en el
##                punto de aparición más cercano de ese monstruo.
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
var raza_juego := ""               # "gato_maine_coon" (para el modelo 3D con el equipo)
var _sel_objeto := {}              # {id, de: "inventario"|"equipo", slot}

var _pestana := 0                   # 0 stats, 1 habilidades, 2 equipo, 3 opciones, 4 forja, 5 batalla
var _tienda := 1                    # tienda del Battleground: 1..4 equipo de batalla, 0 consumibles
var _filtro := ""                   # mercado: "" todo, "equipo", "carta", "usable", "material"
var _pagina := 0                    # mercado: página de lo publicado
var _pagina_mia := 0                # mercado: página de mis cosas
var _vender := {}                   # mercado: lo elegido para vender {de, cosa, max}
var _cantidad := 1
var _precio := ""
var _precio_edit: LineEdit = null
var _t_mercado := 0.0
var _tramo := 0                     # tramo mostrado en la forja (0 = el del nivel del jugador)
var _sel_forja := ""                # pieza elegida en la forja
var _forjado := ""                  # la última pieza forjada (para ofrecer Equipar)
var _ranura := -1                   # ranura de carta tocada en la ficha del objeto (-1 ninguna)
var _donde := ""                    # forja: material del que se muestra "Dónde conseguirlo" ("" = cerrado)
var _donde_pagina := 0
var _carta_elegida := ""            # carta de la bolsa tocada para ponerla (se ve su efecto antes de Poner)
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

	# índices de pestaña: 0 stats, 1 habilidades, 2 equipo, 3 opciones, 4 forja (en pantalla la forja va antes
	# de opciones; los índices se mantienen para quien abre una pestaña por número)
	var orden := [0, 1, 2, 4, 6, 5, 3]
	var nombres := ["Stats", "Habilidades", "Equipo", "Opciones", "Forja", "Batalla", "Mercado"]
	_botones_pestana.resize(7)
	for k in orden.size():
		var i: int = orden[k]
		var b := _boton(nombres[i], 26)
		b.position = Vector2(40 + k * 190, 28)
		b.size = Vector2(180, 88)
		b.name = "Pestana_" + nombres[i]
		b.pressed.connect(_elegir_pestana.bind(i))
		panel.add_child(b)
		_botones_pestana[i] = b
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
		progreso.equipo_cambiado.connect(_redibujar)
	Red.bg_cola.connect(func(_d) -> void: if _pestana == 5: _redibujar())
	Red.monedas_bg.connect(func(_n) -> void: if _pestana == 5: _redibujar())
	Red.mercado_lista.connect(func(_l) -> void: if _pestana == 6: _redibujar())
	Red.oro_cambio.connect(func(_o, _g) -> void: if _pestana == 6 or _pestana == 2: _redibujar())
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
	if i == 6:
		Red.mercado_ver()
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
	elif _pestana == 1:
		_armar_habilidades()
	elif _pestana == 2:
		_armar_equipo()
	elif _pestana == 4:
		_armar_forja()
	elif _pestana == 5:
		_armar_batalla()
	elif _pestana == 6:
		_armar_mercado()
	else:
		_armar_opciones()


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
	var totales := p.stats_totales()
	var y := 112.0
	# las filas se acomodan al alto (con Agilidad son 8)
	var paso := minf(102.0, floorf((_contenido.size.y - 112.0) / Progresion.STATS.size()))
	for s in Progresion.STATS:
		var fila := Panel.new()
		fila.add_theme_stylebox_override("panel", _estilo(1.0))
		fila.position = Vector2(0, y)
		fila.size = Vector2(ancho, paso - 10.0)
		fila.mouse_filter = MOUSE_FILTER_IGNORE
		_contenido.add_child(fila)
		var n := _etiqueta(Progresion.NOMBRE_STAT[s], 34)
		n.position = Vector2(28, 18)
		fila.add_child(n)
		var bono := int(totales.get(s, 0)) - int(p.stats.get(s, 0))
		var pts := _etiqueta(str(int(p.stats.get(s, 0))), 38, DORADO)
		pts.position = Vector2(230, 14)
		pts.size = Vector2(60, 50)
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fila.add_child(pts)
		if bono != 0:
			var lb := _etiqueta("(%+d)" % bono, 26, VERDE)
			lb.position = Vector2(290, 24)
			lb.name = "Bono_" + s
			fila.add_child(lb)
		# textos largos (Agilidad) van en dos líneas y un poco más chicos, sin pasarse a la columna siguiente
		var texto_val := _valor_stat(s, v)
		var val := _etiqueta(_partir(texto_val, 26), 28 if texto_val.length() <= 26 else 22, CREMA)
		val.position = Vector2(375, 0)
		val.size = Vector2(370, fila.size.y)
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fila.add_child(val)
		var texto_txt: String = "Cada punto: " + Progresion.TEXTO_STAT[s]
		var txt := _etiqueta(_partir(texto_txt, 62), 24 if texto_txt.length() <= 62 else 20, GRIS)
		txt.position = Vector2(760, 0)
		txt.size = Vector2(ancho - 760 - 120, fila.size.y)
		txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fila.add_child(txt)
		var mas := _boton_textura(TEX_MAS, Vector2(84, 88))
		mas.position = Vector2(ancho - 110, 2)
		mas.disabled = p.puntos_stat <= 0
		mas.modulate = Color(1, 1, 1) if p.puntos_stat > 0 else Color(0.45, 0.45, 0.48, 0.85)
		mas.pressed.connect(func() -> void:
			if progreso.subir_stat(s):
				Son.ef("ui_punto")
			else:
				Son.ef("ui_error"))
		mas.name = "Mas_" + s
		fila.add_child(mas)
		y += paso


## Parte en dos líneas un texto más largo que `largo` letras (en el espacio más cerca de la mitad).
static func _partir(t: String, largo: int) -> String:
	if t.length() <= largo or "\n" in t:
		return t
	var mitad := t.length() / 2
	var mejor := -1
	for i in t.length():
		if t[i] == " " and (mejor < 0 or absi(i - mitad) < absi(mejor - mitad)):
			mejor = i
	return t if mejor < 0 else t.substr(0, mejor) + "\n" + t.substr(mejor + 1)


func _valor_stat(s: String, v: Dictionary) -> String:
	match s:
		"vida":
			# regeneración: la misma fórmula que jugador3d.regenera_vida() (fuera de combate)
			return "%d de vida · recupera %s/s" % [int(v["vida_max"]), _numero(1.0 + 0.1 * progreso.nivel)]
		"fuerza":
			return "%d–%d de ataque" % [int(v["ataque_min"]), int(v["ataque_max"])]
		"habilidad":
			return "%d de poder · %d de maná" % [int(v["poder"]), int(v["mana_max"])]
		"defensa":
			return "-%d%% daño de golpes" % roundi(float(v["reduccion_golpes"]) * 100.0)
		"resistencia":
			return "-%d%% daño de habilidades" % roundi(float(v["reduccion_habilidades"]) * 100.0)
		"agilidad":
			return "ataque %d%% · movimiento %d%%\nsalto %s bloques" % [roundi(float(v["velocidad_ataque"]) * 100.0),
					roundi(float(v["velocidad"]) * 100.0), String.num(float(v["salto"]), 2).replace(".", ",")]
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
		datos += " · %d de maná · %s s de enfriamiento" % [int(LanzadorH.costo_mana(float(h.get("mana", 0)), progreso.nivel)),
				_numero(float(h.get("enfriamiento", 0)))]
	if str(h.get("elemento", "")) != "":
		datos += " · " + Elementos.nombre(str(h["elemento"]))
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
		b.set_meta("sin_sonido", true)              # suena lo suyo, no el clic
		var nueva := rango == 0
		b.pressed.connect(func() -> void:
			if progreso.desbloquear(id):
				Son.ef("habilidad_nueva" if nueva else "ui_confirmar")
			else:
				Son.ef("ui_error"))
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


# ------------------------------------------------------------------ pestaña OPCIONES

## Volumen de la música y de los efectos (autoload Sonido; se guardan solos en user://audio.cfg).
func _armar_opciones() -> void:
	var s := get_tree().root.get_node_or_null("Sonido")
	var t := _etiqueta("Sonido", 40, DORADO)
	t.position = Vector2(30, 10)
	_contenido.add_child(t)
	var filas := [["Música", "volumen_musica", "poner_volumen_musica"], ["Efectos", "volumen_efectos", "poner_volumen_efectos"]]
	for i in filas.size():
		var f: Array = filas[i]
		var y := 110.0 + i * 140.0
		var l := _etiqueta(f[0], 36)
		l.position = Vector2(30, y)
		_contenido.add_child(l)
		var sl := HSlider.new()
		sl.name = "Volumen" + str(f[0])
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.position = Vector2(260, y + 4)
		sl.size = Vector2(900, 56)
		sl.value = float(s.get(f[1])) if s != null else 1.0
		# barra gruesa (para el dedo) con los colores del panel: fondo oscuro, lleno dorado
		var fondo_sl := StyleBoxFlat.new()
		fondo_sl.bg_color = Color(0.12, 0.1, 0.16)
		fondo_sl.border_color = DORADO
		fondo_sl.set_border_width_all(2)
		fondo_sl.set_corner_radius_all(10)
		fondo_sl.content_margin_top = 10
		fondo_sl.content_margin_bottom = 10
		var lleno := StyleBoxFlat.new()
		lleno.bg_color = DORADO.darkened(0.15)
		lleno.set_corner_radius_all(10)
		lleno.content_margin_top = 10
		lleno.content_margin_bottom = 10
		sl.add_theme_stylebox_override("slider", fondo_sl)
		sl.add_theme_stylebox_override("grabber_area", lleno)
		sl.add_theme_stylebox_override("grabber_area_highlight", lleno)
		var pct := _etiqueta("%d%%" % roundi(sl.value * 100.0), 32, CREMA)
		pct.position = Vector2(1190, y)
		sl.value_changed.connect(func(v: float) -> void:
			pct.text = "%d%%" % roundi(v * 100.0)
			if s != null:
				s.call(f[2], v)
			if f[1] == "volumen_efectos":
				Son.ef("ui_punto"))
		_contenido.add_child(sl)
		_contenido.add_child(pct)
	_armar_graficos(420.0)
	_armar_bots(640.0)


## Bots (sin conexión): activados / desactivados, al momento.
func _armar_bots(y: float) -> void:
	var l := _etiqueta("Bots", 36)
	l.position = Vector2(30, y)
	_contenido.add_child(l)
	var activos := BotsH.activados()
	for i in 2:
		var si := i == 0
		var b := _boton("Activados" if si else "Desactivados", 28)
		b.name = "Bots_%s" % ("si" if si else "no")
		b.position = Vector2(260 + i * 300, y - 8)
		b.size = Vector2(280, 80)
		if si == activos:
			b.add_theme_color_override("font_color", DORADO)
			b.add_theme_stylebox_override("normal", _estilo(1.6))
		b.pressed.connect(func() -> void:
			BotsH.guardar_activados(si)
			var esc := get_tree().current_scene
			if esc != null and esc.has_method("poner_bots"):
				esc.poner_bots(si)
			_redibujar())
		_contenido.add_child(b)
	var ayuda := _etiqueta("19 gatos y 20 perros manejados por el juego (solo sin conexión): farmean y pelean con el bando contrario.", 22, GRIS)
	ayuda.position = Vector2(30, y + 96)
	_contenido.add_child(ayuda)


# Calidad de los gráficos: Automático (calidad_auto.gd baja / sube según los FPS) o fija.
const CALIDADES := [["Automático", -1], ["Alta", 0], ["Media", 1], ["Baja", 2], ["Muy baja", 3]]


## Lee la calidad guardada (-1 = automático) y la aplica al nodo CalidadAuto de la escena.
static func aplicar_calidad_guardada(arbol: SceneTree) -> void:
	aplicar_calidad(arbol, calidad_guardada())


static func calidad_guardada() -> int:
	var cfg := ConfigFile.new()
	if cfg.load("user://ajustes.cfg") != OK:
		return -1
	return int(cfg.get_value("graficos", "calidad", -1))


static func aplicar_calidad(arbol: SceneTree, n: int) -> void:
	var cal := arbol.current_scene.find_child("CalidadAuto", true, false) if arbol.current_scene else null
	if cal == null:
		return
	cal.set_process(n < 0)                     # automático: sigue midiendo los FPS
	if n >= 0:
		cal.call("_aplicar", n)


func _armar_graficos(y: float) -> void:
	var l := _etiqueta("Gráficos", 36)
	l.position = Vector2(30, y)
	_contenido.add_child(l)
	var actual := calidad_guardada()
	for i in CALIDADES.size():
		var nombre: String = CALIDADES[i][0]
		var n: int = CALIDADES[i][1]
		var b := _boton(nombre, 28)
		b.name = "Calidad_%d" % n
		b.position = Vector2(260 + i * 250, y - 8)
		b.size = Vector2(230, 80)
		if n == actual:
			b.add_theme_color_override("font_color", DORADO)
			b.add_theme_stylebox_override("normal", _estilo(1.6))
		b.pressed.connect(func() -> void:
			var cfg := ConfigFile.new()
			cfg.load("user://ajustes.cfg")
			cfg.set_value("graficos", "calidad", n)
			cfg.save("user://ajustes.cfg")
			aplicar_calidad(get_tree(), n)
			_redibujar())
		_contenido.add_child(b)
	var ayuda := _etiqueta("Automático baja los efectos si el juego va lento. Baja / Muy baja: sin sombras ni brillo, menos partículas y vegetación.", 22, GRIS)
	ayuda.position = Vector2(30, y + 96)
	_contenido.add_child(ayuda)


# ------------------------------------------------------------------ pestaña EQUIPO

const MARCOS := {
	"normal": preload("res://arte/hud/marco_objeto_comun.png"),
	"superior": preload("res://arte/hud/marco_objeto_raro.png"),
	"epico": preload("res://arte/hud/marco_objeto_epico.png"),
	"legendario": preload("res://arte/hud/marco_objeto_legendario.png"),
}
const COLOR_RAREZA := {
	"normal": Color(0.85, 0.85, 0.88), "superior": Color(0.45, 0.72, 1.0),
	"epico": Color(0.8, 0.55, 1.0), "legendario": Color(1.0, 0.8, 0.3),
}
const NOMBRE_RAREZA := {"normal": "Normal", "superior": "Superior", "epico": "Épico", "legendario": "Legendario"}
const NOMBRE_SLOT := {"casco": "Casco", "armadura": "Armadura", "pantalones": "Pantalones", "zapatos": "Zapatos", "arma": "Arma"}
const POS_SLOT := {"casco": Vector2(0, 20), "armadura": Vector2(0, 170), "pantalones": Vector2(0, 320),
		"arma": Vector2(480, 95), "zapatos": Vector2(480, 245)}

var _visor_modelo: Node3D = null


func _armar_equipo() -> void:
	var p := progreso
	# --- izquierda: el personaje en 3D con lo puesto, girando, y los 5 slots alrededor
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.position = Vector2(125, 10)
	cont.size = Vector2(340, 440)
	cont.mouse_filter = MOUSE_FILTER_IGNORE
	_contenido.add_child(cont)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(340, 440)
	cont.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.9
	cam.position = Vector3(0, 1.15, 6)
	vp.add_child(cam)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.6, 0.5, 0)
	vp.add_child(luz)
	_visor_modelo = Node3D.new()
	vp.add_child(_visor_modelo)
	if raza_juego != "":
		Razas.cargar_modelos_equipo(raza_juego, _visor_modelo, p.rarezas_puestas())
	var oro := _etiqueta("Oro: %d" % Red.oro, 26, Color(1.0, 0.85, 0.35))   # el oro ya no va en el HUD
	oro.name = "Oro"
	oro.position = Vector2(150, 452)
	_contenido.add_child(oro)
	_visor_modelo.rotation.y = 0.6
	for slot in POS_SLOT:
		var id := str(p.equipo.get(slot, ""))
		var b := _casilla(id, Vector2(118, 118), slot)
		b.position = POS_SLOT[slot]
		b.name = "Slot_" + slot
		b.pressed.connect(func() -> void:
			_sel_objeto = {"id": id, "de": "equipo", "slot": slot} if id != "" else {}
			_ranura = -1
			_redibujar())
		_contenido.add_child(b)
		var l := _etiqueta(NOMBRE_SLOT[slot], 20, GRIS)
		l.position = POS_SLOT[slot] + Vector2(0, 118)
		l.size = Vector2(118, 26)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_contenido.add_child(l)

	# --- derecha: inventario en grilla
	var x0 := 640.0
	var t := _etiqueta("Inventario  %d / %d" % [p.inventario.size(), Progresion.INVENTARIO_MAX], 30, DORADO)
	t.position = Vector2(x0, 0)
	_contenido.add_child(t)
	for i in Progresion.INVENTARIO_MAX:
		var id := str(p.inventario[i]) if i < p.inventario.size() else ""
		var b := _casilla(id, Vector2(104, 76), "", i)
		b.position = Vector2(x0 + (i % 8) * 113, 44 + int(i / 8) * 84)
		b.name = "Inv_%d" % i
		if id != "":
			var indice := i
			b.pressed.connect(func() -> void:
				_sel_objeto = {"id": id, "de": "inventario", "indice": indice}
				_ranura = -1
				_redibujar())
		_contenido.add_child(b)

	# --- abajo: ficha del objeto tocado
	_ficha_objeto(Vector2(0, 470), Vector2(_contenido.size.x, _contenido.size.y - 470))


## Casilla con el marco de la rareza y el nombre del objeto (no hay iconos de objetos en arte/hud).
func _casilla(id: String, tam: Vector2, slot := "", indice := -1) -> TextureButton:
	var o := Progresion.objeto(id)
	var rareza := str(o.get("rareza", "normal"))
	var b := TextureButton.new()
	b.texture_normal = MARCOS[rareza]
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	if id == "":
		b.modulate = Color(1, 1, 1, 0.45)
	# marca solo la casilla tocada (puede haber dos objetos iguales)
	var elegido: bool = id != "" and not _sel_objeto.is_empty() and str(_sel_objeto.get("id", "")) == id and (
			(slot != "" and _sel_objeto.get("de") == "equipo" and str(_sel_objeto.get("slot", "")) == slot)
			or (slot == "" and _sel_objeto.get("de") == "inventario" and int(_sel_objeto.get("indice", -1)) == indice))
	if elegido:
		var borde := _Borde.new()
		borde.position = Vector2(-5, -5)
		borde.size = tam + Vector2(10, 10)
		borde.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(borde)
	if id != "":
		var n := _etiqueta(str(o.get("nombre", "")), 17, COLOR_RAREZA[rareza])
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.position = Vector2(8, 8)
		n.size = tam - Vector2(16, 16)
		b.add_child(n)
	return b


func _ficha_objeto(pos: Vector2, tam: Vector2) -> void:
	var caja := Panel.new()
	caja.add_theme_stylebox_override("panel", _estilo(1.1))
	caja.position = pos
	caja.size = tam
	caja.mouse_filter = MOUSE_FILTER_IGNORE
	caja.name = "FichaObjeto"
	_contenido.add_child(caja)
	var id := str(_sel_objeto.get("id", ""))
	var o := Progresion.objeto(id)
	if o.is_empty():
		var l := _etiqueta("Toca un objeto para ver sus bonos.", 26, GRIS)
		l.position = Vector2(30, 30)
		caja.add_child(l)
		return
	var rareza := str(o.get("rareza", "normal"))
	var n := _etiqueta(str(o["nombre"]), 34, COLOR_RAREZA[rareza])
	n.position = Vector2(30, 16)
	caja.add_child(n)
	var d := _etiqueta("%s · %s · pide nivel %d" % [NOMBRE_RAREZA[rareza], NOMBRE_SLOT.get(str(o["slot"]), ""), int(o.get("nivel", 1))], 24, GRIS)
	d.position = Vector2(30, 62)
	caja.add_child(d)
	var bonos := _texto_bonos(o.get("bonos", {}))
	if o.has("texto_pvp"):                     # equipo de batalla: lo que da contra jugadores
		bonos += "   ·   " + str(o["texto_pvp"])
	var lb := _etiqueta(bonos if bonos != "" else "Sin bonos", 28, CREMA)
	lb.position = Vector2(30, 102)
	caja.add_child(lb)
	_cartas_ficha(caja, tam, id)
	# comparación con lo que lleva puesto en ese slot
	if _sel_objeto.get("de") == "inventario":
		var puesto := Progresion.objeto(str(progreso.equipo.get(str(o["slot"]), "")))
		var dif := {}
		for s in o.get("bonos", {}):
			dif[s] = int(dif.get(s, 0)) + int(o["bonos"][s])
		for s in puesto.get("bonos", {}):
			dif[s] = int(dif.get(s, 0)) - int(puesto["bonos"][s])
		var partes := []
		for s in Progresion.STATS:
			if int(dif.get(s, 0)) != 0:
				partes.append("%s %+d" % [Progresion.NOMBRE_STAT[s], int(dif[s])])
		var txt := ("Comparado con %s: " % puesto["nombre"] if not puesto.is_empty() else "Comparado con nada puesto: ") + \
				(", ".join(partes) if not partes.is_empty() else "igual")
		var lc := _etiqueta(txt, 22, VERDE if not partes.is_empty() else GRIS)
		lc.position = Vector2(30, 146)
		lc.size = Vector2(tam.x - 520, 60)
		lc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(lc)
	# botones
	var der := tam.x - 470
	if _sel_objeto.get("de") == "inventario":
		var motivo := progreso.motivo_no_equipar(id)
		if motivo == "":
			var be := _boton("Equipar", 30)
			be.position = Vector2(der, 20)
			be.size = Vector2(220, 82)
			be.name = "BotonEquipar"
			be.add_theme_color_override("font_color", DORADO)
			be.pressed.connect(func() -> void:
				if progreso.equipar_objeto(id):
					_sel_objeto = {"id": id, "de": "equipo", "slot": str(o["slot"])}
					_redibujar())
			caja.add_child(be)
		else:
			var lm := _etiqueta(motivo, 22, ROJO)
			lm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lm.position = Vector2(der, 20)
			lm.size = Vector2(220, 82)
			lm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			caja.add_child(lm)
		var bt := _boton("Tirar", 28)
		bt.position = Vector2(der + 240, 20)
		bt.size = Vector2(200, 82)
		bt.name = "BotonTirar"
		bt.add_theme_color_override("font_color", ROJO)
		bt.pressed.connect(func() -> void:
			if progreso.tirar_objeto(id):
				_sel_objeto = {}
				_redibujar())
		caja.add_child(bt)
	else:
		var bq := _boton("Quitar", 30)
		bq.position = Vector2(der, 20)
		bq.size = Vector2(220, 82)
		bq.name = "BotonQuitar"
		var slot := str(_sel_objeto.get("slot", ""))
		var lleno := progreso.inventario.size() >= Progresion.INVENTARIO_MAX
		bq.disabled = lleno
		bq.pressed.connect(func() -> void:
			if progreso.quitar_objeto(slot):
				_sel_objeto = {}
				_redibujar())
		caja.add_child(bq)
		if lleno:
			var ll := _etiqueta("Inventario lleno", 22, ROJO)
			ll.position = Vector2(der + 240, 46)
			caja.add_child(ll)


# ------------------------------------------------------------------ pestaña MERCADO

const FILTROS := [["", "Todo"], ["equipo", "Equipo"], ["carta", "Cartas"], ["usable", "Usables"], ["material", "Materiales"]]
const POR_PAGINA := 7
const MIAS_POR_PAGINA := 5


## Nombre para mostrar de una cosa del mercado: pieza ("id|cartas") o id de la bolsa.
static func nombre_cosa(cosa: String) -> String:
	var o := Progresion.objeto(cosa)
	if not o.is_empty():
		var nc := Progresion.cartas_de(cosa).size()
		return str(o["nombre"]) + ("  (+%d carta%s)" % [nc, "s" if nc > 1 else ""] if nc > 0 else "")
	return str(Progresion.cosa(cosa).get("nombre", cosa))


static func color_cosa(cosa: String) -> Color:
	var o := Progresion.objeto(cosa)
	if not o.is_empty():
		return COLOR_RAREZA.get(str(o.get("rareza", "normal")), Color.WHITE)
	return Color(str(Progresion.cosa(cosa).get("color", "#ffffff"))).lerp(Color.WHITE, 0.35)


## Detalle corto: slot y nivel de una pieza; qué hace una carta o un usable.
static func detalle_cosa(cosa: String) -> String:
	var o := Progresion.objeto(cosa)
	if not o.is_empty():
		return "%s · %s · nivel %d" % [NOMBRE_RAREZA.get(str(o["rareza"]), ""), NOMBRE_SLOT.get(str(o["slot"]), ""), int(o.get("nivel", 1))]
	return str(Progresion.cosa(cosa).get("texto", ""))


func _armar_mercado() -> void:
	var conectado: bool = Red.en_mundo and not Red.sin_conexion and not Red.en_batalla
	var t := _etiqueta("Mercado", 28, DORADO)
	_contenido.add_child(t)
	var lo := _etiqueta("Tu oro: %d" % Red.oro, 26, Color(1.0, 0.85, 0.35))
	lo.position = Vector2(170, 2)
	lo.name = "Oro"
	_contenido.add_child(lo)
	var x := 0.0
	for f in FILTROS:
		var clave: String = f[0]
		var b := _boton(str(f[1]), 20)
		b.position = Vector2(x, 44)
		b.size = Vector2(150, 54)
		b.name = "Filtro_" + (clave if clave != "" else "todo")
		b.add_theme_stylebox_override("normal", _estilo(1.35 if clave == _filtro else 0.8))
		b.add_theme_color_override("font_color", DORADO if clave == _filtro else GRIS)
		b.pressed.connect(func() -> void:
			_filtro = clave
			_pagina = 0
			_redibujar())
		_contenido.add_child(b)
		x += 160
	var lista := Red.mercado.filter(func(p): return _filtro == "" or str(p.get("tipo", "")) == _filtro)
	var paginas := maxi(1, ceili(lista.size() / float(POR_PAGINA)))
	_pagina = clampi(_pagina, 0, paginas - 1)
	_paginador(Vector2(820, 44), _pagina, paginas, func(n: int) -> void:
		_pagina = n
		_redibujar())
	var y := 110.0
	if lista.is_empty():
		var l := _etiqueta("No hay nada publicado." if conectado else "Necesitas jugar conectado al servidor (y fuera del Battleground) para usar el mercado.", 22, GRIS if conectado else ROJO)
		l.position = Vector2(0, y)
		_contenido.add_child(l)
	for i in range(_pagina * POR_PAGINA, mini(lista.size(), (_pagina + 1) * POR_PAGINA)):
		var p: Dictionary = lista[i]
		var cosa := str(p.get("cosa", ""))
		var mia := str(p.get("vendedor", "")) == Red.usuario_id
		var caja := Panel.new()
		caja.add_theme_stylebox_override("panel", _estilo(1.15 if mia else 0.95))
		caja.position = Vector2(0, y)
		caja.size = Vector2(990, 92)
		caja.mouse_filter = MOUSE_FILTER_IGNORE
		caja.name = "Pub_" + str(p.get("id", ""))
		_contenido.add_child(caja)
		var n := int(p.get("n", 1))
		var ln := _etiqueta(("%d x " % n if n > 1 else "") + nombre_cosa(cosa), 23, color_cosa(cosa))
		ln.position = Vector2(18, 8)
		caja.add_child(ln)
		var ld := _etiqueta("%s · vende %s" % [detalle_cosa(cosa), "tú" if mia else str(p.get("nombre", "?"))], 17, GRIS)
		ld.position = Vector2(18, 46)
		ld.clip_text = true
		caja.add_child(ld)
		ld.size = Vector2(600, 30)
		var lp := _etiqueta("%d oro" % int(p.get("precio", 0)), 24, Color(1.0, 0.85, 0.35))
		lp.position = Vector2(630, 26)
		lp.size = Vector2(150, 40)
		lp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		caja.add_child(lp)
		var bc := _boton("Retirar" if mia else "Comprar", 21)
		bc.position = Vector2(800, 14)
		bc.size = Vector2(172, 64)
		bc.name = ("Retirar_" if mia else "Comprar_") + str(p.get("id", ""))
		bc.disabled = not conectado or (not mia and Red.oro < int(p.get("precio", 0)))
		bc.add_theme_color_override("font_color", GRIS if mia else DORADO)
		var id := str(p.get("id", ""))
		bc.pressed.connect(func() -> void:
			if mia:
				Red.mercado_retirar(id)
			else:
				Red.mercado_comprar(id)
				Son.ef("moneda"))
		caja.add_child(bc)
		y += 98
	_armar_vender(Vector2(1010, 0), Vector2(_contenido.size.x - 1010, _contenido.size.y), conectado)


func _paginador(pos: Vector2, actual: int, total: int, ir: Callable) -> void:
	var a := _boton("◀", 22)
	a.position = pos
	a.size = Vector2(54, 54)
	a.disabled = actual <= 0
	a.pressed.connect(func() -> void: ir.call(actual - 1))
	_contenido.add_child(a)
	var l := _etiqueta("%d / %d" % [actual + 1, total], 20, CREMA)
	l.position = pos + Vector2(56, 12)
	l.size = Vector2(60, 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_contenido.add_child(l)
	var b := _boton("▶", 22)
	b.position = pos + Vector2(116, 0)
	b.size = Vector2(54, 54)
	b.disabled = actual >= total - 1
	b.pressed.connect(func() -> void: ir.call(actual + 1))
	_contenido.add_child(b)


func _armar_vender(pos: Vector2, tam: Vector2, conectado: bool) -> void:
	var reglas = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mercado.json"))
	var comision: float = float(reglas.get("comision", 0.05)) if reglas is Dictionary else 0.05
	var maximo: int = int(reglas.get("max_publicaciones", 10)) if reglas is Dictionary else 10
	var t := _etiqueta("Vender", 28, DORADO)
	t.position = pos
	_contenido.add_child(t)
	var mias := Red.mercado.filter(func(p): return str(p.get("vendedor", "")) == Red.usuario_id).size()
	var lm := _etiqueta("Publicado: %d / %d" % [mias, maximo], 20, GRIS)
	lm.position = pos + Vector2(130, 8)
	_contenido.add_child(lm)
	# tus cosas: piezas del inventario y lo de la bolsa
	var cosas := []
	for i in progreso.inventario.size():
		cosas.append({"de": "inventario", "cosa": str(progreso.inventario[i]), "max": 1})
	var orden_bolsa := progreso.bolsa.keys()
	orden_bolsa.sort()
	for id in orden_bolsa:
		cosas.append({"de": "bolsa", "cosa": str(id), "max": progreso.cuantos(str(id))})
	var paginas := maxi(1, ceili(cosas.size() / float(MIAS_POR_PAGINA)))
	_pagina_mia = clampi(_pagina_mia, 0, paginas - 1)
	_paginador(pos + Vector2(tam.x - 170, 44), _pagina_mia, paginas, func(n: int) -> void:
		_pagina_mia = n
		_redibujar())
	var ltus := _etiqueta("Tus cosas", 20, CREMA)
	ltus.position = pos + Vector2(0, 58)
	_contenido.add_child(ltus)
	var y := pos.y + 110
	if cosas.is_empty():
		var l := _etiqueta("No tienes nada para vender.", 20, GRIS)
		l.position = Vector2(pos.x, y)
		_contenido.add_child(l)
	for i in range(_pagina_mia * MIAS_POR_PAGINA, mini(cosas.size(), (_pagina_mia + 1) * MIAS_POR_PAGINA)):
		var c: Dictionary = cosas[i]
		var elegida: bool = not _vender.is_empty() and _vender["cosa"] == c["cosa"] and _vender["de"] == c["de"]
		var b := _boton("", 18)
		b.position = Vector2(pos.x, y)
		b.size = Vector2(tam.x, 58)
		b.name = "Mia_%d" % i
		b.add_theme_stylebox_override("normal", _estilo(1.35 if elegida else 0.85))
		var ln := _etiqueta(("%d x " % int(c["max"]) if int(c["max"]) > 1 else "") + nombre_cosa(str(c["cosa"])), 19, color_cosa(str(c["cosa"])))
		ln.position = Vector2(14, 14)
		ln.clip_text = true
		b.add_child(ln)
		ln.size = Vector2(tam.x - 28, 30)
		b.pressed.connect(func() -> void:
			_vender = c.duplicate()
			_cantidad = 1
			_redibujar())
		_contenido.add_child(b)
		y += 64
	# lo elegido: cantidad, precio y Publicar
	var y2 := pos.y + 110 + MIAS_POR_PAGINA * 64 + 10
	if _vender.is_empty():
		var l := _etiqueta("Toca algo tuyo para venderlo.", 20, GRIS)
		l.position = Vector2(pos.x, y2)
		_contenido.add_child(l)
		return
	# si ya no lo tiene (lo vendió o lo usó), se olvida
	var max_ahora := 1 if _vender["de"] == "inventario" else progreso.cuantos(str(_vender["cosa"]))
	if (_vender["de"] == "inventario" and not str(_vender["cosa"]) in progreso.inventario) or max_ahora <= 0:
		_vender = {}
		_redibujar.call_deferred()
		return
	_cantidad = clampi(_cantidad, 1, max_ahora)
	if max_ahora > 1:
		var lc := _etiqueta("Cantidad", 20, CREMA)
		lc.position = Vector2(pos.x, y2 + 12)
		_contenido.add_child(lc)
		for k in 2:
			var bb := _boton("−" if k == 0 else "+", 24)
			bb.position = Vector2(pos.x + 110 + k * 150, y2)
			bb.size = Vector2(54, 54)
			bb.name = "Cantidad_" + ("menos" if k == 0 else "mas")
			var paso := -1 if k == 0 else 1
			bb.pressed.connect(func() -> void:
				_cantidad = clampi(_cantidad + paso, 1, max_ahora)
				_redibujar())
			_contenido.add_child(bb)
		var lnum := _etiqueta("%d / %d" % [_cantidad, max_ahora], 22, CREMA)
		lnum.position = Vector2(pos.x + 166, y2 + 12)
		lnum.size = Vector2(90, 30)
		lnum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_contenido.add_child(lnum)
		y2 += 64
	var lpr := _etiqueta("Precio (oro)", 20, CREMA)
	lpr.position = Vector2(pos.x, y2 + 12)
	_contenido.add_child(lpr)
	_precio_edit = LineEdit.new()
	_precio_edit.name = "Precio"
	_precio_edit.text = _precio
	_precio_edit.placeholder_text = "0"
	_precio_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_precio_edit.add_theme_font_size_override("font_size", 24)
	_precio_edit.position = Vector2(pos.x + 150, y2)
	_precio_edit.size = Vector2(170, 54)
	_precio_edit.text_changed.connect(func(tx: String) -> void:
		var limpio := ""
		for ch in tx:
			if ch >= "0" and ch <= "9":
				limpio += ch
		_precio = limpio.left(7)
		if limpio != tx:
			_precio_edit.text = _precio
			_precio_edit.caret_column = _precio.length()
		_actualizar_ganancia(comision))
	_contenido.add_child(_precio_edit)
	var lg := _etiqueta("", 18, GRIS)
	lg.name = "Ganancia"
	lg.position = Vector2(pos.x, y2 + 62)
	_contenido.add_child(lg)
	var bp := _boton("Publicar", 24)
	bp.position = Vector2(pos.x + tam.x - 190, y2)
	bp.size = Vector2(190, 54)
	bp.name = "Publicar"
	bp.disabled = not conectado or mias >= maximo
	bp.add_theme_color_override("font_color", DORADO)
	bp.pressed.connect(func() -> void:
		var precio := int(_precio) if _precio != "" else 0
		if precio <= 0:
			return
		Red.mercado_publicar(str(_vender["de"]), str(_vender["cosa"]), _cantidad, precio)
		_vender = {}
		_precio = "")
	_contenido.add_child(bp)
	_actualizar_ganancia(comision)


func _actualizar_ganancia(comision: float) -> void:
	var lg := _contenido.find_child("Ganancia", true, false) as Label
	if lg == null:
		return
	var precio := int(_precio) if _precio != "" else 0
	lg.text = "Te llegan %d de oro (el mercado cobra %d%%)" % [int(floor(precio * (1.0 - comision))), int(round(comision * 100))] if precio > 0 else "Escribe el precio"


# ------------------------------------------------------------------ pestaña BATALLA

func _armar_batalla() -> void:
	var bg := Progresion.batalla()
	var conectado: bool = Red.en_mundo and not Red.sin_conexion
	var t := _etiqueta("Battleground: gatos contra perros (mínimo %d por equipo)" % int(bg.get("min_equipo", 3)), 28, DORADO)
	t.position = Vector2(0, 0)
	_contenido.add_child(t)
	var mon := _etiqueta("Monedas de batalla: %d" % Red.monedas, 26, CREMA)
	mon.position = Vector2(0, 42)
	mon.name = "Monedas"
	_contenido.add_child(mon)
	var en_cola := str(Red.cola.get("modo", ""))
	var y := 90.0
	for modo in bg.get("orden", []):
		var m: Dictionary = bg["modos"][modo]
		var caja := Panel.new()
		caja.add_theme_stylebox_override("panel", _estilo(1.25 if modo == en_cola else 0.95))
		caja.position = Vector2(0, y)
		caja.size = Vector2(760, 170)
		caja.mouse_filter = MOUSE_FILTER_IGNORE
		caja.name = "Modo_" + modo
		_contenido.add_child(caja)
		var n := _etiqueta(str(m["nombre"]), 28, DORADO if modo == en_cola else CREMA)
		n.position = Vector2(24, 12)
		caja.add_child(n)
		var tx := _etiqueta(str(m.get("texto", "")), 19, GRIS)
		tx.position = Vector2(24, 52)
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(tx)
		tx.size = Vector2(470, 110)
		var b := _boton("Salir de la cola" if modo == en_cola else "Entrar a la cola", 22)
		b.position = Vector2(520, 30)
		b.size = Vector2(220, 70)
		b.name = "Cola_" + modo
		b.disabled = not conectado or Red.en_batalla
		b.pressed.connect(func() -> void:
			Red.bg_entrar_cola("" if modo == en_cola else modo)
			Red.cola = {"modo": "" if modo == en_cola else modo, "gatos": 0, "perros": 0, "min": int(bg.get("min_equipo", 3))}
			_redibujar())
		caja.add_child(b)
		if modo == en_cola:
			var mn := int(Red.cola.get("min", 3))
			var le := _etiqueta("Gatos %d/%d · Perros %d/%d" % [int(Red.cola.get("gatos", 0)), mn, int(Red.cola.get("perros", 0)), mn], 20, VERDE)
			le.position = Vector2(520, 110)
			le.size = Vector2(220, 40)
			le.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caja.add_child(le)
		y += 180.0
	if not conectado:
		var l := _etiqueta("Necesitas jugar conectado al servidor para el Battleground.", 22, ROJO)
		l.position = Vector2(0, y + 4)
		_contenido.add_child(l)
	elif Red.en_batalla:
		var l := _etiqueta("Estás en una batalla.", 22, VERDE)
		l.position = Vector2(0, y + 4)
		_contenido.add_child(l)
	_armar_tienda(Vector2(790, 0), Vector2(_contenido.size.x - 790, _contenido.size.y), conectado)


func _armar_tienda(pos: Vector2, tam: Vector2, conectado: bool) -> void:
	var bg := Progresion.batalla()
	var t := _etiqueta("Tienda", 28, DORADO)
	t.position = pos
	_contenido.add_child(t)
	var filtros := [[1, "Nv 10"], [2, "Nv 30"], [3, "Nv 50"], [4, "Nv 70"], [0, "Consumibles"]]
	var x := pos.x
	for f in filtros:
		var k: int = f[0]
		var b := _boton(str(f[1]), 20)
		b.position = Vector2(x, pos.y + 44)
		b.size = Vector2(180 if k == 0 else 120, 56)
		b.name = "Tienda_%d" % k
		b.add_theme_stylebox_override("normal", _estilo(1.35 if k == _tienda else 0.8))
		b.add_theme_color_override("font_color", DORADO if k == _tienda else GRIS)
		b.pressed.connect(func() -> void:
			_tienda = k
			_redibujar())
		_contenido.add_child(b)
		x += b.size.x + 10
	var filas := []
	if _tienda == 0:
		for c in bg.get("usables", []):
			filas.append({"id": c["id"], "nombre": c["nombre"], "texto": c.get("texto", ""), "precio": int(c["precio"]),
				"color": Color(str(c.get("color", "#ffffff")))})
		for v in bg.get("vende", []):
			var c := Progresion.cosa(str(v["id"]))
			filas.append({"id": v["id"], "nombre": c.get("nombre", v["id"]), "texto": c.get("texto", ""),
				"precio": int(v["precio"]), "color": Color(str(c.get("color", "#ffffff")))})
	else:
		for o in bg.get("piezas", []):
			if int(o["batalla"]) == _tienda and progreso.raza in o.get("razas", []):
				filas.append({"id": o["id"], "nombre": o["nombre"], "precio": int(o["precio"]), "color": COLOR_RAREZA["epico"],
					"texto": "%s · pide nivel %d · %s · %s" % [NOMBRE_SLOT.get(str(o["slot"]), ""), int(o["nivel"]),
						_texto_bonos(o.get("bonos", {})), o.get("texto_pvp", "")]})
	var y := pos.y + 116
	for f in filas:
		var caja := Panel.new()
		caja.add_theme_stylebox_override("panel", _estilo(0.95))
		caja.position = Vector2(pos.x, y)
		caja.size = Vector2(tam.x, 110)
		caja.mouse_filter = MOUSE_FILTER_IGNORE
		caja.name = "Fila_" + str(f["id"])
		_contenido.add_child(caja)
		var ln := _etiqueta(str(f["nombre"]), 24, f["color"])
		ln.position = Vector2(20, 8)
		caja.add_child(ln)
		var lt := _etiqueta(str(f["texto"]), 18, GRIS)
		lt.position = Vector2(20, 42)
		lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(lt)
		lt.size = Vector2(tam.x - 250, 64)
		var precio := int(f["precio"])
		var bc := _boton("%d  Comprar" % precio, 20)
		bc.position = Vector2(tam.x - 215, 24)
		bc.size = Vector2(195, 62)
		bc.name = "Comprar_" + str(f["id"])
		bc.disabled = not conectado or Red.monedas < precio
		bc.add_theme_color_override("font_color", DORADO)
		var id := str(f["id"])
		bc.pressed.connect(func() -> void:
			Red.bg_comprar(id)
			Son.ef("moneda"))
		caja.add_child(bc)
		y += 118
		if y + 110 > pos.y + tam.y:
			break


# ------------------------------------------------------------------ pestaña FORJA

const ORDEN_SLOTS := ["casco", "armadura", "pantalones", "zapatos", "arma"]
const ORDEN_RAREZAS := ["normal", "superior", "epico", "legendario"]


func _armar_forja() -> void:
	var p := progreso
	var tramos: Array = Progresion.forja().get("tramos", [])
	if tramos.is_empty():
		var l := _etiqueta("No hay datos de forja.", 28, GRIS)
		_contenido.add_child(l)
		return
	if _tramo <= 0:
		_tramo = Progresion.tramo_de_nivel(p.nivel)
	# --- arriba: tramos
	for i in tramos.size():
		var tr: Dictionary = tramos[i]
		var t := int(tr["tramo"])
		var b := _boton("%s %d–%d" % [tr["nombre"], int(tr["desde"]), int(tr["hasta"])], 19)
		b.position = Vector2(i * 194, 0)
		b.size = Vector2(186, 66)
		b.name = "Tramo_%d" % t
		var activo := t == _tramo
		b.add_theme_stylebox_override("normal", _estilo(1.35 if activo else 0.8))
		b.add_theme_color_override("font_color", Color(str(tr["color"])).lerp(Color.WHITE, 0.3) if activo else GRIS)
		b.pressed.connect(func() -> void:
			_tramo = t
			_sel_forja = ""
			_forjado = ""
			_redibujar())
		_contenido.add_child(b)
	# --- izquierda: piezas de la raza en el tramo (filas: slot; columnas: rareza)
	var piezas := {}
	for o in p.piezas_forjables(_tramo):
		piezas["%s/%s" % [o["slot"], o["rareza"]]] = o
	for c in ORDEN_RAREZAS.size():
		var lr := _etiqueta(NOMBRE_RAREZA[ORDEN_RAREZAS[c]], 20, COLOR_RAREZA[ORDEN_RAREZAS[c]])
		lr.position = Vector2(160 + c * 150, 84)
		lr.size = Vector2(140, 28)
		lr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_contenido.add_child(lr)
	for f in ORDEN_SLOTS.size():
		var slot: String = ORDEN_SLOTS[f]
		var ls := _etiqueta(NOMBRE_SLOT[slot], 22, CREMA)
		ls.position = Vector2(0, 118 + f * 110)
		ls.size = Vector2(150, 100)
		ls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_contenido.add_child(ls)
		for c in ORDEN_RAREZAS.size():
			var o: Dictionary = piezas.get("%s/%s" % [slot, ORDEN_RAREZAS[c]], {})
			if o.is_empty():
				continue
			var id := str(o["id"])
			var b := _casilla(id, Vector2(140, 100))
			b.position = Vector2(160 + c * 150, 118 + f * 110)
			b.name = "Forja_%s_%s" % [slot, ORDEN_RAREZAS[c]]
			var se_puede := p.motivo_no_forjar(id) == ""
			if not se_puede:
				b.modulate = Color(0.72, 0.72, 0.76)
			else:
				var ok := _etiqueta("✓", 26, VERDE)
				ok.position = Vector2(108, 64)
				b.add_child(ok)
			if id == _sel_forja:
				var borde := _Borde.new()
				borde.position = Vector2(-5, -5)
				borde.size = Vector2(150, 110)
				borde.mouse_filter = MOUSE_FILTER_IGNORE
				b.add_child(borde)
			b.pressed.connect(func() -> void:
				_sel_forja = id
				_forjado = ""
				_redibujar())
			_contenido.add_child(b)
	# --- derecha: receta
	_ficha_receta(Vector2(790, 84), Vector2(_contenido.size.x - 790, 584))
	# --- abajo: bolsa
	_bolsa(Vector2(0, 684), Vector2(_contenido.size.x, _contenido.size.y - 684))
	if _donde != "":
		_ventana_donde()


func _ficha_receta(pos: Vector2, tam: Vector2) -> void:
	var caja := Panel.new()
	caja.add_theme_stylebox_override("panel", _estilo(1.1))
	caja.position = pos
	caja.size = tam
	caja.mouse_filter = MOUSE_FILTER_IGNORE
	caja.name = "FichaReceta"
	_contenido.add_child(caja)
	var o := Progresion.objeto(_sel_forja)
	if o.is_empty():
		var l := _etiqueta("Toca una pieza para ver qué materiales pide.\n\nLos monstruos de cada tramo sueltan sus\nmateriales; las esencias y los núcleos, sobre\ntodo los minijefes y jefes.", 24, GRIS)
		l.position = Vector2(30, 30)
		caja.add_child(l)
		return
	var rareza := str(o.get("rareza", "normal"))
	var n := _etiqueta(str(o["nombre"]), 32, COLOR_RAREZA[rareza])
	n.position = Vector2(30, 16)
	caja.add_child(n)
	var d := _etiqueta("%s · %s · pide nivel %d" % [NOMBRE_RAREZA[rareza], NOMBRE_SLOT.get(str(o["slot"]), ""), int(o.get("nivel", 1))], 22, GRIS)
	d.position = Vector2(30, 58)
	caja.add_child(d)
	var lb := _etiqueta(_texto_bonos(o.get("bonos", {})), 24, CREMA)
	lb.position = Vector2(30, 92)
	caja.add_child(lb)
	var tit := _etiqueta("Materiales", 24, DORADO)
	tit.position = Vector2(30, 140)
	caja.add_child(tit)
	var receta: Dictionary = o.get("receta", {})
	var y := 178.0
	for m in receta:
		var c := Progresion.cosa(str(m))
		var tiene := progreso.cuantos(str(m))
		var pide := int(receta[m])
		var bm := _boton_material(str(m), str(c.get("nombre", m)), 24, Color(str(c.get("color", "#ffffff"))).lerp(Color.WHITE, 0.35))
		bm.position = Vector2(22, y - 4)
		caja.add_child(bm)
		var lc := _etiqueta("%d / %d" % [tiene, pide], 24, VERDE if tiene >= pide else ROJO)
		lc.position = Vector2(tam.x - 190, y)
		lc.size = Vector2(150, 32)
		lc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		caja.add_child(lc)
		y += 40.0
	var motivo := progreso.motivo_no_forjar(_sel_forja)
	if _forjado == _sel_forja:
		var lf := _etiqueta("¡Forjado! Quedó en tu inventario.", 24, VERDE)
		lf.position = Vector2(30, tam.y - 130)
		caja.add_child(lf)
		if progreso.motivo_no_equipar(_forjado) == "" and _forjado in progreso.inventario:
			var be := _boton("Equipar", 28)
			be.position = Vector2(30, tam.y - 96)
			be.size = Vector2(220, 76)
			be.name = "BotonEquiparForjado"
			be.add_theme_color_override("font_color", DORADO)
			var id := _forjado
			be.pressed.connect(func() -> void:
				progreso.equipar_objeto(id)
				_forjado = ""
				_redibujar())
			caja.add_child(be)
	var bf := _boton("Forjar", 32)
	bf.position = Vector2(tam.x - 270, tam.y - 100)
	bf.size = Vector2(240, 82)
	bf.name = "BotonForjar"
	bf.disabled = motivo != ""
	bf.add_theme_color_override("font_color", DORADO)
	bf.pressed.connect(func() -> void:
		var id := _sel_forja
		if progreso.forjar(id):
			Son.ef("botin_legendario" if str(o.get("rareza")) == "legendario" else "botin_epico" if str(o.get("rareza")) == "epico" else "botin_recoger")
			_forjado = id
			_redibujar())
	caja.add_child(bf)
	if motivo != "" and _forjado != _sel_forja:
		var lm := _etiqueta(motivo, 22, ROJO)
		lm.position = Vector2(30, tam.y - 70)
		caja.add_child(lm)


## Ranuras de cartas de la pieza elegida: llenas (tocar = ver y Sacar, que la rompe) y vacías (tocar = cartas de la
## bolsa que caben, tocar una = ponerla).
func _cartas_ficha(caja: Control, tam: Vector2, pieza: String) -> void:
	var y := 214.0
	var t := _etiqueta("Cartas", 24, DORADO)
	t.position = Vector2(30, y + 12)
	caja.add_child(t)
	var cs := Progresion.cartas_de(pieza)
	var n := Progresion.ranuras(pieza)
	var de := str(_sel_objeto.get("de", ""))
	var clave = _sel_objeto.get("slot", "") if de == "equipo" else _sel_objeto.get("indice", -1)
	for i in n:
		var c := Progresion.carta(str(cs[i])) if i < cs.size() else {}
		var b := _boton(str(c.get("nombre", "+  Ranura libre")), 19)
		b.position = Vector2(140 + i * 250, y)
		b.size = Vector2(236, 56)
		b.name = "Ranura_%d" % i
		b.add_theme_stylebox_override("normal", _estilo(1.3 if i == _ranura else 0.9))
		b.add_theme_color_override("font_color", Color(str(c.get("color", "#a8a4ac"))) if not c.is_empty() else GRIS)
		b.pressed.connect(func() -> void:
			_ranura = -1 if _ranura == i else i
			_carta_elegida = ""
			_redibujar())
		caja.add_child(b)
	if _ranura < 0 or _ranura >= n:
		return
	var y2 := y + 70.0
	if _ranura < cs.size():
		var c := Progresion.carta(str(cs[_ranura]))
		var lt := _etiqueta(str(c.get("texto", "")), 22, CREMA)
		lt.position = Vector2(30, y2 + 12)
		lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(lt)
		lt.size = Vector2(tam.x - 820, 40)
		var bs := _boton("Sacar (se rompe)", 20)
		bs.position = Vector2(tam.x - 780, y2)
		bs.size = Vector2(260, 56)
		bs.name = "SacarCarta"
		bs.add_theme_color_override("font_color", ROJO)
		var k := _ranura
		bs.pressed.connect(func() -> void:
			if progreso.sacar_carta(de, clave, k):
				_sel_objeto["id"] = progreso._pieza_en(de, clave)
				_ranura = -1
				_redibujar())
		caja.add_child(bs)
		return
	# ranura vacía: cartas de la bolsa que caben en esta pieza
	var opciones := []
	for c in Progresion.forja().get("cartas", []):
		if progreso.cuantos(str(c["id"])) > 0 and Progresion.motivo_no_carta(pieza, str(c["id"])) == "":
			opciones.append(c)
	if opciones.is_empty():
		var l := _etiqueta("No tienes cartas que vayan en esta pieza.", 22, GRIS)
		l.position = Vector2(30, y2 + 12)
		caja.add_child(l)
		return
	for i in mini(opciones.size(), 4):   # 4 por ahora (las que más tienes no se ordenan: van por nivel del monstruo)
		var c: Dictionary = opciones[i]
		var b := _boton("%s x%d" % [c["nombre"], progreso.cuantos(str(c["id"]))], 18)
		b.position = Vector2(30 + i * 260, y2)
		b.size = Vector2(250, 56)
		b.name = "PonerCarta_%d" % i
		b.tooltip_text = str(c.get("texto", ""))
		b.add_theme_color_override("font_color", Color(str(c.get("color", "#ffffff"))))
		var cid := str(c["id"])
		if cid == _carta_elegida:
			b.add_theme_stylebox_override("normal", _estilo(1.35))
		b.pressed.connect(func() -> void:
			_carta_elegida = "" if _carta_elegida == cid else cid
			_redibujar())
		caja.add_child(b)
	var ce := Progresion.carta(_carta_elegida)
	if not ce.is_empty():
		var lt := _etiqueta(str(ce.get("texto", "")), 20, CREMA)
		lt.position = Vector2(1080, y + 2)
		lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(lt)
		lt.size = Vector2(tam.x - 1110, 60)
		var bp := _boton("Poner", 22)
		bp.position = Vector2(tam.x - 200, y2)
		bp.size = Vector2(170, 56)
		bp.name = "PonerCarta"
		bp.add_theme_color_override("font_color", DORADO)
		bp.pressed.connect(func() -> void:
			if progreso.poner_carta(de, clave, _carta_elegida):
				_sel_objeto["id"] = progreso._pieza_en(de, clave)
				_ranura = -1
				_carta_elegida = ""
				Son.ef("botin_epico")
				_redibujar())
		caja.add_child(bp)


## Nombre de un material que se puede tocar (subrayado): abre "Dónde conseguirlo".
func _boton_material(id: String, nombre: String, tam: int, color: Color) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = nombre + "  ⓘ"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", tam)
	for estado in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(estado, color if estado == "font_color" else color.lightened(0.3))
	b.size = Vector2(380, 40)
	b.name = "Material_" + id
	b.tooltip_text = "Dónde conseguirlo"
	b.pressed.connect(func() -> void:
		_donde = id
		_donde_pagina = 0
		_redibujar())
	return b


static var _monstruos_cache := []
static var _zonas_cache := {}
static var _puntos_cache := {}


static func _datos_monstruos() -> void:
	if not _monstruos_cache.is_empty():
		return
	var dm = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/monstruos.json"))
	_monstruos_cache = dm.get("monstruos", []) if dm is Dictionary else []
	var di = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mundo/indice.json"))
	if di is Dictionary:
		for z in di.get("zonas", []):
			_zonas_cache[str(z["id"])] = str(z["nombre"])
		for pt in di.get("monstruos", []):
			if not _puntos_cache.has(str(pt["tipo"])):
				_puntos_cache[str(pt["tipo"])] = []
			_puntos_cache[str(pt["tipo"])].append(Vector2(float(pt["x"]), float(pt["z"])))


## Qué monstruos sueltan un material y con qué probabilidad por derrota (las mismas reglas que el botín:
## juego3d/combate/monstruos.gd y forja.json). [{id, nombre, nivel, rango, prob, zonas: [nombres]}], de más a menos.
static func donde_conseguir(id: String) -> Array:
	_datos_monstruos()
	var c := Progresion.cosa(id)
	if c.is_empty() or str(c.get("tipo", "")) != "material":
		return []
	var t := int(c.get("tramo", 0))
	var clase := str(c.get("clase", "comun"))
	var botin: Dictionary = Progresion.forja().get("botin", {})
	var r := []
	for m in _monstruos_cache:
		if Progresion.tramo_de_nivel(int(m.get("nivel", 1))) != t or (m.get("zonas", []) as Array).is_empty():
			continue
		var b: Dictionary = botin.get(str(m.get("rango", "normal")), botin.get("normal", {}))
		var com := float(b.get("comun", 0.0))
		var extra := float(b.get("comun_extra", 0.0))
		var prob := 0.0
		if id.ends_with("_a"):               # el común sale 60% "a"; el extra, 40% "a"
			prob = 1.0 - (1.0 - com * 0.6) * (1.0 - extra * 0.4)
		elif id.ends_with("_b"):
			prob = 1.0 - (1.0 - com * 0.4) * (1.0 - extra * 0.6)
		elif clase == "esencia":
			prob = float(b.get("esencia", 0.0))
		elif clase == "nucleo":
			prob = float(b.get("nucleo", 0.0))
		if prob <= 0.0:
			continue
		var zonas := []
		for z in m.get("zonas", []):
			var nz: String = _zonas_cache.get(str(z), str(z))
			if not nz in zonas:
				zonas.append(nz)
		r.append({"id": str(m["id"]), "nombre": str(m.get("nombre", m["id"])), "nivel": int(m.get("nivel", 1)),
			"rango": str(m.get("rango", "normal")), "prob": prob, "zonas": zonas})
	r.sort_custom(func(a, b): return a["prob"] > b["prob"] if a["prob"] != b["prob"] else a["nivel"] < b["nivel"])
	return r


static func _texto_prob(p: float) -> String:
	if p >= 0.995:
		return "100%"
	if p >= 0.1:
		return "%d%%" % int(round(p * 100))
	if p >= 0.01:
		return "%.1f%%" % (p * 100)
	return "%.2f%%" % (p * 100)


const NOMBRE_RANGO := {"normal": "", "minijefe": " · Minijefe", "jefe": " · Jefe"}
const DONDE_POR_PAGINA := 5


## Ventana "Dónde conseguirlo" sobre la forja.
func _ventana_donde() -> void:
	var c := Progresion.cosa(_donde)
	var lista := donde_conseguir(_donde)
	var fondo := Panel.new()
	fondo.name = "VentanaDonde"
	var est := _estilo(1.5).duplicate()
	if est is StyleBoxFlat:
		(est as StyleBoxFlat).bg_color.a = 1.0          # opaca: que no se lea lo de atrás
	fondo.add_theme_stylebox_override("panel", est)
	fondo.position = Vector2(150, 60)
	fondo.size = Vector2(1260, 720)
	fondo.mouse_filter = MOUSE_FILTER_STOP
	var tapa := ColorRect.new()                  # capa sólida detrás: que no se lea la forja de abajo
	tapa.color = Color(0.11, 0.08, 0.12)
	tapa.position = fondo.position + Vector2(6, 6)
	tapa.size = fondo.size - Vector2(12, 12)
	tapa.mouse_filter = MOUSE_FILTER_STOP
	_contenido.add_child(tapa)
	_contenido.add_child(fondo)
	var t := _etiqueta("Dónde conseguir: %s" % c.get("nombre", _donde), 30, Color(str(c.get("color", "#ffffff"))).lerp(Color.WHITE, 0.35))
	t.position = Vector2(30, 18)
	fondo.add_child(t)
	var st := _etiqueta("Probabilidad de que caiga al derrotar a cada monstruo (los minijefes y jefes sueltan más de uno).", 19, GRIS)
	st.position = Vector2(30, 64)
	fondo.add_child(st)
	var bc := _boton("Cerrar", 24)
	bc.position = Vector2(fondo.size.x - 200, 16)
	bc.size = Vector2(180, 64)
	bc.name = "CerrarDonde"
	bc.pressed.connect(func() -> void:
		_donde = ""
		_redibujar())
	fondo.add_child(bc)
	if lista.is_empty():
		var l := _etiqueta("Ningún monstruo lo suelta por ahora.", 24, GRIS)
		l.position = Vector2(30, 120)
		fondo.add_child(l)
		return
	var paginas := ceili(lista.size() / float(DONDE_POR_PAGINA))
	_donde_pagina = clampi(_donde_pagina, 0, paginas - 1)
	var y := 108.0
	for i in range(_donde_pagina * DONDE_POR_PAGINA, mini(lista.size(), (_donde_pagina + 1) * DONDE_POR_PAGINA)):
		var m: Dictionary = lista[i]
		var fila := Panel.new()
		fila.add_theme_stylebox_override("panel", _estilo(0.9))
		fila.position = Vector2(24, y)
		fila.size = Vector2(fondo.size.x - 48, 104)
		fila.mouse_filter = MOUSE_FILTER_IGNORE
		fondo.add_child(fila)
		var n := _etiqueta("%s  ·  Nv %d%s" % [m["nombre"], m["nivel"], NOMBRE_RANGO.get(m["rango"], "")], 26,
			DORADO if m["rango"] != "normal" else CREMA)
		n.position = Vector2(20, 10)
		fila.add_child(n)
		var z := _etiqueta("Vive en: " + ", ".join(m["zonas"]), 20, GRIS)
		z.position = Vector2(20, 56)
		z.clip_text = true
		fila.add_child(z)
		z.size = Vector2(fila.size.x - 470, 32)
		var lp := _etiqueta(_texto_prob(float(m["prob"])), 34, VERDE if float(m["prob"]) >= 0.3 else CREMA)
		lp.position = Vector2(fila.size.x - 430, 26)
		lp.size = Vector2(170, 50)
		lp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fila.add_child(lp)
		var bm := _boton("Marcar", 22)
		bm.position = Vector2(fila.size.x - 220, 20)
		bm.size = Vector2(196, 64)
		bm.name = "Marcar_" + str(m["id"])
		var mid := str(m["id"])
		bm.disabled = not _puntos_cache.has(mid)
		bm.pressed.connect(func() -> void: _marcar_monstruo(mid, str(m["nombre"])))
		fila.add_child(bm)
		y += 112.0
	if paginas > 1:
		var pag := Control.new()
		fondo.add_child(pag)
		var a := _boton("◀", 24)
		a.position = Vector2(fondo.size.x / 2 - 120, fondo.size.y - 74)
		a.size = Vector2(64, 58)
		a.disabled = _donde_pagina <= 0
		a.pressed.connect(func() -> void:
			_donde_pagina -= 1
			_redibujar())
		fondo.add_child(a)
		var lp := _etiqueta("%d / %d" % [_donde_pagina + 1, paginas], 22, CREMA)
		lp.position = Vector2(fondo.size.x / 2 - 50, fondo.size.y - 62)
		lp.size = Vector2(100, 34)
		lp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fondo.add_child(lp)
		var b := _boton("▶", 24)
		b.position = Vector2(fondo.size.x / 2 + 56, fondo.size.y - 74)
		b.size = Vector2(64, 58)
		b.disabled = _donde_pagina >= paginas - 1
		b.pressed.connect(func() -> void:
			_donde_pagina += 1
			_redibujar())
		fondo.add_child(b)


## Pone el marcador del mapa en el punto de aparición de ese monstruo más cercano al jugador y cierra el panel.
func _marcar_monstruo(id: String, nombre: String) -> void:
	var hud := get_parent()
	while hud != null and not hud.has_method("poner_marcador"):
		hud = hud.get_parent()
	if hud == null:
		return
	var yo := Vector2.ZERO
	var j = hud.get("_jugador_mapa")
	if j != null and is_instance_valid(j):
		yo = Vector2(j.global_position.x, j.global_position.z)
	var mejor := Vector2.ZERO
	var dist := INF
	for p in _puntos_cache.get(id, []):
		var d: float = (p as Vector2).distance_squared_to(yo)
		if d < dist:
			dist = d
			mejor = p
	if dist == INF:
		return
	hud.poner_marcador(Vector2(floorf(mejor.x), floorf(mejor.y)))
	if hud.has_method("avisar_botin"):
		hud.avisar_botin("Marcado en el mapa: %s (%d bloques)" % [nombre, int(sqrt(dist))], Color(1.0, 0.85, 0.35))
	Son.ef("ui_confirmar")
	_donde = ""
	cerrar_panel()


## Bolsa: los 4 materiales del tramo mostrado y los usables que tiene (con Usar).
func _bolsa(pos: Vector2, tam: Vector2) -> void:
	var t := _etiqueta("Bolsa", 24, DORADO)
	t.position = pos + Vector2(0, 46)
	_contenido.add_child(t)
	var cosas := []
	for c in Progresion.forja().get("materiales", []):
		if int(c["tramo"]) == _tramo:
			cosas.append(c)
	for c in Progresion.forja().get("usables", []):
		if progreso.cuantos(str(c["id"])) > 0:
			cosas.append(c)
	var x := pos.x + 100
	for c in cosas:
		if x + 170 > pos.x + tam.x:
			break
		var id := str(c["id"])
		var caja := Panel.new()
		caja.add_theme_stylebox_override("panel", _estilo(0.95))
		caja.position = Vector2(x, pos.y)
		caja.size = Vector2(170, tam.y)
		caja.mouse_filter = MOUSE_FILTER_IGNORE
		caja.name = "Bolsa_" + id
		_contenido.add_child(caja)
		if str(c.get("tipo", "")) == "material":           # tocar el material: dónde conseguirlo
			var toque := Button.new()
			toque.flat = true
			toque.focus_mode = Control.FOCUS_NONE
			toque.position = Vector2.ZERO
			toque.size = Vector2(170, 90)
			toque.name = "Donde_" + id
			toque.tooltip_text = "Dónde conseguirlo"
			toque.pressed.connect(func() -> void:
				_donde = id
				_donde_pagina = 0
				_redibujar())
			caja.add_child(toque)
		var ln := _etiqueta(str(c["nombre"]), 16, Color(str(c.get("color", "#ffffff"))).lerp(Color.WHITE, 0.35))
		ln.position = Vector2(8, 6)
		ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ln.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(ln)
		ln.size = Vector2(154, 48)
		var lc := _etiqueta("x%d" % progreso.cuantos(id), 24, CREMA if progreso.cuantos(id) > 0 else GRIS)
		lc.position = Vector2(8, 54)
		lc.size = Vector2(154, 32)
		lc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(lc)
		if str(c.get("tipo", "")) == "usable":
			var bu := _boton("Usar", 20)
			bu.position = Vector2(30, tam.y - 50)
			bu.size = Vector2(110, 44)
			bu.name = "Usar_" + id
			bu.pressed.connect(func() -> void:
				get_tree().call_group("usar_cosa", "usar_cosa", id)
				if str(c.get("efecto", "")) == "regreso":
					cerrar_panel()
				else:
					_redibujar())
			caja.add_child(bu)
		x += 180


static func _texto_bonos(b: Dictionary) -> String:
	var partes := []
	for s in Progresion.STATS:
		if int(b.get(s, 0)) != 0:
			partes.append("%+d %s" % [int(b[s]), Progresion.NOMBRE_STAT[s]])
	return "   ".join(partes)


func _process(delta: float) -> void:
	if is_instance_valid(_visor_modelo):
		_visor_modelo.rotation.y += delta * 0.5
	if _pestana == 6:                         # el mercado se refresca cada 10 s (menos mientras se escribe el precio)
		_t_mercado += delta
		if _t_mercado >= 10.0 and not (is_instance_valid(_precio_edit) and _precio_edit.has_focus()):
			_t_mercado = 0.0
			Red.mercado_ver()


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
