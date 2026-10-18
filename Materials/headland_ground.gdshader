shader_type spatial;

// Grass and dirt on top are projected from above in world space, and the cliff
// rock is projected from the side, so the CSG mesh's own UVs don't matter.

uniform sampler2D grass_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_rough : hint_roughness_gray, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_rough : hint_roughness_gray, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_rough : hint_roughness_gray, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_height : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_height : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_rough : hint_roughness_gray, repeat_enable, filter_linear_mipmap_anisotropic;

// How much snow has settled, 0 to 1. SnowCover raises it while it snows and lowers it as it melts.
global uniform float snow_cover;

// Meters covered by one repeat of each texture
uniform float grass_tile = 4.0;
uniform float dirt_tile = 3.0;
uniform float rock_tile = 10.0;
uniform float snow_tile = 6.0;
// snow_02 is a mid grey; this lifts it to the brightness of fresh snow
uniform float snow_brightness = 1.3;
// snow_02 has dark cracks in it; below 1 this flattens them toward its average grey
uniform float snow_contrast = 0.45;
// Pulls the reddish cliff_side rock toward the tan mudstone of the reference
uniform vec3 rock_tint : source_color = vec3(1.0, 0.92, 0.78);
// Bare dirt around the lighthouse fades into grass by this distance
uniform float dirt_radius = 34.0;
// Grass004's roughness map is glossy (around 0.26), which mirrors the sky. Remap it into a matte range.
uniform float grass_roughness_min = 0.85;
// Specular strength on the grass; the default 0.5 gives a sky-colored sheen
uniform float grass_specular = 0.2;

group_uniforms realism;
// Height blending: dirt settles into the low spots between grass instead of a soft crossfade.
// Smaller is a sharper edge.
uniform float height_blend_depth = 0.15;
// Anti-tiling: each texture is also sampled rotated at this many times its size, and noise
// picks between the two, so repeats never line up. Far ground leans on the larger sample.
uniform float tiling_break_scale = 3.7;
// Macro variation: brightness and warmth that shift over tens of meters
uniform float macro_strength = 0.22;
uniform vec3 macro_warm : source_color = vec3(1.08, 1.02, 0.82);
// Where the tall grass grows, in meters from the lighthouse (matches the grass PlantSpawn)
uniform float tall_grass_start = 20.0;
uniform float tall_grass_full = 30.0;
// Ground under the tall grass darkens toward the grass roots, so gaps read as dense growth
uniform float under_grass_amount = 0.55;
uniform vec3 under_grass_color : source_color = vec3(0.10, 0.12, 0.04);
group_uniforms;

varying vec3 world_pos;
varying vec3 world_normal;

// Normal maps may be stored as two channels, so rebuild Z
vec3 unpack_normal(vec4 c) {
	vec2 xy = c.rg * 2.0 - 1.0;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

vec2 rotate2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

const float BREAK_ANGLE = 0.6;

vec2 break_uv(vec2 uv) {
	return rotate2(uv, BREAK_ANGLE) / tiling_break_scale + 0.31;
}

// Each texture read twice: at its normal size, and rotated and larger, mixed by t.
// One helper per texture kind, since Godot needs every texture passed to a function
// to share the same filter and hint.
vec3 tiled_color(sampler2D tex, vec2 uv, float t) {
	return mix(texture(tex, uv).rgb, texture(tex, break_uv(uv)).rgb, t);
}

float tiled_rough(sampler2D tex, vec2 uv, float t) {
	return mix(texture(tex, uv).r, texture(tex, break_uv(uv)).r, t);
}

float tiled_height(sampler2D tex, vec2 uv, float t) {
	return mix(texture(tex, uv).r, texture(tex, break_uv(uv)).r, t);
}

vec3 tiled_normal(sampler2D tex, vec2 uv, float t) {
	vec3 a = unpack_normal(texture(tex, uv));
	vec3 b = unpack_normal(texture(tex, break_uv(uv)));
	b.xy = rotate2(b.xy, -BREAK_ANGLE);
	return normalize(mix(a, b, t));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Top: grass and dirt, more dirt near the building
	vec2 grass_uv = world_pos.xz / grass_tile;
	vec2 dirt_uv = world_pos.xz / dirt_tile;
	float far = smoothstep(15.0, 60.0, length(world_pos - CAMERA_POSITION_WORLD));
	float tile_mix = clamp(smoothstep(0.3, 0.7, texture(noise, world_pos.xz * 0.013).r) * 0.6 + far * 0.4, 0.0, 1.0);

	float patches = texture(noise, world_pos.xz * 0.02).r;
	float near = 1.0 - smoothstep(dirt_radius * 0.6, dirt_radius, length(world_pos.xz));
	float mask = smoothstep(0.45, 0.6, patches + 0.2 - near * 0.5);
	// Height blend: whichever surface sits higher wins near the edge of the mask
	float hg = tiled_height(grass_height, grass_uv, tile_mix) + mask;
	float hd = tiled_height(dirt_height, dirt_uv, tile_mix) + (1.0 - mask);
	float top_level = max(hg, hd) - height_blend_depth;
	float wg = max(hg - top_level, 0.0);
	float wd = max(hd - top_level, 0.0);
	float grass = wg / max(wg + wd, 0.0001);

	vec3 top_albedo = mix(tiled_color(dirt_albedo, dirt_uv, tile_mix), tiled_color(grass_albedo, grass_uv, tile_mix), grass);
	float grass_r = mix(grass_roughness_min, 1.0, tiled_rough(grass_rough, grass_uv, tile_mix));
	float top_rough = mix(tiled_rough(dirt_rough, dirt_uv, tile_mix), grass_r, grass);
	vec3 tn = mix(tiled_normal(dirt_normal, dirt_uv, tile_mix), tiled_normal(grass_normal, grass_uv, tile_mix), grass);
	vec3 top_n = normalize(vec3(tn.x, tn.z, tn.y));

	// Macro variation over three large scales, so wide areas never look stamped
	float macro = texture(noise, world_pos.xz * 0.004).r * 0.5
		+ texture(noise, world_pos.xz * 0.017 + 0.5).r * 0.3
		+ texture(noise, world_pos.xz * 0.061 + 0.2).r * 0.2;
	top_albedo *= mix(vec3(1.0 - macro_strength), macro_warm * (1.0 + macro_strength), macro);

	// Under the tall grass the ground sits in the blades' shade
	float cover = smoothstep(tall_grass_start, tall_grass_full, length(world_pos.xz)) * grass;
	top_albedo = mix(top_albedo, under_grass_color, cover * under_grass_amount);

	// Sides: rock projected along X and Z, blended by which way the face points
	vec3 w = abs(world_normal);
	vec2 blend = vec2(w.x, w.z) / max(w.x + w.z, 0.0001);
	vec2 uv_x = world_pos.zy / rock_tile;
	vec2 uv_z = world_pos.xy / rock_tile;
	vec3 side_albedo = (texture(rock_albedo, uv_x).rgb * blend.x + texture(rock_albedo, uv_z).rgb * blend.y) * rock_tint;
	float side_rough = texture(rock_rough, uv_x).r * blend.x + texture(rock_rough, uv_z).r * blend.y;
	vec3 nx = unpack_normal(texture(rock_normal, uv_x));
	vec3 nz = unpack_normal(texture(rock_normal, uv_z));
	vec3 side_n = normalize(vec3(sign(world_normal.x) * nx.z, nx.y, nx.x) * blend.x
		+ vec3(nz.x, nz.y, sign(world_normal.z) * nz.z) * blend.y);

	// Snow settles in the low spots between the grass first, then spreads in patches until it
	// covers the whole top by a snow_cover of about 0.8. It never sticks to the cliff faces.
	vec2 snow_uv = world_pos.xz / snow_tile;
	float ground_height = mix(tiled_height(dirt_height, dirt_uv, tile_mix), tiled_height(grass_height, grass_uv, tile_mix), grass);
	float snow_order = texture(noise, world_pos.xz * 0.05).r * 0.6 + ground_height * 0.4;
	float snow = smoothstep(-0.08, 0.08, snow_cover * 1.3 - snow_order) * step(0.001, snow_cover);
	snow *= smoothstep(0.75, 0.95, world_normal.y);
	vec3 snow_n = tiled_normal(snow_normal, snow_uv, tile_mix);
	top_albedo = mix(top_albedo, mix(vec3(0.65), tiled_color(snow_albedo, snow_uv, tile_mix), snow_contrast) * snow_brightness, snow);
	top_rough = mix(top_rough, tiled_rough(snow_rough, snow_uv, tile_mix), snow);
	top_n = normalize(mix(top_n, vec3(snow_n.x, snow_n.z, snow_n.y), snow));

	float up = smoothstep(0.6, 0.9, world_normal.y);
	ALBEDO = mix(side_albedo, top_albedo, up);
	ROUGHNESS = mix(side_rough, top_rough, up);
	SPECULAR = mix(0.5, mix(grass_specular, 0.5, snow), grass * up);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(side_n, top_n, up), 0.0)).xyz);
}
