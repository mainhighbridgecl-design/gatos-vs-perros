extends RefCounted
## Entrar con Gmail (PC y Android). Usa el inicio de sesión de Google en el navegador del equipo:
##   1. El juego escucha en 127.0.0.1 (un puerto libre) y abre el navegador en la página de Google.
##   2. Al aceptar, Google vuelve a http://127.0.0.1:<puerto>/?code=... : el juego lo recibe y muestra "Listo".
##   3. El juego cambia ese código por el "id_token" de Google (con PKCE) y se lo pasa al servidor
##      (Nakama: /v2/account/authenticate/google), que crea o abre la cuenta.
## Hace falta un "ID de cliente de OAuth" de tipo "App de escritorio" en Google Cloud (gratis): CLIENT_ID y
## CLIENT_SECRET de abajo. Google dice que en las apps de escritorio esa "clave secreta" no es secreta (va en el
## juego); lo que protege es PKCE y que la vuelta solo puede ir a 127.0.0.1 del mismo equipo.

const CLIENT_ID := "748431967572-t00g0evv60m8l78q1plbbn7b0r4i4b3q.apps.googleusercontent.com"          # termina en .apps.googleusercontent.com
const CLIENT_SECRET := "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"      # empieza con GOCSPX-
const ESPERA_MAX := 300.0      # segundos para terminar en el navegador
const PAGINA_LISTO := """<!DOCTYPE html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Gatos vs Perros</title><body style="font-family:sans-serif;background:#335fa0;color:#fff;text-align:center;padding-top:20vh">
<h1>%s</h1><p style="font-size:20px">%s</p></body></html>"""

static var cancelado := false
static var ultima_url := ""     # la última página de Google que se abrió (para las pruebas)


static func configurado() -> bool:
	return CLIENT_ID != "" and CLIENT_SECRET != ""


static func _azar(n: int) -> String:
	const LETRAS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
	var b := Crypto.new().generate_random_bytes(n)
	var s := ""
	for x in b:
		s += LETRAS[x % LETRAS.length()]
	return s


static func _base64url(raw: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(raw).replace("+", "-").replace("/", "_").replace("=", "")


## Lo que dice el id_token (correo, nombre): la parte del medio del JWT.
static func datos_token(id_token: String) -> Dictionary:
	var partes := id_token.split(".")
	if partes.size() < 2:
		return {}
	var b := partes[1].replace("-", "+").replace("_", "/")
	while b.length() % 4 != 0:
		b += "="
	var d = JSON.parse_string(Marshalls.base64_to_utf8(b))
	return d if d is Dictionary else {}


## Abre Google en el navegador y espera. Devuelve {"id_token": ...} o {"error": "texto para mostrar"}.
static func pedir_token(host: Node) -> Dictionary:
	if not configurado():
		return {"error": "Falta configurar el inicio con Gmail (ID de cliente de Google)."}
	cancelado = false
	var tcp := TCPServer.new()
	if tcp.listen(0, "127.0.0.1") != OK:
		return {"error": "No se pudo abrir el inicio con Gmail en este equipo."}
	var puerto := tcp.get_local_port()
	var vuelta := "http://127.0.0.1:%d" % puerto
	var verificador := _azar(64)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(verificador.to_utf8_buffer())
	var reto := _base64url(hc.finish())
	var estado := _azar(24)
	var url := "https://accounts.google.com/o/oauth2/v2/auth?" + "&".join([
		"client_id=" + CLIENT_ID.uri_encode(), "redirect_uri=" + vuelta.uri_encode(), "response_type=code",
		"scope=" + "openid email profile".uri_encode(), "code_challenge=" + reto, "code_challenge_method=S256",
		"state=" + estado, "prompt=select_account"])
	ultima_url = url
	OS.shell_open(url)
	var codigo := ""
	var t0 := Time.get_ticks_msec()
	while codigo == "":
		await host.get_tree().process_frame
		if cancelado:
			tcp.stop()
			return {"error": "Cancelado."}
		if (Time.get_ticks_msec() - t0) / 1000.0 > ESPERA_MAX:
			tcp.stop()
			return {"error": "Se acabó el tiempo para entrar con Gmail."}
		if not tcp.is_connection_available():
			continue
		var c := tcp.take_connection()
		var pedido := await _leer(host, c)
		var q := _consulta(pedido)
		if q.get("state", "") != estado:
			_responder(c, "Gatos vs Perros", "Vuelve al juego.")
			continue
		if q.has("error"):
			_responder(c, "No se pudo entrar", "Vuelve al juego e inténtalo de nuevo.")
			tcp.stop()
			return {"error": "Google no dio permiso (" + str(q["error"]) + ")."}
		codigo = str(q.get("code", ""))
		_responder(c, "¡Listo!", "Ya puedes volver al juego.")
	tcp.stop()
	# código -> id_token
	var http := HTTPRequest.new()
	host.add_child(http)
	var cuerpo := "&".join(["code=" + codigo.uri_encode(), "client_id=" + CLIENT_ID.uri_encode(),
		"client_secret=" + CLIENT_SECRET.uri_encode(), "redirect_uri=" + vuelta.uri_encode(),
		"grant_type=authorization_code", "code_verifier=" + verificador])
	http.request("https://oauth2.googleapis.com/token", ["Content-Type: application/x-www-form-urlencoded"],
		HTTPClient.METHOD_POST, cuerpo)
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		return {"error": "No se pudo conectar con Google. Revisa tu internet."}
	var d = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not d is Dictionary or not d.has("id_token"):
		return {"error": "Google no respondió bien (%s)." % (d.get("error_description", d.get("error", r[1])) if d is Dictionary else r[1])}
	return {"id_token": str(d["id_token"])}


static func _leer(host: Node, c: StreamPeerTCP) -> String:
	var texto := ""
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		c.poll()
		var n := c.get_available_bytes()
		if n > 0:
			texto += c.get_utf8_string(n)
			if texto.contains("\r\n\r\n"):
				break
		await host.get_tree().process_frame
	return texto


## "GET /?code=..&state=.. HTTP/1.1" -> {code, state}
static func _consulta(pedido: String) -> Dictionary:
	var linea := pedido.get_slice("\r\n", 0)
	var ruta := linea.get_slice(" ", 1)
	var d := {}
	if not ruta.contains("?"):
		return d
	for par in ruta.get_slice("?", 1).split("&"):
		d[par.get_slice("=", 0).uri_decode()] = par.get_slice("=", 1).uri_decode()
	return d


static func _responder(c: StreamPeerTCP, titulo: String, texto: String) -> void:
	var html := (PAGINA_LISTO % [titulo, texto]).to_utf8_buffer()
	var cab := "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % html.size()
	c.put_data(cab.to_utf8_buffer() + html)
	c.disconnect_from_host()
