// Cubos del mundo (juego/datos/mundo/*.json): color del vóxel del concepto × patrón de la cara de un bloque
// del arte (cuadrícula 4×4 + sombreado), repetido en cada bloque de la cara (UV de 0 a "lado").
// Con luz: la luz ambiente blanca deja el color como en el arte y las luces cálidas (EMIT) suman brillo.
// La lava (UV2.x = 2) además emite luz propia.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

const float PATRON_MAX = 1.25;   // igual que en herramientas/exportar_3d.py

uniform sampler2D patron_arriba : filter_linear_mipmap, repeat_enable;
uniform sampler2D patron_x : filter_linear_mipmap, repeat_enable;
uniform sampler2D patron_z : filter_linear_mipmap, repeat_enable;
uniform float brillo_lava = 1.6;

varying vec3 normal_mundo;
varying float clase;

void vertex() {
	normal_mundo = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	clase = UV2.x;
}

void fragment() {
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
