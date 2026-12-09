extends RefCounted
## Razas jugables por bando (DISENO.md: la raza es la clase). La clave es la carpeta de arte3d/personajes.

const BANDOS := {
	"gatos": ["gato_maine_coon", "gato_esfinge", "gato_mau_egipcio", "gato_angora", "gato_gato_negro", "gato_siames", "gato_gato_rubio"],
	"perros": ["perro_mastin_tibetano", "perro_golden_retriever", "perro_labrador", "perro_beagle", "perro_rottweiler", "perro_pastor_aleman", "perro_husky_siberiano"],
}

const DATOS := {
	"gato_maine_coon": ["Maine Coon", "Guerrero"],
	"gato_esfinge": ["Esfinge", "Mago"],
	"gato_mau_egipcio": ["Mau egipcio", "Arquero"],
	"gato_angora": ["Angora", "Clérigo"],
	"gato_gato_negro": ["Gato negro", "Ladrón"],
	"gato_siames": ["Siamés", "Monje"],
	"gato_gato_rubio": ["Gato rubio", "Gato callejero"],
	"perro_mastin_tibetano": ["Mastín tibetano", "Tanque"],
	"perro_golden_retriever": ["Golden retriever", "Chamán sanador"],
	"perro_labrador": ["Labrador", "Lanzador de huesos"],
	"perro_beagle": ["Beagle", "Rastreador"],
	"perro_rottweiler": ["Rottweiler", "Berserker"],
	"perro_pastor_aleman": ["Pastor alemán", "Guardián"],
	"perro_husky_siberiano": ["Husky siberiano", "Explorador"],
}


static func nombre(raza: String) -> String:
	return DATOS.get(raza, [raza, ""])[0]


static func clase(raza: String) -> String:
	return DATOS.get(raza, ["", ""])[1]


static func retrato(raza: String) -> Texture2D:
	return load("res://arte/personajes/%s/%s_frente_izq_quieto.png" % [raza, raza])


## Cuadros de cada personaje, en este orden (índice en la lista de modelos): ataque1 = preparación, ataque2 = golpe.
const CUADROS := ["quieto", "camina1", "camina2", "ataque1", "ataque2"]
const CUADRO_ATAQUE1 := 3
const CUADRO_ATAQUE2 := 4


static var _compartido: ShaderMaterial = null


## Un solo material para todos los otros jugadores y bots (menos cambios de material al dibujar).
static func material_compartido() -> ShaderMaterial:
	if _compartido == null:
		_compartido = ShaderMaterial.new()
		_compartido.shader = load("res://juego3d/materiales/voxel.gdshader")
	return _compartido


## Los modelos de vóxeles (CUADROS) de una raza, como hijos de `padre`.
static func cargar_modelos(raza: String, padre: Node3D) -> Array[Node3D]:
	var material := ShaderMaterial.new()
	material.shader = load("res://juego3d/materiales/voxel.gdshader")
	var lista: Array[Node3D] = []
	for cuadro in CUADROS:
		var n: Node3D = (load("res://arte3d/personajes/%s/%s.glb" % [raza, cuadro]) as PackedScene).instantiate()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = material
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # sombra del personaje
		n.visible = cuadro == "quieto"
		padre.add_child(n)
		lista.append(n)
	return lista


## Igual que cargar_modelos, pero con el cuerpo desnudo (sin ropa ni arma) y las piezas de equipo encima ({slot: rareza}).
## Sin arma equipada no lleva arma: se ve solo lo que el jugador tiene puesto. Piezas: arte3d/equipo/<raza>/ (herramientas/exportar_equipo.py).
## `material`: si se da, todas las mallas usan ese (los otros jugadores y bots comparten material_compartido()).
static func cargar_modelos_equipo(raza: String, padre: Node3D, equipo: Dictionary, material: ShaderMaterial = null) -> Array[Node3D]:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = load("res://juego3d/materiales/voxel.gdshader")
	var material_arma := ShaderMaterial.new()       # el filo brilla, como en el arte conceptual
	material_arma.shader = load("res://juego3d/materiales/voxel.gdshader")
	material_arma.set_shader_parameter("brillo_extra", 0.6)
	var eq := equipo.duplicate()          # sin nada equipado: el animal desnudo y sin arma (así parte el jugador)
	var lista: Array[Node3D] = []
	var sin_arma := not eq.has("arma")
	for cuadro in CUADROS:
		var raiz := Node3D.new()
		var tag: String = cuadro
		if sin_arma and cuadro.begins_with("ataque"):
			tag = "zarpazo" + cuadro.substr(6)       # sin arma: la pose del zarpazo con las garras afuera
		var rutas := ["res://arte3d/personajes/%s/cuerpo_%s.glb" % [raza, tag]]
		for slot in eq:
			if slot == "casco":
				rutas.append("res://arte3d/equipo/%s/casco_%s.glb" % [raza, eq[slot]])
			else:
				rutas.append("res://arte3d/equipo/%s/%s_%s_%s.glb" % [raza, slot, eq[slot], tag])
		for ruta in rutas:
			if not ResourceLoader.exists(ruta):
				continue
			var n: Node3D = (load(ruta) as PackedScene).instantiate()
			var es_arma: bool = "/arma_" in str(ruta)
			if es_arma:
				n.name = "Arma"                  # las habilidades de arma le ponen el efecto (golpe_arma.gd)
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = material_arma if es_arma else material
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # sombra del personaje (solo si el sol tiene sombras)
			raiz.add_child(n)
		raiz.visible = cuadro == "quieto"
		padre.add_child(raiz)
		lista.append(raiz)
	return lista
