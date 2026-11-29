shader_type spatial;
render_mode world_vertex_coords, shadows_disabled;
// Wave reading and the lighting model are shared with the Deosai lake.
#include "res://Assets/Ocean/shaders/water_common.gdshaderinc"

group_uniforms surf; // Tourora: foam where the waves meet the cliffs and rocks
// Meters from the nearest cliff or rock, divided by coast_max_distance. Baked from the headland outline.
uniform sampler2D coast_distance : hint_default_white, filter_linear, repeat_disable;
uniform vec2 coast_origin = vec2(-110.0, -75.0);
uniform float coast_size = 220.0;
uniform float coast_max_distance = 32.0;
// How far out from the rock the surf reaches, in meters (wider in rough weather)
uniform float surf_width = 8.0;
uniform sampler2D surf_noise : hint_default_black, filter_linear_mipmap, repeat_enable;
group_uniforms;

void vertex() {
	UV = VERTEX.xz;
	// Tourora: displacement fades out completely by 245 m, where the flat horizon ring takes over
	float distance_factor = 1.0 - smoothstep(150.0, 245.0, length(VERTEX.xz - CAMERA_POSITION_WORLD.xz));

	vec3 displacement = wave_displacement(UV);
	VERTEX += displacement * distance_factor;
	wave_height = displacement.y;
}

void fragment() {
	float dist = length(VERTEX.xz);
	// Read foam and normal information from normal maps.
	vec3 gradient = wave_gradient(UV);

	foam_factor = smoothstep(0.0, 1.0, gradient.z*0.75) * exp(-dist*0.0075);

	// Tourora: surf. Foam piles up against the rock and rolls in toward it in bands, lacy and
	// broken up, heavier on wave crests and in rough weather.
	vec2 coast_uv = (UV - coast_origin) / coast_size;
	float coast = texture(coast_distance, coast_uv).r * coast_max_distance;
	if (any(lessThan(coast_uv, vec2(0.0))) || any(greaterThan(coast_uv, vec2(1.0)))) {
		coast = coast_max_distance;
	}
	float zone = 1.0 - smoothstep(0.0, surf_width * (0.7 + 0.6 * tree_wind), coast);
	float roll_in = sin(coast * 0.9 + TIME * 1.6) * 0.5 + 0.5;
	float lace = texture(surf_noise, UV * 0.08 + vec2(TIME * 0.01, 0.0)).r * 0.6
		+ texture(surf_noise, UV * 0.21 - vec2(0.0, TIME * 0.013)).r * 0.4;
	float crest = clamp(wave_height * 0.4, 0.0, 0.5);
	float surf = zone * zone + zone * (roll_in * 0.6 + crest);
	surf = smoothstep(0.45, 0.75, surf * (0.25 + lace)) * mix(0.6, 1.0, tree_wind);
	foam_factor = max(foam_factor, surf);
	ALBEDO = mix(water_color.rgb, foam_color.rgb, foam_factor);

	gradient *= mix(0.015, normal_strength, exp(-dist*0.0175)); // Blend normal with terrain normal as distance increases.
	NORMAL = (VIEW_MATRIX * vec4(normalize(vec3(-gradient.x, 1.0, -gradient.y)), 0.0)).xyz;

	fresnel = mix(pow(1.0 - dot(VIEW, NORMAL), 5.0*exp(-2.69*roughness)) / (1.0 + 22.7*pow(roughness, 1.5)), 1.0, REFLECTANCE);
	ROUGHNESS = (1.0 - fresnel) * foam_factor + 0.4; // Roughness is proportional to foam/fog amount and fresnel.
}
