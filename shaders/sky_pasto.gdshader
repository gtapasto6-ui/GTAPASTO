shader_type sky;
// GTA PASTO — Fase 12 (Bloque N1): Cielo procedural andino con 3 capas de nubes Perlin/Worley,
// dispersion solar Mie/Rayleigh, transicion dia/atardecer/noche y estrellas integradas.

uniform vec3 top_color : source_color = vec3(0.13, 0.37, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.80, 0.92);
uniform vec3 ground_color : source_color = vec3(0.18, 0.21, 0.25);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 cloud_shadow_color : source_color = vec3(0.48, 0.56, 0.68);
uniform float overcast = 0.22;
uniform float dusk = 0.0;
uniform float night = 0.0;
uniform float rain_amt = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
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

// Worley billow ligero para volumen de cumulos andinos
float worley_billow(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float h = hash21(n + g);
			vec2 o = vec2(h, fract(h * 17.31));
			vec2 r = g + o - f;
			md = min(md, dot(r, r));
		}
	}
	return 1.0 - clamp(sqrt(md), 0.0, 1.0);
}

float fbm4(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.04 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = dir.y;
	float h_curve = pow(clamp(elev, 0.0, 1.0), 0.48);

	// 1) Domo de cielo con gradiente Rayleigh + banda atmosferica calida en el horizonte
	vec3 sky_col = mix(horizon_color, top_color, h_curve);
	if (elev < 0.0) {
		sky_col = mix(horizon_color, ground_color, smoothstep(0.0, -0.35, elev));
	}

	// 2) Disco solar y dispersion Mie (atardeceres/amaneceres andinos cinematograficos)
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	float day_vis = clamp(1.0 - night * 1.1, 0.0, 1.0) * (1.0 - overcast * 0.72);
	float mie = pow(sun_dot, 8.0) * (0.20 + dusk * 0.65) + pow(sun_dot, 64.0) * 0.42;
	float disc = smoothstep(0.9988, 0.9997, sun_dot) * 1.8;
	sky_col += sun_color * (mie + disc) * day_vis * smoothstep(-0.08, 0.06, elev);

	// Resplandor horizontal dorado en atardecer/amanecer
	float horizon_glow = exp(-abs(elev) * 7.5) * dusk * (0.42 + 0.55 * pow(sun_dot, 2.0));
	sky_col += vec3(1.0, 0.46, 0.18) * horizon_glow * 0.58 * (1.0 - overcast * 0.55);

	// 3) Estrellas nocturnas integradas en cielo despejado
	if (night > 0.05 && elev > 0.02) {
		vec3 sp = dir * 270.0;
		vec3 cell = floor(sp);
		float h = hash13(cell);
		float star = step(0.9958, h);
		float d = length(fract(sp) - 0.5);
		float twinkle = 0.75 + 0.25 * sin(TIME * 2.4 + h * 90.0);
		float a = star * smoothstep(0.42, 0.06, d) * night * (1.0 - overcast * 0.85) * smoothstep(0.02, 0.22, elev) * twinkle;
		sky_col += vec3(0.86, 0.91, 1.0) * a * 1.35;
	}

	// 4) Tres capas de nubes procedurales animadas (Perlin + Worley) sobre el horizonte
	if (elev > 0.005) {
		float proj = 1.0 / (elev + 0.17);
		vec2 cuv = dir.xz * proj;

		// Capa 1: Cirros altos rapidos
		vec2 uv_hi = cuv * 0.42 + vec2(TIME * 0.0032, TIME * 0.0014);
		float cirrus = fbm4(uv_hi * 1.4);
		float c_hi = smoothstep(0.60 - overcast * 0.16, 0.88, cirrus) * 0.36;

		// Capa 2: Cumulos andinos con volumen (Perlin + Worley)
		vec2 uv_mid = cuv * 0.68 + vec2(TIME * 0.0058, -TIME * 0.0021);
		float perlin_m = fbm4(uv_mid);
		float worley_m = worley_billow(uv_mid * 1.85);
		float shape = mix(perlin_m, worley_m, 0.40);
		float cover_t = mix(0.58, 0.26, clamp(overcast + rain_amt * 0.35, 0.0, 1.0));
		float c_mid = smoothstep(cover_t, cover_t + 0.26, shape);

		// Capa 3: Estratos bajos grises en lluvia/nublado
		vec2 uv_lo = cuv * 1.15 + vec2(-TIME * 0.0045, TIME * 0.0030);
		float c_lo = smoothstep(0.64 - overcast * 0.28, 0.90, fbm4(uv_lo)) * (0.18 + overcast * 0.52);

		// Sombreado 3D aproximado de nube hacia el sol (borde plateado/dorado)
		vec2 sun_off = normalize(sun_dir.xz + vec2(0.0001)) * 0.11;
		float shape_sun = mix(fbm4(uv_mid + sun_off), worley_billow((uv_mid + sun_off) * 1.85), 0.40);
		float self_shadow = clamp((shape - shape_sun) * 2.5 + 0.52, 0.0, 1.0);
		float silver_lining = pow(sun_dot, 6.0) * (1.0 - c_mid * 0.45) * day_vis;

		vec3 c_col = mix(cloud_shadow_color, cloud_lit_color, self_shadow);
		c_col += sun_color * silver_lining * (0.28 + dusk * 0.55);
		c_col = mix(c_col, cloud_shadow_color * 0.72, rain_amt * 0.45);

		float horizon_fade = smoothstep(0.005, 0.16, elev);
		float cloud_alpha = clamp(c_mid * 0.88 + c_hi * (1.0 - c_mid) + c_lo * 0.48, 0.0, 0.92) * horizon_fade;
		sky_col = mix(sky_col, c_col, cloud_alpha);
	}

	COLOR = sky_col;
}
