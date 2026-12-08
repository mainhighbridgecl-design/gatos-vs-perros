// Cubos del mundo (juego/datos/mundo/*.json): color del vóxel del concepto × patrón de la cara de un bloque
// del arte (cuadrícula 4×4 + sombreado), repetido en cada bloque de la cara (UV de 0 a "lado").
// Con luz: la luz ambiente blanca deja el color como en el arte y las luces cálidas (EMIT) suman brillo.
// La lava (UV2.x = 2) además emite luz propia.
// Corte: no se dibuja lo que queda entre la cámara y el jugador (copas, techos) cerca de él, para que siempre
// se vea; no cambia el mundo ni su colisión.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

const float PATRON_MAX = 1.25;   // igual que en herramientas/exportar_3d.py

uniform sampler2D patron_arriba : filter_linear_mipmap, repeat_enable;
uniform sampler2D patron_x : filter_linear_mipmap, repeat_enable;
uniform sampler2D patron_z : filter_linear_mipmap, repeat_enable;
uniform float brillo_lava = 1.6;
uniform vec3 jugador = vec3(0.0, -1000.0, 0.0);
uniform float radio_corte = 3.5;
uniform float altura_corte = 3.2;   // solo lo que está a más de un bloque del mapa sobre los pies

varying vec3 normal_mundo;
varying float clase;
varying vec3 pos_mundo;

void vertex() {
	normal_mundo = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	clase = UV2.x;
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 hacia_camara = normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 v = pos_mundo - (jugador + vec3(0.0, 1.0, 0.0));
	float delante = dot(v, hacia_camara);
	float lejos_del_rayo = length(v - hacia_camara * delante);
	if (delante > 0.3 && lejos_del_rayo < radio_corte && pos_mundo.y > jugador.y + altura_corte) {
		discard;
	}
	vec3 n = normalize(normal_mundo);
	float f;
	if (abs(n.y) > 0.5) {
		f = texture(patron_arriba, UV).r;
	} else if (abs(n.x) > abs(n.z)) {
		f = texture(patron_x, UV).r;
	} else {
		f = texture(patron_z, UV).r;
	}
	vec3 c = clamp(COLOR.rgb * f * PATRON_MAX, 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	if (clase > 1.5 && clase < 2.5) {
		EMISSION = c * brillo_lava;
	}
}
