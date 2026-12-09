extends Node
## Bots sin conexión: GATOS gatos y PERROS perros repartidos por el mapa (juego3d/bots/bot.gd).
## Unos andan solos y otros en grupos de 2 a 4 que siguen a un líder (viajan, farmean y pelean juntos).
## Los gatos andan por sus zonas (Pueblo, Bosque) y los perros por las suyas (Montañas, Fortaleza); todos van
## también a las zonas en disputa (Puerto, Pantano), donde se cruzan y pelean. El nivel va con el de la zona donde
## aparecen y el equipo (rareza por pieza) con el nivel. Los arma principal3d.gd solo sin conexión y si están
## activados en Opciones (user://ajustes.cfg, [juego] bots).

const AJUSTES := "user://ajustes.cfg"


static func activados() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(AJUSTES) != OK:
		return true
	return bool(cfg.get_value("juego", "bots", true))


static func guardar_activados(si: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(AJUSTES)
	cfg.set_value("juego", "bots", si)
	cfg.save(AJUSTES)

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
## Tamaños de los grupos, en orden (1 = anda solo): con 19 / 20 bots salen ~9 solos y ~4 grupos por bando.
const TAMANOS_GRUPO := [1, 3, 1, 2, 1, 4, 1, 2, 1, 3, 1]
const HUECOS := [Vector3.ZERO, Vector3(1.6, 0, 1.2), Vector3(-1.6, 0, 1.2), Vector3(0, 0, 2.4)]

var mundo: Node = null
var jugador: Node3D = null
var capa: Control = null
var bando_jugador := ""
var _zonas := []                  # [{id, bando, rect: Rect2i, nivel: [min, max]}]

## Rendimiento: solo los LLENOS_MAX más cercanos (a menos de CERCA bloques) tienen modelo e IA completa.
const CERCA := 45.0
const LLENOS_MAX := 8
const REVISA_CADA := 0.5
## Cuántos bots andan según la calidad (CalidadAuto 0 Alta .. 3 Muy baja).
const POR_CALIDAD := [39, 20, 10, 0]
var _orden: Array = []            # gatos y perros alternados (el líder antes que su grupo)
var _t_revisa := 0.0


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
		# grupos: unos solos y otros en grupos de 2 a 4 (el primero es el líder)
		var i := 0
		var g := 0
		while i < cuantos:
			var tam: int = TAMANOS_GRUPO[g % TAMANOS_GRUPO.size()]
			tam = mini(tam, cuantos - i)
			var lista: Array = disputa if g % 3 == 2 and not disputa.is_empty() else propias
			var z: Dictionary = lista[g % lista.size()]
			var lider_g: Node3D = null
			var nivel_g := randi_range(int(z["nivel"][0]), int(z["nivel"][1]))
			for k in tam:
				var b := _crear(bando, i, z, rects, usados, lider_g, nivel_g, k)
				if k == 0:
					lider_g = b
				i += 1
			g += 1
	# orden de activación: alternando bandos, cada grupo con su líder primero
	var por_bando := {"gatos": [], "perros": []}
	for b in get_children():
		if b is Bot:
			por_bando[b.bando].append(b)
	for k in maxi(por_bando["gatos"].size(), por_bando["perros"].size()):
		for bando in ["gatos", "perros"]:
			if k < por_bando[bando].size():
				_orden.append(por_bando[bando][k])
	add_to_group("calidad_bots")
	var ca := get_tree().root.find_child("CalidadAuto", true, false)
	poner_calidad(int(ca.get("nivel")) if ca != null else 0)


## Cuántos bots andan según la calidad (la llama CalidadAuto al cambiar de nivel).
func poner_calidad(n: int) -> void:
	var cuantos: int = POR_CALIDAD[clampi(n, 0, POR_CALIDAD.size() - 1)]
	for k in _orden.size():
		_orden[k].activar(k < cuantos)
	_t_revisa = 0.0


## Cada medio segundo: los más cercanos al jugador se llenan (modelo, IA), los demás quedan livianos.
func _process(delta: float) -> void:
	_t_revisa -= delta
	if _t_revisa > 0.0 or jugador == null or not is_instance_valid(jugador):
		return
	_t_revisa = REVISA_CADA
	var pj := jugador.global_position
	var lista: Array = []
	for b in _orden:
		if b.process_mode != Node.PROCESS_MODE_DISABLED:
			lista.append([Vector2(b._p.x - pj.x, b._p.z - pj.z).length(), b])
	lista.sort_custom(func(a, c): return a[0] < c[0])
	for k in lista.size():
		var b = lista[k][1]
		var umbral := CERCA + (6.0 if b.lleno else 0.0)      # un margen para que no parpadee en el borde
		b.poner_lleno(k < LLENOS_MAX and lista[k][0] < umbral)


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


func _crear(bando: String, i: int, z: Dictionary, rects: Array, usados: Dictionary, lider: Node3D, nivel_g: int, k: int) -> Node3D:
	var b := Bot.new()
	b.mundo = mundo
	b.jugador = jugador
	b.capa = capa
	b.bots = self
	b.zonas = rects
	b.bando_jugador = bando_jugador
	b.nivel = clampi(nivel_g + randi_range(-2, 2), 1, 50)       # el grupo es de nivel parecido
	b.vida_max = 300 + 28 * b.nivel
	b.danio = 18 + 4 * b.nivel
	b.eq = _equipo(b.nivel)
	b.lider = lider
	b.hueco = HUECOS[k % HUECOS.size()]
	var nombres: Array = NOMBRES[bando]
	var nombre: String = nombres[i % nombres.size()]
	while usados.has(nombre):
		nombre += "I"
	usados[nombre] = true
	var raza: String = RAZAS[bando][randi() % RAZAS[bando].size()]
	var p := punto_cerca((lider as Node3D).get("_p") + b.hueco) if lider != null else punto_de_aparicion([z["rect"]])
	add_child(b)
	b.preparar({"id": "bot_%s_%d" % [bando, i], "nombre": nombre, "bando": bando, "raza": raza,
		"x": p.x, "y": p.y, "z": p.z, "a": randf() * TAU, "eq": b.eq}, bando_jugador)
	return b


## Un punto en tierra firme cerca de `p` (para que el grupo aparezca y se junte en el mismo lugar).
func punto_cerca(p: Vector3) -> Vector3:
	for intento in 12:
		var c := Vector2i(floori(p.x) + randi_range(-2, 2), floori(p.z) + randi_range(-2, 2))
		if not agua(c):
			return Vector3(c.x + 0.5, suelo(c, p.y), c.y + 0.5)
	return p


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
		if not agua(c):
			return Vector3(c.x + 0.5, suelo(c, _y_def()), c.y + 0.5)
	var r0: Rect2i = rects[0]
	var c0 := r0.get_center()
	return Vector3(c0.x + 0.5, suelo(c0, _y_def()), c0.y + 0.5)


# ------------------------------------------------------------------ consultas al mundo sin cargar zonas
# El mundo descarga las zonas lejos del jugador; si un bot lejano preguntara por el suelo de una de ellas, el mundo
# la volvería a cargar entera (un JSON de ~1 MB, ~300 ms) y la descargaría de nuevo: eso era lo que bajaba los FPS.
# Lejos y sin zona cargada, el bot no ve el agua ni el suelo (nadie lo ve a él); al acercarse se acomoda.

## ¿Está cargada la zona de esa celda? (fuera de las zonas no hay nada que cargar)
func cargada(c: Vector2i) -> bool:
	for z in mundo.zonas:
		if (z["rect"] as Rect2i).has_point(c):
			return mundo._zonas_cargadas.has(z["id"])
	return true


func agua(c: Vector2i) -> bool:
	return cargada(c) and mundo.es_agua_o_lava(c)


func suelo(c: Vector2i, si_no: float) -> float:
	return float(mundo.superficie(c)) if cargada(c) else si_no


func _y_def() -> float:
	return jugador.global_position.y if jugador != null and is_instance_valid(jugador) else 1.0
