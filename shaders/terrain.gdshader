shader_type spatial;
// GTA PASTO — Fase 12 (Bloque N2.2 & N2.3): Terreno SRTM con mapeo triplanar real en laderas
// (elimina estiramiento de UVs en pendientes andinas y el Galeras) + normales + rugosidad humeda.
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
varying vec3 wpos;
varying vec3 wnorm;
varying float steep;

vec3 sample_triplanar(sampler2D tex, vec3 p, vec3 w, float sc) {
	vec3 cy = texture(tex, p.xz / sc).rgb;
	vec3 cx = texture(tex, p.zy / sc).rgb;
	vec3 cz = texture(tex, p.xy / sc).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	steep = 1.0 - clamp(wnorm.y, 0.0, 1.0);
}

void fragment() {
	vec2 wxz = wpos.xz;
	vec3 tri_w = pow(abs(wnorm), vec3(4.0));
	tri_w /= max(tri_w.x + tri_w.y + tri_w.z, 0.0001);

	vec3 s = texture(splat, UV).rgb;
	float nz = texture(grass_tex, wxz / 7.3).g + texture(dirt_tex, wxz / 2.1).g * 0.5 - 0.75;
	s = clamp(s + nz * 0.55, 0.0, 1.0);
	s = pow(s, vec3(1.6));
	float tot = max(s.r + s.g + s.b, 0.001);
	s /= tot;

	vec3 g = mix(texture(grass_tex, wxz / grass_scale).rgb, texture(grass_tex, wxz / (grass_scale * 3.7) + 0.31).rgb, 0.45);
	// En pendientes pronunciadas (laderas/taludes), el muestreo triplanar evita estiramiento de UVs
	vec3 d_flat = mix(texture(dirt_tex, wxz / dirt_scale).rgb, texture(dirt_tex, wxz / (dirt_scale * 4.3) + 0.17).rgb, 0.4);
	vec3 d = (steep > 0.12) ? sample_triplanar(dirt_tex, wpos, tri_w, dirt_scale) : d_flat;
	vec3 c = texture(conc_tex, wxz / conc_scale).rgb;
	float macro = texture(grass_tex, wxz / 90.0).g;
	float rocky = smoothstep(0.18, 0.44, steep);
	vec3 col = g * s.r * (1.0 - rocky) + d * (s.g + s.r * rocky) + c * s.b;
	col *= 0.92 + 0.16 * texture(grass_tex, wxz / 380.0).g;
	col *= 0.78 + 0.34 * macro;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 0.82) * 0.88;
	col *= mix(1.0, 0.72, wetness);
	ALBEDO = col;

	vec3 gn = texture(grass_n, wxz / grass_scale).rgb;
	vec3 dn = (steep > 0.12) ? sample_triplanar(dirt_n, wpos, tri_w, dirt_scale) : texture(dirt_n, wxz / dirt_scale).rgb;
	vec3 cn = texture(conc_n, wxz / conc_scale).rgb;
	NORMAL_MAP = gn * s.r + dn * (s.g + s.r * rocky) + cn * s.b;
	NORMAL_MAP_DEPTH = mix(1.25, 1.55, rocky);
	float micro_r = clamp(0.84 + (macro - 0.5) * 0.22, 0.62, 0.98);
	ROUGHNESS = mix(micro_r, 0.52, wetness);
	SPECULAR = mix(0.14, 0.36, wetness);
	AO = mix(0.78, 1.0, macro);
	AO_LIGHT_AFFECT = 0.55;
}
