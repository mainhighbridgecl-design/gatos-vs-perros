extends RefCounted
## Bases de cada bando: las "aparicion" de las zonas del mundo (juego/datos/mundo/, solo lectura),
## y la celda del muñeco de entrenamiento.
## Gatos -> Bosque de los Bigotes, perros -> Fortaleza del Huargo (las pone generar_mundo.py).

const RUTA_INDICE := "res://juego/datos/mundo/indice.json"

static var _bases := {}
static var _muneco := Vector2i(-1, -1)


## Punto de aparición (centro de la celda, sobre el piso) del bando ("gatos" o "perros").
static func base(bando: String) -> Vector3:
	if _bases.is_empty():
		_cargar()
	return _bases.get(bando, _bases.get("gatos", Vector3.ZERO))


## Celda del muñeco de entrenamiento (objeto "muneco_entrenamiento" de alguna zona).
static func muneco() -> Vector2i:
	if _bases.is_empty():
		_cargar()
	return _muneco


static func _cargar() -> void:
	var indice = JSON.parse_string(FileAccess.get_file_as_string(RUTA_INDICE))
	if not indice is Dictionary:
		return
	var carpeta := RUTA_INDICE.get_base_dir()
	for lado in indice.get("aparicion", {}):          # si el índice trae las apariciones, valen esas
		var a: Dictionary = indice["aparicion"][lado]
		_bases[lado] = Vector3(float(a["x"]) + 0.5, float(a.get("y", 0)), float(a["z"]) + 0.5)
	for z in indice.get("zonas", []):
		var d = JSON.parse_string(FileAccess.get_file_as_string(carpeta.path_join(str(z["archivo"]))))
		if not d is Dictionary:
			continue
		for o in d.get("objetos", []):
			if str(o.get("tipo", "")) == "muneco_entrenamiento":
				_muneco = Vector2i(int(o["x"]), int(o["z"]))
		for lado in d.get("aparicion", {}):
			if _bases.has(lado):
				continue
			var p: Dictionary = d["aparicion"][lado]
			_bases[lado] = Vector3(float(p["x"]) + 0.5, float(p.get("y", 0)), float(p["z"]) + 0.5)
