shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Pintura de vehiculo con abolladuras: hasta 6 golpes que hunden la lamina (y la oscurecen).
// Lo crea CarDamage a partir de los materiales del .glb; el aspecto sin golpes es el mismo.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform float metallic = 0.0;
uniform float roughness = 0.6;
uniform vec4 emission : source_color = vec4(0.0);
uniform float emission_energy = 1.0;
uniform vec4 dent_pos[6];   // xyz = lugar del golpe (espacio de la malla), w = radio (0 = sin golpe)
uniform vec4 dent_off[6];   // xyz = cuanto se hunde la lamina
uniform float burn = 0.0;   // 0..1 chamuscado general (carro incendiado)
uniform float glass = 0.0;  // 1 = vidrio (se agrieta/opaca con el dano)
uniform float cracks = 0.0;

varying float v_dent;
varying vec3 v_local;

void vertex() {
	float tot = 0.0;
	for (int i = 0; i < 6; i++) {
		float r = dent_pos[i].w;
		if (r > 0.0) {
			float d = distance(VERTEX, dent_pos[i].xyz);
			float f = smoothstep(r, 0.0, d);
			float n = 0.65 + 0.35 * sin(VERTEX.x * 41.0 + VERTEX.y * 23.0) * sin(VERTEX.z * 37.0 - VERTEX.x * 19.0);
			VERTEX += dent_off[i].xyz * f * n;
			tot += f;
		}
	}
	v_dent = clamp(tot, 0.0, 1.0);
	v_local = VERTEX;
}

void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(tex, UV);
	}
	vec3 col = c.rgb;
	float scrape = v_dent * (0.55 + 0.45 * sin(v_local.x * 53.0 + v_local.z * 47.0));
	col = mix(col, vec3(0.16, 0.15, 0.15) * (0.6 + 0.4 * col), clamp(scrape * 0.85, 0.0, 0.85));
	col = mix(col, vec3(0.03, 0.03, 0.03), burn);
	ALBEDO = col;
	float a = c.a;
	if (glass > 0.5) {
		a = clamp(a + cracks * 0.55, 0.0, 0.92);
		col = mix(col, vec3(0.75, 0.78, 0.8), cracks * 0.35 * (0.5 + 0.5 * sin(v_local.x * 60.0 + v_local.y * 44.0)));
		ALBEDO = col;
	}
	//@ALPHA ALPHA = a;
	METALLIC = metallic * (1.0 - v_dent) * (1.0 - burn);
	ROUGHNESS = mix(roughness, 0.95, max(v_dent, burn));
	EMISSION = emission.rgb * emission_energy;
}
