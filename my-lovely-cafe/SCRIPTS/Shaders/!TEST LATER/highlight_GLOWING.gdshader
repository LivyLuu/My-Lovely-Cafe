// Outline Highlight Shader (Pulsing Item Glow) for Godot 4
// MIT License. Copyright (c) 2026 gennai (https://gennai.itch.io)
//
// A glowing outline for pickups, interactables and selected objects. It is an inverted-hull
// pass: the mesh is pushed out along its normals and only the back faces are drawn, so a
// coloured shell shows around the silhouette. Use it as the Next Pass of the object's
// material (Material > Next Pass), or on a second MeshInstance3D that copies the first.
// It works best on meshes with smooth normals (spheres, capsules, rounded props). Hard
// edged boxes will show gaps at the corners.
//
// The outline breathes with pulse_speed and pulse_amount, and a bright band of light sweeps
// up the object every few seconds (shine_speed, 0 turns it off). Switch it on and off by
// animating the intensity uniform. Values above 1 bloom when Glow is on in the
// WorldEnvironment. No textures, and it looks the same on every renderer.
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

group_uniforms outline;
// Thickness of the outline in metres, measured along the surface normal.
uniform float width : hint_range(0.0, 0.3) = 0.04;
uniform vec4 outline_color : source_color = vec4(1.0, 0.75, 0.2, 1.0);
// Brightness. 0 hides the outline. Values above 1 bloom with Glow.
uniform float intensity : hint_range(0.0, 8.0) = 2.5;

group_uniforms pulse;
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.5;
// How much the width and brightness swing. 0 is a steady outline.
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.35;
// Offset so several objects do not pulse together.
uniform float pulse_offset : hint_range(0.0, 6.3) = 0.0;

group_uniforms shine;
// Speed of the light band sweeping up the object. 0 = off.
uniform float shine_speed : hint_range(0.0, 3.0) = 0.7;
// Height of the object in metres, so the band knows where to start and stop.
uniform float object_height : hint_range(0.1, 10.0) = 1.5;
uniform vec4 shine_color : source_color = vec4(1.0, 1.0, 0.9, 1.0);

varying float v_y;

void vertex() {
	float p = 0.5 + 0.5 * sin(TIME * pulse_speed + pulse_offset);
	float w = width * (1.0 - pulse_amount * 0.5 + pulse_amount * p);
	VERTEX += NORMAL * w;
	v_y = VERTEX.y;
}

void fragment() {
	float p = 0.5 + 0.5 * sin(TIME * pulse_speed + pulse_offset);
	float b = 1.0 - pulse_amount * 0.6 + pulse_amount * 0.6 * p;
	vec3 c = outline_color.rgb * b;
	if (shine_speed > 0.0) {
		float k = fract(TIME * shine_speed * 0.5 + pulse_offset * 0.1);
		float y = v_y / object_height + 0.5;
		float band = exp(-pow((y - (k * 1.6 - 0.3)) * 5.0, 2.0));
		c += shine_color.rgb * band * 1.5;
	}
	ALBEDO = c * intensity;
	ALPHA = 1.0;
}
