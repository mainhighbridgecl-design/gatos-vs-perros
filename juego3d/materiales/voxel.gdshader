// Personajes de vóxeles (arte3d/personajes/*.glb) con el mismo aspecto que voxel_base.render:
// sin luces; cara de arriba 1.0, lado +Z 0.84, lado +X 0.66 (en coordenadas del mundo,
// así el sombreado sigue igual aunque el personaje gire) y el borde de cada cara a ×0.88.
shader_type spatial;
render_mode unshaded, cull_back;

const float ANCHO_BORDE = 0.045;   // fracción de la cara de un vóxel

varying vec3 normal_mundo;

void vertex() {
	normal_mundo = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(normal_mundo);
	float s;
	if (n.y > 0.5) {
		s = 1.0;
	} else if (n.y < -0.5) {
		s = 0.5;
	} else {
		float px = max(n.x, 0.0);
		float pz = max(n.z, 0.0);
		float t = px + pz;
		s = t > 0.001 ? (px * 0.66 + pz * 0.84) / t : 0.75;
	}
	vec2 e = min(UV, 1.0 - UV);
	float d = min(e.x, e.y);
	float fw = fwidth(d);
	float borde = 1.0 - smoothstep(ANCHO_BORDE - fw, ANCHO_BORDE + fw, d);
	ALBEDO = COLOR.rgb * s * mix(1.0, 0.88, borde);
}
