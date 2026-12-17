shader_type spatial;
// GTA PASTO — Fase 12 (Bloque N1): Niebla volumetrica falsa de ladera para Volcan Galeras y cerros de Pasto.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 mist_color : source_color = vec3(0.76, 0.83, 0.91);
uniform float opacity = 0.28;
uniform float speed = 0.018;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	// Billboard cilindrico suave (siempre orientado hacia la camara en eje Y)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z)), 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 uv = UV;
	float edge_x = smoothstep(0.0, 0.35, uv.x) * smoothstep(1.0, 0.65, uv.x);
	float edge_y = smoothstep(0.0, 0.40, uv.y) * smoothstep(1.0, 0.55, uv.y);
	float n1 = vnoise(uv * vec2(3.6, 2.2) + vec2(TIME * speed, TIME * speed * 0.35));
	float n2 = vnoise(uv * vec2(7.2, 4.4) - vec2(TIME * speed * 1.4, -TIME * speed * 0.2));
	float wisp = smoothstep(0.28, 0.82, n1 * 0.65 + n2 * 0.35);
	float a = edge_x * edge_y * wisp * opacity;
	ALBEDO = mist_color * (0.92 + 0.12 * n1);
	ALPHA = clamp(a, 0.0, 0.68);
}
