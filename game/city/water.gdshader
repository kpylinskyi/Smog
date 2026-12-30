shader_type spatial;
// Paints the sea and the rivers. The surface is flat, and only the light shows the waves.

#include "res://assets/shaders/variation.gdshaderinc"

/** The color of dark water, between the waves. */
uniform vec3 deep_color : source_color = vec3(0.050, 0.095, 0.100);
/** The color of light water, at the top of the waves. */
uniform vec3 light_color : source_color = vec3(0.095, 0.150, 0.140);
/** The height of the waves. 0 is a mirror. */
uniform float wave_strength : hint_range(0.0, 2.0) = 0.4;
/** The size of the waves. A higher value makes them longer. */
uniform float wave_size : hint_range(0.3, 4.0) = 1.0;
/** The speed of the waves. 0 stops them. */
uniform float wave_speed : hint_range(0.0, 3.0) = 1.0;
/** 0 is dry and 1 is rain. day_night.gd changes it. */
uniform float wet : hint_range(0.0, 1.0) = 0.0;
/** Makes the surface larger, so the sea reaches the horizon. */
uniform float surface_scale : hint_range(1.0, 6.0) = 3.0;

/** The position of the pixel in the world. */
varying vec3 place;

/** Makes the surface larger, and sends the position in the world to fragment(). */
void vertex() {
	VERTEX.xz *= surface_scale;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

/** Gives the height of the water: long waves, and small noise that moves in two directions. */
float get_height(vec2 point, float time) {
	vec2 bend = vec2(value_noise(point * 0.07), value_noise(point.yx * 0.06)) * 6.0;
	float height = sin(dot(point, vec2(0.35, 0.22)) + bend.x + time * 0.9) * 0.10;
	height += sin(dot(point, vec2(-0.31, 0.62)) + bend.y + time * 1.2) * 0.06;
	height += value_noise(point * 0.9 + vec2(time * 0.45, time * 0.2)) * 0.20;
	height += value_noise(point * 2.1 - vec2(time * 0.4, time * 0.55)) * 0.09;
	height += value_noise(point * 5.3 + vec2(-time * 0.7, time * 0.6)) * 0.03;
	return height;
}

/** Calculates the direction of the surface from the waves and the rain, and then the color. */
void fragment() {
	vec2 point = place.xz / wave_size;
	float time = TIME * wave_speed;
	// The slope of the water comes from three heights that are close together.
	const float STEP = 0.12;
	float center = get_height(point, time);
	float right = get_height(point + vec2(STEP, 0.0), time);
	float front = get_height(point + vec2(0.0, STEP), time);
	// Small waves disappear far away. If not, they flicker.
	float far = length(VERTEX);
	float strength = wave_strength * mix(1.0, 0.12, smoothstep(15.0, 350.0, far));
	vec3 normal = vec3((center - right) / STEP, 1.0 / max(strength, 0.001), (center - front) / STEP);
	// Rain makes small rings near the camera.
	if (wet > 0.0 && far < 60.0) {
		vec2 rings = get_ripples(place.xz, TIME) * wet * smoothstep(60.0, 10.0, far) * 0.35;
		normal += vec3(rings.x, 0.0, rings.y) / max(strength, 0.001);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normal), 0.0)).xyz);
	// High waves let more light through. Large areas have different colors.
	float areas = dirt_noise(place.xz * 0.012 + time * 0.004);
	float light = smoothstep(0.1, 0.45, center) * 0.6 + areas * 0.4;
	ALBEDO = mix(deep_color, light_color, light);
	ROUGHNESS = mix(0.04, 0.22, smoothstep(20.0, 500.0, far)) + wet * 0.06;
	SPECULAR = 0.6;
}
