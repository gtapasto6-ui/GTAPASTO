shader_type spatial;
// Montanas de Pasto (Galeras y cerros). Sin sombras ni niebla del motor: la luz, la bruma por distancia,
// la neblina del valle y las nubes sobre las cumbres se calculan aqui (barato, 1 textura).
render_mode unshaded, fog_disabled, cull_disabled;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 map_rect = vec4(-22000.0, -20000.0, 42000.0, 34000.0);   // x0, z0, ancho, alto (m)
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.3);            // hacia el sol
uniform vec3 sun_col : source_color = vec3(1.0);       // color * energia
uniform vec3 moon_dir = vec3(-0.4, 0.8, 0.3);
uniform vec3 moon_col : source_color = vec3(0.0);
uniform vec3 amb_col : source_color = vec3(0.5);
uniform vec3 haze_col : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 cloud_col : source_color = vec3(0.8);
uniform float haze_dist = 26000.0;     // distancia a la que la bruma llega a ~60 %
uniform float mist = 0.4;              // neblina en el fondo del valle (0..1)
uniform float cloud_base = 1650.0;     // altura (m sobre la Plaza) donde empiezan las nubes
uniform float cloud_cover = 0.6;       // 0..1

varying vec3 wpos;
varying vec3 wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = (wpos.xz - map_rect.xy) / map_rect.zw;
	vec3 alb = texture(albedo_map, uv).rgb;
	float dist = length(wpos - CAMERA_POSITION_WORLD);

	// detalle fino solo de cerca (la textura pintada tiene ~20 m por pixel)
	float nd = 1.0 - smoothstep(500.0, 3500.0, dist);
	if (nd > 0.0) {
		float n1 = vnoise(wpos.xz * 0.05);
		float n2 = vnoise(wpos.xz * 0.23);
		alb *= 1.0 + nd * ((n1 - 0.5) * 0.45 + (n2 - 0.5) * 0.30);
	}

	// luz: sol + luna + ambiente (con algo mas de cielo en las caras que miran arriba)
	vec3 N = normalize(wnorm);
	float sd = clamp(dot(N, normalize(sun_dir)), 0.0, 1.0);
	float md = clamp(dot(N, normalize(moon_dir)), 0.0, 1.0);
	vec3 lit = alb * (amb_col * (0.72 + 0.28 * N.y) + sun_col * sd + moon_col * md);

	// nubes que se posan sobre las cumbres y laderas altas
	float cn = fbm(wpos.xz * 0.00028 + vec2(TIME * 0.004, TIME * 0.0016));
	float base = cloud_base + (cn - 0.5) * 520.0;
	float cm = smoothstep(base, base + 300.0, wpos.y) * cloud_cover;
	// jirones de nube mas bajos pegados a la ladera
	float wisp = fbm(wpos.xz * 0.0009 + vec2(-TIME * 0.006, TIME * 0.002));
	float low = smoothstep(0.52, 0.78, wisp) * smoothstep(base - 520.0, base - 120.0, wpos.y) * cloud_cover * 0.55;
	cm = clamp(cm + low * (1.0 - cm), 0.0, 1.0);
	vec3 col = mix(lit, cloud_col * (0.88 + 0.2 * fbm(wpos.xz * 0.0016 + 5.0)), cm * 0.93);

	// bruma por distancia (menos densa en lo alto) + neblina del fondo del valle
	float hz = 1.0 - exp(-pow(dist / haze_dist, 1.35));
	hz *= 1.0 - 0.35 * smoothstep(250.0, 1500.0, wpos.y);
	float vm = mist * exp(-max(wpos.y, 0.0) / 260.0) * smoothstep(1500.0, 7000.0, dist);
	hz = clamp(hz + vm * (1.0 - hz), 0.0, 0.93);
	col = mix(col, haze_col, hz);

	ALBEDO = col;
}
