shader_type spatial;
render_mode cull_disabled;

// Blowing leaf particle. Each particle tumbles in 3D around its own random axis,
// which the built-in particle rotation can't do (it only spins in the screen plane).
// Color comes from the particle (ParticleProcessMaterial color ramp).

uniform float spin_speed = 7.0;

varying vec3 leaf_color;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

mat3 rotation(vec3 axis, float a) {
	axis = normalize(axis);
	float s = sin(a);
	float c = cos(a);
	float oc = 1.0 - c;
	return mat3(
		vec3(oc * axis.x * axis.x + c, oc * axis.x * axis.y + axis.z * s, oc * axis.z * axis.x - axis.y * s),
		vec3(oc * axis.x * axis.y - axis.z * s, oc * axis.y * axis.y + c, oc * axis.y * axis.z + axis.x * s),
		vec3(oc * axis.z * axis.x + axis.y * s, oc * axis.y * axis.z - axis.x * s, oc * axis.z * axis.z + c));
}

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 axis = vec3(hash(id) - 0.5, hash(id + 1.3) - 0.5, hash(id + 2.7) - 0.5) + vec3(0.0, 0.001, 0.0);
	float speed = spin_speed * (0.5 + hash(id + 4.1));
	mat3 r = rotation(axis, TIME * speed + hash(id + 5.9) * 6.283);
	VERTEX = r * VERTEX;
	NORMAL = r * NORMAL;
	leaf_color = COLOR.rgb;
}

void fragment() {
	ALBEDO = leaf_color;
	ROUGHNESS = 0.7;
	// Thin leaves glow when the sun is behind them
	BACKLIGHT = leaf_color * 0.5;
}
