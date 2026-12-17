// Level Up Light Shader (Rising Rings and Sparkles) for Godot 4
// MIT License. Copyright (c) 2026 gennai (https://gennai.itch.io)
//
// A burst of light for level ups, heals, buffs and pickups. It goes on an open cylinder around
// the character: a CylinderMesh with top and bottom radius 0.8, height 2.4, cap_top and
// cap_bottom switched off, and 64 or more radial segments. Set it as Material Override and
// animate progress from 0 to 1 over 1 to 1.5 seconds. Three rings of light rise from the feet,
// thin streaks of light climb the sides, and sparkles float up and fade. The whole thing
// fades in and out on its own, so you can start it and forget it.
//
// color_main is the body of the light and color_hot the bright part of the rings: gold and
// white for a level up, green for a heal, blue for mana. intensity above 1 blooms when Glow is
// on. It is additive, so it needs a darker background than the light. No textures, and it
// looks the same in Forward+, Mobile and Compatibility.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

group_uniforms burst;
// 0 = nothing, 1 = finished. Animate this.
uniform float manual_progress : hint_range(0.0, 1.0) = 0.4;
uniform bool auto_play = true;
uniform float loop_seconds : hint_range(0.2, 10.0) = 1.5;
// Number of rings that rise.
uniform float ring_count : hint_range(1.0, 5.0) = 3.0;
// Thickness of each ring as a fraction of the height.
uniform float ring_width : hint_range(0.01, 0.3) = 0.06;
// Amount of vertical streaks on the sides.
uniform float streaks : hint_range(0.0, 1.0) = 0.7;
// Amount of sparkles.
uniform float sparkles : hint_range(0.0, 1.0) = 0.8;
uniform float seed : hint_range(0.0, 100.0) = 0.0;

group_uniforms look;
uniform vec4 color_main : source_color = vec4(1.0, 0.7, 0.15, 1.0);
uniform vec4 color_hot : source_color = vec4(1.0, 0.97, 0.8, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.5;

group_uniforms calm_circle;
// Which state: 0 = the burst, 1 = the calm circle on the floor. In between blends the two.
uniform float calm : hint_range(0.0, 1.0) = 0.0;
// How fast the calm circle flows.
uniform float flow_speed : hint_range(0.0, 2.0) = 0.35;

float lu_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Value noise that repeats every `period` cells across x, so it has no seam on a cylinder.
float lu_wrap_noise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	return mix(mix(lu_hash(vec2(x0, i.y)), lu_hash(vec2(x1, i.y)), f.x),
			mix(lu_hash(vec2(x0, i.y + 1.0)), lu_hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}

// The calm state: a soft ring on the floor with light drifting around inside it.
// A Godot cylinder keeps its bottom lid in the lower right quarter of the UVs, as a circle
// around (0.75, 0.75), and its sides in the upper half. So we can draw on just the floor.
float calm_light(vec2 uv, float side) {
	float t = TIME * flow_speed;
	if (uv.y <= 0.5) {
		// The sides: only a low haze right above the floor.
		float height = 1.0 - uv.y * 2.0;
		float haze = lu_wrap_noise(vec2(uv.x * 12.0 + t, t * 1.5), 12.0);
		return exp(-height * 22.0) * haze * 0.35 * side; // side: fades out at the edges
	}
	if (uv.x < 0.5) {
		return 0.0; // the top lid
	}
	vec2 p = (uv - vec2(0.75)) * 4.0; // -1 to 1 across the floor circle
	float dist = length(p);
	float around = atan(p.y, p.x) / TAU + 0.5; // 0 to 1 once around
	float wobble = lu_wrap_noise(vec2(around * 8.0 + t, dist * 2.0 - t), 8.0) - 0.5;
	float ring = exp(-pow((dist - 0.82 + wobble * 0.10) / 0.06, 2.0));
	// Two layers of light swirling opposite ways.
	float swirl = lu_wrap_noise(vec2((around + dist * 0.45) * 9.0 - t * 1.3, dist * 3.0 - t), 9.0)
			* lu_wrap_noise(vec2((around - dist * 0.30) * 6.0 + t, dist * 4.0 - t * 1.4), 6.0);
	float inside = smoothstep(0.95, 0.60, dist) * smoothstep(0.05, 0.45, dist);
	return ring * (0.45 + wobble * 0.5) + smoothstep(0.08, 0.75, swirl) * inside * 0.45;
}

void fragment() {
	float progress = auto_play ? fract(TIME / loop_seconds) : manual_progress;
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float env = smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.72, 1.0, progress));
	// 0 while the burst is whole, 1 while it comes apart at the end.
	float late = smoothstep(0.60, 0.95, progress);
	float rise = progress * 1.3;
	// Rings
	float rings = 0.0;
	for (int k = 0; k < 5; k++) {
		if (float(k) < ring_count) {
			float y = clamp(rise - float(k) * 0.18, 0.0, 1.2) / 1.2 * 1.05;
			float on = step(0.001, rise - float(k) * 0.18);
			rings += exp(-pow((h - y) / ring_width, 2.0)) * on * (1.0 - y * 0.6);
		}
	}
	rings *= 1.0 - late * 0.85;
	// Streaks: tall thin lines that slide up and fade near the top.
	float sx = UV.x * 36.0 + seed;
	float col = floor(sx);
	float r = lu_hash(vec2(col, seed));
	float line = smoothstep(0.22, 0.0, abs(fract(sx) - 0.5));
	float sy = fract(h * 0.6 - progress * (0.8 + r) + r * 3.0);
	float st = line * pow(sy, 3.0) * smoothstep(1.0, 0.86, sy) * step(0.35, r) * (1.0 - h);
	st *= streaks * (1.0 - late * 0.9);
	// Sparkles: small dots in a grid that move up.
	vec2 g = vec2(UV.x * 40.0, h * 14.0 - progress * 7.0);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float rr = lu_hash(id + seed);
	float dot_ = smoothstep(0.22, 0.0, length(f + (vec2(lu_hash(id + 3.0), lu_hash(id + 7.0)) - 0.5) * 0.4));
	float tw = 0.5 + 0.5 * sin(progress * 25.0 + rr * 20.0);
	float sp = dot_ * step(0.82, rr) * tw * sparkles * (1.0 - h * 0.5) * (1.0 + late * 0.8);
	// Let the light die out where the cylinder turns away from the camera, so the edge of the
	// mesh never shows up as a hard line.
	float side = smoothstep(0.30, 0.85, abs(dot(normalize(NORMAL), normalize(VIEW))));
	float bottom = smoothstep(0.0, 0.04, h);
	float tn = lu_wrap_noise(vec2(UV.x * 14.0, 5.0 + seed), 14.0);
	float top = 1.0 - smoothstep(0.60 + tn * 0.18, 0.96 + tn * 0.12, h);
	// Break the last of the light into grains instead of one flat sheet.
	float grain = lu_wrap_noise(vec2(UV.x * 30.0, h * 16.0 - progress * 5.0 + seed), 30.0);
	float frayed = mix(1.0, smoothstep(0.34, 0.82, grain), late);
	float v = (rings * 1.6 + st * 1.2 + sp * 2.0) * bottom * top * side * frayed;
	vec3 c = mix(color_main.rgb, color_hot.rgb, clamp(rings * 0.9 + sp, 0.0, 1.0));
	float glow = calm_light(UV, side);
	vec3 calm_color = mix(color_main.rgb, color_hot.rgb, clamp(glow * 0.6, 0.0, 1.0));
	ALBEDO = mix(c * intensity * env, calm_color * intensity, calm);
	ALPHA = mix(clamp(v * env, 0.0, 1.0), clamp(glow, 0.0, 1.0), calm);
}
