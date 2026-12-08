// Cubos de los objetos del mapa (herramientas/objetos_bloques.json), sin luces.
// Cada cara = color del cubo (COLOR: color_arriba arriba, color_lado en los lados) × patrón de esa
// cara sacado del arte (cuadrícula 4×4 + sombreado: arriba ~0.95, lado +Z ~0.78, lado +X ~0.60).
shader_type spatial;
render_mode unshaded, cull_back;

const float PATRON_MAX = 1.25;   // igual que en herramientas/exportar_3d.py

uniform sampler2D patron_arriba : filter_linear_mipmap, repeat_disable;
uniform sampler2D patron_x : filter_linear_mipmap, repeat_disable;
uniform sampler2D patron_z : filter_linear_mipmap, repeat_disable;

varying vec3 normal_mundo;

void vertex() {
	normal_mundo = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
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
	ALBEDO = COLOR.rgb * f * PATRON_MAX;
}
