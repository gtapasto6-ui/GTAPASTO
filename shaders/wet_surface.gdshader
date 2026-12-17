shader_type spatial;
render_mode cull_disabled;
// Calles, andenes y senderos que se mojan con el clima: oscurecen, bajan la rugosidad, forman charcos
// solo en zonas casi planas (mascara de ruido, no todo el asfalto) y muestran ondas cuando llueve.
global uniform float wetness;
global uniform float rain_amount;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float dry_rough = 0.9;
uniform float normal_depth = 1.0;
uniform float puddle_amount = 1.0;
varying vec3 wp;
varying vec3 wn;

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1.0, 0.0)), f.x), mix(h12(i + vec2(0.0, 1.0)), h12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec3 alb = t.rgb * tint;
	float macro = vnoise(wp.xz * 0.06) * 0.55 + vnoise(wp.xz * 0.27) * 0.45;
	alb *= 0.88 + 0.24 * macro;                       // rompe la repeticion de la textura
	float wet = clamp(wetness * (0.75 + 0.5 * macro), 0.0, 1.0);
	float flat_ = smoothstep(0.93, 0.985, wn.y);
	float pn = vnoise(wp.xz * 0.33) * 0.65 + vnoise(wp.xz * 1.1) * 0.35;
	float pud = smoothstep(0.0, 0.07, pn + (wetness - 0.6) * 0.35 - 0.70) * flat_ * puddle_amount * smoothstep(0.45, 0.75, wetness);
	alb *= mix(1.0, 0.64, wet);
	alb *= mix(1.0, 0.55, pud);
	ALBEDO = alb;
	vec3 nm = texture(normal_tex, UV).rgb;
	nm = mix(nm, vec3(0.5, 0.5, 1.0), pud * 0.9);
	// ondas de gotas en los charcos
	if (rain_amount > 0.02 && pud > 0.05) {
		vec2 g = wp.xz * 2.2;
		vec2 c = floor(g);
		vec2 f = fract(g) - 0.5;
		float ph = fract(TIME * 1.1 + h12(c));
		vec2 ctr = (vec2(h12(c + 7.1), h12(c + 3.7)) - 0.5) * 0.5;
		float r = length(f - ctr);
		float ring = sin((r - ph * 0.45) * 38.0) * smoothstep(0.45, 0.0, r) * (1.0 - ph) * step(h12(c + 1.3), 0.22 + 0.4 * rain_amount);
		vec2 dir = normalize(f - ctr + vec2(0.0001));
		nm.xy += dir * ring * 0.11 * pud * rain_amount;
	}
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_depth * 1.25;
	float var_dry = clamp(dry_rough + (macro - 0.5) * 0.24, 0.55, 0.96);
	ROUGHNESS = mix(var_dry, 0.30, wet);
	ROUGHNESS = mix(ROUGHNESS, 0.04, pud);
	SPECULAR = mix(0.26, 0.68, max(wet, pud));
	AO = mix(0.76, 1.0, smoothstep(0.0, 0.5, macro));
	AO_LIGHT_AFFECT = 0.55;
}
