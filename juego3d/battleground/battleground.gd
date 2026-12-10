extends Node
## Battleground en el cliente (reglas en el servidor: servidor/modulos/gatos_vs_perros.lua; datos en
## juego/datos/battleground.json, herramientas/battleground.py).
##   - Cuando la cola arma los equipos (Red.bg_listo) guarda dónde estaba en el mundo, sale del mundo y entra a la
##     partida de la arena; el servidor lo pone en la base de su bando (Red.bg_inicio).
##   - Dibuja lo del modo: banderas, altares o cristales (el cristal del otro bando se ataca con el ataque básico),
##     y el marcador arriba al centro (puntos, tiempo, avisos).
##   - Al terminar (Red.bg_fin) muestra el resultado y las monedas ganadas, y a los 8 s vuelve al mundo donde estaba.

const Son := preload("res://juego3d/audio/son.gd")
const COLOR := {"gatos": Color(0.91, 0.59, 0.28), "perros": Color(0.32, 0.55, 0.89), "": Color(0.89, 0.75, 0.36)}
const VOLVER_EN := 8.0

var jugador: Node3D = null
var mundo: Node = null
var hud: Node = null
var aviso_region: Node = null

var modo := ""
var _casa = null                     # Vector3: dónde estaba en el mundo antes de entrar
var _objetos := {}                   # nombre -> Node3D (banderas, altares, cristales)
var _capa: CanvasLayer = null
var _marcador: Label = null
var _avisos: Label = null
var _t_aviso := 0.0


func _ready() -> void:
	Red.bg_listo.connect(_listo)
	Red.bg_inicio.connect(_inicio)
	Red.bg_estado.connect(_estado)
	Red.bg_aviso.connect(_aviso)
	Red.bg_fin.connect(_fin)


static func datos_modo(m: String) -> Dictionary:
	return Progresion.batalla().get("modos", {}).get(m, {})


func _listo(d: Dictionary) -> void:
	if Red.en_batalla:
		return
	_casa = jugador.global_position
	aviso_region.mostrar("¡A la batalla!", str(datos_modo(str(d.get("modo", ""))).get("nombre", "Battleground")))
	Son.ef("botin_epico")
	var e: String = await Red.entrar_batalla(str(d.get("match_id", "")))
	if e != "":
		aviso_region.mostrar("No se pudo entrar", e)
		await Red.volver_al_mundo()


func _inicio(d: Dictionary) -> void:
	modo = str(d.get("modo", ""))
	_ir_a(Vector3(float(d.get("x", 0)), float(d.get("y", 9)), float(d.get("z", 0))))
	jugador.curar_todo()
	hud.poner_vida(2000, 2000)
	_armar_objetos()
	_armar_marcador()
	var m := datos_modo(modo)
	_aviso(str(m.get("texto", "")))


func _ir_a(p: Vector3) -> void:
	var c := Vector2i(floori(p.x), floori(p.z))
	mundo.preparar(c)
	jugador.colocar(mundo.centro_celda(c))


# ------------------------------------------------------------------ objetos del modo

func _armar_objetos() -> void:
	_borrar_objetos()
	var m := datos_modo(modo)
	var mi_bando := str(Red.personaje.get("bando", "gatos"))
	match modo:
		"bandera":
			for b in ["gatos", "perros"]:
				var p: Dictionary = m["banderas"][b]
				_objetos["bandera_" + b] = _bandera(COLOR[b])
				_poner(_objetos["bandera_" + b], float(p["x"]), float(p["z"]))
				_objetos["pedestal_" + b] = _pedestal(COLOR[b])
				_poner(_objetos["pedestal_" + b], float(p["x"]), float(p["z"]))
		"puntos":
			for p in m["puntos"]:
				var a := _altar(str(p["nombre"]))
				_objetos["altar_" + str(p["id"])] = a
				_poner(a, float(p["x"]), float(p["z"]))
		"cristal":
			for b in ["gatos", "perros"]:
				var p: Dictionary = m["cristales"][b]
				var c := Cristal.new()
				c.bando = b
				c.atacable = b != mi_bando
				c.armar(COLOR[b], int(m.get("vida", 8000)))
				get_parent().add_child(c)
				_objetos["cristal_" + b] = c
				_poner(c, float(p["x"]), float(p["z"]))


func _poner(n: Node3D, x: float, z: float, alto := 0.0) -> void:
	if not n.is_inside_tree():
		get_parent().add_child(n)
	n.global_position = Vector3(x, mundo.superficie(Vector2i(floori(x), floori(z))) + alto, z)


func _borrar_objetos() -> void:
	for k in _objetos:
		if is_instance_valid(_objetos[k]):
			_objetos[k].queue_free()
	_objetos.clear()


func _bandera(c: Color) -> Node3D:
	var n := Node3D.new()
	var palo := Kit.cubo(Color(0.45, 0.36, 0.28), 1.0)
	palo.scale = Vector3(0.14, 3.2, 0.14)
	palo.position.y = 1.6
	n.add_child(palo)
	var tela := Kit.cubo(c, 1.0)
	tela.scale = Vector3(1.2, 0.8, 0.08)
	tela.position = Vector3(0.65, 2.75, 0)
	n.add_child(tela)
	var punta := Kit.cubo(Color(1.0, 0.86, 0.4), 0.26)
	punta.position.y = 3.3
	n.add_child(punta)
	return n


func _pedestal(c: Color) -> Node3D:
	var n := Node3D.new()
	var base := Kit.cubo(c.darkened(0.25), 1.0)
	base.scale = Vector3(1.6, 0.2, 1.6)
	base.position.y = 0.1
	n.add_child(base)
	return n


func _altar(nombre: String) -> Node3D:
	var n := Node3D.new()
	var pilar := Kit.cubo(Color(0.55, 0.53, 0.6), 1.0)
	pilar.scale = Vector3(0.8, 2.2, 0.8)
	pilar.position.y = 1.1
	n.add_child(pilar)
	var gema := Kit.cubo(COLOR[""], 1.0)
	gema.name = "Gema"
	gema.scale = Vector3(0.7, 0.7, 0.7)
	gema.rotation = Vector3(0.6, 0.6, 0)
	gema.position.y = 2.8
	gema.material_override = Kit.mat_propio(COLOR[""])
	n.add_child(gema)
	var l := Label3D.new()
	l.name = "Texto"
	l.text = nombre
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.outline_size = 12
	l.position.y = 3.9
	l.no_depth_test = true
	n.add_child(l)
	return n


## Cristal de un bando: el del otro bando entra al grupo de objetivos (el ataque básico avisa al servidor).
class Cristal extends Node3D:
	var bando := ""
	var atacable := false
	var radio := 1.2
	var vida := 1.0
	var ko := false
	var _max := 8000
	var _texto: Label3D = null

	func armar(c: Color, vida_max: int) -> void:
		_max = vida_max
		vida = vida_max
		var piedra := Kit.cubo(c.darkened(0.4), 1.0)
		piedra.scale = Vector3(2.0, 0.5, 2.0)
		piedra.position.y = 0.25
		add_child(piedra)
		var cr := Kit.cubo(c, 1.0)
		cr.material_override = Kit.mat_propio(c.lightened(0.2))
		cr.scale = Vector3(1.1, 3.2, 1.1)
		cr.rotation.y = PI / 4.0
		cr.position.y = 2.1
		add_child(cr)
		_texto = Label3D.new()
		_texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_texto.font_size = 56
		_texto.outline_size = 14
		_texto.no_depth_test = true
		_texto.position.y = 4.3
		add_child(_texto)
		poner_vida(vida_max)
		if atacable:
			add_to_group("objetivo_combate")

	func poner_vida(v: int) -> void:
		vida = maxf(0.0, v)
		ko = vida <= 0.0
		_texto.text = "%d / %d" % [int(vida), _max]

	func recibir_golpe(_danio: int, _de_bot := false) -> void:
		Red.bg_golpe_cristal(bando)


# ------------------------------------------------------------------ estado del servidor

func _estado(d: Dictionary) -> void:
	if modo == "" or str(d.get("modo", "")) != modo:
		return
	var pts: Dictionary = d.get("puntos", {})
	var linea := "%s\nGatos  %d  —  %d  Perros" % [datos_modo(modo).get("nombre", ""), int(pts.get("gatos", 0)), int(pts.get("perros", 0))]
	if modo == "cristal":
		var cr: Dictionary = d.get("cristales", {})
		linea = "%s\nCristal gatos %d  —  %d cristal perros" % [datos_modo(modo).get("nombre", ""), int(cr.get("gatos", 0)), int(cr.get("perros", 0))]
		for b in ["gatos", "perros"]:
			if _objetos.has("cristal_" + b):
				_objetos["cristal_" + b].poner_vida(int(cr.get(b, 0)))
	var prep := int(d.get("prep", 0))
	if prep > 0:
		linea += "\nEmpieza en %d s" % prep
	elif not bool(d.get("fin", false)):
		var q := int(d.get("queda", 0))
		linea += "\n%d:%02d" % [q / 60, q % 60]
	if _marcador:
		_marcador.text = linea
	if modo == "bandera":
		for b in ["gatos", "perros"]:
			var f: Dictionary = d.get("banderas", {}).get(b, {})
			if f.is_empty() or not _objetos.has("bandera_" + b):
				continue
			var alto := 1.6 if str(f.get("estado", "")) == "llevada" else 0.0
			_poner(_objetos["bandera_" + b], float(f["x"]), float(f["z"]), alto)
	if modo == "puntos":
		for a in d.get("altares", []):
			var n: Node3D = _objetos.get("altar_" + str(a["id"]))
			if n == null:
				continue
			var dueno := str(a.get("dueno", ""))
			var c: Color = COLOR.get(dueno, COLOR[""])
			var prog := float(a.get("prog", 0.0))
			if dueno == "" and absf(prog) > 0.01:
				c = COLOR[""].lerp(COLOR["gatos"] if prog > 0 else COLOR["perros"], absf(prog))
			(n.get_node("Gema") as MeshInstance3D).material_override = Kit.mat_propio(c)


func _aviso(texto: String) -> void:
	if _avisos:
		_avisos.text = texto
		_avisos.modulate.a = 1.0
		_t_aviso = 4.0


func _process(delta: float) -> void:
	if _t_aviso > 0.0 and _avisos:
		_t_aviso -= delta
		if _t_aviso < 1.0:
			_avisos.modulate.a = maxf(0.0, _t_aviso)
	for k in _objetos:                       # las gemas de los altares giran
		if k.begins_with("altar_") and is_instance_valid(_objetos[k]):
			_objetos[k].get_node("Gema").rotate_y(delta * 1.2)


func _armar_marcador() -> void:
	if _capa:
		_capa.queue_free()
	_capa = CanvasLayer.new()
	_capa.layer = 2
	add_child(_capa)
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(raiz)
	_marcador = Label.new()
	_marcador.name = "MarcadorBG"
	_marcador.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_marcador.anchor_left = 0.5
	_marcador.anchor_right = 0.5
	_marcador.offset_left = -330
	_marcador.offset_right = 330
	_marcador.offset_top = 160                       # bajo el aviso de zona (que sale arriba al centro)
	_marcador.add_theme_font_size_override("font_size", 30)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.1, 0.07, 0.09, 0.62)
	fondo.border_color = Color(1.0, 0.82, 0.38, 0.8)
	fondo.set_border_width_all(3)
	fondo.set_corner_radius_all(14)
	fondo.content_margin_top = 8
	fondo.content_margin_bottom = 10
	_marcador.add_theme_stylebox_override("normal", fondo)
	_marcador.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05))
	_marcador.add_theme_constant_override("outline_size", 10)
	_marcador.text = str(datos_modo(modo).get("nombre", ""))
	raiz.add_child(_marcador)
	_avisos = Label.new()
	_avisos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avisos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_avisos.anchor_left = 0.5
	_avisos.anchor_right = 0.5
	_avisos.offset_left = -420
	_avisos.offset_right = 420
	_avisos.offset_top = 320
	_avisos.add_theme_font_size_override("font_size", 26)
	_avisos.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_avisos.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05))
	_avisos.add_theme_constant_override("outline_size", 8)
	raiz.add_child(_avisos)


# ------------------------------------------------------------------ fin

func _fin(d: Dictionary) -> void:
	var ganador := str(d.get("ganador", ""))
	var mio := str(Red.personaje.get("bando", "gatos"))
	var titulo := "¡Empate!" if ganador == "" else ("¡Victoria!" if ganador == mio else "Derrota")
	var ganadas := int(d.get("ganadas", {}).get(Red.usuario_id, 0))
	Red.monedas = int(d.get("monedas", {}).get(Red.usuario_id, Red.monedas))
	Red.monedas_bg.emit(Red.monedas)
	aviso_region.mostrar(titulo, "+%d monedas de batalla (tienes %d)" % [ganadas, Red.monedas])
	Son.ef("victoria_jefe" if ganador == mio else "botin_recoger")
	await get_tree().create_timer(VOLVER_EN).timeout
	await volver()


func volver() -> void:
	_borrar_objetos()
	if _capa:
		_capa.queue_free()
		_capa = null
		_marcador = null
		_avisos = null
	modo = ""
	await Red.volver_al_mundo()
	if _casa != null and is_instance_valid(jugador):
		_ir_a(_casa)
	_casa = null
