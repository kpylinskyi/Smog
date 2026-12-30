shader_type sky;
// Paints the sky: a horizon with haze, clouds and a sun. The first directional light of the
// scene gives the direction and the color of the sun.

#include "res://assets/shaders/variation.gdshaderinc"

/** The color of the sky above the city during the day. */
uniform vec3 top_color : source_color = vec3(0.27, 0.40, 0.55);
/** The color of the haze near the horizon during the day. */
uniform vec3 horizon_color : source_color = vec3(0.76, 0.75, 0.70);
/** The color under the horizon. It is similar to far water. */
uniform vec3 ground_color : source_color = vec3(0.45, 0.50, 0.51);
/** A high value makes the haze above the city thicker. */
uniform float haze : hint_range(0.0, 1.0) = 0.7;
/** The color of the clouds during the day. */
uniform vec3 cloud_color : source_color = vec3(0.93, 0.92, 0.89);
/** 0 is a clear sky. 1 is a sky full of clouds. */
uniform float clouds : hint_range(0.0, 1.0) = 0.45;
/** The size of the sun, in degrees. The real sun has 0.5 degrees. */
uniform float sun_size : hint_range(0.1, 5.0) = 1.6;
/** The strength of the light around the sun. */
uniform float sun_glow : hint_range(0.0, 2.0) = 0.8;
/** 0 is the day and 1 is the night. day_night.gd changes it. */
uniform float night : hint_range(0.0, 1.0) = 0.0;
/** 1 is the time when the sun is at the horizon. */
uniform float evening : hint_range(0.0, 1.0) = 0.0;
/** 1 is a rainy sky without sun. day_night.gd changes it. */
uniform float rain : hint_range(0.0, 1.0) = 0.0;
/** The color of the rain clouds during the day. */
uniform vec3 rain_color : source_color = vec3(0.60, 0.63, 0.65);
/** The color of the sky at night. */
uniform vec3 night_color : source_color = vec3(0.13, 0.17, 0.29);
/** The lights of the city make the haze orange at night. */
uniform vec3 city_glow : source_color = vec3(0.52, 0.38, 0.29);
/** The color of the sky near the sun at sunrise and at sunset. */
uniform vec3 evening_color : source_color = vec3(1.0, 0.42, 0.16);

/** Calculates the color of the sky in one direction. The parts come from back to front. */
void sky() {
	float height = EYEDIR.y;
	// 1. The haze makes the lower part of the sky light.
	float haze_part = exp(-max(height, 0.0) * mix(9.0, 2.2, haze));
	vec3 color = mix(top_color, horizon_color, haze_part);
	color = mix(color, rain_color * mix(0.72, 1.12, haze_part), rain * 0.92);
	// Rain clouds at night are gray and brown, because they show the light of the city.
	vec3 night_rain = mix(vec3(0.25, 0.23, 0.25), city_glow * 0.8, haze_part * 0.7);
	vec3 night_sky = mix(night_color, city_glow, haze_part * haze_part * 0.8);
	color = mix(color, mix(night_sky, night_rain, rain), night);
	float sun = LIGHT0_ENABLED ? dot(EYEDIR, LIGHT0_DIRECTION) : -1.0;
	// In the evening, the sky near the sun is orange. The other side is pink and blue.
	float near_sun = pow(max(dot(normalize(vec3(EYEDIR.x, 0.0, EYEDIR.z) + 0.0001),
			normalize(vec3(LIGHT0_DIRECTION.x, 0.0, LIGHT0_DIRECTION.z) + 0.0001)), 0.0), 2.0);
	vec3 dusk = mix(vec3(0.62, 0.42, 0.45), evening_color, near_sun);
	float dusk_part = evening * (1.0 - rain * 0.75) * (1.0 - night * 0.75) * haze_part;
	color = mix(color, dusk, dusk_part * mix(0.45, 0.95, near_sun));
	// Stars: one random point in some cells of a grid around the city.
	if (night > 0.05 && height > 0.0) {
		vec3 star_place = EYEDIR * 90.0;
		vec3 star_cell = floor(star_place);
		vec4 star = hash_4(star_cell.xy + star_cell.z * 37.0);
		float star_far = length(fract(star_place) - 0.25 - star.xyz * 0.5);
		float is_star = step(0.93, star.w) * smoothstep(0.16, 0.04, star_far);
		is_star *= night * (1.0 - rain) * (1.0 - haze_part);
		color += vec3(0.8, 0.85, 1.0) * is_star * mix(0.3, 1.2, star.x);
	}
	// 2. The clouds are on a flat layer high above the city. They disappear in the haze.
	float cover = 0.0;
	if (height > 0.01) {
		vec2 place = EYEDIR.xz / (height + 0.12) * 1.6;
		float shape = dirt_noise(place + dirt_noise(place * 0.7) * 1.5);
		shape = shape * 0.75 + dirt_noise(place * 4.0) * 0.25;
		float limit = mix(0.85, 0.25, mix(clouds, 1.05, rain));
		cover = smoothstep(limit, limit + 0.28, shape) * smoothstep(0.03, 0.25, height);
		// Clouds are darker in the middle, and light near the sun.
		vec3 cloud = cloud_color * mix(1.0, 0.72, smoothstep(limit + 0.1, limit + 0.5, shape));
		vec3 rain_cloud = rain_color * mix(1.05, 0.65, smoothstep(limit, limit + 0.45, shape));
		cloud = mix(cloud, rain_cloud, rain);
		vec3 dusk_cloud = mix(vec3(0.6, 0.45, 0.45), evening_color, near_sun);
		cloud = mix(cloud, dusk_cloud, evening * 0.7 * (1.0 - rain * 0.7));
		cloud = mix(cloud, mix(vec3(0.045, 0.042, 0.055), vec3(0.17, 0.155, 0.16), rain), night);
		cloud += LIGHT0_COLOR * LIGHT0_ENERGY * pow(max(sun, 0.0), 24.0) * 0.35;
		color = mix(color, cloud, cover * 0.85);
	}
	// 3. The sun has a bright disk and a soft light around it.
	float edge = cos(radians(sun_size * 0.5));
	float disk = smoothstep(edge - 0.00006, edge + 0.00002, sun);
	disk *= (1.0 - cover * 0.8) * (1.0 - rain);
	// At night, the same light is the moon. It has a weak light around it.
	color += LIGHT0_COLOR * disk * mix(12.0, 1.6, night);
	float glow = pow(max(sun, 0.0), 350.0) * 0.9 + pow(max(sun, 0.0), 16.0) * 0.18;
	color += LIGHT0_COLOR * sun_glow * LIGHT0_ENERGY * (1.0 - rain * 0.85) * glow;
	// 4. The part under the horizon.
	color = mix(color, ground_color * mix(1.0, 0.06, night), smoothstep(0.0, -0.06, height));
	COLOR = color;
}
