shader_type spatial;
render_mode cull_disabled;

// Grass blades with the look of GodotGrass (github.com/2Retr0/GodotGrass, MIT, (c) 2024 Ethan
// Truong; see Materials/LICENSE-GodotGrass.txt): each blade turns and bends around its own root,
// edge-on blades are thickened toward the camera, blade normals are rounded across the width,
// roots are darkened, distant blades fade to a flat color, and light() adds a never-fully-dark
// diffuse with a glow through backlit blades.
//
// What differs from GodotGrass: wind comes from the same inputs as Materials/grass.gdshader
// (gust_phase, flutter_phase, wind_strength, bend_scale, driven by WeatherManager and
// BabusarGrass), heights come from the mesh, blades fade out and sink under snow, and colors
// come from each map's material.
//
// Expects GrassClumpMesh with blade_shape GODOT_HIGH or GODOT_LOW: flat blades facing +Z
// standing at the origin of their own root (UV2 = root x, z in the clump), UV.x 0/1 at the blade
// edges, UV.y 0 at the root to 1 at the tip, COLOR.rg random per blade.
// INSTANCE_CUSTOM.r, when the MultiMesh has custom data, is closeness to water for wet_green.
//
// Target: Forward+, desktop. About one vertex-shader noise sample per wind lookup, no
// per-fragment texture reads.

uniform vec3 base_color : source_color = vec3(0.04, 0.08, 0.02);
uniform vec3 tip_color : source_color = vec3(0.40, 0.55, 0.17);
uniform vec3 dry_tip_color : source_color = vec3(0.66, 0.62, 0.32);
// Share of blades with dry, straw-colored tips
uniform float dry_amount : hint_range(0.0, 1.0) = 0.2;
// Share of blades that are dead and brown all the way down
uniform float dead_amount : hint_range(0.0, 1.0) = 0.12;
uniform vec3 dead_color : source_color = vec3(0.42, 0.33, 0.18);
// How late the blade turns from root color to tip color: 1 is even, 4 keeps most of the blade
// root-colored (GodotGrass)
uniform float tip_curve : hint_range(1.0, 6.0) = 1.6;
// Share of the root color kept at the very root (GodotGrass: 0.1)
uniform float root_ao : hint_range(0.0, 1.0) = 0.3;

group_uniforms clumping;
// How much the clump noise turns neighboring blades the same way (GodotGrass: 0.5)
uniform float clumping_factor : hint_range(0.0, 1.0) = 0.5;
// Size of the patches that share height and color: lower is bigger
uniform float clump_scale = 0.06;
// Height range across patches, as a multiple of the blade's own height
uniform float clump_height_min = 0.7;
uniform float clump_height_max = 1.25;
// How strongly patches shift toward the dry tip color
uniform float clump_dryness = 0.5;
// How far each blade's facing strays from its clump's, in turns (GodotGrass: 0.15)
uniform float turn_spread : hint_range(0.0, 0.5) = 0.15;
group_uniforms;

group_uniforms wind;
uniform sampler2D wind_noise : repeat_enable, filter_linear;
uniform vec2 wind_direction = vec2(1.0, 0.35);
// How far the gust pattern and blade flutter have moved. BabusarGrass advances these each
// frame from its wind settings, so changing wind speed never makes the pattern jump.
uniform float gust_phase = 0.0;
uniform float flutter_phase = 0.0;
// Size of gusts: lower is bigger
uniform float gust_scale = 0.025;
// Weather's grass bend (0.25 snow to 1.0 windy)
uniform float wind_strength = 0.35;
// Per-map scale on the wind, as in grass.gdshader
uniform float bend_scale = 1.0;
// wind_strength * bend_scale that counts as GodotGrass's default wind (its wind_speed = 1)
uniform float reference_wind = 0.15;
// Rest bend of a blade tip, in half turns (GodotGrass: 0.12 to 0.25, a little stiffer here)
uniform float rest_bend_min = 0.08;
uniform float rest_bend_max = 0.18;
// Extra tip bend in the strongest gust at reference wind, in half turns
uniform float gust_bend = 0.06;
// Brightness added where gusts pass, as in grass.gdshader
uniform float gust_sheen = 0.12;
group_uniforms;

group_uniforms lighting;
// Edge-on blades widen up to this many times their half-width toward the camera (GodotGrass: 1)
uniform float edge_on_widen = 1.0;
// Extra width with distance, to cover thinner far density (GodotGrass: 1; 0 for none)
uniform float distance_widen : hint_range(0.0, 1.0) = 0.3;
// Blades turn to a flat ground color with distance: higher is sooner (GodotGrass: 0.017 per m)
uniform float distance_flatten = 0.017;
// Brightness of that flat distant color, against the blades' average color (GodotGrass: 0.5)
uniform float distance_tint : hint_range(0.0, 1.5) = 0.8;
// How far blade normals lean toward the sky even up close, so the field takes light from
// above like a lawn seen as a whole (GodotGrass: 0; grass.gdshader: 0.45)
uniform float normal_up_lean : hint_range(0.0, 1.0) = 0.45;
// Light through the blade, looking toward the sun
uniform vec3 subsurface_color : source_color = vec3(1.0, 0.75, 0.1);
// Share of the sun that lights a blade's far side, as thin leaves pass light through (GodotGrass:
// none; grass.gdshader: 0.6). Without it, blades seen from behind go nearly black.
uniform float back_side_light : hint_range(0.0, 1.0) = 0.6;
// Brightness of the grass lighting
uniform float light_gain = 1.4;
group_uniforms;

group_uniforms ground;
uniform vec3 wet_color : source_color = vec3(0.3, 0.42, 0.12);
uniform float wet_green : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

global uniform float snow_cover;
uniform vec3 snow_color : source_color = vec3(0.88, 0.9, 0.95);

uniform vec3 player_position = vec3(0.0, -1000.0, 0.0);
// Blades lie flat within this many meters of the player
uniform float push_radius = 0.8;

// Blades shrink to nothing between these distances from the camera
uniform float fade_start = 22.0;
uniform float fade_end = 32.0;

varying float tip;
varying float gust;
varying vec3 tint;
varying vec3 root_tint;
varying float fog;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

mat3 rotate_x(float angle) {
	float s = sin(angle), c = cos(angle);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

mat3 rotate_y(float angle) {
	float s = sin(angle), c = cos(angle);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

float ease_in_quartic(float x) {
	float a = x * x;
	return a * a;
}

void vertex() {
	mat3 to_world = mat3(MODEL_MATRIX);
	float scale2 = dot(to_world[0], to_world[0]);
	// Back to the clump's own space from a direction in world space
	mat3 to_model = transpose(to_world) / scale2;

	vec3 clump_world = MODEL_MATRIX[3].xyz;
	vec3 root_model = vec3(UV2.x, 0.0, UV2.y);
	vec3 root = (MODEL_MATRIX * vec4(root_model, 1.0)).xyz;
	vec3 blade = VERTEX - root_model;
	float h = UV.y;
	tip = h;

	float hash0 = hash12(root.xz);
	float hash1 = hash12(-root.zx);
	float clump_noise = texture(wind_noise, root.xz * clump_scale + vec2(0.37, 0.11)).r;
	float clump_turn = texture(wind_noise, -root.zx * 0.035).r;
	float dry_patch = smoothstep(0.45, 0.75, texture(wind_noise, root.xz * clump_scale * 0.6 + vec2(0.71, 0.53)).r);

	vec3 to_camera = root - CAMERA_POSITION_WORLD;
	float camera_distance = length(to_camera);
	fog = exp(-camera_distance * distance_flatten);

	// Height: the mesh's own, varied in patches. Width: wider with distance
	blade.y *= mix(clump_height_min, clump_height_max, clump_noise);
	blade.x *= mix(0.6, 1.0, hash1) * (1.0 + distance_widen * min(ease_in_quartic(0.033 * camera_distance), 75.0));
	vec3 blade_flat = blade;

	// Wind, worked out once per blade from its root
	vec2 wind_dir = normalize(wind_direction);
	float gust_noise = texture(wind_noise, root.xz * gust_scale - wind_dir * gust_phase).r;
	gust = smoothstep(0.35, 0.8, gust_noise);
	float wind = clamp(wind_strength * bend_scale / reference_wind, 0.0, 5.0);
	float lull = mix(0.25, 1.0, gust_noise);
	float wind_mix = clamp(lull * lull * mix(0.6, 0.7, hash1) * wind, 0.0, 1.0);

	// The player lays blades down and turns them away
	vec2 away = root.xz - player_position.xz;
	float player_distance = length(vec3(away.x, root.y - player_position.y, away.y));
	float crushed = min(player_distance * player_distance / (push_radius * push_radius), 1.0);
	wind_mix *= crushed;

	// Turn: the clump's facing, then toward the wind. The wind's direction is taken into the
	// clump's own space, because the clump is turned in the world.
	vec3 wind_model = normalize(to_model * vec3(wind_dir.x, 0.0, wind_dir.y) + vec3(0.0001, 0.0, 0.0));
	vec3 away_model = normalize(to_model * vec3(away.x, 0.0, away.y) + vec3(0.0001, 0.0, 0.0));
	float turn_base = (mix(-turn_spread, turn_spread, hash0) + clump_turn * clumping_factor) * TAU;
	float wind_angle = atan(wind_model.x, wind_model.z);
	float away_angle = atan(away_model.x, away_model.z);
	float turn = mix(turn_base, wind_angle, wind_mix);
	turn = mix(away_angle, turn, crushed);

	// Bend grows up the blade. Turbulence samples the gust a little later at the tip.
	float rest_bend = mix(rest_bend_min, rest_bend_max, hash1) * PI * h;
	float flutter = sin(flutter_phase + COLOR.g * 6.283 + root.x * 0.6 + root.z * 0.4) * 0.05 * PI;
	float late_noise = texture(wind_noise, root.xz * gust_scale - wind_dir * (gust_phase + h * h * 0.01)).r;
	float turbulence = (mix(0.25, 1.0, late_noise) * gust_bend * PI + flutter) * min(wind, 3.0) * h * h;
	float bend = mix(0.45 * PI, rest_bend + turbulence, crushed);
	bend = min(bend, 0.47 * PI);

	mat3 turn_matrix = rotate_y(turn);
	mat3 blade_matrix = turn_matrix * rotate_x(bend);
	blade = blade_matrix * blade;

	// Rounded normal across the blade, then the same bend, then toward the sky with distance
	vec3 round_normal = rotate_y(mix(-0.12, 0.12, UV.x) * PI) * vec3(0.0, 0.0, 1.0);
	vec3 normal_world = normalize(to_world * (blade_matrix * round_normal));
	normal_world = normalize(mix(vec3(0.0, 1.0, 0.0), normal_world, fog * (1.0 - normal_up_lean)));
	NORMAL = normalize(to_model * normal_world);

	// Edge-on blades widen toward the camera, on the side the vertex is on
	vec3 camera_right = INV_VIEW_MATRIX[0].xyz;
	vec3 side_world = normalize(to_world * (turn_matrix * vec3(1.0, 0.0, 0.0)));
	float edge_side = (UV.x - 0.5) * 2.0 * sign(dot(side_world, camera_right) + 0.0001);
	float facing = abs(dot(normal_world, normalize(to_camera)));
	float widen = ease_in_quartic(1.0 - facing) * abs(blade_flat.x) * edge_on_widen;
	blade += to_model * (camera_right * edge_side * widen);

	// Far blades shrink away so no edge shows; snow buries them and they drop under it
	float shrink = (1.0 - smoothstep(fade_start, fade_end, camera_distance)) * (1.0 - snow_cover);
	blade *= shrink;
	blade.y -= 0.06 * smoothstep(0.7, 1.0, snow_cover);
	VERTEX = root_model + blade;

	vec3 blade_tip = mix(tip_color, dry_tip_color, max(step(1.0 - dry_amount, COLOR.r), dry_patch * clump_dryness));
	float dead = step(COLOR.r, dead_amount);
	tint = mix(blade_tip * (0.8 + 0.4 * hash0), dead_color, dead);
	root_tint = mix(base_color, dead_color * 0.5, dead);
	tint = mix(tint, wet_color * (0.8 + 0.4 * hash0), clamp(INSTANCE_CUSTOM.r, 0.0, 1.0) * wet_green);
}

void fragment() {
	float t = ease_in_quartic(pow(tip, 4.0 / tip_curve));
	vec3 color = mix(root_tint, tint, t);
	// Darker toward the roots, where the clump shades itself
	color *= mix(root_ao, 1.0, tip * tip);
	color = mix(color, snow_color, snow_cover * 0.7 * tip);
	// Color becomes more uniform with distance
	ALBEDO = mix(mix(root_tint, tint, 0.5) * distance_tint, color, fog) * (1.0 + gust * gust_sheen * tip);
	// GodotGrass goes down to 0.4 at the tip; tips stay duller here so they do not mirror the sky
	ROUGHNESS = mix(1.0, 0.7, 1.0 - pow(1.0 - tip, 4.0));
	// GodotGrass also sets ANISOTROPY = 0.85. Left out: the blades have no tangents, and the
	// anisotropic path costs fragment time on every blade.
}

void light() {
	// Diffuse never drops to 0, to stand in for light bouncing between blades
	float ndl = dot(NORMAL, LIGHT);
	float diffuse_factor = pow(4.0, max(ndl, -ndl * back_side_light)) / 4.0;
	// Glow through the blade, looking toward the sun
	float subsurface_factor = max(-dot(VIEW, LIGHT), 0.0) * 0.5;
	DIFFUSE_LIGHT += (diffuse_factor + subsurface_factor * subsurface_color) * ATTENUATION * LIGHT_COLOR * light_gain;
	SPECULAR_LIGHT *= diffuse_factor;
}
