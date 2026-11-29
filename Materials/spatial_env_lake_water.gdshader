shader_type spatial;
render_mode world_vertex_coords, shadows_disabled, blend_mix, depth_draw_always, cull_back;

// Deosai's Sheosar Lake (Tourora). Small FFT waves from GodotOceanWaves (the shared wave reading and
// lighting in water_common.gdshaderinc), on see-through water: clear in the shallows, darker as it
// deepens, fading out onto the bank, with a broken foam line where it laps at the shore.
// The mesh is the camera-following ocean clipmap plus ring (Scripts/ocean.gd); everything outside
// lake_half_size is discarded, because the plateau dips below the water line beyond the basin.
// Target: Forward+, desktop. Transparent pass: one depth read, two noise reads, plus the cascades.

#include "res://Assets/Ocean/shaders/water_common.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

group_uniforms lake;
uniform vec3 shallow_color : source_color = vec3(0.18, 0.27, 0.24);
uniform vec3 deep_color : source_color = vec3(0.02, 0.06, 0.09);
// Water this deep, in meters, looks fully deep
uniform float clear_depth : hint_range(0.1, 20.0) = 3.0;
// Water exists only within this many meters of the scene origin on X and Z (the basin the
// terrain build keeps above the water line)
uniform vec2 lake_half_size = vec2(690.0, 740.0);
group_uniforms;

group_uniforms shore;
// Water shallower than this (m) fades to clear, so the lake meets the bank without a hard line
uniform float edge_fade_depth : hint_range(0.0, 1.0) = 0.12;
// Depth (m) the foam band reaches out to in calm weather; the wind widens it
uniform float foam_depth : hint_range(0.0, 2.0) = 0.35;
// Small laps running up the bank: waves per meter of depth, and how fast they come in
uniform float lap_frequency : hint_range(0.0, 60.0) = 18.0;
uniform float lap_speed : hint_range(0.0, 5.0) = 1.2;
uniform sampler2D shore_noise : hint_default_black, filter_linear_mipmap, repeat_enable;
group_uniforms;

// Displacement fades out by this distance (m) from the camera, where the flat ring takes over
const float WAVE_FADE_START = 150.0;
const float WAVE_FADE_END = 245.0;
// Water's base roughness under the foam
const float WATER_ROUGHNESS = 0.3;

void vertex() {
	UV = VERTEX.xz;
	float distance_factor = 1.0 - smoothstep(WAVE_FADE_START, WAVE_FADE_END, length(VERTEX.xz - CAMERA_POSITION_WORLD.xz));
	vec3 displacement = wave_displacement(UV);
	VERTEX += displacement * distance_factor;
	wave_height = displacement.y;
}

void fragment() {
	if (any(greaterThan(abs(UV), lake_half_size))) {
		discard;
	}
	float dist = length(VERTEX.xz);
	vec3 gradient = wave_gradient(UV);
	foam_factor = smoothstep(0.0, 1.0, gradient.z*0.75) * exp(-dist*0.0075);

	// The ground already drawn behind this point: its distance along the view (for the color)
	// and how far below the surface it lies in world height (for the shore, so the bands keep
	// their width at grazing angles)
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 ground_view = ground.xyz / ground.w;
	float water_depth = max(VERTEX.z - ground_view.z, 0.0);
	float ground_y = (INV_VIEW_MATRIX * vec4(ground_view, 1.0)).y;
	float surface_y = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
	float shore_depth = max(surface_y - ground_y, 0.0);

	// Shore foam: a band that widens with the wind, pulsing as small laps run in, broken into lace
	float lap = sin(shore_depth * lap_frequency - TIME * lap_speed) * 0.5 + 0.5;
	float lace = texture(shore_noise, UV * 0.15 + vec2(TIME * 0.01, 0.0)).r * 0.6
		+ texture(shore_noise, UV * 0.4 - vec2(0.0, TIME * 0.013)).r * 0.4;
	float band = 1.0 - smoothstep(0.0, foam_depth * (0.6 + tree_wind), shore_depth);
	float shore_foam = smoothstep(0.3, 0.7, band * mix(0.4, 1.0, lap) * (0.4 + lace));
	foam_factor = max(foam_factor, shore_foam);

	float deep = clamp(water_depth / clear_depth, 0.0, 1.0);
	ALBEDO = mix(mix(shallow_color, deep_color, deep), foam_color.rgb, foam_factor);

	gradient *= mix(0.015, normal_strength, exp(-dist*0.0175)); // Blend normal with terrain normal as distance increases.
	NORMAL = (VIEW_MATRIX * vec4(normalize(vec3(-gradient.x, 1.0, -gradient.y)), 0.0)).xyz;

	fresnel = mix(pow(1.0 - dot(VIEW, NORMAL), 5.0*exp(-2.69*roughness)) / (1.0 + 22.7*pow(roughness, 1.5)), 1.0, REFLECTANCE);
	ROUGHNESS = (1.0 - fresnel) * foam_factor + WATER_ROUGHNESS;
	ALPHA = mix(mix(0.5, 0.96, deep), 0.9, foam_factor) * smoothstep(0.0, edge_fade_depth, shore_depth);
}
