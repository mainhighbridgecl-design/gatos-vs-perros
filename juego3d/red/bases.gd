extends RefCounted
## Bases de cada bando, su muñeco de entrenamiento y de qué bando es cada zona (juego/datos/mundo/indice.json).
## Gatos -> Bosque de los Bigotes (isla de los gatos), perros -> Prados del Hueso (isla de los perros); las pone
## herramientas/generar_mundo_v2.py en "aparicion" y "munecos" del índice, así no hay que abrir los archivos de las
## zonas (son ~27 MB: en el celular tardaba). Si un índice viejo no los trae, se buscan en las zonas como antes.

const RUTA_INDICE := "res://juego/datos/mundo/indice.json"

static var _bases := {}
static var _munecos := {}           # bando -> celda
static var _zonas: Array = []       # [{rect: Rect2i, bando}]


## Punto de aparición (centro de la celda, sobre el piso) del bando ("gatos" o "perros").
static func base(bando: String) -> Vector3:
	if _bases.is_empty():
		_cargar()
	return _bases.get(bando, _bases.get("gatos", Vector3.ZERO))


## Celda del muñeco de entrenamiento del bando (cada isla tiene el suyo junto a su base).
static func muneco(bando := "gatos") -> Vector2i:
	if _bases.is_empty():
		_cargar()
	return _munecos.get(bando, _munecos.get("gatos", Vector2i(-1, -1)))


## Bando de la zona en ese punto ("gatos", "perros", "neutral"...; "" si no hay zona).
static func bando_en(x: float, z: float) -> String:
	if _bases.is_empty():
		_cargar()
	for zn in _zonas:
		if (zn["rect"] as Rect2i).has_point(Vector2i(floori(x), floori(z))):
			return str(zn["bando"])
	return ""


## ¿Un personaje guardado ahí debe volver a su base? Un perro guardado en la isla de los gatos (la base perruna
## vieja estaba en la Fortaleza de esa isla) aparece en los Prados del Hueso. Lo mismo hace el servidor.
static func fuera_de_casa(bando: String, x: float, z: float) -> bool:
	return bando == "perros" and bando_en(x, z) == "gatos"


static func _cargar() -> void:
	var indice = JSON.parse_string(FileAccess.get_file_as_string(RUTA_INDICE))
	if not indice is Dictionary:
		return
	for z in indice.get("zonas", []):
		var o: Dictionary = z.get("origen", {"x": 0, "z": 0})
		_zonas.append({"rect": Rect2i(int(o["x"]), int(o["z"]), int(z.get("ancho", 0)), int(z.get("largo", 0))),
			"bando": str(z.get("bando", ""))})
	for lado in indice.get("aparicion", {}):          # si el índice trae las apariciones, valen esas
		var a: Dictionary = indice["aparicion"][lado]
		_bases[lado] = Vector3(float(a["x"]) + 0.5, float(a.get("y", 0)), float(a["z"]) + 0.5)
	for lado in indice.get("munecos", {}):
		var m: Dictionary = indice["munecos"][lado]
		_munecos[lado] = Vector2i(int(m["x"]), int(m["z"]))
	if not _bases.is_empty() and not _munecos.is_empty():
		return
	# índice viejo: se buscan en los archivos de las zonas
	var carpeta := RUTA_INDICE.get_base_dir()
	var archivos := []
	for z in indice.get("zonas", []):
		for p in z.get("partes", [{"archivo": z["archivo"]}]):
			archivos.append(str(p["archivo"]))
	for archivo in archivos:
		var d = JSON.parse_string(FileAccess.get_file_as_string(carpeta.path_join(archivo)))
		if not d is Dictionary:
			continue
		for o in d.get("objetos", []):
			if str(o.get("tipo", "")) == "muneco_entrenamiento" and not _munecos.has("gatos"):
				_munecos["gatos"] = Vector2i(int(o["x"]), int(o["z"]))
		for lado in d.get("aparicion", {}):
			if _bases.has(lado):
				continue
			var p: Dictionary = d["aparicion"][lado]
			_bases[lado] = Vector3(float(p["x"]) + 0.5, float(p.get("y", 0)), float(p["z"]) + 0.5)
