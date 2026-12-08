extends Node3D
## Escena principal 3D: mundo por zonas (juego/datos/mundo/indice.json, cargado por trozos) + jugador +
## muñeco + cámara + HUD. El Pantano Pulga de prueba sigue en el repo con juego3d/mundo/mundo3d.gd.
## Con sesión online (Red, desde juego3d/escenas/entrada.tscn) usa el personaje del servidor (raza, bando,
## última posición o la base de su bando) y muestra a los demás jugadores. Sin conexión (Red.sin_conexion) usa
## el personaje local, sin red: no hay otros jugadores y la posición se guarda en el equipo cada 10 s y al salir.

const Razas := preload("res://juego3d/jugador/razas.gd")
const Bases := preload("res://juego3d/red/bases.gd")
const Sincronia := preload("res://juego3d/red/sincronia.gd")
const GUARDAR_LOCAL_CADA := 10.0

@onready var mundo = $Mundo3D
@onready var jugador = $Jugador3D
@onready var muneco = $Muneco3D
@onready var camara = $Camara
@onready var hud = $HUD
@onready var aviso_region = $AvisoRegion

var _local := false


func _ready() -> void:
	var nombre := "Mishi"
	var raza := "gato_maine_coon"
	var inicio: Vector2i = mundo.inicio
	var online: bool = Red.en_mundo
	_local = Red.sin_conexion and not online and not Red.personaje.is_empty()
	if online or _local:
		nombre = Red.nombre
		raza = str(Red.personaje.get("raza", raza))
		var p: Dictionary = Red.personaje
		if p.has("x") and p.get("x") != null:
			inicio = Vector2i(floori(float(p["x"])), floori(float(p["z"])))
		else:
			var b := Bases.base(str(p.get("bando", "gatos")))
			inicio = Vector2i(floori(b.x), floori(b.z))
		jugador.poner_raza(raza)

	var celda_muneco := Bases.muneco()
	mundo.preparar(celda_muneco)
	muneco.mundo = mundo
	muneco.colocar(celda_muneco)
	mundo.preparar(inicio)      # trozos alrededor de la aparición antes de poner al jugador
	mundo.objetivo = jugador
	mundo.region_cambiada.connect(aviso_region.mostrar)
	jugador.camara = camara
	jugador.colocar(mundo.centro_celda(inicio))
	camara.objetivo = jugador
	camara.global_position = camara._destino()

	hud.movimiento.connect(func(v: Vector2) -> void: jugador.entrada = Vector2.ZERO if jugador.ko else v)
	hud.ataque.connect(jugador.atacar)
	hud.girar_camara.connect(camara.girar)

	# Valores de la Fase 1 (aún no hay stats, energía ni ciclo día/noche reales).
	hud.poner_jugador(nombre, "%s · %s" % [Razas.nombre(raza), Razas.clase(raza)])
	hud.poner_retrato(Razas.retrato(raza))
	hud.poner_vida(2000, 2000)
	hud.poner_mana(500, 500)
	hud.poner_exp(0, 1000)
	hud.poner_energia(30, 30)
	hud.poner_monedas(0)
	hud.poner_dia(true)

	if _local:
		var t := Timer.new()
		t.wait_time = GUARDAR_LOCAL_CADA
		t.autostart = true
		t.timeout.connect(_guardar_local)
		add_child(t)
		_guardar_local()
	if online:
		var s := Sincronia.new()
		s.name = "Sincronia"
		s.jugador = jugador
		s.mundo = mundo
		s.hud = hud
		add_child(s)


func _guardar_local() -> void:
	if _local and is_instance_valid(jugador) and not jugador.ko:
		# al salir el jugador puede estar ya fuera del árbol: su position es la global (cuelga de esta escena en el origen)
		Red.guardar_personaje_local(jugador.global_position if jugador.is_inside_tree() else jugador.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_guardar_local()


func _exit_tree() -> void:
	_guardar_local()
