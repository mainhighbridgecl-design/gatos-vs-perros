extends Node2D
## Escena principal de la Fase 1: une el Mundo (Parte A), el jugador, el muñeco y el HUD.

@onready var mundo: Node = $Mundo
@onready var jugador = $Jugador
@onready var muneco = $Muneco
@onready var hud = $HUD


func _ready() -> void:
	jugador.mundo = mundo
	muneco.mundo = mundo
	jugador.colocar(mundo.inicio)
	muneco.colocar(mundo.pos_muneco)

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
