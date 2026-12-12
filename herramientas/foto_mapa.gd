extends SceneTree
## Saca la FOTO DEL MAPA: el mundo real entero (los mismos cubos, árboles, agua y luz del juego) visto con la cámara
## isométrica del juego (giro 45°, inclinación 35,26°), en BALDOSAS de 1024 píxeles:
##   arte/hud/plano/b_<columna>_<fila>.webp   (las que son solo mar no se guardan)
##   arte/hud/plano/plano_chico.webp          (la foto entera a 1/3, para el mapa alejado)
##   arte/hud/plano_mundo.json                (la proyección, para pasar de un punto del mundo a un píxel)
##   píxel = ((P · derecha) - min_derecha, max_arriba - (P · arriba)) * pixeles     (P = punto del mundo)
## La usan el mapa completo (tecla M) y el minimapa (juego/hud/mapa.gd, juego/hud/mapa_dibujo.gd).
## El mundo completo (isla de los gatos, continente central, isla de los perros) va de z negativa a x ~2400: en una sola
## imagen serían ~80 megapíxeles (no entra en la memoria de un celular); por eso van baldosas.
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s herramientas/foto_mapa.gd
##
## (Necesita ventana para dibujar: en un servidor sin pantalla, con xvfb-run.) Por cada toma arma solo los trozos que
## se ven en ella y suelta los demás (el mundo entero armado no entra en memoria). Volver a correrlo cuando cambie el mundo,
## y después: python3 herramientas/marcas_mapa.py --mar  (marcas de bases y mazmorras, y el mar de fuera color agua).

const PIXELES := 5.0                # píxeles por unidad del mundo
const TOMA := 1024                  # píxeles por lado de cada toma = de cada baldosa
const CHICA := 3                    # la foto chica es la entera dividida por esto
const GIRO := 45.0
const INCLINACION := 35.264
const CARPETA := "res://arte/hud/plano/"
const DATOS := "res://arte/hud/plano_mundo.json"
const FONDO := Color(0.2, 0.35, 0.62)
const MAR_MAPA := Color(0.247, 0.537, 0.573)   # color medio del agua de las fotos: el mapa pinta así el mar de fuera
const ALTO_MIN := -2.0
const ALTO_MAX := 60.0


func _initialize() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var red := root.get_node("Red")
	red.sin_conexion = true
	var pr := Progresion.nueva("gato_maine_coon")
	red.personaje = {"bando": "gatos", "raza": "gato_maine_coon", "nivel": 1, "progreso": pr.a_diccionario()}
	red.nombre = "Mapa"
	var cfg := ConfigFile.new()
	cfg.load("user://ajustes.cfg")
	cfg.set_value("juego", "bots", false)
	cfg.save("user://ajustes.cfg")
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
		sol.directional_shadow_max_distance = 260.0
	mundo.objetivo = null
	mundo.process_mode = Node.PROCESS_MODE_DISABLED       # los trozos los armamos y soltamos nosotros
	# caja del mundo (puede empezar en z negativa: el continente central)
	var ind = JSON.parse_string(FileAccess.get_file_as_string("res://juego/datos/mundo/indice.json"))
	var x0 := INF
	var z0 := INF
	var x1 := -INF
	var z1 := -INF
	for z in ind["zonas"]:
		if str(z.get("bando", "")) == "arena":           # las arenas del Battleground no van en el mapa
			continue
		x0 = minf(x0, float(z["origen"]["x"]))
		z0 = minf(z0, float(z["origen"]["z"]))
		x1 = maxf(x1, float(z["origen"]["x"]) + float(z["ancho"]))
		z1 = maxf(z1, float(z["origen"]["z"]) + float(z["largo"]))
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
	cam.far = 600.0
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
	# lo que ocupa el mundo en la pantalla (esquinas de la caja del mundo)
	var min_r := INF
	var max_r := -INF
	var min_u := INF
	var max_u := -INF
	for x in [x0, x1]:
		for y in [ALTO_MIN, ALTO_MAX]:
			for z in [z0, z1]:
				var p := Vector3(x, y, z)
				min_r = minf(min_r, p.dot(der))
				max_r = maxf(max_r, p.dot(der))
				min_u = minf(min_u, p.dot(arr))
				max_u = maxf(max_u, p.dot(arr))
	var w := ceili((max_r - min_r) * PIXELES)
	var h := ceili((max_u - min_u) * PIXELES)
	var nx := ceili(float(w) / TOMA)
	var ny := ceili(float(h) / TOMA)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	for f in DirAccess.get_files_at(CARPETA):                   # baldosas de una foto anterior
		if f.begins_with("b_"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(CARPETA + f))
	# el color con que de verdad sale el fondo (el entorno lo retoca): una toma vacía, lejos de todo
	cam.global_position = Vector3(-5000, 300, -5000)
	for k in 3:
		await process_frame
	var vacia := vp.get_texture().get_image()
	vacia.convert(Image.FORMAT_RGB8)
	var mar := vacia.get_pixel(TOMA / 2, TOMA / 2)
	var chica := Image.create(ceili(float(w) / CHICA), ceili(float(h) / CHICA), false, Image.FORMAT_RGB8)
	chica.fill(MAR_MAPA)
	var lado := TOMA / PIXELES
	var guardadas := 0
	print("[foto] %d x %d píxeles, %d x %d tomas" % [w, h, nx, ny])
	for iy in ny:
		for ix in nx:
			var r := min_r + (ix + 0.5) * lado
			var u := max_u - (iy + 0.5) * lado
			var necesarios := _trozos_de_toma(r, u, lado, der, arr, atras, mundo.TROZO)
			var hay := false
			for t in necesarios:
				if mundo._trozo_valido(t):
					hay = true
					break
			if not hay:
				continue                                       # solo mar: ni se toma
			for t in mundo._trozos.keys():                    # suelta los trozos que ya no se ven
				if not necesarios.has(t):
					mundo._trozos[t].queue_free()
					mundo._trozos.erase(t)
			for t in necesarios:
				mundo._armar_trozo(t)
			# el punto del suelo (y = 14) en el centro de la toma, y la cámara 250 más atrás en la dirección de la vista
			var b := _b_en_suelo(r, u, der, arr, atras, 14.0)
			cam.global_position = der * r + arr * u + atras * (b + 250.0)
			for k in 3:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if _solo_mar(img, mar):
				continue
			img.save_webp(ProjectSettings.globalize_path(CARPETA + "b_%d_%d.webp" % [ix, iy]), true, 0.85)
			guardadas += 1
			var c := img.duplicate() as Image
			c.resize(TOMA / CHICA, TOMA / CHICA, Image.INTERPOLATE_LANCZOS)
			chica.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(ix * TOMA / CHICA, iy * TOMA / CHICA))
		print("[foto] fila %d / %d (baldosas %d)" % [iy + 1, ny, guardadas])
	chica.save_webp(ProjectSettings.globalize_path(CARPETA + "plano_chico.webp"), true, 0.85)
	var datos := {"pixeles": PIXELES, "min_derecha": min_r, "max_arriba": max_u,
		"derecha": [der.x, der.y, der.z], "arriba": [arr.x, arr.y, arr.z], "ancho": w, "alto": h,
		"celdas": [x1 - x0, z1 - z0], "origen": [x0, z0], "baldosa": TOMA, "chica": CHICA,
		"mar": [MAR_MAPA.r, MAR_MAPA.g, MAR_MAPA.b]}
	var f := FileAccess.open(DATOS, FileAccess.WRITE)
	f.store_string(JSON.stringify(datos, "  "))
	f.close()
	print("[foto] listo: %d baldosas en %s (%d x %d)" % [guardadas, CARPETA, w, h])
	quit()


## Trozos del mundo que se pueden ver en la toma centrada en (r, u): la huella en el suelo de sus esquinas, de la
## altura más baja a la más alta, con un trozo de margen.
func _trozos_de_toma(r: float, u: float, lado: float, der: Vector3, arr: Vector3, atras: Vector3, trozo: int) -> Dictionary:
	var mx := INF
	var mz := INF
	var Mx := -INF
	var Mz := -INF
	for dr in [-0.5, 0.5]:
		for du in [-0.5, 0.5]:
			for y in [ALTO_MIN, ALTO_MAX]:
				var rr: float = r + dr * lado
				var uu: float = u + du * lado
				var b := _b_en_suelo(rr, uu, der, arr, atras, y)
				var p := der * rr + arr * uu + atras * b
				mx = minf(mx, p.x)
				mz = minf(mz, p.z)
				Mx = maxf(Mx, p.x)
				Mz = maxf(Mz, p.z)
	var out := {}
	for tx in range(floori(mx / trozo) - 1, floori(Mx / trozo) + 2):
		for tz in range(floori(mz / trozo) - 1, floori(Mz / trozo) + 2):
			out[Vector2i(tx, tz)] = true
	return out


## ¿La toma es solo el color del mar de fondo? (entonces no se guarda: el juego pinta ese color)
func _solo_mar(img: Image, mar: Color) -> bool:
	var c := img.duplicate() as Image
	c.resize(32, 32, Image.INTERPOLATE_BILINEAR)
	for y in 32:
		for x in 32:
			var p := c.get_pixel(x, y)
			if absf(p.r - mar.r) + absf(p.g - mar.g) + absf(p.b - mar.b) > 0.04:
				return false
	return true


## Coordenada "atrás" del punto del plano y = alto que se ve en (r, u).
func _b_en_suelo(r: float, u: float, der: Vector3, arr: Vector3, atras: Vector3, alto: float) -> float:
	return (alto - der.y * r - arr.y * u) / atras.y
