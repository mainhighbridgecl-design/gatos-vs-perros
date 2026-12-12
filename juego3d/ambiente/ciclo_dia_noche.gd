extends Node

signal cambio_de_dia(es_dia: bool)
signal direccion_solar_actualizada(hacia_sol: Vector3)

const CIELO := preload("res://juego3d/ambiente/cielo_ciclo.gdshader")
const CICLO := 2400.0       # 40 minutos reales
const CICLO_PRUEBA := 80.0  # solo en depuración, fuera de una partida online
const INTERVALO := 0.10

var sol: DirectionalLight3D
var ambiente: WorldEnvironment

var _env: Environment
var _material := ShaderMaterial.new()
var _mediodia := Vector3.ZERO
var _salida := Vector3.ZERO
var _color_sol: Color
var _energia_sol: float
var _color_ambiente: Color
var _energia_ambiente: float
var _niebla_dia: Color
var _niebla_energia: float
var _niebla_cielo: float
var _dispersion: float
var _saturacion := 1.0

var _periodo := CICLO
var _fase_base := 0.0
var _inicio_ms := 0
var _acumulado := 0.0
var _ultimo_estado := -1

func _ready() -> void:
	if sol == null or ambiente == null or ambiente.environment == null:
		push_error("Ciclo día/noche: faltan Sol o Ambiente en Principal3D.")
		set_process(false)
		return

	# Copia local: no modifica el recurso guardado ni el de otra escena.
	_env = ambiente.environment.duplicate() as Environment
	ambiente.environment = _env
	_color_sol = sol.light_color
	_energia_sol = sol.light_energy
	_color_ambiente = _env.ambient_light_color
	_energia_ambiente = _env.ambient_light_energy
	_niebla_dia = _env.fog_light_color
	_niebla_energia = _env.fog_light_energy
	_niebla_cielo = _env.fog_sky_affect
	_dispersion = _env.fog_sun_scatter
	if _env.adjustment_enabled:
		_saturacion = _env.adjustment_saturation
	_env.adjustment_enabled = true

	# A mediodía se recupera la dirección artística del Sol original.
	_mediodia = sol.global_transform.basis.z.normalized()
	if _mediodia.y < 0.1 or _mediodia.y > 0.95:
		_mediodia = Vector3(0.596, 0.375, -0.710).normalized()
	_salida = Vector3(_mediodia.z, 0.0, -_mediodia.x).normalized()

	_material.shader = CIELO
	var cielo := Sky.new()
	cielo.radiance_size = Sky.RADIANCE_SIZE_32
	cielo.sky_material = _material
	_env.sky = cielo
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = 0.0

	_inicio_ms = Time.get_ticks_msec()
	var prueba := OS.is_debug_build() and not Red.en_mundo \
			and OS.get_cmdline_user_args().has("--probar-noche")
	if prueba:
		_periodo = CICLO_PRUEBA
		_fase_base = 0.47  # empieza justo antes de la puesta de sol
	else:
		# Reloj visual provisional. No decide ventajas de combate.
		_fase_base = fposmod(Time.get_unix_time_from_system(), CICLO) / CICLO
	_actualizar()

func _process(delta: float) -> void:
	_acumulado += delta
	if _acumulado >= INTERVALO:
		_acumulado = fmod(_acumulado, INTERVALO)
		_actualizar()

func _actualizar() -> void:
	var segundos := float(Time.get_ticks_msec() - _inicio_ms) * 0.001
	var fase := fposmod(_fase_base + segundos / _periodo, 1.0)
	var angulo := fase * TAU
	var s := (_salida * cos(angulo) + _mediodia * sin(angulo)).normalized()
	var dia := smoothstep(-0.13, 0.21, s.y)
	var crepusculo := 1.0 - smoothstep(0.015, 0.22, absf(s.y))
	var es_dia := fase < 0.5
	var astro := s if es_dia else -s
	_material.set_shader_parameter("hacia_sol", s)
	direccion_solar_actualizada.emit(s)
	_material.set_shader_parameter("fase_viento", fposmod(segundos, 512.0) / 512.0)

	sol.look_at(sol.global_position - astro, Vector3.UP)
	var sobre_horizonte := smoothstep(0.0, 0.23, maxf(astro.y, 0.0))
	if es_dia:
		sol.light_color = _color_sol.lerp(Color(1.0, 0.48, 0.26), crepusculo)
		sol.light_energy = _energia_sol * sobre_horizonte
	else:
		sol.light_color = Color(0.63, 0.75, 1.0)
		sol.light_energy = 0.38 * sobre_horizonte

	# Relleno frío: a medianoche aún se leen las caras del terreno voxel.
	_env.ambient_light_color = Color(0.45, 0.54, 0.75).lerp(_color_ambiente, dia)
	_env.ambient_light_energy = lerpf(0.38, _energia_ambiente, dia)
	var bruma := Color(0.12, 0.17, 0.27).lerp(_niebla_dia, dia)
	_env.fog_light_color = bruma.lerp(Color(0.58, 0.34, 0.29), crepusculo * 0.5)
	_env.fog_light_energy = lerpf(0.48, _niebla_energia, dia)
	_env.fog_sky_affect = lerpf(0.10, _niebla_cielo, dia)
	_env.fog_sun_scatter = _dispersion * dia * sobre_horizonte

	# De noche los colores se apagan (el pasto no queda verde chillón contra el cielo oscuro)
	_env.adjustment_saturation = lerpf(0.5, _saturacion, dia)

	var estado := 1 if es_dia else 0
	if estado != _ultimo_estado:
		_ultimo_estado = estado
		cambio_de_dia.emit(es_dia)
