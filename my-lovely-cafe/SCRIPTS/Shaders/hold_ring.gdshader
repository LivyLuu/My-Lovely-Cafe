shader_type spatial;
render_mode unshaded;

// The hold button's progress ring: a soft-edged circle that fills clockwise from the top as
// `value` goes from 0 to 1. Same settings as XR Tools' ring shader, but its see-through amount
// (ALPHA) is kept between 0 and 1. Without that, PC (Forward+, which draws in HDR) shows the
// outside of the ring as a black square and makes the ring glow. The Quest's Compatibility
// renderer clamps it by itself, which is why it only looked wrong on PC.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float value : hint_range(0.0, 1.0) = 0.0; // how full the ring is
uniform float fade = 0.05;  // how soft the edges are
uniform float radius = 0.8; // where the ring sits: 1.0 touches the edge of the square
uniform float width = 0.2;  // how thick the ring is

void fragment() {
	vec2 p = UV * 2.0 - 1.0; // -1..1 across the square, 0 in the middle, y = -1 at the top
	float dist = length(p);

	// Below 0 inside the ring's band, climbing past 1 within `fade` of its edges.
	float outside_band = (abs(dist - radius) - width * 0.5) / fade;

	// How far round from the top this pixel is, 0..1 going clockwise. Below 0 = already filled.
	vec2 dir = dist > 0.0001 ? p / dist : vec2(0.0, -1.0); // (the very middle has no direction)
	float turn = acos(clamp(-dir.y, -1.0, 1.0)) / TAU; // 0 at the top, 0.5 at the bottom
	if (dir.x < 0.0) {
		turn = 1.0 - turn; // the left side carries on from 0.5 back up to 1
	}
	float past_fill = (turn - value) * TAU / fade;

	ALBEDO = albedo.rgb;
	ALPHA = clamp(1.0 - max(outside_band, past_fill), 0.0, 1.0) * albedo.a;
}
