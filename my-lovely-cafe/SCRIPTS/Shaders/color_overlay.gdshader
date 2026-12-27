shader_type spatial;
// Paints one color over whatever is underneath. Put it in a material's Next Pass.
// Delete "unshaded, " below if you want the color to react to light and shadow.
render_mode unshaded, depth_draw_never;

uniform vec3 color : source_color = vec3(1.0, 0.35, 0.6);
/** 0 = you can't see it, 1 = it fully covers the material. */
uniform float opacity : hint_range(0.0, 1.0) = 0.5;
/** How bright the color is. 1 = exactly the color you picked. */
uniform float intensity : hint_range(0.0, 5.0) = 1.0;

void fragment() {
	vec3 paint = color * intensity;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Quest can't go brighter than 1, so fade toward white instead of turning into another color
	float brightest = max(paint.r, max(paint.g, paint.b));
	if (brightest > 1.0) {
		paint = mix(vec3(1.0), paint / brightest, 1.0 / brightest);
	}
#endif
	ALBEDO = paint;
	ALPHA = opacity;
}
