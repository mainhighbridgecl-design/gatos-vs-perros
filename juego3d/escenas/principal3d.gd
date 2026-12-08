extends Node3D
## Escena principal 3D: mundo 3D por trozos (juego/datos/mundo.json; el Pantano Pulga de prueba sigue en
## juego/datos/pantano_pulga.json, se elige en Mundo3D > ruta_datos) + jugador + muñeco + cámara + HUD.

@onready var mundo = $Mundo3D
@onready var jugador = $Jugador3D
@onready var muneco = $Muneco3D
@onready var camara = $Camara
@onready var hud = $HUD
@onready var aviso_region = $AvisoRegion


func _ready() -> void:
	mundo.preparar(mundo.inicio)      # trozos alrededor de la aparición antes de poner al jugador
	mundo.objetivo = jugador
	mundo.region_cambiada.connect(aviso_region.mostrar)
	muneco.mundo = mundo
	muneco.colocar(mundo.pos_muneco)
	jugador.camara = camara
	jugador.colocar(mundo.centro_celda(mundo.inicio))
	camara.objetivo = jugador
	camara.global_position = camara._destino()

	hud.movimiento.connect(func(v: Vector2) -> void: jugador.entrada = v)
	hud.ataque.connect(jugador.atacar)

	# Valores de la Fase 1 (aún no hay stats, energía ni ciclo día/noche reales).
	hud.poner_jugador("Mishi", "Maine Coon · Guerrero")
	hud.poner_vida(2000, 2000)
	hud.poner_mana(500, 500)
	hud.poner_exp(0, 1000)
	hud.poner_energia(30, 30)
	hud.poner_monedas(0)
	hud.poner_dia(true)
