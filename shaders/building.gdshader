shader_type spatial;
render_mode cull_disabled;
// Fachadas: textura de un piso (4 m x 3 m) con el vidrio en el canal alfa.
// De noche se encienden al azar algunas ventanas.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float wetness;
uniform float night = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.78, 0.45);
varying vec3 wp;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash13(i);
	float b = hash13(i + vec3(1.0, 0.0, 0.0));
	float c = hash13(i + vec3(0.0, 1.0, 0.0));
	float d = hash13(i + vec3(1.0, 1.0, 0.0));
	float e = hash13(i + vec3(0.0, 0.0, 1.0));
	float g = hash13(i + vec3(1.0, 0.0, 1.0));
	float h = hash13(i + vec3(0.0, 1.0, 1.0));
	float k = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec3 alb = t.rgb * COLOR.rgb;
	float luma = dot(alb, vec3(0.299, 0.587, 0.114));
	alb = mix(alb, vec3(luma), 0.16);
	float big = vn(wp * vec3(0.35, 0.5, 0.35));
	float small = vn(wp * vec3(2.2, 1.6, 2.2));
	alb *= 0.88 + 0.16 * big + 0.04 * small;
	alb *= mix(0.88, 1.0, smoothstep(0.0, 1.5, mod(wp.y, 3.0) + 0.001));
	float gl0 = t.a;
	float wl = clamp(wetness * (0.8 + 0.4 * big), 0.0, 1.0) * (1.0 - gl0);
	alb *= mix(1.0, 0.72, wl);
	ALBEDO = alb;
	AO = mix(0.7, 1.0, smoothstep(0.0, 1.6, mod(wp.y, 3.0) + 0.001));
	AO_LIGHT_AFFECT = 0.7;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	float glass = t.a;
	ROUGHNESS = mix(mix(0.92, 0.55, wl), 0.2, glass);
	SPECULAR = mix(0.2, 0.7, glass);
	vec3 cell = floor(vec3(wp.x / 4.0, wp.y / 3.0, wp.z / 4.0));
	float on = step(0.55, hash13(cell));
	EMISSION = glow_color * glass * on * night * 1.7;
}
