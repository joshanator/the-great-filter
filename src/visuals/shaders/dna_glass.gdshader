shader_type spatial;
render_mode blend_mix, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.20, 0.78, 0.96, 0.72);
uniform float glow_energy : hint_range(0.0, 5.0) = 1.2;
uniform float pulse_speed : hint_range(0.0, 8.0) = 0.0;
uniform float wave_boost : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
	float pulse = 1.0;
	if (pulse_speed > 0.01) {
		pulse = 0.75 + 0.35 * sin(TIME * pulse_speed);
	}
	vec3 col = mix(base_color.rgb * 0.42, base_color.rgb * 1.18, fresnel);
	vec3 wave_col = vec3(1.0, 0.92, 0.58) * wave_boost * 0.72;
	ALBEDO = col;
	ROUGHNESS = 0.18;
	METALLIC = 0.08;
	ALPHA = clamp(base_color.a + fresnel * 0.42, 0.18, 0.96);
	EMISSION = (base_color.rgb * (0.24 + fresnel * 0.92) * glow_energy * pulse) + wave_col;
}
