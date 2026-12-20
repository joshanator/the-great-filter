shader_type spatial;
render_mode blend_mix, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.24, 0.74, 0.78, 0.92);
uniform vec4 deep_color : source_color = vec4(0.11, 0.44, 0.58, 0.96);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float frost_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_pos;

void vertex() {
	float wave = sin(VERTEX.x * 4.5 + TIME * 2.2) * cos(VERTEX.z * 4.0 + TIME * 1.8) * 0.022;
	VERTEX.y += wave * (1.0 - frost_amount * 0.85);
	v_pos = VERTEX;
}

void fragment() {
	float ripple = sin(v_pos.x * 7.5 + TIME * 2.6) * cos(v_pos.z * 6.5 - TIME * 2.0);
	float dist_edge = length(v_pos.xz);
	float foam = smoothstep(0.68, 0.94, dist_edge + ripple * 0.07);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, 0.5 + ripple * 0.25);
	water = mix(water, foam_color.rgb, foam * 0.65);

	// Freeze river/coast surface during severe Ice Age!
	vec3 ice = vec3(0.76, 0.91, 0.99);
	ALBEDO = mix(water, ice, frost_amount * 0.82);
	ROUGHNESS = mix(0.14, 0.28, frost_amount);
	SPECULAR = 0.75;
	ALPHA = mix(0.92, 0.98, frost_amount);
}
