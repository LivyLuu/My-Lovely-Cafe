shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque, shadows_disabled;

// Two small meshes share this one shader:
//   - A thin cylinder for the falling stream (is_splash = false)
//   - A flat disc for the splash on the floor (is_splash = true)
// Toggle the WHOLE EFFECT on/off by setting the parent node's
// `visible = false` in your script — cheapest option, a hidden node
// costs nothing to render.

uniform vec4 liquid_color : source_color = vec4(0.32, 0.18, 0.08, 0.85);

// Stream settings
uniform float flow_speed : hint_range(0.0, 10.0) = 3.0;
uniform float wobble_amount : hint_range(0.0, 0.02) = 0.004;
uniform float wobble_freq : hint_range(0.0, 20.0) = 6.0;

// Splash settings
uniform bool is_splash = false;
uniform float ring_frequency : hint_range(1.0, 40.0) = 14.0;
uniform float ring_speed : hint_range(0.0, 20.0) = 8.0;
uniform float splash_fade_radius : hint_range(0.1, 1.0) = 0.5;

varying float v_uv_y;

void vertex() {
	v_uv_y = UV.y;
	mat3 rot = mat3(MODEL_MATRIX);

	if (is_splash) {
		// Keep the splash disc lying flat, facing world-up, no matter
		// how its parent (the cup) is currently rotated.
		vec3 local_up = transpose(rot) * vec3(0.0, 1.0, 0.0);
		float height = dot(VERTEX, local_up);
		VERTEX -= local_up * height;
	} else {
		// Stream mesh: always stays upright in the WORLD, regardless of
		// the cup's rotation, and regardless of how this node is scaled.
		// The mesh is laid out along world directions (x -> world X,
		// y -> world up, z -> world Z) at this node's own scale, then that
		// world-space offset is converted back into the local space the
		// engine expects. (The old version rebuilt the direction from a
		// scaled vector and assumed it was unit length, so squashing the
		// node, e.g. scale.y = 0.18 to fit the spout-to-cup gap, divided
		// by zero and the whole stream disappeared.)
		vec3 node_scale = vec3(length(rot[0]), length(rot[1]), length(rot[2]));
		float wobble = sin(v_uv_y * wobble_freq + TIME * flow_speed) * wobble_amount;
		vec3 world_offset = vec3(VERTEX.x + wobble, VERTEX.y, VERTEX.z) * node_scale;
		VERTEX = inverse(rot) * world_offset;
	}
}

void fragment() {
	if (is_splash) {
		vec2 centered = UV - vec2(0.5);
		float dist = length(centered) * 2.0;

		float ring = sin(dist * ring_frequency - TIME * ring_speed) * 0.5 + 0.5;
		ring = smoothstep(0.55, 0.65, ring);
		float fade = 1.0 - smoothstep(splash_fade_radius * 0.6, splash_fade_radius, dist);

		ALBEDO = liquid_color.rgb;
		ALPHA = ring * fade * liquid_color.a;
	} else {
		// Scrolling band pattern for flow motion, tapered at both ends
		// so it blends into the cup rim and the splash below instead
		// of showing a hard cutoff edge.
		float flow = fract(v_uv_y * 3.0 - TIME * flow_speed);
		float band = smoothstep(0.0, 0.5, flow) * smoothstep(1.0, 0.5, flow);
		float taper = smoothstep(0.0, 0.08, v_uv_y) * smoothstep(1.0, 0.92, v_uv_y);

		ALBEDO = liquid_color.rgb;
		ALPHA = mix(0.6, 1.0, band) * taper * liquid_color.a;
	}
}
