// Personajes, monstruos y equipo de vóxeles (avance 9A de gráficos, Infinall/Fable).
// Ya no es unshaded: recibe el sol, la niebla y el ambiente del mundo. Mantiene el look vóxel
// con borde por cara (la UV puede ir de 0 a n: el borde se repite con fract) y suma:
//   - sombreado cálido arriba / sombra fría a los lados
//   - luz de borde (rim) suave para separar la silueta del fondo
//   - brillo para gemas, runas, filos y plumas del equipo épico y legendario (vóxeles con alfa < 1)
//   - calidad para celulares antiguos: 0 = máximo, 1 = sin pulso fuerte, 2 = menos rim y brillo, 3 = casi plano
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

const float ANCHO_BORDE = 0.045;   // fracción de la cara de un vóxel

uniform int calidad = 0;

uniform vec3 luz_calida : source_color = vec3(1.12, 0.96, 0.78);
uniform vec3 sombra_fria : source_color = vec3(0.72, 0.88, 0.96);
uniform vec3 luz_relleno : source_color = vec3(0.82, 0.95, 0.86);

uniform float saturacion : hint_range(0.0, 2.0) = 1.16;
uniform float contraste : hint_range(0.5, 1.8) = 1.08;
uniform float fuerza_borde : hint_range(0.0, 1.0) = 0.22;
uniform float fuerza_rim : hint_range(0.0, 1.5) = 0.55;
uniform float rim_power : hint_range(0.5, 8.0) = 2.0;
uniform vec3 rim_color : source_color = vec3(0.90, 1.00, 0.78);

uniform float emision_equipo : hint_range(0.0, 2.0) = 0.55;
uniform float pulso_equipo : hint_range(0.0, 1.0) = 0.35;
uniform float brillo_extra : hint_range(0.0, 3.0) = 0.0;   // el arma lo sube: filo luminoso
uniform float flash_blanco : hint_range(0.0, 1.0) = 0.0;   // destello de impacto (monstruo3d.gd, avance 14)

varying vec3 normal_mundo;
varying vec3 pos_mundo;

void vertex() {
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 ajustar_color(vec3 c) {
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, saturacion);
	c = (c - 0.5) * contraste + 0.5;
	return clamp(c, 0.0, 1.0);
}

void fragment() {
	vec3 n = normalize(normal_mundo);

	// Sombreado direccional falso estable en el mundo, además de la luz real de Godot:
	// mantiene la lectura vóxel aunque el celular apague las sombras reales.
	float arriba = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	float frente = clamp(n.z * 0.5 + 0.5, 0.0, 1.0);
	float lateral = clamp(abs(n.x), 0.0, 1.0);

	vec3 tono = mix(sombra_fria, luz_calida, arriba);
	tono = mix(tono, luz_relleno, frente * 0.18);
	tono *= 1.0 - lateral * 0.05;

	vec3 c = COLOR.rgb * tono;

	// Borde interno de cada cara vóxel.
	vec2 f = fract(UV);
	vec2 e = min(f, 1.0 - f);
	float d = min(e.x, e.y);
	float fw = fwidth(d);
	float borde = 1.0 - smoothstep(ANCHO_BORDE - fw, ANCHO_BORDE + fw, d);
	float fb = fuerza_borde;
	if (calidad >= 3) {
		fb *= 0.45;
	}
	c *= mix(1.0, 0.78, borde * fb);

	c = ajustar_color(c);

	ALBEDO = c;
	ROUGHNESS = calidad >= 2 ? 0.92 : 0.72;
	SPECULAR = calidad >= 2 ? 0.12 : 0.32;

	// Luz de borde: orejas, cabeza, armas y armadura se separan del fondo.
	float rim = pow(1.0 - clamp(dot(normalize(VIEW), normalize(NORMAL)), 0.0, 1.0), rim_power);
	float rim_mul = fuerza_rim;
	if (calidad == 1) {
		rim_mul *= 0.75;
	} else if (calidad == 2) {
		rim_mul *= 0.45;
	} else if (calidad >= 3) {
		rim_mul = 0.0;
	}
	EMISSION = rim_color * rim * rim_mul;

	// Vóxeles con alfa < 1: gemas, runas, filos y plumas del equipo épico y legendario.
	if (COLOR.a < 0.99) {
		float pulso = 1.0;
		if (calidad <= 1) {
			pulso = 1.0 + sin(TIME * 3.0 + pos_mundo.x * 0.7 + UV.y * 0.8) * pulso_equipo;
		}
		vec3 brillo = mix(COLOR.rgb, vec3(1.0, 0.92, 0.65), 0.35);
		float e_mul = emision_equipo * pulso;
		if (calidad == 2) {
			e_mul *= 0.55;
		} else if (calidad >= 3) {
			e_mul *= 0.20;
		}
		EMISSION += brillo * e_mul;
	}
	// Filo luminoso del arma (razas.gd sube brillo_extra solo en el material del arma).
	if (brillo_extra > 0.001) {
		EMISSION += mix(ALBEDO, vec3(1.0, 0.88, 0.55), 0.45) * brillo_extra;
	}
	// Destello blanco al recibir un golpe (decae en ~0,14 s).
	if (flash_blanco > 0.001) {
		ALBEDO = mix(ALBEDO, vec3(1.0), flash_blanco);
		EMISSION += vec3(1.0) * flash_blanco * 1.8;
	}
}
