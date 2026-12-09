extends RefCounted
## Atajos estáticos para el autoload "Sonido" (sonido.gd), sin depender de su nombre global:
##     const Son := preload("res://juego3d/audio/son.gd")
##     Son.ef("monstruo_muere", global_position)
## Si el autoload no está (pruebas, escenas sueltas) no hace nada.


static func _s() -> Node:
	var arbol := Engine.get_main_loop() as SceneTree
	return arbol.root.get_node_or_null("Sonido") if arbol else null


## Efecto: pos Vector3 = en el mundo (3D); null = de interfaz (2D).
static func ef(nombre: String, pos: Variant = null, vol_db := 0.0, tono := 1.0) -> void:
	var s := _s()
	if s:
		s.efecto(nombre, pos, vol_db, tono)


static func musica(nombre: String) -> void:
	var s := _s()
	if s:
		s.musica(nombre)


static func zona(id: String) -> void:
	var s := _s()
	if s:
		s.musica_zona(id)


static func jefe_caza(n: Node) -> void:
	var s := _s()
	if s:
		s.jefe_caza(n)


static func jefe_suelta(n: Node) -> void:
	var s := _s()
	if s:
		s.jefe_suelta(n)


## Sonido del arma al blandirla (tipo de arma de la raza: mandoble, dagas, arco...).
const BLANDIR := {
	"mandoble": "blandir_espada", "dagas": "blandir_dagas", "punos": "blandir_punos",
	"garrote": "blandir_garrote", "maza_escudo": "blandir_maza", "hachas": "blandir_hacha",
	"lanza_escudo": "blandir_lanza", "piolet": "blandir_piolet", "baculo": "lanzar_magia",
	"arco": "disparo_arco", "ballesta": "disparo_ballesta", "baston": "lanzar_magia", "totem": "lanzar_totem",
}


static func arma(tipo: String, pos: Variant = null) -> void:
	ef(str(BLANDIR.get(tipo, "blandir_punos")), pos)


## Sonido de una habilidad según su icono (fuego, hielo, agua, ...): hab_<icono>.
static func habilidad(icono: String, pos: Variant = null) -> void:
	ef("hab_" + icono, pos)
