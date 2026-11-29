shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

// Stands in for the StandardMaterial3D on trees, bushes, rocks and roofs (NatureMaterials copies
// its settings in), and adds two things: snow on surfaces that face up, and sway in the wind.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_map = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 1.0;
uniform float roughness = 1.0;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 roughness_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float metallic = 0.0;
uniform sampler2D metallic_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 metallic_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform bool use_ao = false;
uniform sampler2D ao_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 ao_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float ao_light_affect = 0.0;
// 0 for solid surfaces; leaf cards cut out below this alpha
uniform float alpha_scissor = 0.0;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);

group_uniforms snow;
// How much snow has settled, 0 to 1. SnowCover raises it while it snows.
global uniform float snow_cover;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap, repeat_enable;
// Same look as the ground snow: snow_02 flattened toward its average and brightened
uniform float snow_contrast = 0.45;
uniform float snow_brightness = 1.3;
group_uniforms;

group_uniforms wind;
// 0 calm to 1 gale, and a phase that runs faster in stronger wind. Set by NatureMaterials.
global uniform float tree_wind;
global uniform float tree_wind_phase;
// Downwind lean in meters at full wind, per square meter of height above the base,
// so the trunk barely moves and the crown swings. 0 never moves.
uniform float sway = 0.0;
// Leaf flutter in meters at full wind
uniform float flutter = 0.0;
group_uniforms;

// Same direction as the grass wind
const vec2 WIND_DIR = vec2(0.944, 0.330);

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y - root.y, 0.0);
	// The whole tree leans downwind and swings slowly back and forth, each tree on its own
	// timing, with a slower swell on top so gusts come and go
	float phase = tree_wind_phase + dot(root.xz, vec2(0.11, 0.07));
	float lean = (0.6 + 0.3 * sin(phase) + 0.1 * sin(phase * 0.37 + 1.3)) * tree_wind;
	vec3 offset = vec3(WIND_DIR.x, 0.0, WIND_DIR.y) * lean * sway * h * h;
	// Leaves shiver a little. The wave is about two meters long, so a whole branch moves together
	// instead of every leaf card going its own way.
	offset += sin(TIME * (1.5 + 2.5 * tree_wind) + dot(VERTEX, vec3(0.5, 0.35, 0.45))) * vec3(0.6, 0.4, 0.6)
		* flutter * tree_wind * min(h, 1.0);
	VERTEX += offset;
	world_pos = VERTEX;
	world_normal = NORMAL;
}

void fragment() {
	vec2 uv = UV * uv1_scale.xy + uv1_offset.xy;
	vec4 color = albedo * texture(albedo_texture, uv);
	ALPHA = color.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	float rough = roughness * dot(texture(roughness_texture, uv), roughness_channel);
	float metal = metallic * dot(texture(metallic_texture, uv), metallic_channel);
	vec3 normal_map = use_normal_map ? texture(normal_texture, uv).rgb : vec3(0.5, 0.5, 1.0);
	if (use_ao) {
		AO = dot(texture(ao_texture, uv), ao_channel);
		AO_LIGHT_AFFECT = ao_light_affect;
	}

	// Snow sits on whatever faces up, starting in patches and covering more as it deepens.
	// Leaf cards are two-sided, so the back face uses the flipped normal.
	float up = normalize(world_normal).y * (FRONT_FACING ? 1.0 : -1.0);
	float patches = value_noise(world_pos.xz * 1.5) * 0.6 + value_noise(world_pos.xz * 6.0) * 0.4;
	float snow = smoothstep(0.0, 0.15, snow_cover * 1.4 - (1.0 - up) - patches * 0.4) * smoothstep(0.15, 0.5, up);
	vec3 snow_color = mix(vec3(0.65), texture(snow_albedo, world_pos.xz * 0.5).rgb, snow_contrast) * snow_brightness;

	ALBEDO = mix(color.rgb, snow_color, snow);
	ROUGHNESS = mix(rough, 0.8, snow);
	METALLIC = mix(metal, 0.0, snow);
	NORMAL_MAP = mix(normal_map, vec3(0.5, 0.5, 1.0), snow);
	NORMAL_MAP_DEPTH = normal_scale;
}
