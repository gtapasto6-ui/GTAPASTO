shader_type spatial;
render_mode cull_disabled;
// Follaje con balanceo por viento (el color por instancia entra por COLOR).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float wetness;
uniform float wind = 1.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float k = max(VERTEX.y - 2.2, 0.0) * 0.045 * wind;
	VERTEX.x += sin(TIME * 1.3 + wp.x * 0.21 + wp.z * 0.17) * k;
	VERTEX.z += cos(TIME * 1.1 + wp.x * 0.17 - wp.z * 0.23) * k * 0.7;
}

void fragment() {
	vec3 t = texture(albedo_tex, UV * 3.0).rgb;
	ALBEDO = t * COLOR.rgb * mix(1.0, 0.78, wetness);
	ROUGHNESS = mix(0.9, 0.62, wetness);
	BACKLIGHT = vec3(0.10, 0.14, 0.06);
	SPECULAR = 0.15;
}
