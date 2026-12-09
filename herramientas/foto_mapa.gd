extends SceneTree
## Saca la FOTO DEL MAPA: el mundo real entero (los mismos cubos, árboles, agua y luz del juego) visto con la cámara
## isométrica del juego (giro 45°, inclinación 35,26°), por tomas que se juntan en arte/hud/plano_mundo.webp.
## Guarda también arte/hud/plano_mundo.json con la proyección, para pasar de un punto del mundo a un píxel:
##   píxel = ((P · derecha) - min_derecha, max_arriba - (P · arriba)) * pixeles     (P = punto del mundo)
## La usan el mapa completo (tecla M) y el minimapa (juego/hud/mapa.gd).
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s herramientas/foto_mapa.gd
##
## (Necesita ventana para dibujar: en un servidor sin pantalla, con xvfb-run.) Volver a correrlo cuando cambie el mundo.

const PIXELES := 5.0                # píxeles por unidad del mundo
const TOMA := 384                   # píxeles por lado de cada toma
const GIRO := 45.0
const INCLINACION := 35.264
const SALIDA := "res://arte/hud/plano_mundo.webp"
const DATOS := "res://arte/hud/plano_mundo.json"
const FONDO := Color(0.2, 0.35, 0.62)


func _initialize() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var red := root.get_node("Red")
	red.sin_conexion = true
	var pr := Progresion.nueva("gato_maine_coon")
	red.personaje = {"bando": "gatos", "raza": "gato_maine_coon", "nivel": 1, "progreso": pr.a_diccionario()}
	red.nombre = "Mapa"
	change_scene_to_file("res://juego3d/escenas/principal3d.tscn")
	await create_timer(2.0).timeout
	var esc := current_scene
	var mundo = esc.get("mundo")
	# fuera todo lo que no es el mundo: HUD, jugador, monstruos, muñeco, efectos que siguen al jugador
	for n in esc.get_children():
		if n == mundo or n is WorldEnvironment or n is DirectionalLight3D:
			continue
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
			n.process_mode = Node.PROCESS_MODE_DISABLED
		elif n is Node3D and not n is Camera3D:
			(n as Node3D).visible = false
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var sol := esc.get_node_or_null("Sol") as DirectionalLight3D
	if sol:
		sol.directional_shadow_max_distance = 160.0
	# el mundo entero cargado (sin descargar nada)
	mundo.objetivo = null
	var ind = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mundo/indice.json"))
	var ancho := 0
	var largo := 0
	for z in ind["zonas"]:
		ancho = maxi(ancho, int(z["origen"]["x"]) + int(z["ancho"]))
		largo = maxi(largo, int(z["origen"]["z"]) + int(z["largo"]))
	var trozo: int = mundo.TROZO
	var n_t := 0
	for tz in ceili(float(largo) / trozo):
		for tx in ceili(float(ancho) / trozo):
			mundo._armar_trozo(Vector2i(tx, tz))
			n_t += 1
		await process_frame
	print("[foto] trozos armados: %d" % n_t)
	# cámara isométrica del juego, ortográfica, sin niebla
	var vp := SubViewport.new()
	vp.size = Vector2i(TOMA, TOMA)
	vp.world_3d = esc.get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	esc.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = TOMA / PIXELES
	cam.near = 0.5
	cam.far = 400.0
	cam.rotation = Vector3(deg_to_rad(-INCLINACION), deg_to_rad(GIRO), 0.0)
	var amb := esc.get_node("Ambiente") as WorldEnvironment
	if amb and amb.environment:
		var e := amb.environment.duplicate() as Environment
		e.fog_enabled = false
		e.volumetric_fog_enabled = false
		e.background_mode = Environment.BG_COLOR
		e.background_color = FONDO
		cam.environment = e
	vp.add_child(cam)
	var der := cam.global_basis.x
	var arr := cam.global_basis.y
	var atras := cam.global_basis.z
	# lo que ocupa el mundo en la pantalla (esquinas de la caja del mundo, de -2 a 60 de alto)
	var min_r := INF
	var max_r := -INF
	var min_u := INF
	var max_u := -INF
	for x in [0.0, float(ancho)]:
		for y in [-2.0, 60.0]:
			for z in [0.0, float(largo)]:
				var p := Vector3(x, y, z)
				min_r = minf(min_r, p.dot(der))
				max_r = maxf(max_r, p.dot(der))
				min_u = minf(min_u, p.dot(arr))
				max_u = maxf(max_u, p.dot(arr))
	var w := ceili((max_r - min_r) * PIXELES)
	var h := ceili((max_u - min_u) * PIXELES)
	var foto := Image.create(w, h, false, Image.FORMAT_RGB8)
	foto.fill(FONDO)
	var lado := TOMA / PIXELES
	var nx := ceili(float(w) / TOMA)
	var ny := ceili(float(h) / TOMA)
	for iy in ny:
		for ix in nx:
			var r := min_r + (ix + 0.5) * lado
			var u := max_u - (iy + 0.5) * lado
			# el punto del suelo (y = 14) en el centro de la toma, y la cámara 150 más atrás en la dirección de la vista
			var b := _b_en_suelo(r, u, der, arr, atras, 14.0)
			cam.global_position = der * r + arr * u + atras * (b + 150.0)
			for k in 3:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			foto.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(ix * TOMA, iy * TOMA))
		print("[foto] fila %d / %d" % [iy + 1, ny])
	foto.save_webp(ProjectSettings.globalize_path(SALIDA), true, 0.9)
	var datos := {"pixeles": PIXELES, "min_derecha": min_r, "max_arriba": max_u,
		"derecha": [der.x, der.y, der.z], "arriba": [arr.x, arr.y, arr.z], "ancho": w, "alto": h,
		"celdas": [ancho, largo]}
	var f := FileAccess.open(DATOS, FileAccess.WRITE)
	f.store_string(JSON.stringify(datos, "  "))
	f.close()
	print("[foto] listo: %s (%d x %d)" % [SALIDA, w, h])
	quit()


## Coordenada "atrás" del punto del plano y = alto que se ve en (r, u).
func _b_en_suelo(r: float, u: float, der: Vector3, arr: Vector3, atras: Vector3, alto: float) -> float:
	return (alto - der.y * r - arr.y * u) / atras.y
