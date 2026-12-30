shader_type spatial;
// Paints the beach. The sand is wet and has foam near the water.

/** The height of the water, in meters. */
uniform float water_height = -2.0;
/** The color of dry sand. */
uniform vec3 sand_color : source_color = vec3(0.62, 0.53, 0.38);
/** The color of sand near the water. */
uniform vec3 wet_color : source_color = vec3(0.36, 0.30, 0.21);
/** 0 is dry and 1 is rain. day_night.gd changes it. */
uniform float wet : hint_range(0.0, 1.0) = 0.0;
/** The small spots in the sand. The shader uses only the red channel. */
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;

/** The position of the pixel in the world. */
varying vec3 place;

/** Sends the position in the world to fragment(). */
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

/** Paints the sand, the wet edge and the foam. */
void fragment() {
	float dirt = texture(grain, place.xz * 0.13).r * texture(grain, place.zx * 0.031).r;
	// The waves move the edge of the water up and down.
	float wave = sin(TIME * 0.7 + place.x * 0.15 + place.z * 0.1) * 0.12;
	wave += sin(place.x * 0.9 + place.z * 0.7) * 0.05;
	float above = place.y - water_height - wave;
	vec3 color = mix(wet_color, sand_color, smoothstep(0.1, 0.7, above)) * dirt;
	float foam = smoothstep(0.16, 0.08, above) * smoothstep(-0.05, 0.04, above);
	color *= mix(1.0, 0.6, wet);
	ALBEDO = mix(color, vec3(0.9), foam * 0.8);
	ROUGHNESS = mix(0.4, 1.0, smoothstep(0.1, 0.6, above) * (1.0 - wet * 0.4));
}
