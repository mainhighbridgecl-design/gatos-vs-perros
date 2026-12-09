class_name AtaqueBasico
extends RefCounted
## Ataque básico según el arma de la raza (herramientas/personajes_v2.py: RAZAS[...]["arma"]).
## Cuerpo a cuerpo: mandoble, maza, hachas, garrote, dagas, puños y piolet (1,6 bloques); lanza 2,6.
## A distancia, con un proyectil de vóxeles que vuela y hace el daño al llegar:
##   arco (Mau) y ballesta (Beagle) 9 bloques: flecha / virote.
##   bastón 8: Esfinge bolita de fuego del color de su orbe; Angora rayito de luz.
##   tótem 7 (Golden): espíritu verde.   hueso 7 (Labrador): hueso que gira, va y vuelve.
## Sin arma equipada todos atacan con ZARPAZO: cuerpo a cuerpo (1,6 bloques), tres rasguños blancos.
## Los de dos armas (Gato negro, Siamés, Rottweiler) hacen ZARPAZO_DOBLE: una mano y luego la otra.
## Se pide con la "raza" especial "zarpazo" (jugador3d.raza_ataque(), jugador_remoto._raza_ataque()).
## El proyectil lleva el color de la rareza del arma (filo / gema): superior azul, épico violeta brillante,
## legendario dorado con chispitas. El servidor valida el mismo alcance (servidor/modulos/gatos_vs_perros.lua).

const ARMA := {
	"gato_maine_coon": "mandoble", "gato_esfinge": "baston", "gato_mau_egipcio": "arco", "gato_angora": "baston",
	"gato_gato_negro": "dagas", "gato_siames": "punos", "gato_gato_rubio": "garrote",
	"perro_mastin_tibetano": "maza_escudo", "perro_golden_retriever": "totem", "perro_labrador": "hueso",
	"perro_beagle": "ballesta", "perro_rottweiler": "hachas", "perro_pastor_aleman": "lanza_escudo",
	"perro_husky_siberiano": "piolet",
	"zarpazo": "zarpazo", "zarpazo_doble": "zarpazo_doble",
}
const ZARPAZO := "zarpazo"
const ZARPAZO_DOBLE := "zarpazo_doble"     # los de dos armas rasguñan con una mano y luego con la otra
const ALCANCE_CUERPO := 1.6
const ALCANCE := {"arco": 9.0, "ballesta": 9.0, "baston": 8.0, "totem": 7.0, "hueso": 7.0, "lanza_escudo": 2.6}
const A_DISTANCIA := ["arco", "ballesta", "baston", "totem", "hueso"]
## Dos armas (Gato negro, Siamés, Rottweiler): dos golpes por ataque, derecho (ataque1) e izquierdo (ataque2),
## cada uno con DANIO_DOS_ARMAS del daño normal y su propio crítico.
const DOS_ARMAS := ["dagas", "punos", "hachas", "zarpazo_doble"]
const DANIO_DOS_ARMAS := 0.6
const RAPIDEZ := {"arco": 12.0, "ballesta": 14.0, "baston": 11.0, "totem": 9.0, "hueso": 10.0}   # bloques/s: que se alcancen a ver

# color del filo / gema por rareza (herramientas/equipo.py: PALETA_ARMA y G_EPI, G_EPI2, G_LEG, ORO)
const RAREZA := {
	"superior": [Color8(130, 200, 255), Color8(214, 226, 240)],
	"epico": [Color8(214, 130, 255), Color8(255, 196, 255)],
	"legendario": [Color8(255, 236, 150), Color8(246, 198, 72)],
}
# color propio de cada proyectil con el arma normal
const NORMAL := {
	"arco": [Color8(190, 192, 198), Color8(150, 150, 158)], "ballesta": [Color8(190, 192, 198), Color8(150, 150, 158)],
	"gato_esfinge": [Color8(255, 120, 40), Color8(255, 200, 80)], "gato_angora": [Color8(255, 236, 120), Color8(255, 255, 220)],
	"totem": [Color8(120, 240, 140), Color8(200, 255, 210)], "hueso": [Color8(240, 236, 220), Color8(255, 255, 250)],
}
const MADERA := Color8(130, 86, 48)


## Sonido del golpe que entra según el arma (juego/audio/efectos).
const IMPACTO := {
	"mandoble": "impacto_corte", "dagas": "impacto_corte", "hachas": "impacto_corte", "lanza_escudo": "impacto_corte",
	"piolet": "impacto_corte", "garrote": "impacto_contundente", "maza_escudo": "impacto_contundente",
	"punos": "impacto_contundente", "hueso": "impacto_contundente", "arco": "impacto_flecha",
	"ballesta": "impacto_flecha", "baston": "impacto_magia", "totem": "impacto_magia",
	"zarpazo": "impacto_corte", "zarpazo_doble": "impacto_corte",
}


## Tres rasguños blancos delante de `pos`, cruzados en diagonal (el ataque sin arma).
static func efecto_zarpazo(padre: Node, pos: Vector3, frente: Vector3) -> void:
	var f := Vector3(frente.x, 0.0, frente.z).normalized()
	if f == Vector3.ZERO:
		f = Vector3.FORWARD
	var lado := f.cross(Vector3.UP).normalized()
	for i in 3:
		var o := lado * (float(i) - 1.0) * 0.18 - f * 0.05
		var a := pos + o + lado * 0.28 + Vector3(0, 0.32, 0)
		var b := pos + o - lado * 0.28 - Vector3(0, 0.32, 0)
		Kit.rayo(padre, a, b, [Color.WHITE, Color(1, 0.92, 0.85), Color(1, 0.75, 0.7)], 0.0, 0.22, 0.07, 8.0)


static func sonido_impacto(raza: String) -> String:
	return str(IMPACTO.get(arma(raza), "impacto"))


static func arma(raza: String) -> String:
	return ARMA.get(raza, "mandoble")


static func alcance(raza: String) -> float:
	return float(ALCANCE.get(arma(raza), ALCANCE_CUERPO))


static func dos_armas(raza: String) -> bool:
	return arma(raza) in DOS_ARMAS


static func a_distancia(raza: String) -> bool:
	return arma(raza) in A_DISTANCIA


## Colores del proyectil: [principal, secundario].
static func colores(raza: String, rareza: String) -> Array:
	if RAREZA.has(rareza):
		return RAREZA[rareza]
	var a := arma(raza)
	return NORMAL.get(raza, NORMAL.get(a, [Color.WHITE, Color.WHITE]))


## Lanza el proyectil del arma de `raza` de `desde` a `hasta`; al_llegar se llama cuando llega (ahí entra el daño).
## Devuelve lo que tarda en llegar.
static func disparar(padre: Node, raza: String, rareza: String, desde: Vector3, hasta: Vector3,
		al_llegar: Callable = Callable()) -> float:
	var a := arma(raza)
	var c := colores(raza, rareza)
	var leg := rareza == "legendario"
	var brillo: Array = [c[0], c[1]] + ([Color8(255, 255, 255)] if leg else [])
	var rapidez := float(RAPIDEZ.get(a, 16.0))
	var impacto := func() -> void:
		Kit.estallido(padre, hasta, brillo, 18 if leg else 10, 3.5, 0.45)
		if al_llegar.is_valid():
			al_llegar.call()
	match a:
		"arco", "ballesta":
			var largo := 9 if a == "arco" else 6
			var cajas := [[0, 0, 0, 1, 1, largo, MADERA], [0, 0, largo, 1, 1, 2, c[0]]]
			cajas.append([-1, 0, largo, 3, 1, 1, c[1]])                  # punta ancha
			if a == "arco":
				cajas.append([-1, 0, 0, 1, 1, 2, Color8(220, 80, 60)])   # plumas
				cajas.append([1, 0, 0, 1, 1, 2, Color8(240, 240, 230)])
			else:
				cajas.append([-1, 0, 0, 3, 1, 1, Color8(90, 90, 96)])
			var m := Kit.vox(cajas, 0.13, false)              # flecha de ~1,4 bloques: se ve bien desde la cámara
			m.position = Vector3(0, 0, -largo * 0.065)
			var n := Node3D.new()
			n.add_child(m)
			var estela: Array = brillo if rareza in ["epico", "legendario"] else [Color8(250, 250, 245), Color8(200, 200, 205)]
			return Kit.proyectil(padre, n, desde, hasta, rapidez, estela,
					impacto, 0.6 if a == "arco" else 0.15, Vector3.ZERO, 0.1)
		"baston":
			if raza == "gato_angora":
				# rayito de luz casi instantáneo
				Kit.rayo(padre, desde, hasta, [c[0], c[1], Color.WHITE], 0.12, 0.3, 0.12)
				Kit.destello(padre, hasta, c[0], 0.9, 0.2)
				var t := desde.distance_to(hasta) / 40.0
				Kit.animado(padre, hasta, t).al_final = func(_n) -> void: impacto.call()
				return t
			var bola := Kit.vox([[-1, -1, -1, 3, 3, 3, c[0]], [0, 0, 1, 1, 1, 1, c[1]]], 0.08, true)
			return Kit.proyectil(padre, bola, desde, hasta, rapidez, [c[0], c[1], Color8(255, 200, 80)] + brillo, impacto,
					0.0, Vector3(4, 6, 0), 0.1)
		"totem":
			var esp := Kit.vox([[-1, -1, -1, 3, 3, 3, c[0]], [-1, 0, 2, 1, 1, 1, c[1]], [1, 0, 2, 1, 1, 1, c[1]]], 0.08, true)
			return Kit.proyectil(padre, esp, desde, hasta, rapidez, [c[0], c[1]] + brillo, impacto, 0.4, Vector3(0, 3, 0), 0.1)
		"hueso":
			var forma_hueso := [[-3, 0, 0, 7, 1, 1, c[0]], [-4, -1, 0, 1, 3, 1, c[0]], [4, -1, 0, 1, 3, 1, c[0]]]
			var vuelve := func() -> void:
				impacto.call()
				Kit.proyectil(padre, Kit.vox(forma_hueso, 0.08, true), hasta, desde, rapidez, [], Callable(), 0.6, Vector3(0, 16, 0))
			var ida := Kit.proyectil(padre, Kit.vox(forma_hueso, 0.08, true), desde, hasta, rapidez,
					brillo if rareza != "normal" else [], vuelve, 0.5, Vector3(0, 16, 0))
			return ida
	if al_llegar.is_valid():
		al_llegar.call()
	return 0.0


## La "raza" del ataque básico: la propia con arma; sin arma, zarpazo (doble si su clase usa dos armas).
static func raza_sin_arma(raza: String) -> String:
	return ZARPAZO_DOBLE if dos_armas(raza) else ZARPAZO


static func es_zarpazo(r: String) -> bool:
	return r == ZARPAZO or r == ZARPAZO_DOBLE
