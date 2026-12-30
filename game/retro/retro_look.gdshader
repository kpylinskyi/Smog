shader_type canvas_item;
// Makes large pixels, and uses only a small number of colors.

/** The picture of the 3D view. */
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
/** The size of one large pixel, in pixels of the screen. retro_look.gd changes it. */
uniform int pixel_size = 4;
/** The number of steps for red, green and blue. retro_look.gd changes it. */
uniform int color_steps = 24;
/** The strength of the small dots between two colors. retro_look.gd changes it. */
uniform float dots : hint_range(0.0, 1.0) = 0.8;

/** An order of 16 points. Neighbors have very different values, so the eye mixes them. */
const float PATTERN[16] = float[](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0);

/** Calculates one pixel of the screen. */
void fragment() {
	// 1. All points in one large pixel read the same place of the picture.
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	ivec2 cell = ivec2(floor(SCREEN_UV * size / float(pixel_size)));
	vec2 point = (vec2(cell) + 0.5) * float(pixel_size);
	vec3 color = textureLod(screen, min(point, size - 0.5) / size, 0.0).rgb;
	// 2. Move the color a small distance up or down, and then use the nearest step.
	float place = (PATTERN[(cell.y & 3) * 4 + (cell.x & 3)] + 0.5) / 16.0 - 0.5;
	float steps = float(color_steps - 1);
	COLOR = vec4(floor(color * steps + 0.5 + place * dots) / steps, 1.0);
}
