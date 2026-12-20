shader_type spatial;
render_mode unshaded, blend_mix;

uniform vec4 core_color : source_color = vec4(1.0, 0.90, 0.48, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.98, 0.82, 1.0);

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float pulse = 0.85 + 0.15 * sin(TIME * 3.5);
	ALBEDO = mix(core_color.rgb, rim_color.rgb, fresnel) * (1.25 * pulse);
	ALPHA = 0.95;
}
