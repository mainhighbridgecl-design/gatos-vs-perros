extends Control
## Reloj del mundo (HUD, arriba a la izquierda, bajo el retrato).
## Centro: el cielo del momento (día, atardecer o noche) con el sol o la luna en una aguja de 24 h y la hora del juego.
## Anillo de afuera: las 4 estaciones; se ilumina la actual y una marca avanza por ella.
## Abajo: "Invierno · quedan 3 días".
## Usa la misma referencia de tiempo que el ciclo de día y noche y el calendario
## (juego3d/ambiente/ciclo_dia_noche.gd: 1 día = 2400 s reales, fase 0 = 06:00;
##  calendario_estaciones.gd: 7 días por estación).

const SEG_DIA := 2400.0
const DIAS_ESTACION := 7
const ESTACIONES := ["Primavera", "Verano", "Otoño", "Invierno"]
const COLOR_ESTACION := [Color8(120, 200, 96), Color8(250, 204, 70), Color8(226, 120, 48), Color8(150, 200, 250)]
const BORDE := Color8(236, 190, 72)
const FONDO := Color8(40, 34, 50)
const OSCURO := Color(0.08, 0.06, 0.08)

var es_dia := true            # lo pone el ciclo (cruce real del horizonte)
var _t := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if _t >= 0.5:
		_t = 0.0
		queue_redraw()


func _hora() -> float:
	var fase := fposmod(Time.get_unix_time_from_system(), SEG_DIA) / SEG_DIA
	return fposmod(fase * 24.0 + 6.0, 24.0)


func _draw() -> void:
	var lado := minf(size.x, size.y - 54.0)
	var c := Vector2(size.x / 2.0, lado / 2.0)
	var r := lado / 2.0
	var ahora := Time.get_unix_time_from_system()
	var dur := SEG_DIA * DIAS_ESTACION
	var est := posmod(floori(ahora / dur), 4)
	var avance := fposmod(ahora, dur) / dur
	# --- anillo de estaciones (cada una un cuarto; arriba empieza primavera)
	draw_circle(c + Vector2(0, r * 0.05), r, Color(0, 0, 0, 0.3))
	for i in 4:
		var a0 := -PI / 2.0 + i * PI / 2.0 + 0.04
		var a1 := a0 + PI / 2.0 - 0.08
		var col: Color = COLOR_ESTACION[i]
		if i != est:
			col = col.darkened(0.55)
		draw_arc(c, r * 0.88, a0, a1, 24, col, r * 0.2, true)
	var am := -PI / 2.0 + (est + avance) * PI / 2.0
	draw_line(c + Vector2.from_angle(am) * r * 0.74, c + Vector2.from_angle(am) * r * 1.0, Color.WHITE, 3.0, true)
	# --- esfera: cielo del momento
	var h := _hora()
	var cielo := Color8(22, 30, 70)
	if es_dia:
		cielo = Color8(110, 180, 240)
		if h < 7.5 or h > 17.5:
			cielo = Color8(240, 150, 90)        # amanecer / atardecer
	draw_circle(c, r * 0.72, BORDE)
	draw_circle(c, r * 0.66, cielo)
	if not es_dia:
		for k in 6:
			var p := c + Vector2.from_angle(k * 1.7 + 0.4) * r * (0.25 + 0.06 * (k % 3))
			draw_circle(p, 1.6, Color(1, 1, 1, 0.8))
	# --- aguja de 24 h: medianoche abajo, mediodía arriba; el sol de día, la luna de noche
	var ang := PI / 2.0 + h / 24.0 * TAU
	var punta := c + Vector2.from_angle(ang) * r * 0.46
	if es_dia:
		draw_circle(punta, r * 0.15, Color8(255, 220, 80))
		draw_circle(punta, r * 0.1, Color8(255, 244, 170))
	else:
		draw_circle(punta, r * 0.13, Color8(236, 236, 220))
		draw_circle(punta + Vector2(r * 0.06, -r * 0.04), r * 0.11, cielo)
	# --- estación y días que quedan
	var quedan := ceili((1.0 - avance) * DIAS_ESTACION)
	var f := get_theme_default_font()
	# la hora va bajo la esfera (dentro tapaba el sol o la luna)
	var txt := "%02d:%02d" % [int(h), int(fposmod(h * 60.0, 60.0))]
	var tam := 22
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var base := Vector2((size.x - w) / 2.0, lado + 22.0)
	draw_string_outline(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, OSCURO)
	draw_string(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
	var t2 := "%s · %d %s" % [ESTACIONES[est], quedan, "día" if quedan == 1 else "días"]
	var tam2 := 18
	var w2 := f.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, tam2).x
	var b2 := Vector2((size.x - w2) / 2.0, lado + 46.0)
	draw_string_outline(f, b2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, tam2, 6, OSCURO)
	draw_string(f, b2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, tam2, COLOR_ESTACION[est].lightened(0.45))
