extends Node3D

const Son := preload("res://juego3d/audio/son.gd")
## Mundo por zonas (regla de arquitectura del mundo, TAREAS.md).
## Lee juego/datos/mundo/indice.json (zonas con origen global y tamaño) y carga cada zona
## (<zona>.json) solo cuando un trozo cercano al jugador la necesita; arma y descarga trozos
## de TROZO×TROZO bloques alrededor del jugador, cruzando zonas sin pantallas de carga.
## Agregar una zona = agregar su archivo y una línea en el índice; este código no cambia.
## Las zonas grandes (continente central) vienen en PEDAZOS ("partes" en el índice, un archivo cada uno): se cargan y
## descargan por pedazo; para el nombre, el nivel y la música la zona sigue siendo una sola.
##
## Cada zona trae "cubos" (lista plana: x, y, z, lado, r, g, b, clase; clase 0 sólido, 1 agua, 2 lava, 3 decoración sin colisión)
## y "losas" (x, y, z, ancho, alto, r, g, b, clase): el tope de 1 o 2 bloques de una columna, para desniveles de 1 bloque.
## El último número también puede traer el color de la cara de arriba: clase + 4 * (r << 16 | g << 8 | b) (0 = mismo color).
## y "luces" (x, y, z, r, g, b, alcance), en bloques y coordenadas globales.

signal region_cambiada(nombre: String, nivel: String, bando: String)

const TROZO := 24                    # bloques por lado de cada trozo (múltiplo de 3)
const RADIO := 2                     # trozos cargados alrededor del jugador (5×5)
const RADIO_DESCARGA := 3
## Zonas que se leen por adelantado en otro hilo (a esta distancia en trozos, más allá de RADIO_DESCARGA): leer una
## zona grande del continente central tarda medio segundo en PC y más en el celular; hecho en el hilo principal
## congelaba el juego al cruzar de zona. El hilo solo arma tablas propias; el principal las junta con merge().
const PRECARGA := 4
const TROZOS_POR_CUADRO := 1
const ALTO_MURO := 10.0              # muro invisible sobre el agua y la lava
const ENERGIA_LUZ := 10.0
const ALCANCE_LUZ := 3.0             # multiplica el "alcance" de cada luz

@export_file("*.json") var ruta_indice := "res://juego/datos/mundo/indice.json"

var zonas: Array = []                # [{id, archivo, nombre, nivel, bando, rect: Rect2i}]
var _partes: Array = []              # lo que se carga: [{id, archivo, rect}] (una por zona, o sus pedazos)
var inicio := Vector2i.ZERO
var pos_muneco := Vector2i.ZERO
var objetivo: Node3D = null
var region_actual := -2

var _carpeta := ""
var _zonas_cargadas := {}            # id -> {"cubos": [...], "claves": [...]}
var _cubos_por_trozo := {}           # Vector2i -> {id de zona: Array de cubos (8 enteros c/u)}
var _luces_por_trozo := {}           # Vector2i -> {id de zona: Array de luces}
var _losas_por_trozo := {}           # Vector2i -> {id de zona: Array de losas (9 números c/u)}
var _losa_en := {}                   # Vector2i(x, z) del origen -> [y, alto, clase]: el tope de 1 o 2 bloques de una columna
var _ocupado := {}                   # Vector4i(x, y, z, lado) -> clase
var _columnas := {}                  # Vector3i(x, z, lado) -> Array de y (orígenes de cubos)
var _lados := {}                     # tamaños de cubo usados
var _bloqueadas := {}                # Vector2i -> true (celdas ocupadas por objetos, como el muñeco)
var _trozos := {}                    # Vector2i -> Node3D
var _pendientes: Array[Vector2i] = []
var _material: ShaderMaterial = null
var _tareas := {}                     # id de zona -> id de tarea del WorkerThreadPool (leyendo en otro hilo)
var _listas := {}                     # id de zona -> tablas ya armadas por el hilo (falta juntarlas)
var _mutex := Mutex.new()
var _material_agua: ShaderMaterial = null


func _ready() -> void:
	_carpeta = ruta_indice.get_base_dir()
	var d: Dictionary = JSON.parse_string(FileAccess.open(ruta_indice, FileAccess.READ).get_as_text())
	for z in d["zonas"]:
		var zz: Dictionary = z.duplicate()
		zz["rect"] = Rect2i(int(z["origen"]["x"]), int(z["origen"]["z"]), int(z["ancho"]), int(z["largo"]))
		zonas.append(zz)
		var partes: Array = z.get("partes", [])
		if partes.is_empty():
			_partes.append({"id": str(z["id"]), "archivo": str(z["archivo"]), "rect": zz["rect"]})
		for i in partes.size():
			var p: Dictionary = partes[i]
			_partes.append({"id": "%s#%d" % [z["id"], i], "archivo": str(p["archivo"]),
				"rect": Rect2i(int(p["origen"]["x"]), int(p["origen"]["z"]), int(p["ancho"]), int(p["largo"]))})
	inicio = Vector2i(int(d["inicio"]["x"]), int(d["inicio"]["z"]))
	_material = ShaderMaterial.new()
	_material.shader = load("res://juego3d/materiales/cubo_mundo.gdshader")
	for cara in ["arriba", "x", "z"]:
		_material.set_shader_parameter("patron_" + cara, load("res://arte3d/objetos/patron_%s.png" % cara))
	_material_agua = ShaderMaterial.new()
	_material_agua.shader = load("res://juego3d/materiales/agua_pantano.gdshader")


## Arma de inmediato los trozos alrededor de una celda (al aparecer) y deja el resto en cola.
func preparar(c: Vector2i) -> void:
	var t := _trozo_de(c)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			_armar_trozo(t + Vector2i(dx, dz))
	_actualizar_cola(t)


func _process(_delta: float) -> void:
	if objetivo == null:
		return
	var c := celda_de(objetivo.global_position)
	_precargar(_trozo_de(c))
	_actualizar_cola(_trozo_de(c))
	var n := 0
	while n < TROZOS_POR_CUADRO and not _pendientes.is_empty():
		_armar_trozo(_pendientes.pop_front())
		n += 1
	_revisar_region(c)


# ------------------------------------------------------------------ consultas

func celda_de(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


func zona_en(c: Vector2i) -> int:
	for i in zonas.size():
		if (zonas[i]["rect"] as Rect2i).has_point(c):
			return i
	return -1


## Altura del piso de una columna de bloques: arriba del primer tramo de cubos que empieza en y = 0.
func superficie(c: Vector2i) -> float:
	_asegurar_zonas(Rect2i(c, Vector2i.ONE))
	for lado in _lados:
		var o := Vector2i(floori(float(c.x) / lado) * lado, floori(float(c.y) / lado) * lado)
		var ys: Array = _columnas.get(Vector3i(o.x, o.y, lado), [])
		if ys.is_empty() or int(ys[0]) != 0:
			continue
		var t := 0
		for y in ys:
			if int(y) == t:
				t += lado
			elif int(y) > t:
				break
		var l = _losa_en.get(o)
		if l != null and int(l[0]) == t:
			t += int(l[1])
		return float(t)
	var l0 = _losa_en.get(Vector2i(floori(float(c.x) / 3) * 3, floori(float(c.y) / 3) * 3))
	if l0 != null and int(l0[0]) == 0:
		return float(l0[1])
	return 0.0


## Clase del bloque de arriba de una columna: 0 sólido, 1 agua, 2 lava, 3 decoración, -1 si no hay.
func clase_en(c: Vector2i) -> int:
	_asegurar_zonas(Rect2i(c, Vector2i.ONE))
	for lado in _lados:
		var o := Vector2i(floori(float(c.x) / lado) * lado, floori(float(c.y) / lado) * lado)
		var l = _losa_en.get(o)
		if l != null:
			return int(l[2])
		var ys: Array = _columnas.get(Vector3i(o.x, o.y, lado), [])
		if ys.is_empty():
			continue
		var k := Vector4i(o.x, int(ys[ys.size() - 1]), o.y, lado)
		if _ocupado.has(k):
			return int(_ocupado[k])
	return -1


## Punto 3D en el centro de la cara de arriba de una columna de bloques.
func centro_celda(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, superficie(c), c.y + 0.5)


func trozos_cargados() -> int:
	return _trozos.size()


# ------------------------------------------------------------------ zonas

func _asegurar_zonas(r: Rect2i) -> void:
	for z in _partes:
		if (z["rect"] as Rect2i).intersects(r) and not _zonas_cargadas.has(z["id"]):
			_cargar_zona(z)


## Empieza a leer en otro hilo las zonas que están a PRECARGA trozos más allá de las cargadas, y junta las que
## ya terminaron (en el hilo principal: merge() de tablas, rápido).
func _precargar(centro: Vector2i) -> void:
	var cerca := Rect2i((centro - Vector2i.ONE * (RADIO_DESCARGA + PRECARGA)) * TROZO,
			Vector2i.ONE * (2 * (RADIO_DESCARGA + PRECARGA) + 1) * TROZO)
	for z in _partes:
		var id: String = z["id"]
		if (z["rect"] as Rect2i).intersects(cerca) and not _zonas_cargadas.has(id) and not _tareas.has(id):
			_tareas[id] = WorkerThreadPool.add_task(_leer_en_hilo.bind(z), false, "zona " + id)
	for id in _tareas.keys():
		if WorkerThreadPool.is_task_completed(_tareas[id]):
			WorkerThreadPool.wait_for_task_completion(_tareas[id])
			_tareas.erase(id)
			_mutex.lock()
			var tablas = _listas.get(id)
			_listas.erase(id)
			_mutex.unlock()
			if tablas != null and not _zonas_cargadas.has(id):
				_juntar_zona(_zona_por_id(id), tablas)


## ¿Está cargado el pedazo de zona de esa celda? (fuera de las zonas no hay nada que cargar)
func celda_cargada(c: Vector2i) -> bool:
	for z in _partes:
		if (z["rect"] as Rect2i).has_point(c):
			return _zonas_cargadas.has(z["id"])
	return true


func _zona_por_id(id: String) -> Dictionary:
	for z in _partes:
		if z["id"] == id:
			return z
	return {}


func _leer_en_hilo(z: Dictionary) -> void:
	var tablas := _leer_zona(z)
	_mutex.lock()
	_listas[z["id"]] = tablas
	_mutex.unlock()


func _cargar_zona(z: Dictionary) -> void:
	var id: String = z["id"]
	if _tareas.has(id):                # ya la está leyendo otro hilo: se espera ese
		WorkerThreadPool.wait_for_task_completion(_tareas[id])
		_tareas.erase(id)
		_mutex.lock()
		var tablas = _listas.get(id)
		_listas.erase(id)
		_mutex.unlock()
		if tablas != null:
			_juntar_zona(z, tablas)
			return
	_juntar_zona(z, _leer_zona(z))


## Lee el archivo de una zona y arma sus tablas propias (sin tocar las del mundo: se puede correr en otro hilo).
func _leer_zona(z: Dictionary) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.open(_carpeta.path_join(str(z["archivo"])), FileAccess.READ).get_as_text())
	var cubos: Array = d["cubos"]
	var ocupado := {}
	var columnas := {}
	var lados := {}
	var cubos_t := {}
	var losa_en := {}
	var losas_t := {}
	var luces_t := {}
	var bloqueadas := {}
	var muneco = null
	for i in range(0, cubos.size(), 8):
		if (int(cubos[i + 7]) & 3) == 3:
			# adorno (flor, piedrita, fruto): puede tener medidas con decimales, no tapa caras ni cuenta como suelo
			_lista(cubos_t, _trozo_de(Vector2i(floori(float(cubos[i])), floori(float(cubos[i + 2]))))).append(cubos.slice(i, i + 8))
			continue
		var x := int(cubos[i]); var y := int(cubos[i + 1]); var zc := int(cubos[i + 2]); var s := int(cubos[i + 3])
		ocupado[Vector4i(x, y, zc, s)] = int(cubos[i + 7]) & 3
		lados[s] = true
		var kc := Vector3i(x, zc, s)
		if not columnas.has(kc):
			columnas[kc] = []
		columnas[kc].append(y)
		_lista(cubos_t, _trozo_de(Vector2i(x, zc))).append(cubos.slice(i, i + 8))
	for kc in columnas:
		columnas[kc].sort()
	# losas: x, y, z, ancho, alto, r, g, b, clase (+ color de arriba): la parte de arriba de la columna, de 1 o 2 bloques
	var losas: Array = d.get("losas", [])
	for i in range(0, losas.size(), 9):
		var o := Vector2i(int(losas[i]), int(losas[i + 2]))
		losa_en[o] = [int(losas[i + 1]), int(losas[i + 4]), int(losas[i + 8]) & 3]
		_lista(losas_t, _trozo_de(o)).append(losas.slice(i, i + 9))
	for l in d.get("luces", []):
		_lista(luces_t, _trozo_de(Vector2i(floori(float(l[0])), floori(float(l[2]))))).append(l)
	for o in d.get("objetos", []):
		bloqueadas[Vector2i(int(o["x"]), int(o["z"]))] = true
		if str(o["tipo"]) == "muneco_entrenamiento":
			muneco = Vector2i(int(o["x"]), int(o["z"]))
	return {"ocupado": ocupado, "columnas": columnas, "lados": lados, "cubos": cubos_t, "losa_en": losa_en,
		"losas": losas_t, "luces": luces_t, "bloqueadas": bloqueadas, "muneco": muneco,
		"claves": ocupado.keys(), "celdas_losa": losa_en.keys()}


static func _lista(mapa: Dictionary, t: Vector2i) -> Array:
	if not mapa.has(t):
		mapa[t] = []
	return mapa[t]


## Junta las tablas de una zona con las del mundo (hilo principal).
func _juntar_zona(z: Dictionary, tb: Dictionary) -> void:
	var id: String = z["id"]
	var ocupado: Dictionary = tb["ocupado"]
	var columnas: Dictionary = tb["columnas"]
	_ocupado.merge(ocupado, true)
	var antes := _columnas.size()
	_columnas.merge(columnas, false)
	if _columnas.size() != antes + columnas.size():
		# alguna columna ya era de otra zona (no pasa con zonas sin solaparse): se suman sus cubos
		for kc in columnas:
			if _columnas[kc] != columnas[kc]:
				for y in columnas[kc]:
					if not (_columnas[kc] as Array).has(y):
						_columnas[kc].append(y)
				_columnas[kc].sort()
	_lados.merge(tb["lados"])
	_losa_en.merge(tb["losa_en"], true)
	_bloqueadas.merge(tb["bloqueadas"])
	if tb["muneco"] != null:
		pos_muneco = tb["muneco"]
	for par in [[_cubos_por_trozo, tb["cubos"]], [_losas_por_trozo, tb["losas"]], [_luces_por_trozo, tb["luces"]]]:
		var mapa: Dictionary = par[0]
		var propias: Dictionary = par[1]
		for t in propias:
			if not mapa.has(t):
				mapa[t] = {}
			mapa[t][id] = propias[t]
	_zonas_cargadas[id] = {"claves": tb["claves"], "rect": z["rect"], "losas": tb["celdas_losa"]}


func _en(mapa: Dictionary, t: Vector2i, id) -> Array:
	if not mapa.has(t):
		mapa[t] = {}
	if not mapa[t].has(id):
		mapa[t][id] = []
	return mapa[t][id]


func _juntar(mapa: Dictionary, t: Vector2i) -> Array:
	var r := []
	for lista in mapa.get(t, {}).values():
		r.append_array(lista)
	return r


func _descargar_zonas_lejanas(centro: Vector2i) -> void:
	# más allá de lo que se precarga (si no, se descargaría lo que se acaba de leer por adelantado)
	var lejos := RADIO_DESCARGA + PRECARGA + 2
	var cerca := Rect2i((centro - Vector2i.ONE * lejos) * TROZO, Vector2i.ONE * (2 * lejos + 1) * TROZO)
	for id in _zonas_cargadas.keys():
		var info: Dictionary = _zonas_cargadas[id]
		var r: Rect2i = info["rect"]
		if r.intersects(cerca):
			continue
		for k in info["claves"]:
			_ocupado.erase(k)
			_columnas.erase(Vector3i(k.x, k.z, k.w))
		for o in info.get("losas", []):
			_losa_en.erase(o)
		for tx in range(floori(float(r.position.x) / TROZO), floori(float(r.end.x - 1) / TROZO) + 1):
			for tz in range(floori(float(r.position.y) / TROZO), floori(float(r.end.y - 1) / TROZO) + 1):
				for mapa in [_cubos_por_trozo, _luces_por_trozo, _losas_por_trozo]:
					if mapa.has(Vector2i(tx, tz)):
						mapa[Vector2i(tx, tz)].erase(id)
		_zonas_cargadas.erase(id)


# ------------------------------------------------------------------ trozos

func _trozo_de(c: Vector2i) -> Vector2i:
	return Vector2i(floori(float(c.x) / TROZO), floori(float(c.y) / TROZO))


func _rect_trozo(t: Vector2i) -> Rect2i:
	return Rect2i(t * TROZO, Vector2i(TROZO, TROZO))


func _trozo_valido(t: Vector2i) -> bool:
	var r := _rect_trozo(t)
	for z in zonas:
		if (z["rect"] as Rect2i).intersects(r):
			return true
	return false


func _actualizar_cola(centro: Vector2i) -> void:
	for t in _trozos.keys():
		if maxi(absi(t.x - centro.x), absi(t.y - centro.y)) > RADIO_DESCARGA:
			_trozos[t].queue_free()
			_trozos.erase(t)
	_descargar_zonas_lejanas(centro)
	_pendientes.clear()
	for dx in range(-RADIO, RADIO + 1):
		for dz in range(-RADIO, RADIO + 1):
			var t := centro + Vector2i(dx, dz)
			if not _trozos.has(t) and _trozo_valido(t):
				_pendientes.append(t)
	_pendientes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - centro).length_squared() < (b - centro).length_squared())


func _armar_trozo(t: Vector2i) -> void:
	if _trozos.has(t) or not _trozo_valido(t):
		return
	_asegurar_zonas(_rect_trozo(t).grow(3))      # también las vecinas, para tapar caras ocultas en la costura
	var nodo := Node3D.new()
	nodo.name = "Trozo_%d_%d" % [t.x, t.y]
	add_child(nodo)
	_trozos[t] = nodo
	_armar_cubos(nodo, _juntar(_cubos_por_trozo, t))
	_armar_losas(nodo, _juntar(_losas_por_trozo, t))
	var r := _rect_trozo(t)
	for c in _bloqueadas:
		if r.has_point(c):
			var cuerpo := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(1, 3, 1)
			cs.shape = b
			cs.position = Vector3(c.x + 0.5, superficie(c) + 1.5, c.y + 0.5)
			cuerpo.add_child(cs)
			nodo.add_child(cuerpo)
	for l in _juntar(_luces_por_trozo, t):
		var luz := OmniLight3D.new()
		luz.position = Vector3(float(l[0]), float(l[1]), float(l[2]))
		luz.light_color = Color8(int(l[3]), int(l[4]), int(l[5]))
		luz.light_energy = ENERGIA_LUZ
		luz.omni_range = float(l[6]) * ALCANCE_LUZ
		luz.omni_attenuation = 0.6
		luz.shadow_enabled = false
		nodo.add_child(luz)


const _DIRS := [Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


func _armar_cubos(padre: Node3D, lista: Array) -> void:
	if lista.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_agua := SurfaceTool.new()            # el agua va en su propia malla, con su shader animado
	st_agua.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hay_solido := false
	var hay_agua := false
	var choque := PackedVector3Array()
	var muros := StaticBody3D.new()
	muros.name = "Muros"
	for c in lista:
		var cl := int(c[7]) & 3
		var x := int(c[0]); var y := int(c[1]); var z := int(c[2]); var s := int(c[3])
		var pos := Vector3(x, y, z)
		var lado := float(s)
		if cl == 3:
			pos = Vector3(float(c[0]), float(c[1]), float(c[2]))
			lado = float(c[3])
		var col := Color8(int(c[4]), int(c[5]), int(c[6]))
		var arriba := int(c[7]) >> 2          # color propio de la cara de arriba (pasto sobre tierra), 0 = el mismo
		var col_arriba := col if arriba == 0 else Color8((arriba >> 16) & 255, (arriba >> 8) & 255, arriba & 255)
		var destino: SurfaceTool = st_agua if cl == 1 else st
		for d in _DIRS:
			if d.y == -1 and y == 0:
				continue
			if cl != 3 and _ocupado.has(Vector4i(x + d.x * s, y + d.y * s, z + d.z * s, s)):
				continue
			if d.y == 1 and cl != 3 and _losa_en.has(Vector2i(x, z)) and int(_losa_en[Vector2i(x, z)][0]) == y + s:
				continue                    # la tapa una losa
			var q := _cara(pos, lado, d)
			var n := Vector3(d)
			var uv := [Vector2(0, 0), Vector2(lado, 0), Vector2(lado, lado), Vector2(0, lado)]
			if (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0:
				q = [q[0], q[3], q[2], q[1]]
				uv = [uv[0], uv[3], uv[2], uv[1]]
			for i in [0, 1, 2, 0, 2, 3]:
				destino.set_normal(n)
				destino.set_color(col_arriba if d.y == 1 else col)
				destino.set_uv(uv[i])
				destino.set_uv2(Vector2(cl, 0))
				destino.add_vertex(q[i])
			if cl == 1:
				hay_agua = true
			else:
				hay_solido = true
			if cl != 3:                     # clase 3 = decoración (flores, piedritas, frutos): sin colisión
				choque.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
			if d.y == 1 and (cl == 1 or cl == 2):
				# agua y lava no se pisan: muro invisible sobre su cara de arriba
				var cs := CollisionShape3D.new()
				var b := BoxShape3D.new()
				b.size = Vector3(s, ALTO_MURO, s)
				cs.shape = b
				cs.position = Vector3(x + s * 0.5, y + s + ALTO_MURO * 0.5, z + s * 0.5)
				muros.add_child(cs)
	if hay_solido:
		_agregar_malla(padre, st, _material, "Cubos")
	if hay_agua:
		_agregar_malla(padre, st_agua, _material_agua, "Agua")
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Colision"
	var forma := ConcavePolygonShape3D.new()
	forma.backface_collision = true
	forma.set_faces(choque)
	var cs2 := CollisionShape3D.new()
	cs2.shape = forma
	cuerpo.add_child(cs2)
	padre.add_child(cuerpo)
	padre.add_child(muros)


## Losas (topes de 1 o 2 bloques de las columnas): caja ancho x alto x ancho, mismo material y colisión que los cubos.
func _armar_losas(padre: Node3D, lista: Array) -> void:
	if lista.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_agua := SurfaceTool.new()            # el agua va en su propia malla, con su shader animado
	st_agua.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hay_solido := false
	var hay_agua := false
	var choque := PackedVector3Array()
	var muros := StaticBody3D.new()
	for c in lista:
		var x := int(c[0]); var y := int(c[1]); var z := int(c[2]); var a := int(c[3]); var h := int(c[4])
		var cl := int(c[8]) & 3
		var col := Color8(int(c[5]), int(c[6]), int(c[7]))
		var arriba := int(c[8]) >> 2
		var col_arriba := col if arriba == 0 else Color8((arriba >> 16) & 255, (arriba >> 8) & 255, arriba & 255)
		var destino: SurfaceTool = st_agua if cl == 1 else st
		var x0 := float(x); var x1 := float(x + a); var y0 := float(y); var y1 := float(y + h); var z0 := float(z); var z1 := float(z + a)
		for d in _DIRS:
			if d.y == -1:
				continue
			if d.y == 0:
				# lado tapado por la columna vecina (cubo de 3 a la misma altura o losa igual o más alta)
				var v := Vector2i(x + d.x * a, z + d.z * a)
				if _ocupado.has(Vector4i(v.x, y, v.y, a)):
					continue
				var lv = _losa_en.get(v)
				if lv != null and int(lv[0]) == y and int(lv[1]) >= h:
					continue
			var q: Array
			var uv: Array
			if d.y == 1:
				q = [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]
				uv = [Vector2(0, 0), Vector2(a, 0), Vector2(a, a), Vector2(0, a)]
			elif d.x == 1:
				q = [Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0)]
				uv = [Vector2(0, 0), Vector2(a, 0), Vector2(a, h), Vector2(0, h)]
			elif d.x == -1:
				q = [Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x0, y0, z1)]
				uv = [Vector2(0, 0), Vector2(a, 0), Vector2(a, h), Vector2(0, h)]
			elif d.z == 1:
				q = [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1)]
				uv = [Vector2(0, 0), Vector2(a, 0), Vector2(a, h), Vector2(0, h)]
			else:
				q = [Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0)]
				uv = [Vector2(0, 0), Vector2(a, 0), Vector2(a, h), Vector2(0, h)]
			var n := Vector3(d)
			if (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0:
				q = [q[0], q[3], q[2], q[1]]
				uv = [uv[0], uv[3], uv[2], uv[1]]
			for i in [0, 1, 2, 0, 2, 3]:
				destino.set_normal(n)
				destino.set_color(col_arriba if d.y == 1 else col)
				destino.set_uv(uv[i])
				destino.set_uv2(Vector2(cl, 0))
				destino.add_vertex(q[i])
			if cl == 1:
				hay_agua = true
			else:
				hay_solido = true
			choque.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
			if d.y == 1 and (cl == 1 or cl == 2):
				var cs := CollisionShape3D.new()
				var b := BoxShape3D.new()
				b.size = Vector3(a, ALTO_MURO, a)
				cs.shape = b
				cs.position = Vector3(x + a * 0.5, y + h + ALTO_MURO * 0.5, z + a * 0.5)
				muros.add_child(cs)
	if hay_solido:
		_agregar_malla(padre, st, _material, "Losas")
	if hay_agua:
		_agregar_malla(padre, st_agua, _material_agua, "LosasAgua")
	var cuerpo := StaticBody3D.new()
	var forma := ConcavePolygonShape3D.new()
	forma.backface_collision = true
	forma.set_faces(choque)
	var cs2 := CollisionShape3D.new()
	cs2.shape = forma
	cuerpo.add_child(cs2)
	padre.add_child(cuerpo)
	padre.add_child(muros)


## Confirma la malla de un SurfaceTool con su material y la agrega al trozo.
## El ciclo de día y noche le pasa al agua dónde está el sol (de noche la luna está enfrente).
func actualizar_sol_del_agua(hacia_sol: Vector3) -> void:
	if _material_agua != null:
		_material_agua.set_shader_parameter("dir_sol", hacia_sol)


func _agregar_malla(padre: Node3D, st: SurfaceTool, material: Material, nombre: String) -> void:
	st.set_material(material)
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)


## Cuatro esquinas de la cara de un cubo (origen o, lado s) en la dirección d.
func _cara(o: Vector3, s: float, d: Vector3i) -> Array:
	var x0 := o.x; var y0 := o.y; var z0 := o.z
	var x1 := x0 + s; var y1 := y0 + s; var z1 := z0 + s
	if d.y == 1:
		return [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]
	if d.y == -1:
		return [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1)]
	if d.x == 1:
		return [Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0)]
	if d.x == -1:
		return [Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x0, y0, z1)]
	if d.z == 1:
		return [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1)]
	return [Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0)]


# ------------------------------------------------------------------ regiones

func _revisar_region(c: Vector2i) -> void:
	var r := zona_en(c)
	if r == region_actual:
		return
	region_actual = r
	if r >= 0:
		var g: Dictionary = zonas[r]
		region_cambiada.emit(str(g["nombre"]), str(g.get("nivel", "")), str(g.get("bando", "")))
		Son.zona(str(g["id"]))


## ¿La columna termina en agua o lava? (los monstruos no la pisan)
func es_agua_o_lava(c: Vector2i) -> bool:
	var h := superficie(c)
	var l = _losa_en.get(Vector2i(floori(float(c.x) / 3) * 3, floori(float(c.y) / 3) * 3))
	if l != null and int(l[0]) + int(l[1]) == int(h):
		return int(l[2]) == 1 or int(l[2]) == 2
	for lado in _lados:
		var o := Vector2i(floori(float(c.x) / lado) * lado, floori(float(c.y) / lado) * lado)
		var cl = _ocupado.get(Vector4i(o.x, int(h) - int(lado), o.y, int(lado)), -1)
		if cl == 1 or cl == 2:
			return true
	return false
