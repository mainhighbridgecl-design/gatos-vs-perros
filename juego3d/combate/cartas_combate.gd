extends RefCounted
## Efectos de combate de las cartas puestas en el equipo (juego/datos/forja.json, herramientas/forja.py). Los efectos
## que son stats (vida, maná, velocidad, poder, salto, crítico...) ya los suma Progresion.valores(); aquí van los que
## pasan en un momento: al golpear (procs de estado, rayo, robo de vida, daño extra) y al recibir (esquivar, espinas,
## invisibilidad, escudo). Los llama juego3d/jugador/jugador3d.gd. Inmunidades y duración de estados: estados.gd
## pregunta al objetivo (mult_duracion_estado) y a quien lo aplica (mult_duracion_que_aplica).

const ESPERA_INVISIBLE := 8.0        # segundos entre dos invisibilidades de carta


## Es de noche (cuando exista el ciclo de día y noche, quien lo maneje pone Engine.set_meta("noche", true)).
static func es_de_noche() -> bool:
	return bool(Engine.get_meta("noche", false))


## Al golpear con el ataque básico: devuelve el daño final y aplica los efectos al objetivo.
static func al_golpear(j: Node3D, obj: Node3D, danio: int) -> int:
	if j.progreso == null or not is_instance_valid(obj):
		return danio
	var ef: Dictionary = j.progreso.efectos_cartas()
	var d := float(danio) * (1.0 + float(ef["danio"]) / 100.0)
	if es_de_noche():
		d *= 1.0 + float(ef["noche"])
	var e := Estados.si_hay(obj)
	if float(ef["contra_control"]) > 0.0 and e != null and (e.tiene("frenado") or e.tiene("enredado") or e.tiene("derribado")):
		d *= 1.0 + float(ef["contra_control"])
	var poder := float(j.progreso.valores()["poder"])
	for p in ef["procs"]:
		if randf() < float(p["prob"]):
			var es := Estados.de(obj)
			if es == null:
				continue
			var tipo := str(p["estado"])
			var valor := float(p["valor"])
			if tipo in ["veneno", "quemado"]:
				valor *= poder                           # daño total = fracción del poder
			es.aplicar(tipo, float(p["dur"]), valor, j.global_position, j)
	for r in ef["rayos"]:
		if randf() < float(r["prob"]):
			_rayo(j, obj, int(round(d * float(r["factor"]))), int(r["saltos"]))
	if float(ef["robo_vida"]) > 0.0 and j.has_method("curar"):
		j.curar(maxi(1, int(round(d * float(ef["robo_vida"])))))
	return maxi(1, int(round(d)))


## Rayo que salta del objetivo a otros cercanos (monstruos), haciendo `danio` a cada uno.
static func _rayo(j: Node3D, obj: Node3D, danio: int, saltos: int) -> void:
	var escena := j.get_tree().current_scene
	var desde := obj.global_position + Vector3(0, 1, 0)
	var tocados := [obj]
	for i in saltos:
		var mejor: Node3D = null
		var dist := 5.0
		for o in j.get_tree().get_nodes_in_group("objetivo_combate"):
			if o in tocados or not o.has_method("recibir_golpe") or o.get("datos") == null:
				continue
			var dd := (o as Node3D).global_position.distance_to(desde)
			if dd < dist:
				dist = dd
				mejor = o
		if mejor == null:
			return
		var hasta := mejor.global_position + Vector3(0, 1, 0)
		Kit.rayo(escena, desde, hasta, [Color(0.6, 0.85, 1.0), Color(1, 1, 1)], 0.3)
		mejor.recibir_golpe(danio)
		tocados.append(mejor)
		desde = hasta


## Antes de que el daño entre: esquivar (devuelve 0), daño recibido menor y espinas contra quien pegó.
static func al_recibir(j: Node3D, danio: int, de: Node) -> int:
	if j.progreso == null:
		return danio
	var ef: Dictionary = j.progreso.efectos_cartas()
	if float(ef["esquivar"]) > 0.0 and randf() < float(ef["esquivar"]):
		Kit.texto(j.get_tree().current_scene, j.global_position + Vector3(0, 2.3, 0), "¡Esquivado!", Color(1, 1, 1), 48)
		return 0
	var d := float(danio) * (1.0 + float(ef["recibido"]) / 100.0)
	if float(ef["espinas"]) > 0.0 and de != null and is_instance_valid(de) and de.has_method("recibir_golpe"):
		de.recibir_golpe(maxi(1, int(round(danio * float(ef["espinas"])))))
	for inv in ef["invisible"]:
		var lz = j.get("lanzador")
		if lz != null and randf() < float(inv["prob"]) and float(j.get_meta("carta_invisible_hasta", 0.0)) < _ahora():
			j.set_meta("carta_invisible_hasta", _ahora() + ESPERA_INVISIBLE)
			lz._poner_mejoras({"invisible": 1.0}, float(inv["dur"]))
	return maxi(1, int(round(d)))


## Después de recibir daño: escudo si bajó del umbral (con espera).
static func tras_recibir(j: Node3D) -> void:
	if j.progreso == null or j.ko:
		return
	var ef: Dictionary = j.progreso.efectos_cartas()
	for e in ef["escudos"]:
		if j.vida / float(j.vida_max()) < float(e["umbral"]) and float(j.get_meta("carta_escudo_listo", 0.0)) <= _ahora():
			j.set_meta("carta_escudo_listo", _ahora() + float(e["espera"]))
			var es := Estados.de(j)
			if es:
				es.escudo(j.vida_max() * float(e["pct"]), 8.0, Color(0.4, 0.95, 0.55, 0.28), Color(0.6, 1.0, 0.7))


static func _ahora() -> float:
	return Time.get_ticks_msec() / 1000.0
