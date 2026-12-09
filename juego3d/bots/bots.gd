extends Node
## Bots sin conexión: GATOS gatos y PERROS perros repartidos por el mapa (juego3d/bots/bot.gd).
## Los gatos andan por sus zonas (Pueblo, Bosque) y los perros por las suyas (Montañas, Fortaleza); todos van
## también a las zonas en disputa (Puerto, Pantano), donde se cruzan y pelean. El nivel va con el de la zona donde
## aparecen y el equipo (rareza por pieza) con el nivel. Los arma principal3d.gd solo sin conexión.

const Bot := preload("res://juego3d/bots/bot.gd")
const GATOS := 19
const PERROS := 20
const RAZAS := {
	"gatos": ["gato_maine_coon", "gato_esfinge", "gato_mau_egipcio", "gato_angora", "gato_gato_negro", "gato_siames", "gato_gato_rubio"],
	"perros": ["perro_mastin_tibetano", "perro_golden_retriever", "perro_labrador", "perro_beagle", "perro_rottweiler",
		"perro_pastor_aleman", "perro_husky_siberiano"],
}
const NOMBRES := {
	"gatos": ["Michi", "Pelusa", "Bigotes", "Garfio", "Luna", "Manchas", "Tigrillo", "Copito", "Nala", "Simba", "Misifú",
		"Pantufla", "Oreo", "Canela", "Zarpa", "Morrón", "Salem", "Kira", "Nube", "Pimienta"],
	"perros": ["Firulais", "Bobby", "Toby", "Rocky", "Max", "Canelo", "Lola", "Rex", "Chispa", "Bruno", "Kaiser", "Tango",
		"Pirata", "Sultán", "Lucas", "Mora", "Thor", "Coco", "Duque", "Negro", "Bolt"],
}
const SLOTS := ["casco", "armadura", "pantalones", "zapatos", "arma"]

var mundo: Node = null
var jugador: Node3D = null
var capa: Control = null
var bando_jugador := ""
var _zonas := []                  # [{id, bando, rect: Rect2i, nivel: [min, max]}]


func _ready() -> void:
	var ind = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mundo/indice.json"))
	for z in ind.get("zonas", []):
		var niv := _rango_nivel(str(z.get("nivel", "Nv 1–10")))
		_zonas.append({"id": str(z["id"]), "bando": str(z.get("bando", "")), "nivel": niv,
			"rect": Rect2i(int(z["origen"]["x"]), int(z["origen"]["z"]), int(z["ancho"]), int(z["largo"]))})
	var usados := {}
	for bando in ["gatos", "perros"]:
		var cuantos := GATOS if bando == "gatos" else PERROS
		var propias := _zonas.filter(func(z): return z["bando"] == bando)
		var disputa := _zonas.filter(func(z): return z["bando"] == "disputa")
		var rects: Array = []
		for z in propias + disputa:
			rects.append(z["rect"])
		for i in cuantos:
			# 2 de cada 3 aparecen en su zona, 1 de cada 3 en las zonas en disputa
			var lista: Array = disputa if i % 3 == 2 else propias
			var z: Dictionary = lista[i % lista.size()]
			_crear(bando, i, z, rects, usados)


func _rango_nivel(txt: String) -> Array:
	var nums := []
	var actual := ""
	for ch in txt:
		if ch >= "0" and ch <= "9":
			actual += ch
		elif actual != "":
			nums.append(int(actual))
			actual = ""
	if actual != "":
		nums.append(int(actual))
	return [nums[0], nums[1]] if nums.size() >= 2 else [1, 10]


func _crear(bando: String, i: int, z: Dictionary, rects: Array, usados: Dictionary) -> void:
	var b := Bot.new()
	b.mundo = mundo
	b.jugador = jugador
	b.capa = capa
	b.bots = self
	b.zonas = rects
	b.bando_jugador = bando_jugador
	b.nivel = randi_range(int(z["nivel"][0]), int(z["nivel"][1]))
	b.vida_max = 300 + 28 * b.nivel
	b.danio = 18 + 4 * b.nivel
	b.eq = _equipo(b.nivel)
	var nombres: Array = NOMBRES[bando]
	var nombre: String = nombres[i % nombres.size()]
	while usados.has(nombre):
		nombre += "I"
	usados[nombre] = true
	var raza: String = RAZAS[bando][i % RAZAS[bando].size()]
	var p := punto_de_aparicion([z["rect"]])
	add_child(b)
	b.preparar({"id": "bot_%s_%d" % [bando, i], "nombre": nombre, "bando": bando, "raza": raza,
		"x": p.x, "y": p.y, "z": p.z, "a": randf() * TAU, "eq": b.eq}, bando_jugador)


## Rareza de cada pieza según el nivel (más nivel, mejores piezas; algunas sin poner).
func _equipo(nivel: int) -> Dictionary:
	var eq := {}
	for s in SLOTS:
		if randf() < 0.2 and s != "arma":
			continue
		var r := randf() + nivel / 60.0
		eq[s] = "legendario" if r > 1.15 else "epico" if r > 0.85 else "superior" if r > 0.5 else "normal"
	return eq


## Un punto en tierra firme dentro de alguna de esas zonas.
func punto_de_aparicion(rects: Array) -> Vector3:
	for intento in 40:
		var r: Rect2i = rects[randi() % rects.size()]
		var c := Vector2i(randi_range(r.position.x + 6, r.end.x - 7), randi_range(r.position.y + 6, r.end.y - 7))
		if not mundo.es_agua_o_lava(c):
			return Vector3(c.x + 0.5, float(mundo.superficie(c)), c.y + 0.5)
	var r0: Rect2i = rects[0]
	var c0 := r0.get_center()
	return Vector3(c0.x + 0.5, float(mundo.superficie(c0)), c0.y + 0.5)
