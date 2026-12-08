extends CanvasLayer
## HUD de la Fase 1 (arte de arte/hud/). Solo muestra datos y reenvía los controles;
## la lógica está en el Jugador.

signal movimiento(vector: Vector2)
signal ataque

const TEX_DIA := preload("res://arte/hud/icono_dia.png")
const TEX_NOCHE := preload("res://arte/hud/icono_noche.png")

@onready var joystick = $Raiz/Joystick
@onready var boton_ataque = $Raiz/BotonAtaque
@onready var nombre: Label = $Raiz/PanelJugador/Nombre
@onready var clase: Label = $Raiz/PanelJugador/Clase
@onready var barra_vida: TextureProgressBar = $Raiz/PanelJugador/BarraVida
@onready var texto_vida: Label = $Raiz/PanelJugador/TextoVida
@onready var barra_mana: TextureProgressBar = $Raiz/PanelJugador/BarraMana
@onready var barra_exp: TextureProgressBar = $Raiz/PanelJugador/BarraExp
@onready var texto_energia: Label = $Raiz/PanelEnergia/Texto
@onready var texto_monedas: Label = $Raiz/PanelMonedas/Texto
@onready var icono_dia_noche: TextureRect = $Raiz/PanelDiaNoche/Icono
@onready var texto_dia_noche: Label = $Raiz/PanelDiaNoche/Texto


func _ready() -> void:
	joystick.movido.connect(func(v: Vector2) -> void: movimiento.emit(v))
	boton_ataque.presionado.connect(func() -> void: ataque.emit())


func poner_jugador(n: String, c: String) -> void:
	nombre.text = n
	clase.text = c


func poner_retrato(tex: Texture2D) -> void:
	$Raiz/PanelJugador/Retrato.texture = tex


func poner_vida(actual: int, maximo: int) -> void:
	barra_vida.max_value = maximo
	barra_vida.value = actual
	texto_vida.text = "%s / %s" % [_miles(actual), _miles(maximo)]


func poner_mana(actual: int, maximo: int) -> void:
	barra_mana.max_value = maximo
	barra_mana.value = actual


func poner_exp(actual: int, maximo: int) -> void:
	barra_exp.max_value = maximo
	barra_exp.value = actual


func poner_energia(actual: int, maximo: int) -> void:
	texto_energia.text = "%d/%d" % [actual, maximo]


func poner_monedas(cantidad: int) -> void:
	texto_monedas.text = _miles(cantidad)


func poner_dia(es_de_dia: bool) -> void:
	icono_dia_noche.texture = TEX_DIA if es_de_dia else TEX_NOCHE
	texto_dia_noche.text = "Día" if es_de_dia else "Noche"


## 1812 -> "1.812" (separador de miles como en la referencia).
static func _miles(n: int) -> String:
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = "." + s.substr(s.length() - 3) + r
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + r
