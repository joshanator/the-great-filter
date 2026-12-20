shader_type spatial;
render_mode blend_mix, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.56, 0.64, 0.94);
uniform vec4 deep_color : source_color = vec4(0.06, 0.30, 0.46, 0.98);
uniform vec4 foam_color : source_color = vec4(0.78, 0.92, 0.96, 1.0);
uniform float frost_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_pos;

void vertex() {
	float wave = sin(VERTEX.x * 4.5 + TIME * 2.2) * cos(VERTEX.z * 4.0 + TIME * 1.8) * 0.016;
	VERTEX.y += wave * (1.0 - frost_amount * 0.85);
	v_pos = VERTEX;
}

void fragment() {
	float ripple = sin(v_pos.x * 8.0 + TIME * 2.4) * cos(v_pos.z * 7.0 - TIME * 1.9);
	float dist_edge = length(v_pos.xz);
	float foam = smoothstep(0.68, 0.92, dist_edge + ripple * 0.06);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, 0.45 + ripple * 0.22);
	water = mix(water, foam_color.rgb, foam * 0.55);

	vec3 ice = vec3(0.68, 0.84, 0.95);
	ALBEDO = mix(water, ice, frost_amount * 0.80 * step(0.02, frost_amount));
	ROUGHNESS = mix(0.18, 0.32, frost_amount);
	SPECULAR = 0.55;
	ALPHA = mix(0.94, 0.99, frost_amount);
}
