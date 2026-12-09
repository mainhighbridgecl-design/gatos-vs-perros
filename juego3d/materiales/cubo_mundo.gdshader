// Cubos del mundo: vóxel estilizado cinematográfico para Android GL Compatibility.
// Mantiene el formato actual de mundo_zonas.gd:
//   COLOR = color base del bloque.
//   UV = patrón por cara.
//   UV2.x = clase del bloque: 0 sólido, 1 agua, 2 lava, 3 decoración.
// Objetivo: más volumen, variación, lectura de caminos/agua y mejor look sin subir mucho el costo.
// (Avance 1 de gráficos del Pantano Pulga.)

shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

const float PATRON_MAX = 1.22;

uniform sampler2D patron_arriba : filter_linear_mipmap, repeat_enable;
uniform sampler2D patron_x : filter_linear_mipmap, repeat_enable;
uniform sampler2D patron_z : filter_linear_mipmap, repeat_enable;

uniform float variacion_color = 0.075;
uniform float fuerza_sombra_lateral = 0.34;
uniform float fuerza_ao_fake = 0.18;
uniform float brillo_arriba = 1.11;
uniform float brillo_borde = 0.16;

uniform vec3 tinte_pantano = vec3(0.78, 0.92, 0.78);
uniform vec3 luz_calida = vec3(1.08, 0.97, 0.82);   // caras de arriba: sol de atardecer
uniform vec3 sombra_fria = vec3(0.80, 0.93, 0.98);  // lados: sombra verde azulada del pantano
uniform float saturacion = 1.10;
uniform vec3 color_agua = vec3(0.22, 0.54, 0.58);
uniform vec3 color_agua_sombria = vec3(0.10, 0.27, 0.29);
uniform float brillo_agua = 0.10;
uniform float oleaje_agua = 0.055;

uniform float brillo_lava = 1.75;

varying vec3 normal_mundo;
varying vec3 pos_mundo;
varying float clase;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float patron_de_cara(vec3 n, vec2 uv) {
	if (abs(n.y) > 0.5) {
		return texture(patron_arriba, uv).r;
	}
	if (abs(n.x) > abs(n.z)) {
		return texture(patron_x, uv).r;
	}
	return texture(patron_z, uv).r;
}

void vertex() {
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	clase = UV2.x;
}

void fragment() {
	vec3 n = normalize(normal_mundo);
	float patron = patron_de_cara(n, UV);

	vec3 base = COLOR.rgb;
	float ruido = hash21(floor(pos_mundo.xz * 0.333)) * 2.0 - 1.0;
	base *= 1.0 + ruido * variacion_color;

	float es_arriba = step(0.5, n.y);
	float es_lado = 1.0 - es_arriba;

	float lado_x = abs(n.x);
	float lado_z = abs(n.z);
	float luz_direccional_fake = 1.0;
	luz_direccional_fake -= es_lado * fuerza_sombra_lateral;
	luz_direccional_fake += es_arriba * (brillo_arriba - 1.0);
	luz_direccional_fake += es_lado * lado_x * 0.08;
	luz_direccional_fake -= es_lado * lado_z * 0.05;

	float altura_ao = clamp(pos_mundo.y / 10.0, 0.0, 1.0);
	float ao_fake = mix(1.0 - fuerza_ao_fake, 1.0, altura_ao);

	vec3 c = clamp(base * patron * PATRON_MAX * luz_direccional_fake * ao_fake, 0.0, 1.0);

	// Tinte general del pantano: baja el verde chillón y acerca el mundo al concepto cinematográfico.
	c *= tinte_pantano;
	c *= mix(sombra_fria, luz_calida, es_arriba);
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, saturacion);

	// Agua: se mantiene opaca por ahora para evitar problemas de orden/transparencia en móviles.
	if (clase > 0.5 && clase < 1.5) {
		float onda = sin((pos_mundo.x * 0.75 + pos_mundo.z * 0.55) + TIME * 1.6) * oleaje_agua;
		vec3 agua = mix(color_agua_sombria, color_agua, 0.65 + onda);
		c = mix(c, agua, 0.68);
		EMISSION = agua * brillo_agua;
	}

	// Lava del mundo de perros: mantiene emisión si aparece en otras zonas.
	if (clase > 1.5 && clase < 2.5) {
		EMISSION = c * brillo_lava;
	}

	// Decoraciones pequeñas: un poco más claras para que juncos, piedras y props no se pierdan.
	if (clase > 2.5 && clase < 3.5) {
		c *= 1.08;
	}

	// Borde iluminado (VIEW y NORMAL están los dos en espacio de cámara).
	float rim = pow(1.0 - clamp(dot(normalize(VIEW), normalize(NORMAL)), 0.0, 1.0), 2.4) * brillo_borde;
	c += rim * vec3(0.20, 0.28, 0.18);

	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
}
