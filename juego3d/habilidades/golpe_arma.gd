extends RefCounted
## Habilidades que se hacen CON EL ARMA (lo usa Lanzador.ejecutar, para el jugador local y para los remotos):
##   "golpe":  ataques de arma (formas objetivo, cono, carga, línea corta, círculo chico y los que llevan al
##             personaje junto al objetivo). El personaje anima el golpe (ataque1 preparación -> ataque2 golpe; con
##             dos armas alterna derecha / izquierda) y el daño entra en el cuadro del golpe.
##   "lanzar": habilidades a distancia de las razas con bastón, báculo, arco, ballesta o tótem (y proyectiles de
##             cualquiera): anima el lanzamiento y el proyectil sale de la punta del arma.
## El efecto va EN EL ARMA: mientras se prepara, el arma se envuelve en el color de la habilidad (capa brillante
## sobre la pieza del arma, chispas pegadas a la punta y una luz chica); al bajar deja una estela gruesa siguiendo el
## arco del arma (del cuadro de preparación al del golpe, alrededor del hombro) y en el impacto estalla en el objetivo.
## Los golpes fuertes sacuden un poco la cámara del jugador local.

const Ataque := preload("res://juego3d/combate/ataque_basico.gd")
const Razas := preload("res://juego3d/jugador/razas.gd")

const PREPARA := 0.2        # s de preparación antes del golpe (el daño se corre esto)
const DURA_GOLPE := 0.3     # s que se ve el cuadro del golpe
const FORMAS_GOLPE := ["objetivo", "cono", "carga"]
const FORMAS_MAGIA := ["proyectil", "linea", "area", "objetivo", "cadena", "cono", "circulo"]

# color de cada habilidad de arma (el resto sale del estado que aplica)
const COLORES := {
	"gato_rubio__garrotazo": Color(1.0, 0.82, 0.25), "gato_rubio__golpe_de_pandilla": Color(0.95, 0.62, 0.3),
	"gato_rubio__remolino_callejero": Color(0.8, 0.6, 0.35), "gato_rubio__arena_a_los_ojos": Color(0.93, 0.85, 0.6),
	"maine_coon__corte_del_rey": Color(1.0, 0.85, 0.35), "maine_coon__tajo_giratorio": Color(0.85, 0.9, 1.0),
	"maine_coon__embestida": Color(1.0, 0.55, 0.3), "maine_coon__salto_aplastante": Color(0.75, 0.55, 0.3),
	"gato_negro__doble_punalada": Color(0.65, 0.35, 0.9), "gato_negro__golpe_de_suerte": Color(0.4, 0.95, 0.45),
	"gato_negro__paso_sombrio": Color(0.5, 0.3, 0.8),
	"siames__rafaga_de_punos": Color(1.0, 0.6, 0.2), "siames__palma_interior": Color(0.45, 0.7, 1.0),
	"siames__patada_voladora": Color(1.0, 0.6, 0.2), "siames__torbellino": Color(0.95, 0.95, 1.0),
	"mastin_tibetano__golpe_de_escudo": Color(1.0, 1.0, 0.9), "mastin_tibetano__mazazo": Color(0.75, 0.72, 0.7),
	"rottweiler__doble_hachazo": Color(0.85, 0.15, 0.15), "rottweiler__ejecutar": Color(1.0, 0.2, 0.15),
	"rottweiler__torbellino_de_hachas": Color(1.0, 0.55, 0.2), "rottweiler__salto_furioso": Color(0.9, 0.3, 0.2),
	"pastor_aleman__barrido": Color(0.4, 0.6, 1.0), "pastor_aleman__persecucion": Color(0.5, 0.7, 1.0),
	"husky_siberiano__piolet": Color(0.6, 0.9, 1.0),
	"labrador__orbe_sombrio": Color(0.6, 0.3, 0.9), "labrador__garras_del_abismo": Color(0.5, 0.25, 0.75),
	"labrador__eclipse": Color(0.45, 0.2, 0.7), "labrador__maldicion_de_pulgas": Color(0.45, 0.95, 0.4),
	"labrador__mirada_de_piedra": Color(0.75, 0.75, 0.78), "labrador__maldicion_ancestral": Color(0.6, 0.3, 0.9),
	"labrador__hueso_fantasma": Color(0.6, 0.9, 1.0), "labrador__manada_espectral": Color(0.5, 1.0, 0.6),
}
const COLOR_ESTADO := {
	"aturdido": Color(1.0, 0.85, 0.25), "quemado": Color(1.0, 0.5, 0.15), "congelado": Color(0.55, 0.9, 1.0),
	"frenado": Color(0.55, 0.85, 1.0), "veneno": Color(0.45, 0.95, 0.35), "derribado": Color(0.8, 0.6, 0.35),
	"cegado": Color(1.0, 1.0, 0.8), "debilitado": Color(0.7, 0.4, 0.9), "marcado": Color(1.0, 0.35, 0.35),
	"petrificado": Color(0.75, 0.75, 0.78), "maldito": Color(0.6, 0.3, 0.9), "aterrorizado": Color(0.6, 0.9, 1.0),
}
const POLVO := [Color(0.72, 0.58, 0.4), Color(0.6, 0.48, 0.32), Color(0.85, 0.74, 0.55)]
## Pegan pero no con el arma (aliento, aullido, silbato) o son instantáneas (Sello de piedra: sin carga, el
## counter del Gato negro que aparece a la espalda).
const SIN_ARMA := ["husky_siberiano__aliento_helado", "mastin_tibetano__aullido_helado", "pastor_aleman__silbato",
	"labrador__sello_de_piedra"]


## "golpe", "lanzar" o "" (no es de arma).
static func clase(mec: Dictionary, raza: String, id := "") -> String:
	if id in SIN_ARMA:
		return ""
	var forma := str(mec.get("forma", ""))
	var pega: bool = mec.has("pct") or mec.has("estado") or mec.has("ejecuta")
	if not pega or raza == "":
		return ""
	var mov := str(mec.get("mov", {}).get("tipo", ""))
	if forma == "proyectil" or (Ataque.a_distancia(raza) and forma in FORMAS_MAGIA):
		return "lanzar"
	if forma in FORMAS_GOLPE or mov in ["al_objetivo", "detras"]:
		return "golpe"
	if forma == "linea" and float(mec.get("alcance", 9)) <= 4.0:
		return "golpe"
	if forma == "circulo" and float(mec.get("radio", 9)) <= 3.5:
		return "golpe"
	return ""


static func color(id: String, mec: Dictionary) -> Color:
	if COLORES.has(id):
		return COLORES[id]
	var e = mec.get("estado")
	if e is Dictionary and COLOR_ESTADO.has(str(e.get("tipo", ""))):
		return COLOR_ESTADO[str(e["tipo"])]
	return Color(1.0, 0.9, 0.6)


## Cuadro que se ve en el segundo `t` de la animación de una habilidad (o -1 si ya terminó): `veces` golpes cada
## `cada` s, el golpe de cada uno a los `en` s de empezar. Con dos armas alterna ataque1 (derecha) y ataque2 (izquierda).
static func cuadro(t: float, en: float, veces: int, cada: float, dos_armas: bool) -> int:
	if t < 0.0:
		return -1
	var k := mini(veces - 1, int(t / maxf(cada, 0.01)))
	var local := t - k * cada
	if local > en + DURA_GOLPE:
		return -1
	if dos_armas:
		if local < en * 0.5:
			return 0
		return Razas.CUADRO_ATAQUE1 if k % 2 == 0 else Razas.CUADRO_ATAQUE2
	return Razas.CUADRO_ATAQUE1 if local < en else Razas.CUADRO_ATAQUE2


## Prepara la animación y el efecto del arma. Devuelve cuánto hay que esperar para dibujar la receta y hacer la
## mecánica (para que el golpe coincida con el cuadro del golpe): 0 si la habilidad ya mueve al personaje.
static func empezar(quien: Node3D, id: String, mec: Dictionary, ctx: Dictionary) -> float:
	var raza := str(quien.get("raza")) if quien.get("raza") != null else ""
	var tipo := clase(mec, raza, id)
	if tipo == "":
		return 0.0
	var mueve: bool = mec.has("mov") or str(mec.get("forma", "")) == "carga"
	var veces := maxi(1, int(mec.get("golpes", 1)))
	var cada := maxf(0.22, float(mec.get("cada", 0.3)))
	var en := PREPARA
	var espera := PREPARA
	if mueve:
		en = maxf(0.2, float(mec.get("retraso", 0.3)))     # el golpe cae al llegar
		espera = 0.0
	if quien.has_method("animar_golpe"):
		quien.animar_golpe(en, veces, cada)
	var ef := Efecto.new()
	ef.quien = quien
	ef.tipo = tipo
	ef.color = color(id, mec)
	ef.en = en
	ef.veces = veces
	ef.cada = cada
	ef.ctx = ctx
	ef.fuerte = float(mec.get("pct", 0)) >= 150.0 or mec.has("ejecuta") or id.ends_with("garrotazo")
	ef.garrotazo = id.ends_with("__garrotazo")
	ef.dos_armas = Ataque.dos_armas(raza)
	if quien.has_method("destello_habilidad"):         # avance 13: destello del color de la habilidad
		quien.destello_habilidad(ef.color, ef.fuerte)
	(ctx["escena"] as Node).add_child(ef)
	return espera


## Lleva el efecto en el tiempo: carga en el arma, estela al bajar e impacto. Se borra solo.
class Efecto extends Node3D:
	const DURA_GOLPE := 0.3
	const POLVO := [Color(0.72, 0.58, 0.4), Color(0.6, 0.48, 0.32), Color(0.85, 0.74, 0.55)]
	const RazasE := preload("res://juego3d/jugador/razas.gd")
	const SonE := preload("res://juego3d/audio/son.gd")
	const AtaqueE := preload("res://juego3d/combate/ataque_basico.gd")
	var quien: Node3D
	var tipo := "golpe"
	var color := Color.WHITE
	var en := 0.2
	var veces := 1
	var cada := 0.3
	var ctx := {}
	var fuerte := false
	var garrotazo := false
	var dos_armas := false
	var _t := 0.0
	var _golpes_hechos := 0
	var _chispas: Kit.Particulas
	var _capas: Array[Node3D] = []
	var _luz: OmniLight3D
	var _acum := 0.0

	## Punta del arma en el mundo (el punto del arma más lejos del cuerpo) en el cuadro `cuadro`; sin arma, la mano.
	static func punta(quien: Node3D, cuadro: int) -> Vector3:
		var arma := arma_de(quien, cuadro)
		var centro := quien.global_position + Vector3(0, 0.9, 0)
		if arma == null:
			var a: float = quien.angulo() if quien.has_method("angulo") else float(quien.get("_angulo") if quien.get("_angulo") != null else 0.0)
			return centro + Vector3(sin(a), 0.3, cos(a)) * 0.6
		var caja := arma.global_transform * arma.get_aabb()
		var mejor := caja.get_center()
		var mejor_d := -1.0
		for i in 8:
			var p := caja.get_endpoint(i)
			var d := p.distance_to(centro)
			if d > mejor_d:
				mejor = p
				mejor_d = d
		return caja.get_center().lerp(mejor, 0.75)


	## La malla del arma del cuadro (Razas.cargar_modelos_equipo la nombra "Arma").
	static func arma_de(quien: Node3D, cuadro: int) -> MeshInstance3D:
		var modelos = quien.get("_modelos")
		if not modelos is Array or cuadro < 0 or cuadro >= modelos.size():
			return null
		var raiz: Node3D = modelos[cuadro]
		if not is_instance_valid(raiz):
			return null
		var nodo := raiz.get_node_or_null("Arma")
		if nodo == null:
			return null
		var mallas := nodo.find_children("*", "MeshInstance3D", true, false)
		return mallas[0] if not mallas.is_empty() else null

	func _ready() -> void:
		_chispas = Kit.particulas(get_parent(), Vector3.ZERO, -2.0, 1.5)
		_chispas.mantener = true
		_luz = OmniLight3D.new()
		_luz.light_color = color
		_luz.light_energy = 2.5
		_luz.omni_range = 3.0
		add_child(_luz)
		# capa brillante sobre la pieza del arma de cada cuadro (el arma "envuelta" en el color)
		var modelos = quien.get("_modelos") if is_instance_valid(quien) else null
		if modelos is Array:
			for i in modelos.size():
				var arma := arma_de(quien, i)
				if arma == null:
					continue
				var capa := MeshInstance3D.new()
				capa.mesh = arma.mesh
				var c := arma.get_aabb().get_center()
				capa.transform = arma.transform * Transform3D(Basis.from_scale(Vector3.ONE * 1.18), c - c * 1.18)
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.albedo_color = Color(color.r, color.g, color.b, 0.0)
				capa.material_override = m
				capa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				arma.get_parent().add_child(capa)
				_capas.append(capa)

	func _process(delta: float) -> void:
		_t += delta
		if not is_instance_valid(quien):
			_terminar()
			return
		var fin := (veces - 1) * cada + en + DURA_GOLPE
		if _t >= fin + 0.15:
			_terminar()
			return
		var visible_ := int(quien.get("cuadro_activo")) if quien.get("cuadro_activo") != null else 0
		var tip := punta(quien, visible_)
		global_position = tip
		# cargando: el arma brilla cada vez más y suelta chispas pegadas a la punta
		var k := mini(veces - 1, int(_t / cada))
		var local := _t - k * cada
		var carga := clampf(local / maxf(en, 0.01), 0.0, 1.0) if local < en else maxf(0.0, 1.0 - (local - en) / DURA_GOLPE)
		for capa in _capas:
			if is_instance_valid(capa):
				(capa.material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.5 * carga * (0.8 + 0.2 * sin(_t * 40.0))
		_luz.light_energy = 1.0 + 3.0 * carga
		_acum += delta
		if _acum > 0.016:
			_acum = 0.0
			for i in 3:
				var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.18
				_agregar(tip + off, Vector3(0, randf_range(0.5, 1.6), 0) + off * 2.0,
						color.lerp(Color.WHITE, randf() * 0.5), randf_range(0.07, 0.13), randf_range(0.25, 0.45))
		# cada golpe: estela del arco del arma e impacto
		while _golpes_hechos < veces and _t >= _golpes_hechos * cada + en:
			_golpe(_golpes_hechos)
			_golpes_hechos += 1

	## Chispa en `pos` (mundo); si el emisor se borró (limpiezas), arma otro.
	func _agregar(pos: Vector3, vel: Vector3, c: Color, tam: float, vida: float) -> void:
		if _chispas == null or not is_instance_valid(_chispas):
			_chispas = Kit.particulas(get_parent(), Vector3.ZERO, -2.0, 1.5)
			_chispas.mantener = true
		_chispas.agregar(pos - _chispas.global_position, vel, c, tam, vida)

	func _golpe(i: int) -> void:
		var esc: Node = get_parent()
		# sonido del arma al bajarla (golpe o lanzamiento), del arma de su raza
		var raza_q := str(quien.get("raza")) if quien.get("raza") != null else ""
		SonE.ef(str(SonE.BLANDIR.get(AtaqueE.arma(raza_q), "blandir_punos")), quien.global_position + Vector3(0, 1, 0), -4.0)
		var prep := RazasE.CUADRO_ATAQUE1
		var golpe := RazasE.CUADRO_ATAQUE2
		if dos_armas:
			prep = 0
			golpe = RazasE.CUADRO_ATAQUE1 if i % 2 == 0 else RazasE.CUADRO_ATAQUE2
		var a := punta(quien, prep)
		var b := punta(quien, golpe)
		_estela(esc, a, b)
		if tipo == "lanzar":
			# el proyectil sale de la punta del arma (Recetas._pecho lo usa mientras dura)
			quien.set_meta("origen_arma", b)
			quien.set_meta("origen_arma_hasta", Time.get_ticks_msec() / 1000.0 + 0.35)
			Kit.destello(esc, b, color, 1.0, 0.2)
			Kit.estallido(esc, b, [color, color.lerp(Color.WHITE, 0.5), Color.WHITE], 16, 3.0, 0.35, 0.11)
			return
		var obj = ctx.get("principal")
		var p: Vector3 = (obj as Node3D).global_position + Vector3(0, 0.9, 0) if obj != null and is_instance_valid(obj) \
				else b
		Kit.destello(esc, p, color, 1.6 if fuerte else 1.1, 0.22)
		Kit.estallido(esc, p, [color, color.lerp(Color.WHITE, 0.5), Color.WHITE, color.darkened(0.3)], 34 if fuerte else 22,
				5.0, 0.55, 0.16)
		if fuerte or garrotazo:
			var suelo := Vector3(p.x, p.y - 0.9, p.z)
			Kit.anillo(esc, suelo + Vector3(0, 0.05, 0), 0.3, 2.4 if garrotazo else 1.8, POLVO if garrotazo else [color, Color.WHITE], 0.5)
			if quien.get("camara") != null and quien.camara.has_method("sacudir"):
				quien.camara.sacudir(0.12 if garrotazo else 0.08, 0.28)
		if garrotazo:
			_grietas(esc, Vector3(p.x, p.y - 0.88, p.z))
			Kit.nube(esc, Vector3(p.x, p.y - 0.6, p.z), 1.4, POLVO, 0.8, 0.7, 22, 0.25)

	## Estela gruesa siguiendo el arco del arma: de la punta preparada a la punta del golpe, girando en el hombro.
	func _estela(esc: Node, a: Vector3, b: Vector3) -> void:
		var hombro := quien.global_position + Vector3(0, 1.35, 0)
		var va := a - hombro
		var vb := b - hombro
		var n := 18
		for k in n + 1:
			var f := float(k) / n
			var v := va.slerp(vb, f) if va.length() > 0.05 and vb.length() > 0.05 else va.lerp(vb, f)
			var p := hombro + v.normalized() * lerpf(va.length(), vb.length(), f)
			for capa in 2:
				var c := color.lerp(Color.WHITE, 0.35 * capa)
				_agregar(p + (hombro - p).normalized() * 0.12 * capa, Vector3.ZERO, c,
						0.2 - 0.06 * capa, 0.3 + 0.15 * f)

	## Grietas oscuras que salen del punto de impacto y se apagan.
	func _grietas(esc: Node, centro: Vector3) -> void:
		var raiz := Kit.animado(esc, centro, 1.4)
		for r in 7:
			var ang := r * TAU / 7.0 + randf_range(-0.3, 0.3)
			var largo := randf_range(0.9, 1.8)
			var pasos := int(largo / 0.14)
			var pos := Vector3.ZERO
			for s in pasos:
				ang += randf_range(-0.35, 0.35)
				pos += Vector3(cos(ang), 0, sin(ang)) * 0.14
				var cubo := Kit.cubo(Color(0.22, 0.16, 0.1), 0.12)
				cubo.position = pos
				cubo.scale = Vector3(0.13, 0.04, 0.13)          # raya fina pegada al suelo
				raiz.add_child(cubo)
		raiz.paso = func(nodo: Kit.Animado, f: float, _dt: float) -> void:
			nodo.visible = f < 0.7 or fmod(f * 20.0, 2.0) < 1.0

	func _terminar() -> void:
		for capa in _capas:
			if is_instance_valid(capa):
				capa.queue_free()
		_capas.clear()
		if _chispas != null and is_instance_valid(_chispas):
			_chispas.mantener = false
		queue_free()
