// Agua del mundo (clase 1): malla propia, separada de los cubos sólidos.
// Opaca a propósito: sin transparencia ni lectura de profundidad, barata en GL Compatibility (Android).
// (Avance 2 de gráficos del Pantano Pulga.)
// Avance 9D: suma reflejo falso del sol, brillos largos y fresnel suave para acercarse al concept art.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec3 tinte_pantano : source_color = vec3(0.18, 0.34, 0.28);
uniform float mezcla_pantano : hint_range(0.0, 1.0) = 0.42;
uniform vec3 color_espuma : source_color = vec3(0.80, 0.90, 0.78);
uniform float velocidad = 0.6;
uniform float escala_ondas = 0.9;
uniform float fuerza_ondas = 0.10;
uniform float fuerza_espuma = 0.18;
uniform float relieve_normal = 3.0;
uniform float brillo = 0.08;
uniform float oscuro_lados = 0.70;
// Reflejo falso del sol (dirección hacia el Sol de principal3d.tscn).
uniform vec3 dir_sol = vec3(0.596, 0.375, -0.71);
uniform vec3 color_reflejo : source_color = vec3(1.0, 0.80, 0.48);
uniform float fuerza_reflejo = 1.0;    // 0.45 si se ve demasiado dorada
uniform float largo_reflejo = 2.0;     // estira los brillos hacia la cámara
uniform float fuerza_fresnel = 0.35;
uniform vec3 color_cielo : source_color = vec3(0.95, 0.78, 0.52);

varying vec3 pos_mundo;
varying vec3 normal_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float ondas(vec2 p, float t) {
	float a = sin(p.x * escala_ondas + t * 1.3);
	float b = sin((p.x * 0.6 + p.y) * escala_ondas * 1.4 - t * 1.1);
	float c = sin(p.y * escala_ondas * 0.8 + t * 0.7);
	return (a + b + c) / 3.0;
}

void fragment() {
	vec3 base = mix(COLOR.rgb, tinte_pantano, mezcla_pantano);
	float t = TIME * velocidad;

	if (normal_mundo.y > 0.5) {
		float o = ondas(pos_mundo.xz, t);
		base *= 1.0 + o * fuerza_ondas;

		float espuma = smoothstep(0.82, 0.98, ondas(pos_mundo.xz * 1.7 + vec2(3.1, 1.7), t * 1.4));
		base = mix(base, color_espuma, espuma * fuerza_espuma);

		float dx = ondas(pos_mundo.xz + vec2(0.1, 0.0), t) - o;
		float dz = ondas(pos_mundo.xz + vec2(0.0, 0.1), t) - o;
		vec3 n_mundo = normalize(vec3(-dx * relieve_normal, 1.0, -dz * relieve_normal));
		NORMAL = normalize((VIEW_MATRIX * vec4(n_mundo, 0.0)).xyz);

		ROUGHNESS = 0.25;
		SPECULAR = 0.5;

		// Reflejo falso del sol: el rayo de vista rebota en la ola y se compara con el sol.
		vec3 cam = INV_VIEW_MATRIX[3].xyz;
		vec3 v = normalize(cam - pos_mundo);
		// normal "estirada": las ondas inclinan menos a lo largo de la vista -> brillos largos
		vec3 n_ref = n_mundo;
		vec2 lado = normalize(vec2(-v.z, v.x) + vec2(1e-4));
		float a_lo_largo = dot(n_ref.xz, normalize(v.xz + vec2(1e-4)));
		float a_lado = dot(n_ref.xz, lado);
		vec2 h = lado * a_lado + normalize(v.xz + vec2(1e-4)) * a_lo_largo / max(largo_reflejo, 0.1);
		n_ref = normalize(vec3(h.x, 1.0, h.y));
		vec3 r = reflect(-v, n_ref);
		float sol = max(dot(r, normalize(dir_sol)), 0.0);
		float glint = pow(sol, 220.0) * 3.0 + pow(sol, 24.0) * 0.35;
		float fres = pow(1.0 - clamp(v.y, 0.0, 1.0), 4.0);
		base = mix(base, color_cielo * 0.55, fres * fuerza_fresnel);
		EMISSION = color_reflejo * glint * fuerza_reflejo;
	} else {
		base *= oscuro_lados;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	}

	ALBEDO = clamp(base, 0.0, 1.0);
	EMISSION += ALBEDO * brillo;
}
