shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 top_color : source_color = vec4(0.32, 0.50, 0.21, 1.0);
uniform vec4 cliff_top_color : source_color = vec4(0.42, 0.28, 0.17, 1.0);
uniform vec4 cliff_bottom_color : source_color = vec4(0.18, 0.12, 0.08, 1.0);
uniform float frost_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float soil_depletion : hint_range(0.0, 1.0) = 0.0;
uniform float irrigated_lush : hint_range(0.0, 1.0) = 0.0;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.0;
uniform float tile_radius : hint_range(0.5, 2.5) = 0.95;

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
	float grain = (hash21(floor(local_pos.xz * 10.0)) - 0.5) * 0.055;
	float is_top = smoothstep(0.50, 0.78, local_nrm.y);
	float dist_norm = length(local_pos.xz) / max(tile_radius, 0.01);

	// Crisp subtle hex-edge bevel shading so adjacent tiles read like a handcrafted diorama
	float edge_shade = 1.0 - smoothstep(0.78, 0.98, dist_norm) * 0.18;

	// Layered terracotta-to-dark-earth cliff strata on vertical sides
	float stratum = smoothstep(-0.95, -0.02, local_pos.y);
	vec3 cliff_col = mix(cliff_bottom_color.rgb, cliff_top_color.rgb, stratum);
	float band = step(0.0, sin(local_pos.y * 16.0)) * 0.035;
	cliff_col += vec3(band, band * 0.8, band * 0.6);

	vec3 surf_col = (top_color.rgb + vec3(grain)) * edge_shade;

	// Age 2+ Canal Irrigation lushness (reclaims arid land & deserts into rich fertile emerald!)
	vec3 lush_col = vec3(0.24, 0.56, 0.28) * edge_shade;
	surf_col = mix(surf_col, lush_col, irrigated_lush * 0.58);

	// Age 2+ Soil Exhaustion parching (dryland over-farmed hexes turn parched cracked ochre)
	vec3 parched_col = vec3(0.54, 0.40, 0.24) * edge_shade;
	surf_col = mix(surf_col, parched_col, soil_depletion * 0.72);

	// Creeping Ice Age / Winter frost shader (only visible when frost_amount > 0.02!)
	float frost_mask = smoothstep(0.05, 0.95, frost_amount + grain * 1.4);
	vec3 snow_col = vec3(0.74, 0.85, 0.94);
	surf_col = mix(surf_col, snow_col, frost_mask * 0.85 * step(0.02, frost_amount));

	// Volcanic winter ash tint
	surf_col = mix(surf_col, vec3(0.18, 0.17, 0.20), ash_amount * 0.65);

	float pulse = 0.88 + 0.12 * sin(TIME * 4.5);
	float rim_ring = smoothstep(0.68, 0.95, dist_norm);
	float hl = highlight_strength * is_top;
	vec3 final_albedo = mix(cliff_col, surf_col, is_top);
	// Crisp luminous perimeter highlight with gentle center tint so terrain & 3D buildings stay razor-sharp!
	final_albedo = mix(final_albedo, highlight_color.rgb, hl * (0.14 + rim_ring * 0.54) * pulse);

	ALBEDO = final_albedo;
	ROUGHNESS = mix(0.92, 0.50, frost_mask * is_top * step(0.02, frost_amount));
	METALLIC = 0.0;
	EMISSION = highlight_color.rgb * hl * (0.05 + rim_ring * 0.42) * pulse;
}
