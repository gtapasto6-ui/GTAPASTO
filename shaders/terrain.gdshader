shader_type spatial;
// Suelo con 3 superficies (pasto, tierra, concreto) mezcladas por un mapa 'splat' + variacion de tono.
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float wetness;
uniform float grass_scale = 6.0;
uniform float dirt_scale = 4.0;
uniform float conc_scale = 3.0;
varying vec2 wxz;
varying float steep;

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	steep = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
}

void fragment() {
	vec3 s = texture(splat, UV).rgb;
	float nz = texture(grass_tex, wxz / 7.3).g + texture(dirt_tex, wxz / 2.1).g * 0.5 - 0.75;
	s = clamp(s + nz * 0.55, 0.0, 1.0);
	s = pow(s, vec3(1.6));
	float tot = max(s.r + s.g + s.b, 0.001);
	s /= tot;
	vec3 g = mix(texture(grass_tex, wxz / grass_scale).rgb, texture(grass_tex, wxz / (grass_scale * 3.7) + 0.31).rgb, 0.45);
	vec3 d = mix(texture(dirt_tex, wxz / dirt_scale).rgb, texture(dirt_tex, wxz / (dirt_scale * 4.3) + 0.17).rgb, 0.4);
	vec3 c = texture(conc_tex, wxz / conc_scale).rgb;
	float macro = texture(grass_tex, wxz / 90.0).g;
	float rocky = smoothstep(0.22, 0.5, steep);
	vec3 col = g * s.r * (1.0 - rocky) + d * (s.g + s.r * rocky) + c * s.b;
	col *= 0.92 + 0.16 * texture(grass_tex, wxz / 380.0).g;
	col *= 0.78 + 0.34 * macro;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 0.78) * 0.86;
	col *= mix(1.0, 0.74, wetness);
	ALBEDO = col;
	vec3 gn = texture(grass_n, wxz / grass_scale).rgb;
	vec3 dn = texture(dirt_n, wxz / dirt_scale).rgb;
	vec3 cn = texture(conc_n, wxz / conc_scale).rgb;
	NORMAL_MAP = gn * s.r + dn * s.g + cn * s.b;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(0.96, 0.72, wetness);
	SPECULAR = 0.1;
}
