shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

// Dense procedural grass, built on techniques from Ghost of Tsushima's GDC talk and
// open reimplementations of it: clumps of neighboring blades share height, lean and
// color; edge-on blades are thickened toward the camera; lighting wraps around the
// dark side, glows through backlit blades and has a glossy highlight. Wind gusts roll
// across the field, the player pushes blades aside, and blades shrink out in the
// distance so chunk edges never pop.
// Expects GrassClumpMesh (UV.y root to tip, UV.x 0/1 at blade edges, COLOR.rg random per blade).
// INSTANCE_CUSTOM.r, when the MultiMesh has custom data, is closeness to water for wet_green.

uniform vec3 base_color : source_color = vec3(0.04, 0.08, 0.02);
uniform vec3 tip_color : source_color = vec3(0.40, 0.55, 0.17);
uniform vec3 dry_tip_color : source_color = vec3(0.66, 0.62, 0.32);
// Share of blades with dry, straw-colored tips
uniform float dry_amount : hint_range(0.0, 1.0) = 0.2;
// Share of blades that are dead and brown all the way down
uniform float dead_amount : hint_range(0.0, 1.0) = 0.12;
uniform vec3 dead_color : source_color = vec3(0.42, 0.33, 0.18);

group_uniforms clumping;
// Size of the patches that share height and color: lower is bigger
uniform float clump_scale = 0.06;
// Height range across patches, as a multiple of the blade's own height
uniform float clump_height_min = 0.7;
uniform float clump_height_max = 1.25;
// How strongly patches shift toward the dry tip color
uniform float clump_dryness = 0.5;
group_uniforms;

group_uniforms wind;
uniform sampler2D wind_noise : repeat_enable, filter_linear;
uniform vec2 wind_direction = vec2(1.0, 0.35);
// How far the gust pattern and blade flutter have moved. VegetationScatter advances
// these each frame from its wind settings, so changing wind speed never makes the
// pattern jump.
uniform float gust_phase = 0.0;
uniform float flutter_phase = 0.0;
// Size of gusts: lower is bigger
uniform float gust_scale = 0.025;
// Tip bend in meters at full gust
uniform float wind_strength = 0.35;
// Share of the bend that stays even between gusts, so the field always looks swept
uniform float rest_bend = 0.45;
// Scales every wind bend, so short grass can sway in proportion to its height. Weather sets
// wind_strength in meters for knee-high grass; below 1.0 a short meadow keeps a visible range
// from calm to storm instead of lying flat in a breeze.
uniform float bend_scale = 1.0;
// How much a gust brightens the grass it passes over
uniform float gust_sheen = 0.12;
group_uniforms;

group_uniforms lighting;
// Widening for blades seen edge-on, in meters, so they never collapse into slivers
uniform float edge_thicken = 0.012;
// How far sunlight wraps around to the side of a blade facing away from it
uniform float light_wrap = 0.6;
// Glow through blades when the sun is behind them
uniform float translucency = 0.8;
// Share of sunlight a blade's far side gets through the leaf
uniform float back_side_light = 0.6;
uniform vec3 translucency_tint : source_color = vec3(1.0, 1.1, 0.6);
// Glossy highlight on the blades
uniform float gloss = 0.12;
uniform float shininess = 32.0;
// Ambient occlusion at the root, where the clump shades itself: lower is darker
uniform float root_ao = 0.3;
group_uniforms;

// Green toward water: a plant's INSTANCE_CUSTOM.r says how close it is (1 at the water's edge,
// set by BabusarGrass when wet_reach > 0). wet_green 0 ignores it.
uniform vec3 wet_color : source_color = vec3(0.3, 0.42, 0.12);
uniform float wet_green : hint_range(0.0, 1.0) = 0.0;

// Colors for FlowerClumpMesh heads (grass blades never use these)
uniform vec3 petal_color : source_color = vec3(0.95, 0.95, 0.92);
uniform vec3 center_color : source_color = vec3(0.95, 0.75, 0.2);

// How much snow has settled, 0 to 1. Blades sink into it and their tips frost over.
global uniform float snow_cover;
uniform vec3 snow_color : source_color = vec3(0.88, 0.9, 0.95);

uniform vec3 player_position = vec3(0.0, -1000.0, 0.0);
uniform float push_radius = 0.8;

// Blades shrink to nothing between these distances from the camera
uniform float fade_start = 22.0;
uniform float fade_end = 32.0;

varying float tip;
varying float gust;
varying vec3 tint;
varying vec3 root_tint;
varying float part;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	tip = h;
	float rnd = hash(root.xz);

	// Clumping: a static noise at the root gives neighboring clumps the same height,
	// lean and dryness, so the field reads as patches instead of an even carpet
	float clump = texture(wind_noise, root.xz * clump_scale + vec2(0.37, 0.11)).r;
	float dry_patch = smoothstep(0.45, 0.75, texture(wind_noise, root.xz * clump_scale * 0.6 + vec2(0.71, 0.53)).r);
	VERTEX.y = root.y + (VERTEX.y - root.y) * mix(clump_height_min, clump_height_max, clump);

	// Wind and push are worked out once per clump, from its root, so every vertex of a
	// blade or flower head moves the same way. Per-vertex values tore flower heads into
	// streaks next to the player, where the push direction changes over a few centimeters.
	vec2 dir = normalize(wind_direction);
	float n = texture(wind_noise, root.xz * gust_scale - dir * gust_phase).r;
	gust = smoothstep(0.35, 0.8, n);
	float flutter = sin(flutter_phase + COLOR.g * 6.283 + root.x * 0.6 + root.z * 0.4) * 0.15;
	float lean = rest_bend * mix(0.6, 1.4, clump);
	vec3 offset = vec3(dir.x, 0.0, dir.y) * (lean + gust + flutter) * wind_strength * bend_scale * h * h;

	vec3 away = root - player_position;
	away.y = 0.0;
	float push = (1.0 - smoothstep(0.1, push_radius, length(away))) * h * h;
	offset += normalize(away + vec3(0.0001, 0.0, 0.0)) * push * 0.5;

	// Bend without stretching: the sideways shift is capped below the point's height
	// above the root, and the point drops so it stays the same distance from the root.
	// Strong wind lays blades down flat instead of pulling them longer.
	float above = max(VERTEX.y - root.y, 0.0);
	float shift = min(length(offset.xz), above * 0.95);
	vec2 sideways = normalize(offset.xz + vec2(0.0001, 0.0)) * shift;

	float fade = 1.0 - smoothstep(fade_start, fade_end, length(VERTEX - CAMERA_POSITION_WORLD));
	VERTEX.xz += sideways;
	// Snow buries the blades: they shrink with it, then drop just under the ground so flattened
	// blades don't show as dark streaks on top of the snow
	VERTEX.y = root.y + sqrt(above * above - shift * shift) * fade * (1.0 - snow_cover) - 0.06 * smoothstep(0.7, 1.0, snow_cover);

	// View-space thickening: widen blades that are edge-on to the camera. The blade's
	// sideways direction is up x normal, and UV.x says which edge this vertex is on.
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - VERTEX);
	vec3 blade_side = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL) + vec3(0.0001, 0.0, 0.0));
	vec3 cam_right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam) + vec3(0.0001, 0.0, 0.0));
	float edge_on = 1.0 - abs(dot(normalize(NORMAL), to_cam));
	float edge = (UV.x - 0.5) * 2.0 * sign(dot(blade_side, cam_right));
	VERTEX += cam_right * edge * edge_thicken * edge_on * (1.0 - h);

	// Lean normals toward the sky so the field shades softly, like a lawn seen as a whole
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.45));

	part = COLOR.b;
	vec3 blade_tip = mix(tip_color, dry_tip_color, max(step(1.0 - dry_amount, COLOR.r), dry_patch * clump_dryness));
	float dead = step(COLOR.r, dead_amount);
	tint = mix(blade_tip * (0.8 + 0.4 * rnd), dead_color, dead);
	root_tint = mix(base_color, dead_color * 0.5, dead);
	tint = mix(tint, wet_color * (0.8 + 0.4 * rnd), clamp(INSTANCE_CUSTOM.r, 0.0, 1.0) * wet_green);
}

void fragment() {
	float t = pow(tip, 0.8);
	float is_head = step(0.25, part);
	vec3 head = mix(center_color, petal_color, step(0.75, part));
	ALBEDO = mix(mix(root_tint, tint, t), head, is_head) * (1.0 + gust * gust_sheen * t);
	ALBEDO = mix(ALBEDO, snow_color, snow_cover * 0.7 * t);
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
	// Not used as backlight: passes to light() how much light passes through here (r, thin
	// tips and petals most) and whether this is a flower head (g)
	BACKLIGHT = vec3(mix(t, 1.0, is_head), is_head, 0.0);
	// Darker toward the roots, where the clump shades itself
	AO = mix(mix(root_ao, 1.0, t), 1.0, is_head);
	AO_LIGHT_AFFECT = 0.6;
}

void light() {
	// Blades and petals are thin, so their far side is lit too: blades get some of the
	// light through the leaf, petals are lit the same from either side
	float raw_ndl = dot(NORMAL, LIGHT);
	float ndl = max(raw_ndl, -raw_ndl * mix(back_side_light, 1.0, BACKLIGHT.g));
	// Wrapped diffuse on a power curve, so blades turned from the sun aren't black
	float diffuse = pow(clamp((ndl + light_wrap) / (1.0 + light_wrap), 0.0, 1.0), 1.5);
	DIFFUSE_LIGHT += diffuse * ATTENUATION * LIGHT_COLOR / PI;
	// Translucency: strongest looking toward the sun through the blade
	float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0) * translucency * BACKLIGHT.r;
	DIFFUSE_LIGHT += through * ATTENUATION * LIGHT_COLOR * translucency_tint / PI;
	// Glossy highlight
	vec3 half_vector = normalize(VIEW + LIGHT);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, half_vector), 0.0), shininess) * gloss * ATTENUATION * LIGHT_COLOR * step(0.0, ndl);
}
