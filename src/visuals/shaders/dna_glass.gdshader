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
	vec3 col = mix(base_color.rgb * 0.45, base_color.rgb * 1.25, fresnel);
	vec3 wave_col = vec3(1.0, 0.94, 0.65) * wave_boost;
	ALBEDO = col;
	ROUGHNESS = 0.14;
	METALLIC = 0.1;
	ALPHA = clamp(base_color.a + fresnel * 0.45, 0.18, 0.98);
	EMISSION = (base_color.rgb * (0.45 + fresnel * 1.15) * glow_energy * pulse) + wave_col;
}
