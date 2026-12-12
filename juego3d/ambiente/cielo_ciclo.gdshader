shader_type sky;

uniform vec3 hacia_sol = vec3(0.596, 0.375, -0.710);

float crater(vec2 p, vec2 centro, float radio) {
	return 1.0 - smoothstep(radio * 0.70, radio, length(p - centro));
}

void sky() {
	vec3 v = normalize(EYEDIR);
	vec3 s = normalize(hacia_sol);
	vec3 luna = -s;

	float dia = smoothstep(-0.13, 0.21, s.y);
	float ocaso = 1.0 - smoothstep(0.015, 0.22, abs(s.y));
	float altura = pow(clamp(v.y, 0.0, 1.0), 0.48);

	vec3 cenit = mix(vec3(0.025, 0.043, 0.110),
	                 vec3(0.20, 0.37, 0.43), dia);
	vec3 horizonte = mix(vec3(0.105, 0.145, 0.235),
	                     vec3(0.82, 0.70, 0.51), dia);

	// El último resplandor queda hacia el sol, no en todo el horizonte.
	float oeste = smoothstep(-0.20, 0.95, dot(v, s));
	horizonte = mix(horizonte, vec3(0.92, 0.40, 0.19),
	                ocaso * (0.16 + 0.65 * oeste));

	vec3 fondo = mix(horizonte, cenit, altura);
	if (v.y < 0.0) {
		vec3 bajo = mix(vec3(0.035, 0.050, 0.075),
		                vec3(0.17, 0.22, 0.19), dia);
		fondo = mix(horizonte, bajo, smoothstep(0.0, 0.32, -v.y));
	}

	// Los reflejos reciben los colores del cielo, no discos brillantes.
	if (!AT_CUBEMAP_PASS && v.y > 0.0) {
		float ds = dot(v, s);
		float disco_sol = smoothstep(0.99968, 0.99984, ds);
		fondo += vec3(1.0, 0.63, 0.31) *
		         (0.18 * smoothstep(0.983, 1.0, ds) + disco_sol);

		float dl = dot(v, luna);
		float salida = smoothstep(-0.025, 0.045, luna.y);
		if (dl > 0.991 && salida > 0.0) {
			vec3 derecha = normalize(cross(vec3(0.0, 1.0, 0.0), luna));
			vec3 arriba = cross(luna, derecha);
			vec2 p = vec2(dot(v, derecha), dot(v, arriba)) / 0.033;
			float r = length(p);
			float disco = 1.0 - smoothstep(0.94, 1.03, r);
			float halo = 1.0 - smoothstep(0.8, 3.8, r);

			float marcas = 0.16 * crater(p, vec2(-0.29, 0.20), 0.27)
			             + 0.10 * crater(p, vec2(0.25, -0.32), 0.19)
			             + 0.08 * crater(p, vec2(0.37, 0.29), 0.12);
			vec3 plata = vec3(0.83, 0.89, 1.0)
			           * (1.0 - marcas - 0.12 * smoothstep(0.66, 1.0, r));
			fondo += vec3(0.075, 0.105, 0.17) * halo * halo * salida;
			fondo = mix(fondo, plata, disco * salida);
		}
	}
	COLOR = fondo;
}
