shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

// Still lake water: clear at the edge and darker as it deepens, with small ripples from two
// noise normal maps drifting across each other. Sky reflections come from the environment.

uniform sampler2D ripple_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 shallow_color : source_color = vec3(0.18, 0.27, 0.24);
uniform vec3 deep_color : source_color = vec3(0.02, 0.06, 0.09);
// Water this deep, in meters, looks fully deep
uniform float clear_depth = 3.0;
// Meters per repeat of the ripple map, and how fast it drifts
uniform float ripple_tile = 7.0;
uniform float ripple_speed = 0.02;
uniform float ripple_strength = 0.35;
// Surface roughness. At 0.04 the sky's moon disc reflects as a hard-edged block of cubemap texels
uniform float water_roughness : hint_range(0.0, 1.0) = 0.04;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz / ripple_tile;
	float t = TIME * ripple_speed;
	vec3 a = texture(ripple_normal, uv + vec2(t, t * 0.6)).rgb;
	vec3 b = texture(ripple_normal, uv * 0.43 + vec2(-t * 0.7, t * 0.4)).rgb;
	NORMAL_MAP = mix(a, b, 0.5);
	NORMAL_MAP_DEPTH = ripple_strength;

	// Depth of water behind this point, from the ground already drawn
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float water_depth = max(-ground.z / ground.w + VERTEX.z, 0.0);
	float deep = clamp(water_depth / clear_depth, 0.0, 1.0);
	ALBEDO = mix(shallow_color, deep_color, deep);
	ALPHA = mix(0.5, 0.96, deep);
	ROUGHNESS = water_roughness;
	SPECULAR = 0.5;
}
