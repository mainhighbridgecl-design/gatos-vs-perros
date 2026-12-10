extends Node
## Cliente de red (autoload "Red"): cuenta, personaje y partida del mundo en Nakama.
## Usa la API REST de Nakama (HTTPRequest) y su socket en tiempo real (WebSocketPeer, formato JSON),
## sin librerías externas. Ver servidor/LEEME.md.
## Modo sin conexión: el personaje vive en user://personaje_local.json y no se abre ninguna conexión.

signal estado(lista: Array)            # todos los jugadores del mundo, 10 veces por segundo
signal golpe(datos: Dictionary)        # {atacante, objetivo, danio, vida}
signal ko(datos: Dictionary)           # {atacante, objetivo}
signal reaparecer(datos: Dictionary)   # {objetivo}
signal desconectado
signal exp_ganada(cantidad: int)       # el servidor dio experiencia (KO en PvP)
signal revivir(datos: Dictionary)          # {objetivo}: un aliado lo levantó del KO
signal habilidad_vista(datos: Dictionary)   # otro jugador lanzó una habilidad: {lanzador, id, x, z, dx, dz, px, pz}
signal progreso_servidor(progreso: Dictionary, motivo: String)   # el servidor rechazó lo enviado: este es el válido
# Battleground (servidor/modulos/gatos_vs_perros.lua, juego3d/battleground/battleground.gd)
signal bg_cola(datos: Dictionary)          # {modo, gatos, perros, min}: cómo va la cola ("" = no estoy en cola)
signal bg_listo(datos: Dictionary)         # {match_id, modo}: hay equipos, a la arena
signal bg_inicio(datos: Dictionary)        # {modo, bando, x, y, z}: entré a la partida
signal bg_estado(datos: Dictionary)        # marcador, banderas, altares, cristales, tiempo
signal bg_aviso(texto: String)
signal bg_fin(datos: Dictionary)           # {ganador, puntos, monedas, ganadas}
signal monedas_bg(n: int)
# oro y mercado
signal oro_cambio(oro: int, ganado: int)
signal mercado_lista(lista: Array)
signal mercado_aviso(datos: Dictionary)    # {texto, accion, cosa, n, oro}
# chat, party y gremio
signal chat_msg(datos: Dictionary)          # {canal, id, nombre, bando, texto}
signal social(datos: Dictionary)            # {party: {lider, miembros}, gremio: {nombre, lider, miembros}}
signal invitacion(datos: Dictionary)        # {tipo: "party"|"gremio", de, nombre}

const OP_MOVER := 1
const OP_ATACAR := 2
const OP_PROGRESO := 3
const OP_EXP_MONSTRUO := 7         # derroté a un monstruo (el servidor suma su exp, validada)
const OP_HABILIDAD := 4            # lancé una habilidad (los demás la ven)
const OP_HABILIDAD_GOLPE := 5      # una habilidad mía le pegó a otro jugador (el servidor calcula el daño)
const OP_HABILIDAD_APOYO := 6      # una habilidad de apoyo mía tocó a un aliado (cura, escudo, revivir)
const OP_HABILIDAD_VISTA := 16
const OP_REVIVIR := 17
const OP_ESTADO := 10
const OP_GOLPE := 11
const OP_KO := 12
const OP_REAPARECER := 13
const OP_PROGRESO_SERVIDOR := 14
const OP_EXP := 15
const OP_BG_COLA := 20
const OP_BG_COMPRAR := 21
const OP_USAR := 22
const OP_BG_CRISTAL := 23
const OP_BG_COLA_ESTADO := 30
const OP_BG_LISTO := 31
const OP_BG_INICIO := 32
const OP_BG_ESTADO := 33
const OP_BG_FIN := 34
const OP_BG_MONEDAS := 35
const OP_BG_AVISO := 36
const OP_MERCADO_VER := 24
const OP_MERCADO_PUBLICAR := 25
const OP_MERCADO_COMPRAR := 26
const OP_MERCADO_RETIRAR := 27
const OP_MERCADO_LISTA := 37
const OP_ORO := 38
const OP_MERCADO_AVISO := 39
const OP_CHAT := 40
const OP_SOCIAL_ACCION := 41
const OP_CHAT_MSG := 42
const OP_SOCIAL := 43
const OP_INVITACION := 44
const DOMINIO_CORREO := "@gatosvsperros.juego"   # la cuenta es usuario + contraseña; Nakama pide un correo
const RUTA_LOCAL := "user://personaje_local.json"
const NOMBRE_SIN_CONEXION := "Jugador"                 # sin cuenta no hay nombre de usuario
const Razas := preload("res://juego3d/jugador/razas.gd")
const Google := preload("res://juego3d/red/google.gd")

# Servidor en internet (Contabo, EE. UU. Este; lo instaló servidor/instalar_vps.sh), con candado (https y wss):
# Caddy (servidor/web/Caddyfile) recibe en el 443 del dominio y lo pasa a Nakama. Las versiones viejas del juego
# siguen entrando sin candado por 45.66.139.11:7350.
# Para probar con el servidor de tu PC: godot -- --servidor=127.0.0.1 --clave_servidor=defaultkey
# (--servidor= pasa a http/ws en el puerto 7350; --puerto= y --seguro=1 lo cambian)
var servidor := "feralwar.duckdns.org"
var puerto := 443
var seguro := true                     # https / wss
var clave_servidor := "25fcb36a8739e0a20554f1dc6b17e81d"

var token := ""
var usuario_id := ""
var nombre := ""
var personaje := {}                    # {bando, raza, nivel, x, y, z}
var partida_id := ""
var en_mundo := false
var progreso: Progresion = null       # nivel, stats y habilidades del personaje en juego (va en personaje["progreso"])
var sin_conexion := false              # jugando sin servidor (personaje local)
var en_batalla := false                # en una partida de Battleground (no en la del mundo)
var monedas := 0                       # monedas de batalla (las manda el servidor)
var cola := {}                         # último estado de la cola del Battleground {modo, gatos, perros, min}
var oro := 0                           # oro (en línea lo manda el servidor; sin conexión va en el personaje local)
var mercado: Array = []                # última lista del mercado [{id, vendedor, nombre, de, cosa, n, precio, tipo}]
var social_actual := {}                # mi party y mi gremio (lo manda el servidor)

var _ws: WebSocketPeer = null
var _cid := 0
var _respuestas := {}                  # cid -> respuesta del socket


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--servidor="):
			servidor = a.get_slice("=", 1)
			seguro = false
			puerto = 7350
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seguro="):
			seguro = a.get_slice("=", 1) == "1"
		elif a.begins_with("--puerto="):
			puerto = int(a.get_slice("=", 1))
		elif a.begins_with("--clave_servidor="):
			clave_servidor = a.get_slice("=", 1)


func conectado() -> bool:
	return token != ""


# ------------------------------------------------------------------ cuenta y personaje

## Entra (o crea la cuenta si crear = true). Devuelve "" si salió bien, o el error para mostrar.
func entrar(usuario: String, clave: String, crear: bool) -> String:
	usuario = usuario.strip_edges()
	if usuario.length() < 3 or usuario.length() > 20 or not usuario.is_valid_identifier():
		return "El usuario debe tener de 3 a 20 letras o números (sin espacios ni tildes)."
	if clave.length() < 8:
		return "La contraseña debe tener 8 caracteres o más."
	var ruta := "/v2/account/authenticate/email?create=%s" % ("true" if crear else "false")
	if crear:
		ruta += "&username=" + usuario.uri_encode()
	var cuerpo := JSON.stringify({"email": usuario.to_lower() + DOMINIO_CORREO, "password": clave})
	var r := await _pedir(ruta, cuerpo, true)
	if r.has("error"):
		var c: int = r.get("codigo", 0)
		if c == 409:
			return "Ese usuario ya existe."
		if c == 401 or c == 404:
			return "Usuario o contraseña incorrectos." if not crear else str(r["error"])
		return str(r["error"])
	token = str(r.get("token", ""))
	sin_conexion = false
	var carga := _jwt(token)
	usuario_id = str(carga.get("uid", ""))
	nombre = str(carga.get("usn", usuario))
	return ""


## Entra con Gmail (id_token de Google: juego3d/red/google.gd). Si es la primera vez, crea la cuenta con un usuario
## sacado del correo (sin repetir). Devuelve "" si salió bien, o el error para mostrar.
func entrar_google(id_token: String) -> String:
	var correo := str(Google.datos_token(id_token).get("email", ""))
	var base := ""
	for ch in correo.get_slice("@", 0):
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_":
			base += ch
	base = base.left(16) if base.length() >= 3 else "jugador"
	var cuerpo := JSON.stringify({"token": id_token})
	var r := {}
	for intento in 4:
		var nombre_u := base if intento == 0 else base + str(randi_range(10, 9999))
		r = await _pedir("/v2/account/authenticate/google?create=true&username=" + nombre_u.uri_encode(), cuerpo, true)
		if not (r.has("error") and str(r["error"]).to_lower().contains("username")):
			break                                   # el usuario ya existía: se prueba con números
	if r.has("error"):
		if str(r["error"]).to_lower().contains("email"):
			return "Ese Gmail ya está en otra cuenta. Entra con tu usuario y clave y toca \"Unir Gmail\"."
		return str(r["error"])
	token = str(r.get("token", ""))
	sin_conexion = false
	var carga := _jwt(token)
	usuario_id = str(carga.get("uid", ""))
	nombre = str(carga.get("usn", base))
	return ""


## Entra con Gmail solo si ya hay una cuenta con ese Gmail (para borrarla: no crea una nueva).
func entrar_google_existente(id_token: String) -> String:
	var r := await _pedir("/v2/account/authenticate/google?create=false", JSON.stringify({"token": id_token}), true)
	if r.has("error"):
		if int(r.get("codigo", 0)) == 404:
			return "No hay ninguna cuenta de Feral Wars con ese Gmail."
		return str(r["error"])
	token = str(r.get("token", ""))
	sin_conexion = false
	usuario_id = str(_jwt(token).get("uid", ""))
	return ""


## Une Gmail a la cuenta con la que ya entró (usuario y clave): desde ahí puede entrar con cualquiera de las dos.
func unir_google(id_token: String) -> String:
	var r := await _pedir("/v2/account/link/google", JSON.stringify({"token": id_token}), false)
	if r.has("error"):
		if str(r["error"]).to_lower().contains("in use") or int(r.get("codigo", 0)) == 409:
			return "Ese Gmail ya está unido a otra cuenta."
		return str(r["error"])
	return ""


## Lee el personaje guardado en el servidor ({} si aún no tiene).
func cargar_personaje() -> String:
	var r := await rpc_servidor("personaje_obtener", {})
	if r.has("error"):
		return str(r["error"])
	personaje = r
	_normalizar_progreso(personaje)
	monedas = int(personaje.get("monedas_bg", 0))
	oro = int(personaje.get("oro", 0))
	return ""


func crear_personaje(bando: String, raza: String) -> String:
	var r := await rpc_servidor("personaje_crear", {"bando": bando, "raza": raza})
	if r.has("error"):
		return str(r["error"])
	personaje = r
	_normalizar_progreso(personaje)
	return ""


## Borra la cuenta con la que entró (y su personaje, para siempre; lo pide Google Play) y cierra la sesión.
func borrar_cuenta() -> String:
	var r := await rpc_servidor("borrar_mi_cuenta", {"confirmar": "BORRAR"})
	if r.has("error"):
		return str(r["error"])
	salir_mundo()
	token = ""
	usuario_id = ""
	personaje = {}
	return ""


func rpc_servidor(id: String, datos: Dictionary) -> Dictionary:
	var r := await _pedir("/v2/rpc/" + id, JSON.stringify(JSON.stringify(datos)), false)
	if r.has("error"):
		return r
	var p = JSON.parse_string(str(r.get("payload", "{}")))
	return p if p is Dictionary else {}


# ------------------------------------------------------------------ sin conexión

## Personaje guardado en este equipo ({} si no hay).
func leer_personaje_local() -> Dictionary:
	if not FileAccess.file_exists(RUTA_LOCAL):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_LOCAL))
	if not d is Dictionary or not Razas.BANDOS.has(str(d.get("bando", ""))) \
			or not str(d.get("raza", "")) in Razas.BANDOS[str(d["bando"])]:
		return {}
	d["nivel"] = int(d.get("nivel", 1))
	_normalizar_progreso(d)
	return d


func hay_personaje_local() -> bool:
	return not leer_personaje_local().is_empty()


## Pasa a jugar sin servidor con el personaje local (si existe). No abre conexiones.
func entrar_sin_conexion() -> void:
	salir_mundo()
	token = ""
	sin_conexion = true
	personaje = leer_personaje_local()
	nombre = NOMBRE_SIN_CONEXION


func crear_personaje_local(bando: String, raza: String) -> String:
	if not Razas.BANDOS.has(bando) or not raza in Razas.BANDOS[bando]:
		return "La raza no es de ese bando."
	personaje = {"bando": bando, "raza": raza, "nivel": 1}
	nombre = NOMBRE_SIN_CONEXION
	return guardar_personaje_local()


## Guarda el personaje local; con `posicion` actualiza también x, y, z.
func guardar_personaje_local(posicion = null) -> String:
	if posicion is Vector3:
		personaje["x"] = snappedf(posicion.x, 0.01)
		personaje["y"] = snappedf(posicion.y, 0.01)
		personaje["z"] = snappedf(posicion.z, 0.01)
	var f := FileAccess.open(RUTA_LOCAL, FileAccess.WRITE)
	if f == null:
		return "No se pudo guardar el personaje en este equipo."
	f.store_string(JSON.stringify(personaje))
	return ""


# ------------------------------------------------------------------ mundo en tiempo real

func unirse_mundo() -> String:
	var r := await rpc_servidor("mundo_unirse", {})
	if r.has("error"):
		return str(r["error"])
	partida_id = str(r.get("match_id", ""))
	_ws = WebSocketPeer.new()
	var url := _base("wss" if seguro else "ws") + "/ws?lang=es&status=false&format=json&token=" + token
	if _ws.connect_to_url(url) != OK:
		return "No se pudo abrir la conexión en tiempo real."
	var t := 0.0
	while _ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING and t < 6.0:
		_ws.poll()
		await get_tree().process_frame
		t += get_process_delta_time()
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return "No se pudo conectar en tiempo real."
	var resp := await _pedir_socket({"match_join": {"match_id": partida_id}})
	if resp.has("error"):
		return str(resp["error"].get("message", "No se pudo entrar al mundo."))
	en_mundo = true
	return ""


## golpes: cuántos ataques básicos lleva (los demás animan el golpe cuando cambia); dur: lo que dura la animación.
## punto: adonde fue el último ataque (los demás ven volar el proyectil hasta ahí).
func enviar_movimiento(p: Vector3, angulo: float, caminando: bool, golpes := 0, dur := 0.8, punto := Vector3.ZERO) -> void:
	_enviar_dato(OP_MOVER, {"x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01),
		"a": snappedf(angulo, 0.01), "m": caminando, "g": golpes, "gd": snappedf(dur, 0.01),
		"gx": snappedf(punto.x, 0.01), "gz": snappedf(punto.z, 0.01)})


func atacar(objetivo_id: String) -> void:
	_enviar_dato(OP_ATACAR, {"objetivo": objetivo_id})


## Habilidades: el lanzamiento (para que los demás lo vean), los golpes a jugadores y los apoyos a aliados.
func lanzar_habilidad(id: String, d: Dictionary) -> void:
	var datos := d.duplicate()
	datos["id"] = id
	for k in ["x", "z", "dx", "dz", "px", "pz"]:
		datos[k] = snappedf(float(datos.get(k, 0.0)), 0.01)
	_enviar_dato(OP_HABILIDAD, datos)


func exp_monstruo(monstruo_id: String) -> void:
	_enviar_dato(OP_EXP_MONSTRUO, {"monstruo": monstruo_id})


func golpe_habilidad(id: String, objetivo_id: String) -> void:
	_enviar_dato(OP_HABILIDAD_GOLPE, {"id": id, "objetivo": objetivo_id})


func apoyo_habilidad(id: String, objetivo_id: String) -> void:
	_enviar_dato(OP_HABILIDAD_APOYO, {"id": id, "objetivo": objetivo_id})


## Manda el progreso al servidor (al subir de nivel, al gastar puntos y al salir). El servidor lo valida.
func enviar_progreso() -> void:
	if progreso != null:
		personaje["progreso"] = progreso.a_diccionario()
		personaje["nivel"] = progreso.nivel
		_enviar_dato(OP_PROGRESO, personaje["progreso"])


## El JSON del servidor puede traer un diccionario vacío como [] (Lua no distingue): se deja como {}.
static func _normalizar_progreso(p: Dictionary) -> void:
	var pr = p.get("progreso", null)
	if not pr is Dictionary:
		p.erase("progreso")
		return
	for k in ["stats", "rangos"]:
		if not pr.get(k, {}) is Dictionary:
			pr[k] = {}
	for k in ["activas", "pasivas"]:
		if not pr.get(k, []) is Array:
			pr[k] = []


# ------------------------------------------------------------------ Battleground

# ------------------------------------------------------------------ oro y mercado

## Suma oro sin conexión (en línea lo da el servidor con OP_ORO).
func sumar_oro_local(n: int) -> void:
	oro += n
	personaje["oro"] = oro
	oro_cambio.emit(oro, n)


func mercado_ver() -> void:
	_enviar_dato(OP_MERCADO_VER, {})


## de: "inventario" (cosa = la pieza tal cual, con sus cartas) o "bolsa" (cosa = id, n = cuántos).
func mercado_publicar(de: String, cosa: String, n: int, precio: int) -> void:
	enviar_progreso()                     # primero lo que tengo, para que el servidor vea la cosa
	_enviar_dato(OP_MERCADO_PUBLICAR, {"de": de, "cosa": cosa, "n": n, "precio": precio})


func mercado_comprar(id: String) -> void:
	enviar_progreso()
	_enviar_dato(OP_MERCADO_COMPRAR, {"id": id})


func mercado_retirar(id: String) -> void:
	enviar_progreso()
	_enviar_dato(OP_MERCADO_RETIRAR, {"id": id})


# ------------------------------------------------------------------ chat, party y gremio

func chatear(canal: String, texto: String) -> void:
	_enviar_dato(OP_CHAT, {"canal": canal, "texto": texto.left(140)})


## que: party_invitar / party_aceptar / party_salir / gremio_crear / gremio_invitar / gremio_aceptar / gremio_salir
func accion_social(que: String, nombre := "") -> void:
	_enviar_dato(OP_SOCIAL_ACCION, {"que": que, "nombre": nombre})


func bg_entrar_cola(modo: String) -> void:
	_enviar_dato(OP_BG_COLA, {"modo": modo})


func bg_comprar(id: String) -> void:
	enviar_progreso()                     # primero lo que tengo (botín nuevo), para que el servidor no lo pise
	_enviar_dato(OP_BG_COMPRAR, {"id": id})


## Poción: el servidor cura la vida del PvP (primero se manda la bolsa al día).
func usar(id: String) -> void:
	enviar_progreso()
	_enviar_dato(OP_USAR, {"id": id})


func bg_golpe_cristal(bando: String) -> void:
	_enviar_dato(OP_BG_CRISTAL, {"bando": bando})


## Deja la partida actual y entra a otra por el mismo socket (mundo -> arena y arena -> mundo).
func cambiar_partida(match_id: String) -> String:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return "Sin conexión."
	enviar_progreso()
	_enviar({"match_leave": {"match_id": partida_id}})
	partida_id = match_id
	var resp := await _pedir_socket({"match_join": {"match_id": match_id}})
	if resp.has("error"):
		return str(resp["error"].get("message", "No se pudo entrar."))
	return ""


func entrar_batalla(match_id: String) -> String:
	var e := await cambiar_partida(match_id)
	en_batalla = e == ""
	return e


func volver_al_mundo() -> String:
	en_batalla = false
	var r := await rpc_servidor("mundo_unirse", {})
	if r.has("error"):
		return str(r["error"])
	return await cambiar_partida(str(r.get("match_id", "")))


func salir_mundo() -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		enviar_progreso()
		_enviar({"match_leave": {"match_id": partida_id}})
		_ws.poll()
		_ws.close()
	en_mundo = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		salir_mundo()


func _process(_delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var m = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if m is Dictionary:
			_recibir(m)
	if en_mundo and _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		en_mundo = false
		desconectado.emit()


func _recibir(m: Dictionary) -> void:
	if m.has("cid"):
		_respuestas[str(m["cid"])] = m
	if not m.has("match_data"):
		return
	var md: Dictionary = m["match_data"]
	var datos = JSON.parse_string(Marshalls.base64_to_utf8(str(md.get("data", ""))))
	match int(md.get("op_code", 0)):
		OP_ESTADO:
			if datos is Array:
				estado.emit(datos)
		OP_GOLPE:
			if datos is Dictionary:
				golpe.emit(datos)
		OP_KO:
			if datos is Dictionary:
				ko.emit(datos)
		OP_REAPARECER:
			if datos is Dictionary:
				reaparecer.emit(datos)
		OP_REVIVIR:
			if datos is Dictionary:
				revivir.emit(datos)
		OP_HABILIDAD_VISTA:
			if datos is Dictionary:
				habilidad_vista.emit(datos)
		OP_EXP:
			if datos is Dictionary:
				exp_ganada.emit(int(datos.get("cantidad", 0)))
		OP_ORO:
			if datos is Dictionary:
				oro = int(datos.get("oro", 0))
				personaje["oro"] = oro
				oro_cambio.emit(oro, int(datos.get("ganado", 0)))
		OP_MERCADO_LISTA:
			if datos is Dictionary:
				var l = datos.get("lista", [])
				mercado = l if l is Array else []
				oro = int(datos.get("oro", oro))
				mercado_lista.emit(mercado)
		OP_MERCADO_AVISO:
			if datos is Dictionary:
				mercado_aviso.emit(datos)
		OP_CHAT_MSG:
			if datos is Dictionary:
				chat_msg.emit(datos)
		OP_SOCIAL:
			if datos is Dictionary:
				social_actual = datos
				social.emit(datos)
		OP_INVITACION:
			if datos is Dictionary:
				invitacion.emit(datos)
		OP_BG_COLA_ESTADO:
			if datos is Dictionary:
				cola = datos
				bg_cola.emit(datos)
		OP_BG_LISTO:
			if datos is Dictionary:
				bg_listo.emit(datos)
		OP_BG_INICIO:
			if datos is Dictionary:
				bg_inicio.emit(datos)
		OP_BG_ESTADO:
			if datos is Dictionary:
				bg_estado.emit(datos)
		OP_BG_AVISO:
			if datos is Dictionary:
				bg_aviso.emit(str(datos.get("texto", "")))
		OP_BG_FIN:
			if datos is Dictionary:
				bg_fin.emit(datos)
		OP_BG_MONEDAS:
			if datos is Dictionary:
				monedas = int(datos.get("monedas", 0))
				personaje["monedas_bg"] = monedas
				monedas_bg.emit(monedas)
		OP_PROGRESO_SERVIDOR:
			if datos is Dictionary and datos.get("progreso") is Dictionary:
				var p := {"progreso": datos["progreso"]}
				_normalizar_progreso(p)
				progreso_servidor.emit(p["progreso"], str(datos.get("motivo", "")))


func _enviar_dato(op: int, datos: Dictionary) -> void:
	if not en_mundo:
		return
	_enviar({"match_data_send": {"match_id": partida_id, "op_code": str(op),
		"data": Marshalls.utf8_to_base64(JSON.stringify(datos))}})


func _enviar(sobre: Dictionary) -> String:
	_cid += 1
	sobre["cid"] = str(_cid)
	_ws.send_text(JSON.stringify(sobre))
	return str(_cid)


func _pedir_socket(sobre: Dictionary) -> Dictionary:
	var cid := _enviar(sobre)
	var t := 0.0
	while not _respuestas.has(cid) and t < 6.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	return _respuestas.get(cid, {"error": {"message": "El servidor no respondió."}})


# ------------------------------------------------------------------ HTTP

func _pedir(ruta: String, cuerpo: String, basica: bool) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 8.0
	add_child(h)
	var auth := ("Basic " + Marshalls.utf8_to_base64(clave_servidor + ":")) if basica else ("Bearer " + token)
	var err := h.request(_base("https" if seguro else "http") + ruta,
		["Content-Type: application/json", "Accept: application/json", "Authorization: " + auth], HTTPClient.METHOD_POST, cuerpo)
	if err != OK:
		h.queue_free()
		return {"error": "No se pudo conectar al servidor."}
	var r: Array = await h.request_completed
	h.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		return {"error": "No se pudo conectar al servidor (%s)." % _base("https" if seguro else "http")}
	var datos = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not datos is Dictionary:
		datos = {}
	if int(r[1]) >= 400:
		return {"error": str(datos.get("message", "Error %d" % r[1])), "codigo": int(r[1])}
	return datos


## "https://feralwar.duckdns.org" (sin el puerto si es el de siempre: 443 con candado, 80 sin él).
func _base(esquema: String) -> String:
	var normal := 443 if seguro else 80
	return "%s://%s%s" % [esquema, servidor, "" if puerto == normal else ":%d" % puerto]


func _jwt(t: String) -> Dictionary:
	var partes := t.split(".")
	if partes.size() < 2:
		return {}
	var b := partes[1].replace("-", "+").replace("_", "/")
	while b.length() % 4 != 0:
		b += "="
	var d = JSON.parse_string(Marshalls.base64_to_utf8(b))
	return d if d is Dictionary else {}
