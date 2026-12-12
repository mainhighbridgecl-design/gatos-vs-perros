extends Timer

signal estacion_cambiada(actual: String, siguiente: String)

const NOMBRES := ["Primavera", "Verano", "Otoño", "Invierno"]
const SEGUNDOS_POR_DIA := 2400.0
const DIAS_POR_ESTACION := 7
const SEGUNDOS_PRUEBA := 8.0

var indice_actual: int = -1
var _prueba := false
var _inicio_ms: int = 0

func _ready() -> void:
	one_shot = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_prueba = (
		OS.is_debug_build()
		and not Red.en_mundo
		and OS.get_cmdline_user_args().has("--probar-estaciones")
	)
	_inicio_ms = Time.get_ticks_msec()
	timeout.connect(_actualizar)
	_actualizar()

func _actualizar() -> void:
	# En partida normal usamos la misma referencia de hora que Noche 1.
	# En prueba arrancamos siempre en primavera para verificar las 4.
	var instante := Time.get_unix_time_from_system()
	var duracion := SEGUNDOS_POR_DIA * DIAS_POR_ESTACION
	if _prueba:
		instante = float(Time.get_ticks_msec() - _inicio_ms) / 1000.0
		duracion = SEGUNDOS_PRUEBA

	var indice := posmod(floori(instante / duracion), NOMBRES.size())
	if indice != indice_actual:
		indice_actual = indice
		var siguiente := (indice + 1) % NOMBRES.size()
		estacion_cambiada.emit(NOMBRES[indice], NOMBRES[siguiente])

	start(maxf(0.05, duracion - fposmod(instante, duracion)))

func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_actualizar()


## 0 a 1: cuánto lleva la estación actual (fundido de 2 min al cambiar). Lo usa el ciclo de día y noche.
func mezcla_de_entrada() -> float:
	var duracion := SEGUNDOS_PRUEBA if _prueba else SEGUNDOS_POR_DIA * DIAS_POR_ESTACION
	var fundido := 1.0 if _prueba else 120.0
	return smoothstep(0.0, fundido, duracion - time_left)
