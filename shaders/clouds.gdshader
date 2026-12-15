shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_mix, fog_disabled;
uniform vec3 sun_col : source_color = vec3(1.0);
uniform float cover = 0.55;
varying vec3 dirv;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	dirv = normalize(VERTEX);
}

void fragment() {
	vec3 d = dirv;
	float h = max(d.y, 0.0);
	vec2 uv = d.xz / (h + 0.2) * 1.5 + vec2(TIME * 0.004, TIME * 0.0015);
	float n = fbm(uv);
	float c = smoothstep(1.0 - cover, 1.0 - cover + 0.3, n);
	float fade = smoothstep(0.0, 0.22, d.y);
	float shade = mix(0.72, 1.0, smoothstep(0.3, 0.8, fbm(uv + vec2(3.1, 1.7))));
	ALBEDO = sun_col * shade;
	ALPHA = c * fade * 0.9;
}
