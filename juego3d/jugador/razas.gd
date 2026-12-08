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


## Los 3 modelos de vóxeles (quieto, camina1, camina2) de una raza, como hijos de `padre`.
static func cargar_modelos(raza: String, padre: Node3D) -> Array[Node3D]:
	var material := ShaderMaterial.new()
	material.shader = load("res://juego3d/materiales/voxel.gdshader")
	var lista: Array[Node3D] = []
	for cuadro in ["quieto", "camina1", "camina2"]:
		var n: Node3D = (load("res://arte3d/personajes/%s/%s.glb" % [raza, cuadro]) as PackedScene).instantiate()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = material
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = cuadro == "quieto"
		padre.add_child(n)
		lista.append(n)
	return lista
