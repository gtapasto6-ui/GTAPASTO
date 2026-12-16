shader_type spatial;
render_mode cull_disabled;
// GTA PASTO — Fase 12 (Bloque N1): Follaje andino con viento en dos frecuencias,
// gradiente de luz en la copa (interior sombreado, coronilla iluminada) y brillo humedo en lluvia.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float wetness;
uniform float wind = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
varying float v_crown;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h_flex = clamp((VERTEX.y - 1.4) * 0.052, 0.0, 0.32) * wind;
	float gust = 0.72 + 0.28 * sin(TIME * 0.55 + wp.x * 0.04 + wp.z * 0.03);
	VERTEX.x += (sin(TIME * 1.45 + wp.x * 0.21 + wp.z * 0.17 + VERTEX.y * 0.6) * 0.75 + sin(TIME * 3.1 + VERTEX.z * 1.9) * 0.25) * h_flex * gust;
	VERTEX.z += (cos(TIME * 1.20 + wp.x * 0.17 - wp.z * 0.23 + VERTEX.x * 0.5) * 0.75 + cos(TIME * 2.7 + VERTEX.x * 1.7) * 0.25) * h_flex * 0.72 * gust;
	v_crown = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec3 t = texture(albedo_tex, UV * 3.2).rgb;
	vec3 base = t * COLOR.rgb * tint;
	// Profundidad de copa: mas oscura abajo/adentro, mas luminosa arriba
	base *= mix(0.66, 1.14, v_crown);
	ALBEDO = base * mix(1.0, 0.76, wetness);
	ROUGHNESS = mix(0.86, 0.54, wetness);
	BACKLIGHT = vec3(0.14, 0.20, 0.08);
	SPECULAR = mix(0.16, 0.34, wetness);
}
