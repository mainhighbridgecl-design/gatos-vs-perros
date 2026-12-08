extends Node3D
## Escena principal 3D (Fase 1b): mundo 3D + jugador + muñeco + cámara isométrica + HUD de la Fase 1.

@onready var mundo = $Mundo3D
@onready var jugador = $Jugador3D
@onready var muneco = $Muneco3D
@onready var camara = $Camara
@onready var hud = $HUD


func _ready() -> void:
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
