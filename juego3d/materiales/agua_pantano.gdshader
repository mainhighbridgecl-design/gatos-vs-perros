// Agua del mundo (clase 1): malla propia, separada de los cubos sólidos.
// Opaca a propósito: sin transparencia ni lectura de profundidad, barata en GL Compatibility (Android).
// Avance 9D: suma reflejo falso del sol, brillos largos y fresnel suave para acercarse al concept art.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec3 tinte_pantano : source_color = vec3(0.18, 0.34, 0.28);
uniform float mezcla_pantano : hint_range(0.0, 1.0) = 0.42;
uniform vec3 color_espuma : source_color = vec3(0.80, 0.90, 0.78);
uniform float velocidad = 0.6;
uniform float escala_ondas = 0.9;
uniform float fuerza_ondas = 0.10;
uniform float fuerza_espuma = 0.14;
uniform float relieve_normal = 3.0;
uniform float brillo = 0.06;
uniform float oscuro_lados = 0.68;

// Dirección del sol del nodo Sol en principal3d.tscn, aproximada.
// Si cambias la rotación del Sol, ajusta este vector.
uniform vec3 dir_sol = vec3(0.596, 0.375, -0.71);
uniform vec3 color_reflejo : source_color = vec3(1.0, 0.72, 0.36);
uniform vec3 color_luna : source_color = vec3(0.74, 0.84, 0.98);
uniform float fuerza_reflejo : hint_range(0.0, 2.0) = 0.75;
uniform float ancho_reflejo : hint_range(0.02, 0.5) = 0.16;
uniform float largo_reflejo : hint_range(0.1, 3.0) = 1.4;
uniform float fuerza_fresnel : hint_range(0.0, 1.0) = 0.22;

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

float rayas_reflejo(vec2 p, float t) {
	// Rayas alargadas, rotadas en la dirección horizontal del sol.
	vec2 s = normalize(vec2(dir_sol.x, dir_sol.z) + vec2(0.001, 0.0));
	vec2 q = vec2(dot(p, s), dot(p, vec2(-s.y, s.x)));
	float largo = sin(q.x * 0.55 + t * 0.9) * 0.5 + 0.5;
	float fino = sin(q.y * 8.0 + sin(q.x * 0.25 + t) * 1.2) * 0.5 + 0.5;
	float corte = smoothstep(1.0 - ancho_reflejo, 1.0, fino);
	return corte * mix(0.45, 1.0, largo);
}

void fragment() {
	vec3 base = mix(COLOR.rgb, tinte_pantano, mezcla_pantano);
	float t = TIME * velocidad;

	if (normal_mundo.y > 0.5) {
		float o = ondas(pos_mundo.xz, t);
		base *= 1.0 + o * fuerza_ondas;

		float espuma = smoothstep(0.84, 0.98, ondas(pos_mundo.xz * 1.7 + vec2(3.1, 1.7), t * 1.4));
		base = mix(base, color_espuma, espuma * fuerza_espuma);

		float dx = ondas(pos_mundo.xz + vec2(0.1, 0.0), t) - o;
		float dz = ondas(pos_mundo.xz + vec2(0.0, 0.1), t) - o;
		vec3 n_mundo = normalize(vec3(-dx * relieve_normal, 1.0, -dz * relieve_normal));
		NORMAL = normalize((VIEW_MATRIX * vec4(n_mundo, 0.0)).xyz);

		vec3 v = normalize(CAMERA_POSITION_WORLD - pos_mundo);
		float fres = pow(1.0 - clamp(dot(n_mundo, v), 0.0, 1.0), 2.2) * fuerza_fresnel;

		// El cielo de Noche 1 pone la luna exactamente enfrente del sol.
		vec3 s = normalize(dir_sol);
		vec3 astro = s.y >= 0.0 ? s : -s;
		float noche = 1.0 - smoothstep(-0.04, 0.04, s.y);
		float sobre_horizonte = smoothstep(0.0, 0.12, astro.y);

		// ¿Qué parte del cielo vería la cámara reflejada en esta onda?
		vec3 espejo = reflect(-v, n_mundo);
		float alineado = max(dot(espejo, astro), 0.0);

		// Estrecha la franja a los lados, no a lo largo del agua.
		vec2 eje = astro.xz / max(length(astro.xz), 0.001);
		vec2 transversal = vec2(-eje.y, eje.x);
		float desvio = abs(dot(espejo.xz, transversal));
		float franja = pow(alineado, 18.0)
		             * (1.0 - smoothstep(0.035, 0.22, desvio));

		// Las rayas rompen la franja en destellos; fuera de ella no dan luz.
		float rayas = rayas_reflejo(pos_mundo.xz, t);
		float ondas_visibles = mix(0.38, 1.0, clamp(rayas * largo_reflejo, 0.0, 1.0));
		float reflejo = clamp(franja * ondas_visibles * sobre_horizonte
		                    * fuerza_reflejo * (1.0 + fres)
		                    * mix(1.0, 0.72, noche), 0.0, 1.0);

		vec3 color_astro = mix(color_reflejo, color_luna, noche);
		base = mix(base, color_astro, reflejo);

		ROUGHNESS = 0.22;
		SPECULAR = 0.62;
		EMISSION = base * brillo + color_astro * reflejo * 0.24;
	} else {
		base *= oscuro_lados;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		EMISSION = base * brillo * 0.5;
	}

	ALBEDO = clamp(base, 0.0, 1.0);
}
