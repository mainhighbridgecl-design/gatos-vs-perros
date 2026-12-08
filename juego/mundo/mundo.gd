class_name Mundo
extends Node2D
## Mundo isométrico de bloques (Parte A).
## Lee el mapa desde JSON y dibuja bloques y objetos con el arte de res://arte.
## Coordenadas: celda (x, z) en el suelo; "alto" en bloques. El centro de la
## cara superior de la celda (x, z) a la altura h está en celda_a_pantalla(x, z, h).

const HW := 110.5   # medio ancho del rombo superior (px del arte)
const HH := 63.8    # media altura del rombo superior
const L := 127.6    # alto de un bloque
const ANCLA_BLOQUE := Vector2(115.5, 69.8)   # centro de la cara superior dentro de bloque_*.png
const MARGEN_ARTE := 4.0                       # borde transparente inferior de los objetos

const TIPOS_ESCALERA := ["camino", "madera_puente"]

@export_file("*.json") var archivo_mapa := "res://juego/datos/pantano_pulga.json"

var ancho := 0
var largo := 0
var nombre_mapa := ""
var inicio := Vector2i.ZERO
var pos_muneco := Vector2i.ZERO
var objetos: Array = []          # copia de los objetos del JSON

var _alturas: Array = []         # _alturas[x][z] -> int
var _tipos: Array = []           # _tipos[x][z] -> String
var _bloqueadas := {}            # Vector2i -> true
var _texturas := {}


func _ready() -> void:
	_cargar()
	_dibujar()


# ---------------------------------------------------------------- API pública

func celda_a_pantalla(x: float, z: float, alto: float) -> Vector2:
	return Vector2((x - z) * HW, (x + z) * HH - alto * L)


## Inversa de celda_a_pantalla sobre el plano de altura "alto".
func pantalla_a_celda(p: Vector2, alto: float) -> Vector2:
	var a := p.x / HW
	var b := (p.y + alto * L) / HH
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


func dentro(cx: int, cz: int) -> bool:
	return cx >= 0 and cz >= 0 and cx < ancho and cz < largo


func altura(cx: int, cz: int) -> int:
	if not dentro(cx, cz):
		return 0
	return int(_alturas[cx][cz])


func tipo(cx: int, cz: int) -> String:
	if not dentro(cx, cz):
		return ""
	return _tipos[cx][cz]


## Altura continua para personajes que están entre dos celdas (suaviza escalones).
func altura_suave(x: float, z: float) -> float:
	var c := Vector2i(roundi(x), roundi(z))
	var h := float(altura(c.x, c.y))
	var fx := x - c.x
	var fz := z - c.y
	var extra := 0.0
	if absf(fx) > 0.0:
		var n := Vector2i(c.x + (1 if fx > 0.0 else -1), c.y)
		if _es_escalon(c, n):
			extra += (altura(n.x, n.y) - h) * absf(fx)
	if absf(fz) > 0.0:
		var n2 := Vector2i(c.x, c.y + (1 if fz > 0.0 else -1))
		if _es_escalon(c, n2):
			extra += (altura(n2.x, n2.y) - h) * absf(fz)
	return h + extra


func es_pisable(c: Vector2i) -> bool:
	return dentro(c.x, c.y) and tipo(c.x, c.y) != "agua" and not _bloqueadas.has(c)


## true si se puede pasar de la celda "desde" a la celda vecina "hacia".
func puede_pasar(desde: Vector2i, hacia: Vector2i) -> bool:
	if not es_pisable(hacia):
		return false
	var d := altura(hacia.x, hacia.y) - altura(desde.x, desde.y)
	if d == 0:
		return true
	return _es_escalon(desde, hacia)


## z_index para cualquier sprite parado en (x, z) sobre la altura "alto".
func orden_z(x: float, z: float, alto: float) -> int:
	return (floori(x) + floori(z)) * 16 + roundi(alto) * 2 + 1


# ---------------------------------------------------------------- internos

func _es_escalon(a: Vector2i, b: Vector2i) -> bool:
	if absi(altura(b.x, b.y) - altura(a.x, a.y)) != 1:
		return false
	return tipo(a.x, a.y) in TIPOS_ESCALERA or tipo(b.x, b.y) in TIPOS_ESCALERA


func _cargar() -> void:
	var f := FileAccess.open(archivo_mapa, FileAccess.READ)
	if f == null:
		push_error("Mundo: no se pudo abrir " + archivo_mapa)
		return
	var datos = JSON.parse_string(f.get_as_text())
	if typeof(datos) != TYPE_DICTIONARY:
		push_error("Mundo: JSON inválido en " + archivo_mapa)
		return
	nombre_mapa = str(datos.get("nombre", ""))
	ancho = int(datos["ancho"])
	largo = int(datos["largo"])
	_alturas = datos["alturas"]
	_tipos = datos["tipos"]
	inicio = Vector2i(int(datos["inicio"]["x"]), int(datos["inicio"]["z"]))
	objetos = datos["objetos"]
	for o in objetos:
		var c := Vector2i(int(o["x"]), int(o["z"]))
		match str(o["tipo"]):
			"muneco_entrenamiento":
				pos_muneco = c
				_bloqueadas[c] = true
			"torre_captura":
				for dx in range(-1, 2):
					for dz in range(-1, 2):
						_bloqueadas[c + Vector2i(dx, dz)] = true
			_:
				_bloqueadas[c] = true   # árboles: solo el tronco; rocas, cofre, faroles, arbustos


func _textura(carpeta: String, nombre: String) -> Texture2D:
	var ruta := "res://arte/%s/%s.png" % [carpeta, nombre]
	if not _texturas.has(ruta):
		_texturas[ruta] = load(ruta)
	return _texturas[ruta]


func _dibujar() -> void:
	for x in ancho:
		for z in largo:
			var h := altura(x, z)
			var t := tipo(x, z)
			# solo bloques visibles: el superior y los que asoman por delante (+x / +z)
			var h_frente := mini(altura(x + 1, z), altura(x, z + 1))
			# el bloque de arriba siempre se dibuja; los de abajo solo si asoman por delante
			for y in range(clampi(h_frente + 1, 1, h), h + 1):
				var nombre := _bloque_para(t, y, h)
				if nombre == "":
					continue
				var s := Sprite2D.new()
				s.texture = _textura("terreno", "bloque_" + nombre)
				s.centered = false
				s.position = celda_a_pantalla(x, z, y) - ANCLA_BLOQUE
				s.z_index = (x + z) * 16 + y * 2
				add_child(s)
	for o in objetos:
		var tipo_o := str(o["tipo"])
		if tipo_o == "muneco_entrenamiento":
			continue   # lo dibuja la Parte B (combate)
		var x := int(o["x"])
		var z := int(o["z"])
		var n := int(o["huella"])
		var h := altura(x, z)
		var tex := _textura("objetos", tipo_o)
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		var base := celda_a_pantalla(x, z, h) + Vector2(0, n * HH)   # vértice delantero de la huella
		s.position = base - Vector2(tex.get_width() * 0.5, tex.get_height() - MARGEN_ARTE)
		s.z_index = (x + z + n - 1) * 16 + h * 2 + 1
		add_child(s)


func _bloque_para(t: String, y: int, h: int) -> String:
	if y == h:
		return t
	if t == "madera_puente":
		return "agua" if y == 1 else ""
	if t == "nieve" or t == "piedra":
		return "piedra"
	return "tierra"
