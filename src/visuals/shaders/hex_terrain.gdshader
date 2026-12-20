shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 top_color : source_color = vec4(0.42, 0.62, 0.30, 1.0);
uniform vec4 cliff_top_color : source_color = vec4(0.48, 0.34, 0.22, 1.0);
uniform vec4 cliff_bottom_color : source_color = vec4(0.24, 0.17, 0.12, 1.0);
uniform float frost_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;
varying vec3 local_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	local_pos = VERTEX;
	local_nrm = NORMAL;
}

void fragment() {
	float grain = (hash21(floor(local_pos.xz * 12.0)) - 0.5) * 0.06;
	float is_top = smoothstep(0.45, 0.72, local_nrm.y);

	// Layered earthy cliff sides for that tactile floating diorama look
	float stratum = smoothstep(-0.75, 0.05, local_pos.y);
	vec3 cliff_col = mix(cliff_bottom_color.rgb, cliff_top_color.rgb, stratum);
	cliff_col += sin(local_pos.y * 22.0) * 0.025;

	vec3 surf_col = top_color.rgb + vec3(grain);

	// Creeping Ice Age frost shader on top surfaces
	float frost_mask = clamp(frost_amount * 1.25 + grain * 2.5, 0.0, 1.0);
	vec3 snow_col = vec3(0.86, 0.93, 0.99);
	surf_col = mix(surf_col, snow_col, frost_mask * 0.88);

	// Volcanic winter ash tint
	surf_col = mix(surf_col, vec3(0.22, 0.21, 0.24), ash_amount * 0.65);

	vec3 final_albedo = mix(cliff_col, surf_col, is_top);
	final_albedo = mix(final_albedo, highlight_color.rgb, highlight_strength * is_top * 0.55);

	ALBEDO = final_albedo;
	ROUGHNESS = mix(0.88, 0.42, frost_mask * is_top);
	METALLIC = 0.0;
	EMISSION = highlight_color.rgb * highlight_strength * is_top * 0.42;
}
