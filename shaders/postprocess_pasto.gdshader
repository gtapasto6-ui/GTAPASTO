shader_type canvas_item;
// GTA PASTO — Fase 12 (Bloque N1): Postprocesado cinematografico ligero para GL Compatibility.
// Incluye: Bloom controlado (9 o 17 taps en 1 pasada), sharpen adaptativo, split-toning calido/frio,
// sincronizacion atmosferica con DayNight, vineta sutil y grano de pelicula temporal.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform int bloom_quality = 2;          // 0=off, 1=9-tap rapido (BAJO), 2=17-tap dual-ring (MEDIO+)
uniform float bloom_threshold = 0.72;
uniform float bloom_strength = 0.42;
uniform float bloom_radius = 2.4;

uniform float sharpen_strength = 0.22;
uniform float vignette_strength = 0.22;
uniform float vignette_radius = 0.78;
uniform float film_grain_strength = 0.016;

uniform float contrast_boost = 1.07;
uniform float saturation_boost = 1.08;
uniform vec3 shadow_tint : source_color = vec3(0.92, 0.96, 1.06);
uniform vec3 highlight_tint : source_color = vec3(1.05, 1.01, 0.95);

uniform vec3 fog_color : source_color = vec3(0.72, 0.80, 0.88);
uniform float fog_influence = 0.06;
uniform float night_factor = 0.0;
uniform float dusk_factor = 0.0;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 bright_pass(vec3 c, float thresh) {
	float l = luma(c);
	float soft = smoothstep(thresh - 0.14, thresh + 0.24, l);
	return c * soft;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 base = texture(screen_tex, uv).rgb;

	// 1) Sharpen adaptativo barato (unsharp mask 4-tap con clamp anti-halo)
	vec3 col = base;
	if (sharpen_strength > 0.001) {
		vec3 blur4 = (
			texture(screen_tex, uv + vec2(px.x, 0.0)).rgb +
			texture(screen_tex, uv - vec2(px.x, 0.0)).rgb +
			texture(screen_tex, uv + vec2(0.0, px.y)).rgb +
			texture(screen_tex, uv - vec2(0.0, px.y)).rgb
		) * 0.25;
		vec3 detail = clamp(base - blur4, vec3(-0.14), vec3(0.14));
		col = clamp(base + detail * sharpen_strength, vec3(0.0), vec3(2.0));
	}

	// 2) Bloom cinematografico controlado (umbral alto de dia para no quemar el cielo; sensible de noche para faroles)
	if (bloom_quality > 0 && bloom_strength > 0.001) {
		float eff_thresh = mix(bloom_threshold, bloom_threshold - 0.22, night_factor);
		vec3 bsum = bright_pass(base, eff_thresh) * 0.16;
		float wtot = 0.16;
		float r1 = bloom_radius;
		vec2 o1[8] = vec2[](
			vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
			vec2(0.707, 0.707), vec2(-0.707, 0.707), vec2(0.707, -0.707), vec2(-0.707, -0.707)
		);
		for (int i = 0; i < 8; i++) {
			vec3 s = texture(screen_tex, clamp(uv + o1[i] * px * r1 * 2.2, vec2(0.001), vec2(0.999))).rgb;
			bsum += bright_pass(s, eff_thresh) * 0.105;
			wtot += 0.105;
		}
		if (bloom_quality >= 2) {
			float r2 = bloom_radius * 2.6;
			for (int i = 0; i < 8; i++) {
				vec3 s2 = texture(screen_tex, clamp(uv + o1[i] * px * r2 * 2.6, vec2(0.001), vec2(0.999))).rgb;
				bsum += bright_pass(s2, eff_thresh) * 0.065;
				wtot += 0.065;
			}
		}
		vec3 bloom = (bsum / wtot);
		float b_boost = bloom_strength * (1.0 + night_factor * 0.95 + dusk_factor * 0.35);
		col += bloom * b_boost;
	}

	// 3) Color grading secundario: split-toning andino + roll-off suave en altas luces (sin quemar fachadas blancas)
	float lum = clamp(luma(col), 0.0, 1.0);
	vec3 sh_t = mix(shadow_tint, vec3(0.88, 0.93, 1.10), night_factor * 0.6);
	vec3 hi_t = mix(highlight_tint, vec3(1.08, 0.96, 0.84), max(dusk_factor, night_factor * 0.5));
	col *= mix(sh_t, hi_t, smoothstep(0.15, 0.85, lum));

	// Curva de contraste suave alrededor de medios tonos + proteccion de altas luces
	col = max((col - 0.5) * contrast_boost + 0.5, vec3(0.0));
	col = col / (vec3(1.0) + max(col - vec3(0.84), vec3(0.0)) * 0.55);
	float lum2 = luma(col);
	col = mix(vec3(lum2), col, saturation_boost);

	// Velo atmosferico sutil sincronizado con DayNight (mas notorio hacia el horizonte superior)
	float sky_mask = smoothstep(0.62, 0.08, uv.y) * fog_influence;
	col = mix(col, mix(col, fog_color, 0.45), sky_mask);

	// 4) Vineta radial cinematografica
	if (vignette_strength > 0.001) {
		vec2 d = (uv - vec2(0.5)) * vec2(1.18, 1.0);
		float vig = smoothstep(vignette_radius, vignette_radius + 0.52, length(d));
		col *= 1.0 - vig * vignette_strength;
	}

	// 5) Grano de pelicula temporal muy sutil
	if (film_grain_strength > 0.0005) {
		float g = hash12(uv * vec2(1280.0, 720.0) + fract(TIME * 37.3) * 100.0) - 0.5;
		col += vec3(g * film_grain_strength);
	}

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
