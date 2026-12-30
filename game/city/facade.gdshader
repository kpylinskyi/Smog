shader_type spatial;

uniform float night : hint_range(0.0, 1.0) = 0.0;
const vec3 colors[5] = {
	vec3(0.11, 0.03, 0.02), vec3(0.21, 0.15, 0.09), vec3(0.26, 0.23, 0.19),
	vec3(0.13, 0.09, 0.06), vec3(0.07, 0.09, 0.11)};

varying vec3 place;
varying vec3 side;
varying flat vec3 wall_color;

float random(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The position of the building selects its color.
	wall_color = colors[int(random(floor(MODEL_MATRIX[3].xz)) * 5.0)];
	side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	ALBEDO = wall_color;
	ROUGHNESS = 0.9;
	if (abs(side.y) < 0.5) {
		// One window cell is 2.5 m wide and 3.5 m high.
		float along = abs(side.x) > 0.5 ? place.z : place.x;
		vec2 wall = vec2(along / 2.5, place.y / 3.5);
		vec2 cell = floor(wall);
		vec2 inside = abs(fract(wall) - 0.5);
		float window = step(inside.x, 0.28) * step(inside.y, 0.3);
		float is_on = step(random(cell), 0.3);
		ALBEDO = mix(ALBEDO, vec3(0.08, 0.1, 0.13), window);
		ROUGHNESS = mix(0.9, 0.2, window);
		EMISSION = vec3(1.0, 0.8, 0.5) * window * is_on * night;
	}
}
