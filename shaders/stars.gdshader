shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_add, fog_disabled;
uniform float night = 0.0;
varying vec3 dirv;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	dirv = normalize(VERTEX);
}

void fragment() {
	vec3 p = dirv * 260.0;
	vec3 cell = floor(p);
	float h = hash13(cell);
	float star = step(0.9955, h);
	float d = length(fract(p) - 0.5);
	float a = star * smoothstep(0.45, 0.05, d) * night * (0.5 + 0.5 * h);
	ALBEDO = vec3(0.85, 0.9, 1.0) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
