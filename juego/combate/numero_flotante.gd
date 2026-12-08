extends Label
## Número de daño que sube y se desvanece (como el "-70" de referencias/combate.png).

const SUBIDA := 90.0
const DURACION := 0.8


static func crear(padre: Node, posicion: Vector2, valor: int) -> void:
	var n := Label.new()
	n.set_script(load("res://juego/combate/numero_flotante.gd"))
	n.text = "-%d" % valor
	padre.add_child(n)
	n.empezar(posicion)


func empezar(posicion: Vector2) -> void:
	z_index = 4000
	add_theme_font_size_override("font_size", 64)
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.1))
	add_theme_constant_override("outline_size", 14)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	size = Vector2(200, 80)
	position = posicion - size / 2.0 + Vector2(randf_range(-20.0, 20.0), 0.0)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "position:y", position.y - SUBIDA, DURACION).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(self, "modulate:a", 0.0, DURACION * 0.5).set_delay(DURACION * 0.5)
	t.chain().tween_callback(queue_free)
