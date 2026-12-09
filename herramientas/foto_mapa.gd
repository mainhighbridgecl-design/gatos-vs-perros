extends SceneTree
## Saca la FOTO DEL MAPA: el mundo real (los mismos cubos, losas, agua y cuadrícula del juego) visto desde arriba,
## trozo por trozo, y la junta en arte/hud/plano_mundo.webp (PIXELES por celda). La usa el mapa completo (tecla M).
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s herramientas/foto_mapa.gd
##
## (Necesita ventana para dibujar: en un servidor sin pantalla, con xvfb-run.) Volver a correrlo cuando cambie el mundo.

const PIXELES := 6                  # píxeles por celda en la foto
const LADO := 48                    # celdas por toma (lado)
const SALIDA := "res://arte/hud/plano_mundo.webp"
const ALTURA := 80.0                # la cámara mira derecho hacia abajo desde esta altura


func _initialize() -> void:
	_correr.call_deferred()


func _esperar(n: int) -> void:
	for i in n:
		await process_frame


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
	# fuera todo lo que no es el mundo: HUD, jugador, monstruos, muñeco
	for n in ["HUD", "Jugador3D", "Monstruos", "Muneco3D"]:
		var nodo := esc.get_node_or_null(n)
		if nodo:
			nodo.process_mode = Node.PROCESS_MODE_DISABLED
			if nodo is CanvasLayer:
				(nodo as CanvasLayer).visible = false
			elif nodo is Node3D:
				(nodo as Node3D).visible = false
	for n in esc.get_children():
		if n is CanvasLayer:
			n.visible = false
	var guia := Node3D.new()              # el mundo carga sus trozos alrededor de esto
	esc.add_child(guia)
	mundo.objetivo = guia
	# vista desde arriba, ortográfica, sin niebla
	var vp := SubViewport.new()
	vp.size = Vector2i(LADO * PIXELES, LADO * PIXELES)
	vp.world_3d = esc.get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	esc.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = LADO
	cam.near = 1.0
	cam.far = ALTURA + 60.0
	cam.rotation = Vector3(-PI / 2.0, 0, 0)
	var amb := esc.get_node("Ambiente") as WorldEnvironment
	if amb and amb.environment:
		var e := amb.environment.duplicate() as Environment
		e.fog_enabled = false
		e.volumetric_fog_enabled = false
		cam.environment = e
	vp.add_child(cam)
	var ind = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mundo/indice.json"))
	var ancho := 0
	var largo := 0
	for z in ind["zonas"]:
		ancho = maxi(ancho, int(z["origen"]["x"]) + int(z["ancho"]))
		largo = maxi(largo, int(z["origen"]["z"]) + int(z["largo"]))
	var foto := Image.create(ancho * PIXELES, largo * PIXELES, false, Image.FORMAT_RGB8)
	foto.fill(Color8(88, 190, 225))
	var tx := ceili(float(ancho) / LADO)
	var tz := ceili(float(largo) / LADO)
	for iz in tz:
		for ix in tx:
			var centro := Vector2i(ix * LADO + LADO / 2, iz * LADO + LADO / 2)
			guia.global_position = Vector3(centro.x, 0, centro.y)
			mundo.preparar(centro)
			# espera a que el mundo arme los trozos de alrededor
			var vueltas := 0
			while not mundo.get("_pendientes").is_empty() and vueltas < 400:
				await process_frame
				vueltas += 1
			cam.global_position = Vector3(ix * LADO + LADO / 2.0, ALTURA, iz * LADO + LADO / 2.0)
			await _esperar(4)
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			foto.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(ix * LADO * PIXELES, iz * LADO * PIXELES))
		print("[foto] fila %d / %d" % [iz + 1, tz])
	foto.save_webp(ProjectSettings.globalize_path(SALIDA), true, 0.9)
	print("[foto] listo: %s (%d x %d)" % [SALIDA, foto.get_width(), foto.get_height()])
	quit()
