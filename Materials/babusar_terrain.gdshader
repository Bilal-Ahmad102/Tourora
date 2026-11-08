shader_type spatial;
render_mode world_vertex_coords;

// Ground of Babusar Top. BabusarTerrain draws flat grid chunks; this lifts each vertex to the
// real height in height_map and paints the ground from the masks made by build_terrain.py:
// asphalt on the N-15, wet mud and puddles on the parking area, gravel and dirt on tracks, water,
// snow on the far ridges, rock slabs and cliffs on steep ground, bare soil strewn with shale on top
// of the pass and yellow-green alpine meadow lower down.

// Heights for this chunk's grid, centered on the pass
uniform sampler2D height_map : filter_nearest, repeat_disable;
uniform float height_spacing = 2.0;
uniform int height_res = 1025;
// How far chunk skirts hang below the ground
uniform float skirt_depth = 6.0;
// 0 near, 1 mid, 2 far
uniform int ring = 0;
// The camera, set each frame by BabusarTerrain. Ground sinks below it with the curve of the earth.
uniform vec3 view_origin = vec3(0.0);

// near_splat_a: road, dirt and water distance in 0.1 m. near_splat_b: snow, rock, grass, slate.
uniform sampler2D near_splat_a : filter_linear, repeat_disable;
uniform sampler2D near_splat_b : filter_linear, repeat_disable;
// mid_splat: snow, rock, dirt distance in m, water distance in m. mid_road: road distance in 0.25 m.
uniform sampler2D mid_splat : filter_linear, repeat_disable;
uniform sampler2D mid_road : filter_linear, repeat_disable;
// far_splat and horizon_splat: snow, rock
uniform sampler2D far_splat : filter_linear, repeat_disable;
uniform sampler2D horizon_splat : filter_linear, repeat_disable;
uniform float near_spacing = 2.0;
uniform float mid_spacing = 16.0;
uniform float mid_road_spacing = 4.0;
uniform float far_spacing = 128.0;
uniform float horizon_spacing = 1024.0;

// Grass close up, the alpine meadow (moss, grass and grit) and a drone scan of a stony meadow
// that repeats only every 90 m, for the middle distance
uniform sampler2D grass_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slope_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// Rock slabs seen from above, and rock faces for cliffs
uniform sampler2D outcrop_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D outcrop_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// Dusty soil strewn with flat shale stones, on top of the pass
uniform sampler2D slate_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slate_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

// Weather snow, 0 to 1, from SnowCover
global uniform float snow_cover;

group_uniforms look;
// Meters covered by one repeat of each texture
uniform float grass_tile = 3.0;
uniform float meadow_tile = 12.0;
uniform float slope_tile = 70.0;
uniform float outcrop_tile = 28.0;
uniform float cliff_tile = 6.0;
uniform float gravel_tile = 2.5;
uniform float dirt_tile = 4.0;
uniform float snow_tile = 6.0;
uniform float asphalt_tile = 5.0;
uniform float slate_tile = 5.0;
// Fine grit and pebbles over the bare ground and mud close to the camera, meters per repeat
uniform float micro_tile = 0.9;
uniform float micro_strength = 0.6;
uniform float road_half_width = 3.5;
// Close-up grass texture mixed into the meadow near the camera
uniform float grass_detail = 0.35;
// Meadow color shifts: greener in the hollows, browner and drier on open ridges
uniform vec3 meadow_tint : source_color = vec3(0.86, 0.92, 0.8);
uniform vec3 dry_tint : source_color = vec3(0.96, 0.9, 0.76);
// Meadow color near streams and the lake, where the ground stays wet and green. It takes over
// from meadow_tint and dry_tint within wet_reach meters of water; 0 turns it off.
uniform vec3 wet_tint : source_color = vec3(0.86, 0.92, 0.8);
uniform float wet_reach = 0.0;
uniform vec3 rock_tint : source_color = vec3(0.8, 0.8, 0.82);
uniform vec3 scree_tint : source_color = vec3(0.62, 0.6, 0.58);
uniform vec3 dirt_tint : source_color = vec3(0.8, 0.75, 0.7);
uniform vec3 gravel_tint : source_color = vec3(0.66, 0.63, 0.6);
uniform vec3 slate_tint : source_color = vec3(0.8, 0.77, 0.74);
// Trampled mud on the parking area: darker where wet, with puddles in the low spots
uniform vec3 mud_tint : source_color = vec3(0.8, 0.8, 0.82);
uniform float puddles = 0.5;
uniform vec3 water_color : source_color = vec3(0.08, 0.14, 0.17);
// Streams and rivers: cobble banks this many meters wide along them, wet dark stones at the
// water's edge, a stony bed showing through and ripples on the water. 0 turns all of it off.
uniform float bank_reach = 0.0;
// Height above the map's base below which the stream look fades out, so the lake shore, which
// sits at its own water line, keeps its grass
uniform float bank_min_height = -1000000.0;
// Meters per repeat of the gravel texture on banks: larger than gravel_tile, so stones read as cobbles
uniform float cobble_tile = 7.5;
// Brightness of the stones right at the water's edge, where they're wet
uniform float wet_darken = 0.55;
// How much of the stony bed shows through stream water
uniform float stream_clarity = 0.45;
// Ripples on stream water: meters per repeat, drift in meters per second, and how far they tilt the surface
uniform float stream_ripple_tile = 1.5;
uniform float stream_ripple_speed = 0.3;
uniform float stream_ripple_strength = 0.015;
// Meters from a painted stream line that read as water. The terrain stores water distance on a
// coarse grid, so narrow rivers break into specks at the default 1.0
uniform float stream_width = 1.0;
// The Chilas side, north of the pass, lies in the rain shadow: bare brown earth and scree with
// little grass. Dryness rises from dry_start to dry_full meters north of the pass.
uniform float dry_start = 30.0;
uniform float dry_full = -700.0;
uniform vec3 earth_tint : source_color = vec3(0.64, 0.58, 0.52);
uniform float pass_elevation = 4167.7;
// How much of the shale rule for the top of the pass applies past the near grid (0 on maps
// without a pass)
uniform float slate_far_amount = 1.0;
group_uniforms;

group_uniforms far_grass;
// Paints the meadow as wind-rippled grass seen from afar, where the grass blades have faded out.
// 0 (the default) turns it all off, and the ground reads no extra texture. Paths, banks, water,
// rock and snow are painted over it.
uniform float far_grass : hint_range(0.0, 1.0) = 0.0;
// The grass blades' wind: set far_wind_noise, far_wind_direction and far_gust_scale to the grass
// material's wind_noise, wind_direction and gust_scale, and BabusarGrass.sync_terrain_wind feeds
// far_gust_phase, so the gusts here line up with the blades.
uniform sampler2D far_wind_noise : repeat_enable, filter_linear;
uniform vec2 far_wind_direction = vec2(1.0, 0.35);
uniform float far_gust_scale = 0.025;
uniform float far_gust_phase = 0.0;
// Distances from the camera over which the grass color takes over from the ground texture. It
// should be fully in by the distance where the blades are gone.
uniform float far_grass_start = 40.0;
uniform float far_grass_end = 70.0;
// Colors to match the blades' tip_color and dry_tip_color
uniform vec3 far_grass_color : source_color = vec3(0.4, 0.55, 0.17);
uniform vec3 far_grass_dry_color : source_color = vec3(0.66, 0.62, 0.32);
// How much the dry color shows across the dry patches of the plain
uniform float far_dryness = 0.6;
// How much a gust brightens the grass, like the blades' gust_sheen
uniform float far_gust_sheen = 0.12;
// The gust bands fade out between these distances, where they would shrink to specks
uniform float far_gust_fade_start = 300.0;
uniform float far_gust_fade_end = 1500.0;
group_uniforms;

const float EARTH_RADIUS = 7.4e6;

varying vec3 world_pos;

float fetch_h(ivec2 p) {
	return texelFetch(height_map, clamp(p, ivec2(0), ivec2(height_res - 1)), 0).r;
}

float height_at(vec2 xz) {
	vec2 p = (xz + height_spacing * float(height_res - 1) * 0.5) / height_spacing;
	vec2 i = floor(p);
	vec2 f = p - i;
	ivec2 c = ivec2(i);
	return mix(mix(fetch_h(c), fetch_h(c + ivec2(1, 0)), f.x),
		mix(fetch_h(c + ivec2(0, 1)), fetch_h(c + ivec2(1, 1)), f.x), f.y);
}

vec3 ground_normal(vec2 xz, float e) {
	float hx = height_at(xz + vec2(e, 0.0)) - height_at(xz - vec2(e, 0.0));
	float hz = height_at(xz + vec2(0.0, e)) - height_at(xz - vec2(0.0, e));
	return normalize(vec3(-hx, 2.0 * e, -hz));
}

// UV of the texel centers of a square grid centered on the pass
vec2 grid_uv(vec2 xz, float spacing, float res) {
	return ((xz + spacing * (res - 1.0) * 0.5) / spacing + 0.5) / res;
}

vec3 unpack_normal(vec4 c) {
	vec2 xy = c.rg * 2.0 - 1.0;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

// Each texture is also read rotated and 3.7 times larger, mixed by noise, so repeats never line up
vec2 break_uv(vec2 uv) {
	return mat2(vec2(0.825, 0.565), vec2(-0.565, 0.825)) * uv / 3.7 + 0.31;
}

vec3 tiled(sampler2D tex, vec2 uv, float t) {
	return mix(texture(tex, uv).rgb, texture(tex, break_uv(uv)).rgb, t);
}

vec3 tiled_n(sampler2D tex, vec2 uv, float t) {
	return normalize(mix(unpack_normal(texture(tex, uv)), unpack_normal(texture(tex, break_uv(uv))), t));
}

void vertex() {
	vec2 xz = VERTEX.xz;
	float h = height_at(xz);
	world_pos = vec3(xz.x, h, xz.y);
	float d = length(xz - view_origin.xz);
	VERTEX.y = h - d * d / (2.0 * EARTH_RADIUS) - UV2.x * skirt_depth;
	NORMAL = ground_normal(xz, height_spacing);
}

void fragment() {
	vec2 xz = world_pos.xz;
	float dist = length(world_pos - view_origin);
	vec3 n = ground_normal(xz, height_spacing);
	float slope = 1.0 - n.y;
	float elevation = world_pos.y + pass_elevation;
	float macro = texture(noise, xz * 0.0031).r * 0.55 + texture(noise, xz * 0.013 + 0.4).r * 0.3 + texture(noise, xz * 0.05 + 0.7).r * 0.15;
	float dryness = smoothstep(0.35, 0.7, texture(noise, xz * 0.0017 + 0.13).r * 0.7 + macro * 0.3);

	// Masks from the finest grid that has them. Near the edge of each grid they fade into the
	// next grid's, so no seam shows where one ends.
	float edge = max(abs(xz.x), abs(xz.y));
	float lush_slope = 1.0 - smoothstep(0.1, 0.5, slope);
	// Past the near grid, slate follows the rule in build_terrain.py without its hollows
	// and only around the pass; farther off, high ground is scree and rock
	float slate_far = smoothstep(-120.0, -20.0, world_pos.y + (macro - 0.5) * 160.0) * (1.0 - smoothstep(1200.0, 2500.0, length(xz))) * slate_far_amount;
	// Outer masks: snow, rock, dirt distance, water distance
	vec4 outer = vec4(0.0, 0.0, 99.0, 99.0);
	float outer_road = 99.0;
	float near_half = near_spacing * 512.0;
	float mid_half = mid_spacing * 512.0;
	float far_half = far_spacing * 512.0;
	if (edge > near_half - 250.0) {
		vec2 hf = texture(horizon_splat, grid_uv(xz, horizon_spacing, 1025.0)).rg;
		outer = vec4(hf, 99.0, 99.0);
		if (edge < far_half) {
			vec2 f = texture(far_splat, grid_uv(xz, far_spacing, 1025.0)).rg;
			outer = mix(vec4(f, 99.0, 99.0), outer, smoothstep(far_half - 15000.0, far_half - 500.0, edge));
		}
		if (edge < mid_half) {
			vec4 m = texture(mid_splat, grid_uv(xz, mid_spacing, 1025.0));
			vec4 mid = vec4(m.r, m.g, m.b * 255.0, m.a * 255.0);
			outer = mix(mid, outer, smoothstep(mid_half - 2000.0, mid_half - 100.0, edge));
			if (edge < mid_road_spacing * 1024.0) {
				outer_road = texture(mid_road, grid_uv(xz, mid_road_spacing, 2049.0)).r * 63.75;
			}
		}
	}
	float snow = outer.x;
	float rock = outer.y;
	float dirt_d = outer.z;
	float water_d = outer.w;
	float road_d = outer_road;
	float lush = lush_slope;
	float slate = slate_far;
	if (edge < near_half) {
		vec2 uv = grid_uv(xz, near_spacing, 1025.0);
		vec4 a = texture(near_splat_a, uv);
		vec4 b = texture(near_splat_b, uv);
		float t = smoothstep(near_half - 250.0, near_half - 10.0, edge);
		road_d = mix(a.r * 25.5, road_d, t);
		dirt_d = mix(a.g * 25.5, min(dirt_d, 25.5), t);
		water_d = mix(a.b * 25.5, min(water_d, 25.5), t);
		snow = mix(b.r, snow, t);
		rock = mix(b.g, rock, t);
		lush = mix(b.b, lush, t);
		slate = mix(b.a, slate, t);
	}
	// Steep ground is bare everywhere, and high ground thins to scree
	float cliff = smoothstep(0.42, 0.62, slope);
	rock = max(rock, cliff);
	float scree = smoothstep(4250.0, 4550.0, elevation + (macro - 0.5) * 300.0);
	snow = max(snow, smoothstep(0.2, 1.0, snow_cover) * (1.0 - smoothstep(0.5, 0.7, slope)));

	float tile_mix = clamp(smoothstep(0.35, 0.65, texture(noise, xz * 0.011).r) * 0.6 + smoothstep(20.0, 80.0, dist) * 0.4, 0.0, 1.0);

	// Weights for projecting textures from the side as well as from above, so they don't smear
	// down steep slopes
	vec3 tri = pow(abs(n), vec3(4.0));
	tri /= tri.x + tri.y + tri.z;
	// Meadow: the moss and grass meadow close by, the stony meadow scan farther out
	vec2 muv = xz / meadow_tile;
	vec3 meadow = tiled(meadow_albedo, muv, tile_mix) * tri.y
		+ texture(meadow_albedo, world_pos.zy / meadow_tile).rgb * tri.x + texture(meadow_albedo, world_pos.xy / meadow_tile).rgb * tri.z;
	vec3 meadow_n = tiled_n(meadow_normal, muv, tile_mix);
	float near_t = 1.0 - smoothstep(8.0, 30.0, dist);
	meadow = mix(meadow, tiled(grass_albedo, xz / grass_tile, tile_mix) * vec3(1.05, 0.95, 0.7), grass_detail * near_t);
	vec3 slope_c = tiled(slope_albedo, xz / slope_tile, 0.3) * tri.y
		+ texture(slope_albedo, world_pos.zy / slope_tile).rgb * tri.x + texture(slope_albedo, world_pos.xy / slope_tile).rgb * tri.z;
	// Far off, a much larger copy takes over so the repeat of the scan never lines up into a grid
	float far_t = smoothstep(300.0, 1500.0, dist);
	slope_c = mix(slope_c, texture(slope_albedo, xz / (slope_tile * 9.0) + 0.17).rgb, far_t);
	meadow = mix(meadow, texture(meadow_albedo, xz / (meadow_tile * 11.0) + 0.41).rgb, far_t * 0.7);
	meadow = mix(meadow, slope_c, smoothstep(40.0, 250.0, dist) * 0.55 + 0.15);
	// Darker and lighter swathes of grass across whole hillsides
	meadow *= mix(vec3(0.82, 0.86, 0.8), vec3(1.08, 1.05, 1.0), texture(noise, xz * 0.0009 + 0.7).r);
	// Alpine grass is olive and patchy, never lawn green: grey it down and let bare brown through
	meadow = mix(meadow, vec3(dot(meadow, vec3(0.33))) * vec3(1.05, 1.0, 0.9), 0.22);
	float patches = smoothstep(0.45, 0.75, texture(noise, xz * 0.006 + 0.3).r * 0.7 + texture(noise, xz * 0.023).r * 0.3);
	meadow = mix(meadow, vec3(0.44, 0.41, 0.36) * (0.85 + 0.3 * macro), patches * 0.4 * (1.0 - lush * 0.4));
	vec3 tint = mix(meadow_tint, dry_tint, clamp(dryness * (1.0 - lush * 0.6) + slope * 0.6, 0.0, 1.0));
	// Wet ground by water keeps its green; the noise breaks the edge so it doesn't follow the bank in rings
	float wet_t = (1.0 - smoothstep(0.0, 1.0, water_d / max(wet_reach, 0.001) + (macro - 0.5) * 0.6)) * step(0.001, wet_reach);
	meadow *= mix(tint, wet_tint, wet_t);
	meadow *= 0.85 + 0.3 * macro;
	// Rain shadow toward Chilas: the meadow gives way to brown earth and grit, most on slopes
	float arid = smoothstep(dry_start, dry_full, xz.y + (texture(noise, xz * 0.0007).r - 0.5) * 900.0);
	vec3 earth = mix(tiled(dirt_albedo, xz / (dirt_tile * 2.0), tile_mix), tiled(gravel_albedo, xz / (gravel_tile * 4.0), tile_mix) * 0.8, 0.4) * earth_tint;
	earth *= 0.8 + 0.4 * macro;
	float bare = arid * clamp(0.6 + slope * 1.4 + (macro - 0.5) * 0.6 - lush * 0.25, 0.0, 0.95);
	meadow = mix(meadow * mix(vec3(1.0), dry_tint, arid * 0.6), earth, bare);
	// Far grass: from far_grass_start the meadow turns to blade colors, with the same gusts as the
	// near blades sweeping over it. Only where the ground is grass, as the blades are.
	if (far_grass > 0.0) {
		float gust = smoothstep(0.35, 0.8, texture(far_wind_noise, xz * far_gust_scale - normalize(far_wind_direction) * far_gust_phase).r);
		gust *= 1.0 - smoothstep(far_gust_fade_start, far_gust_fade_end, dist);
		vec3 blades = mix(far_grass_color, far_grass_dry_color, smoothstep(0.4, 0.7, macro) * far_dryness);
		blades *= (0.85 + 0.3 * macro) * (1.0 + gust * far_gust_sheen);
		float grass_t = smoothstep(far_grass_start, far_grass_end, dist) * clamp(lush * lush * 1.4, 0.0, 1.0) * far_grass;
		meadow = mix(meadow, blades, grass_t);
	}
	vec3 albedo = meadow;
	vec3 tn = meadow_n;
	float rough = 0.95;

	// Bare soil and shale on top of the pass, with tufts of the meadow left between the stones
	vec2 suv = xz / slate_tile;
	// Projected from the side too, so it doesn't smear down steep slopes
	vec3 slate_c = tiled(slate_albedo, suv, tile_mix) * tri.y
		+ texture(slate_albedo, world_pos.zy / slate_tile).rgb * tri.x + texture(slate_albedo, world_pos.xy / slate_tile).rgb * tri.z;
	slate_c = mix(slate_c, vec3(dot(slate_c, vec3(0.33))), 0.6) * slate_tint * (0.8 + 0.4 * macro);
	// Grey grit in patches, and a green tinge where the grass starts
	slate_c = mix(slate_c, scree_tint * tiled(gravel_albedo, xz / (gravel_tile * 3.0), tile_mix), smoothstep(0.55, 0.8, macro) * 0.5);
	slate_c = mix(slate_c, meadow, (1.0 - slate) * 0.35);
	// Seen from afar the shale and its shadows read darker than the dusty soil close by
	slate_c *= 1.0 - 0.18 * smoothstep(150.0, 900.0, dist);
	float slate_t = smoothstep(0.3, 0.7, slate + (texture(noise, xz * 0.09).r - 0.5) * 0.45);
	albedo = mix(albedo, slate_c, slate_t);
	tn = normalize(mix(tn, tiled_n(slate_normal, suv, tile_mix), slate_t));

	// Scree: grit and broken stone, mostly above 4300 m
	vec3 scree_c = tiled(gravel_albedo, xz / (gravel_tile * 3.0), tile_mix) * scree_tint * (0.75 + 0.5 * macro);
	float scree_t = scree * smoothstep(0.3, 0.6, texture(noise, xz * 0.02 + 0.9).r + scree * 0.4) * (1.0 - lush * 0.5);
	albedo = mix(albedo, scree_c, scree_t);

	// Rock: slabs where the ground is rocky, cliff faces projected from the side on steep ground
	vec3 outcrop = tiled(outcrop_albedo, xz / outcrop_tile, tile_mix) * tri.y
		+ texture(outcrop_albedo, world_pos.zy / outcrop_tile).rgb * tri.x + texture(outcrop_albedo, world_pos.xy / outcrop_tile).rgb * tri.z;
	outcrop = mix(outcrop, texture(outcrop_albedo, xz / (outcrop_tile * 8.0) + 0.53).rgb, far_t);
	outcrop *= rock_tint * mix(vec3(1.0), vec3(1.03, 0.98, 0.94), arid);
	outcrop = mix(outcrop, vec3(dot(outcrop, vec3(0.33))), 0.3);
	outcrop = mix(outcrop, vec3(dot(outcrop, vec3(0.33))), 0.35);
	vec3 outcrop_n = tiled_n(outcrop_normal, xz / outcrop_tile, tile_mix);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 cliff_c = (texture(cliff_albedo, world_pos.zy / cliff_tile).rgb * w.x + texture(cliff_albedo, xz / cliff_tile).rgb * w.y
		+ texture(cliff_albedo, world_pos.xy / cliff_tile).rgb * w.z);
	cliff_c = mix(cliff_c, vec3(dot(cliff_c, vec3(0.33))), mix(0.55, 0.3, arid)) * rock_tint * (0.8 + 0.35 * macro);
	vec3 cliff_n = unpack_normal(texture(cliff_normal, xz / cliff_tile));
	vec3 rock_c = mix(outcrop, cliff_c, cliff);
	float rock_t = smoothstep(0.25, 0.75, rock + (texture(noise, xz * 0.07).r - 0.5) * 0.5);
	albedo = mix(albedo, rock_c, rock_t);
	tn = normalize(mix(tn, mix(outcrop_n, cliff_n, cliff), rock_t));

	// Gravel and dirt on the parking area, tracks and road shoulders
	// Packed dirt with gravel worked in, in soft patches of slightly different shade
	float patch = smoothstep(0.3, 0.7, texture(noise, xz * 0.025 + 0.6).r);
	vec3 gravel_c = tiled(gravel_albedo, xz / gravel_tile, tile_mix) * gravel_tint;
	vec3 ground_c = mix(tiled(dirt_albedo, xz / dirt_tile, tile_mix) * dirt_tint, gravel_c, 0.35 + patch * 0.3);
	ground_c *= 0.9 + 0.2 * texture(noise, xz * 0.006).r;
	vec3 ground_n = normalize(mix(tiled_n(dirt_normal, xz / dirt_tile, tile_mix), tiled_n(gravel_normal, xz / gravel_tile, tile_mix), 0.35 + patch * 0.3));
	float dirt_t = 1.0 - smoothstep(0.5, 3.0, dirt_d + (texture(noise, xz * 0.15).r - 0.5) * 3.0);
	dirt_t = max(dirt_t, 1.0 - smoothstep(road_half_width + 0.6, road_half_width + 2.4, road_d + (texture(noise, xz * 0.4).r - 0.5) * 1.2));
	// Steep road cuts and fill banks show bare rock and soil, not the shoulder gravel
	dirt_t *= 1.0 - smoothstep(0.25, 0.45, slope);
	// The parking area is churned grey mud, wettest along the road where the traffic runs
	float plaza_t = 1.0 - smoothstep(0.0, 6.0, dirt_d + (texture(noise, xz * 0.05).r - 0.5) * 6.0);
	float wet = plaza_t * clamp(1.0 - smoothstep(4.0, 14.0, road_d) + smoothstep(0.45, 0.75, texture(noise, xz * 0.03 + 0.2).r), 0.0, 1.0);
	ground_c = mix(ground_c, ground_c * mud_tint, wet);
	albedo = mix(albedo, ground_c, dirt_t);
	tn = normalize(mix(tn, ground_n, dirt_t));
	rough = mix(rough, 0.35, wet * dirt_t);

	// Asphalt, with ragged edges
	vec2 auv = xz / asphalt_tile;
	float edge_wear = (texture(noise, xz * 0.35).r - 0.5) * 0.6;
	float road_t = 1.0 - smoothstep(road_half_width - 0.1, road_half_width + 0.15, road_d + edge_wear);
	albedo = mix(albedo, tiled(asphalt_albedo, auv, tile_mix) * 0.62, road_t);
	// Worn yellow edge lines, broken where the paint has gone
	float line_t = (1.0 - smoothstep(0.06, 0.1, abs(road_d - (road_half_width - 0.35)))) * road_t * (1.0 - plaza_t);
	line_t *= smoothstep(0.35, 0.6, texture(noise, xz * 0.21 + 0.37).r) * (1.0 - smoothstep(30.0, 120.0, dist));
	albedo = mix(albedo, vec3(0.62, 0.52, 0.2), line_t * 0.8);
	tn = normalize(mix(tn, tiled_n(asphalt_normal, auv, tile_mix), road_t));
	rough = mix(rough, 0.85, road_t);
	wet *= 1.0 - road_t;

	// Puddles in the dips of the muddy parking area
	float puddle_n = texture(noise, xz * 0.09 + 0.5).r * 0.7 + texture(noise, xz * 0.31).r * 0.3;
	float puddle_t = smoothstep(1.0 - puddles * 0.5, 1.02 - puddles * 0.5, puddle_n) * wet * (1.0 - road_t);
	albedo = mix(albedo, albedo * 0.5 + vec3(0.03, 0.035, 0.04), puddle_t);
	rough = mix(rough, 0.04, puddle_t);
	tn = normalize(mix(tn, vec3(0.0, 0.0, 1.0), puddle_t));

	// Water
	float water_t = 1.0 - smoothstep(0.0, 1.0, water_d);
	vec3 water_c = water_color;
	vec3 water_n = vec3(0.0, 0.0, 1.0);
	// Streams and rivers. A uniform branch: maps with bank_reach 0 skip its texture reads entirely.
	if (bank_reach > 0.0) {
		// Fades in over 0.8 m above bank_min_height, keeping cobbles off the lake shore
		float river = smoothstep(bank_min_height, bank_min_height + 0.8, world_pos.y);
		// Widen stream water to stream_width so it reads as a continuous channel
		water_t = max(water_t, (1.0 - smoothstep(stream_width * 0.5, stream_width, water_d)) * river);
		// Cobbles fill the inner half of the bank and thin out to bank_reach, edge broken by macro noise
		float bank_t = (1.0 - smoothstep(bank_reach * 0.5, bank_reach, water_d + (macro - 0.5) * bank_reach * 0.6)) * (1.0 - water_t) * river;
		vec2 cuv = xz / cobble_tile;
		float damp = 1.0 - smoothstep(0.0, bank_reach * 0.5, water_d);
		vec3 cobble_c = texture(gravel_albedo, cuv).rgb * gravel_tint * mix(1.0, wet_darken, damp);
		albedo = mix(albedo, cobble_c, bank_t);
		tn = normalize(mix(tn, unpack_normal(texture(gravel_normal, cuv)), bank_t));
		// Dry stones are matte, wet ones by the water have a sheen
		rough = mix(rough, mix(0.9, 0.35, damp), bank_t);
		// The stony bed shows through shallow stream water
		water_c = mix(water_color, cobble_c, stream_clarity * river);
		// Ripples: the noise read as a drifting height field, its slope tilting the surface
		vec2 ruv = (xz + TIME * stream_ripple_speed) / stream_ripple_tile;
		float e = 1.0 / float(textureSize(noise, 0).x);
		float r0 = texture(noise, ruv).r;
		vec2 slope_r = vec2(texture(noise, ruv + vec2(e, 0.0)).r, texture(noise, ruv + vec2(0.0, e)).r) - r0;
		water_n = mix(water_n, normalize(vec3(-slope_r / e * stream_ripple_strength, 1.0)), river);
	}
	albedo = mix(albedo, water_c, water_t);
	rough = mix(rough, 0.05, water_t);
	tn = normalize(mix(tn, water_n, water_t));

	// Snow
	float snow_t = smoothstep(0.35, 0.65, snow + (texture(noise, xz * 0.12).r - 0.5) * 0.3) * (1.0 - water_t);
	vec3 snow_c = mix(vec3(0.75), texture(snow_albedo, xz / snow_tile).rgb, 0.4) * 1.25;
	albedo = mix(albedo, snow_c, snow_t);
	tn = normalize(mix(tn, vec3(0.0, 0.0, 1.0), snow_t * 0.7));
	rough = mix(rough, 0.6, snow_t);

	// Close up, fine grit and pebble bumps over all the bare ground, so it holds up at your feet
	float micro_t = (1.0 - smoothstep(6.0, 25.0, dist)) * (1.0 - road_t) * (1.0 - water_t) * (1.0 - snow_t) * micro_strength;
	micro_t *= max(max(slate_t, dirt_t), max(rock_t, scree_t)) * 0.8 + 0.2;
	vec2 fuv = xz / micro_tile;
	vec3 micro_c = texture(gravel_albedo, fuv).rgb;
	float micro_l = dot(micro_c, vec3(0.33)) / max(dot(texture(gravel_albedo, fuv, 8.0).rgb, vec3(0.33)), 0.01);
	albedo *= mix(1.0, clamp(micro_l, 0.6, 1.4), micro_t);
	tn = normalize(mix(tn, normalize(tn + vec3(unpack_normal(texture(gravel_normal, fuv)).xy * 1.2, 0.0)), micro_t));

	// Detail normal (tangent space, Z up) onto the ground normal: tangent along X, bitangent along Z
	vec3 t = normalize(cross(n, vec3(0.0, 0.0, 1.0)));
	vec3 bt = normalize(cross(t, n));
	vec3 detail_n = normalize(t * tn.x + bt * tn.y + n * tn.z);
	detail_n = normalize(mix(detail_n, n, smoothstep(80.0, 600.0, dist)));

	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.5, max(max(water_t, snow_t), puddle_t));
	NORMAL = normalize((VIEW_MATRIX * vec4(detail_n, 0.0)).xyz);
}
