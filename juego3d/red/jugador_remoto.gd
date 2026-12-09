extends Node3D
## Otro jugador visto por la red: su raza, posición y dirección suavizadas, animación de caminar,
## KO con estrellitas y su nombre encima (en pantalla, como el HUD).
## Si es del bando contrario, está en el grupo "objetivo_combate": el ataque del jugador lo pide al servidor.

const Razas := preload("res://juego3d/jugador/razas.gd")
## Con preload (y no el class_name): así funciona aunque la caché de clases de .godot no esté al día.
const Ataque := preload("res://juego3d/combate/ataque_basico.gd")
const GolpeArma := preload("res://juego3d/habilidades/golpe_arma.gd")
const Son := preload("res://juego3d/audio/son.gd")
const Estrellas := preload("res://juego3d/combate/estrellas.gd")
const SUAVIZADO := 12.0
const SALTO_DIRECTO := 6.0        # si quedó muy lejos (reaparición, teletransporte) se pone de una
const TIEMPO_PASO := 0.16
const ALTO_NOMBRE := 2.3          # bloques sobre los pies

var id := ""
var nombre := ""
var bando := ""
var raza := ""
var vida := 2000
var ko := false
var _golpes := -1                 # contador de ataques del otro: si sube, anima el golpe
var _t_ataque := 0.0
var cuadro_activo := 0             # el cuadro que se ve (el efecto de las habilidades de arma sigue al arma)
var _hab := [-100.0, 0.2, 1, 0.3]  # animación de una habilidad de arma (golpe_arma.gd)
var _disparo_pendiente = null
var _sonar_golpe := false          # el sonido de su arma suena al bajarla      # Vector3 adonde va su proyectil (sale al soltar, como el suyo)
var _dur_ataque := 0.8
var _equipo_txt := ""              # el equipo puesto que se ve (para rearmar el modelo solo si cambia)

var _modelo := Node3D.new()
var _modelos: Array[Node3D] = []
var _destino := Vector3.ZERO
var _angulo := 0.0
var _caminando := false
var _t_paso := 0.0
var _paso := 0
var _estrellas: Node3D = null
var _etiqueta: Label = null
var cargar_al_iniciar := true      # los bots cargan el modelo solo cuando están cerca (bot.gd)


## d = una entrada del estado del servidor. capa = donde van los nombres (CanvasLayer).
func iniciar(d: Dictionary, mi_bando: String, capa: Control) -> void:
	id = str(d["id"])
	nombre = str(d.get("nombre", ""))
	bando = str(d.get("bando", ""))
	raza = str(d.get("raza", "gato_maine_coon"))
	name = "Remoto_" + nombre
	add_child(_modelo)
	if cargar_al_iniciar:
		_modelos = Razas.cargar_modelos(raza, _modelo)
	if bando != mi_bando:
		add_to_group("objetivo_combate")
	else:
		add_to_group("aliado_combate")      # curas, escudos y revivir de las habilidades de apoyo
	_etiqueta = Label.new()
	_etiqueta.text = nombre
	var ls := LabelSettings.new()
	ls.font_size = 24
	ls.font_color = Color(0.98, 0.92, 0.78)
	ls.outline_size = 6
	ls.outline_color = Color(0.12, 0.08, 0.1)
	_etiqueta.label_settings = ls
	_etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta.size = Vector2(240, 34)
	_etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_etiqueta)
	_destino = _pos(d)
	global_position = _destino
	actualizar(d)


func actualizar(d: Dictionary) -> void:
	_poner_equipo(d.get("eq", {}))
	_destino = _pos(d)
	_angulo = float(d.get("a", 0.0))
	_caminando = bool(d.get("m", false))
	var g := int(d.get("g", 0))
	if _golpes >= 0 and g > _golpes and not ko:
		_dur_ataque = clampf(float(d.get("gd", 0.8)), 0.2, 1.2)
		_t_ataque = _dur_ataque
		_sonar_golpe = true
		if Ataque.a_distancia(_raza_ataque()) and d.has("gx"):
			_disparo_pendiente = Vector3(float(d["gx"]), _destino.y, float(d["gz"]))
	_golpes = g
	var nueva := int(d.get("vida", vida))
	if nueva < vida and not ko:
		Son.ef(("perro_" if raza.begins_with("perro_") else "gato_") + "herido", global_position + Vector3(0, 1, 0))
	vida = nueva
	poner_ko(bool(d.get("ko", false)))


## Rearma el modelo con el equipo puesto ({slot: rareza}) si cambió.
var _tiene_arma := true


## Para el ataque básico: la raza si lleva arma; sin arma, "zarpazo".
func _raza_ataque() -> String:
	return raza if _tiene_arma else Ataque.raza_sin_arma(raza)


func _poner_equipo(eq) -> void:
	if not eq is Dictionary:
		eq = {}
	_tiene_arma = (eq as Dictionary).has("arma")
	var txt := JSON.stringify(eq, "", true)
	if txt == _equipo_txt:
		return
	_equipo_txt = txt
	for m in _modelos:
		m.queue_free()
	_modelos = Razas.cargar_modelos_equipo(raza, _modelo, eq, Razas.material_compartido())


## Habilidad de arma que lanzó (la vemos animar el golpe, golpe_arma.gd).
func animar_golpe(en: float, veces := 1, cada := 0.3) -> void:
	_hab = [Time.get_ticks_msec() / 1000.0, en, veces, cada]


func angulo() -> float:
	return _angulo


func poner_ko(valor: bool) -> void:
	if valor == ko:
		return
	if valor:
		Son.ef(("perro_" if raza.begins_with("perro_") else "gato_") + "ko", global_position + Vector3(0, 1, 0))
	ko = valor
	_modelo.rotation.x = -PI / 2.0 if ko else 0.0
	if ko:
		_estrellas = Estrellas.new()
		_modelo.add_child(_estrellas)
	elif _estrellas != null:
		_estrellas.queue_free()
		_estrellas = null


## Llamado por el ataque del jugador: el servidor decide el daño.
func recibir_golpe(_danio: int) -> void:
	if not ko:
		Red.atacar(id)


func cabeza() -> Vector3:
	return global_position + Vector3(0, ALTO_NOMBRE, 0)


func _pos(d: Dictionary) -> Vector3:
	return Vector3(float(d.get("x", 0)), float(d.get("y", 0)), float(d.get("z", 0)))


func _process(delta: float) -> void:
	if global_position.distance_to(_destino) > SALTO_DIRECTO:
		global_position = _destino
	else:
		global_position = global_position.lerp(_destino, clampf(SUAVIZADO * delta, 0.0, 1.0))
	_modelo.rotation.y = lerp_angle(_modelo.rotation.y, _angulo, clampf(SUAVIZADO * delta, 0.0, 1.0))
	var anda := _caminando and not ko
	if anda:
		_t_paso += delta
		if _t_paso >= TIEMPO_PASO:
			_t_paso = 0.0
			_paso = 1 - _paso
			if _paso == 0:
				Son.ef("paso_pasto", global_position, -8.0)
	else:
		_paso = 0
	var activo := 0 if not anda else (1 if _paso == 0 else 2)
	if _t_ataque > 0.0:
		_t_ataque -= delta
		if _sonar_golpe and _dur_ataque - _t_ataque >= _dur_ataque * 0.4:
			_sonar_golpe = false
			Son.arma(Ataque.arma(_raza_ataque()), global_position + Vector3(0, 1, 0))
		if _disparo_pendiente != null and _dur_ataque - _t_ataque >= _dur_ataque * 0.4:
			var hasta: Vector3 = _disparo_pendiente
			_disparo_pendiente = null
			var frente := Vector3(sin(_angulo), 0, cos(_angulo))
			var eq: Dictionary = JSON.parse_string(_equipo_txt) if _equipo_txt.begins_with("{") else {}
			Ataque.disparar(get_parent(), _raza_ataque(), str(eq.get("arma", "normal")),
					global_position + Vector3(0, 1.0, 0) + frente * 0.45, hasta + Vector3(0, 0.9, 0))
		if _modelos.size() > Razas.CUADRO_ATAQUE2:
			activo = Razas.CUADRO_ATAQUE1 if _dur_ataque - _t_ataque < _dur_ataque * 0.4 else Razas.CUADRO_ATAQUE2
	var c_hab := GolpeArma.cuadro(Time.get_ticks_msec() / 1000.0 - float(_hab[0]), float(_hab[1]), int(_hab[2]),
			float(_hab[3]), Ataque.dos_armas(_raza_ataque()))
	if c_hab >= 0 and _modelos.size() > Razas.CUADRO_ATAQUE2:
		activo = c_hab
	cuadro_activo = activo
	for i in _modelos.size():
		_modelos[i].visible = i == activo
	var cam := get_viewport().get_camera_3d()
	if _etiqueta != null and cam != null:
		var p := cam.unproject_position(cabeza())
		_etiqueta.position = p - Vector2(_etiqueta.size.x * 0.5, _etiqueta.size.y)
		_etiqueta.visible = not cam.is_position_behind(cabeza())


func _exit_tree() -> void:
	if _etiqueta != null:
		_etiqueta.queue_free()
