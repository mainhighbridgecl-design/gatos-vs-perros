extends CanvasLayer
## HUD de la Fase 1 (arte de arte/hud/). Solo muestra datos y reenvía los controles;
## la lógica está en el Jugador.

signal movimiento(vector: Vector2)
signal ataque
signal girar_camara(pasos: int)     # +1 / -1: botones de flecha (solo celular)

const BotonGirar := preload("res://juego/hud/boton_girar.gd")
## Los botones de girar la cámara son solo para pantallas táctiles (en PC se usa Q / E).
static var forzar_botones_celular := false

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
	if forzar_botones_celular or DisplayServer.is_touchscreen_available():
		_armar_botones_girar()


## Dos botones redondos bajo el minimapa: girar a la izquierda y a la derecha.
func _armar_botones_girar() -> void:
	for i in 2:
		var b := TextureRect.new()
		b.set_script(BotonGirar)
		b.name = "GirarIzquierda" if i == 0 else "GirarDerecha"
		b.sentido = 1 if i == 0 else -1
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.offset_left = -238.0 + i * 120.0
		b.offset_right = b.offset_left + 96.0
		b.offset_top = 262.0
		b.offset_bottom = 358.0
		var pasos := 1 if i == 0 else -1
		b.presionado.connect(func() -> void: girar_camara.emit(pasos))
		$Raiz.add_child(b)


## Nombre y "Raza · Clase" en el panel. Si no caben juntos en la fila, achica la letra y, si aún no cabe,
## deja solo la clase (la raza ya se ve en el retrato).
const BORDE_DERECHO := 492.0        # px dentro del panel
const SEPARACION := 12.0


func poner_jugador(n: String, c: String) -> void:
	nombre.text = n
	var ls_n: LabelSettings = nombre.label_settings
	var ls_c: LabelSettings = clase.label_settings
	var ancho_nombre := _ancho(n, ls_n.font_size)
	var libre := BORDE_DERECHO - (nombre.position.x + ancho_nombre) - SEPARACION
	var texto := c
	var tam := 19
	while tam > 15 and _ancho(texto, tam) > libre:
		tam -= 1
	if _ancho(texto, tam) > libre and " · " in c:
		texto = c.get_slice(" · ", 1)
		tam = 19
		while tam > 15 and _ancho(texto, tam) > libre:
			tam -= 1
	var lc := ls_c.duplicate() as LabelSettings
	lc.font_size = tam
	clase.label_settings = lc
	clase.text = texto
	clase.size = Vector2(_ancho(texto, tam) + 2, clase.size.y)
	clase.position.x = BORDE_DERECHO - clase.size.x


func _ancho(t: String, tam: int) -> float:
	var f := nombre.get_theme_default_font()
	return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x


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
