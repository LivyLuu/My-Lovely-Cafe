shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

// Soft, swaying anime grass built for Quest.
//   - Real blade geometry: no textures, no transparency, no discard, so the GPU's early depth test works.
//   - All the motion and colour work is done per vertex; each pixel does almost nothing.
//   - It does not cast or receive shadows (shadow lookups per pixel are the expensive part of grass).
//
// Use it through a GrassPatch node (grass_patch.gd), which builds the blades. The mesh it expects:
//   VERTEX = (blade base x, this blade's height factor, blade base z)
//   NORMAL = the direction the blade droops toward
//   UV     = (random number for this blade, height along the blade 0..1)
//   UV2    = this vertex's sideways offset, for a blade 1 metre wide
//   INSTANCE_CUSTOM.x = this tuft's length variation, .y = distance where it has shrunk away (0 = never)

group_uniforms Shape;
uniform float grass_length : hint_range(0.02, 1.5, 0.01) = 0.25;
uniform float blade_width : hint_range(0.002, 0.1, 0.001) = 0.038;
uniform float droop : hint_range(0.0, 1.0, 0.01) = 0.25;

group_uniforms Wind;
uniform float wind_strength : hint_range(0.0, 1.0, 0.01) = 0.2;
uniform float wind_speed : hint_range(0.0, 6.0, 0.05) = 1.6;
uniform vec2 wind_direction = vec2(1.0, 0.35);
// Metres from one gust to the next.
uniform float wave_size : hint_range(0.5, 20.0, 0.1) = 4.0;
// Small quick shiver of individual blades on top of the big sway.
uniform float flutter : hint_range(0.0, 1.0, 0.01) = 0.25;

group_uniforms Colors;
uniform vec4 root_color : source_color = vec4(0.07, 0.23, 0.17, 1.0);
uniform vec4 tip_color : source_color = vec4(0.40, 0.69, 0.27, 1.0);
// Large soft patches of a second tip colour across the field.
uniform vec4 patch_color : source_color = vec4(0.72, 0.72, 0.26, 1.0);
uniform float patch_amount : hint_range(0.0, 1.0, 0.01) = 0.6;
uniform float patch_size : hint_range(0.3, 20.0, 0.1) = 2.5;
uniform float blade_variation : hint_range(0.0, 1.0, 0.01) = 0.3;
// Tips brighten as a gust passes, so you can see the wind roll across the grass.
uniform float wind_sheen : hint_range(0.0, 1.0, 0.01) = 0.18;

group_uniforms Lighting;
// Tint where light only grazes the ground (evening, back of a lamp).
uniform vec4 shade_color : source_color = vec4(0.45, 0.50, 0.75, 1.0);
// Raise this if the grass looks darker than the anime-shaded props around it.
uniform float brightness : hint_range(0.0, 4.0, 0.05) = 0.9;
group_uniforms;

varying vec3 blade_color;

void vertex() {
	float t = UV.y;       // 0 at the root, 1 at the tip
	float random = UV.x;
	vec3 base = vec3(VERTEX.x, 0.0, VERTEX.z);
	vec3 base_world = (MODEL_MATRIX * vec4(base, 1.0)).xyz; // includes this tuft's own placement

	float blade_length = grass_length * VERTEX.y * (1.0 + INSTANCE_CUSTOM.x);
	// Far away the blades shrink into the ground (no popping, and no transparency needed).
	float visible_amount = 1.0;
	if (INSTANCE_CUSTOM.y > 0.0) {
		visible_amount = 1.0 - smoothstep(INSTANCE_CUSTOM.y * 0.7, INSTANCE_CUSTOM.y, distance(CAMERA_POSITION_WORLD, base_world));
	}
	blade_length *= visible_amount;

	// Wind: a broad wave rolling across the field, wiggled so its front isn't a ruler-straight line,
	// plus a quick little flutter that differs per blade.
	vec2 wind = normalize(wind_direction + vec2(0.0001, 0.0));
	float across = dot(base_world.xz, vec2(-wind.y, wind.x));
	float gust = sin(dot(base_world.xz, wind) * (TAU / wave_size) - TIME * wind_speed + sin(across * 0.9) * 0.9);
	float shiver = sin(TIME * wind_speed * 3.1 + random * TAU + across * 2.0) * flutter;
	// Swings back and forth, leaning a little more downwind than upwind.
	vec2 sway = wind * (gust * 0.8 + 0.3 + shiver * 0.6) * wind_strength;

	// The sway is in world space; undo this tuft's rotation so every tuft leans the same way.
	float scale = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	vec2 sway_local = (vec4(sway.x, 0.0, sway.y, 0.0) * MODEL_MATRIX).xz / scale;

	// Bend grows with height squared: the root stays planted and the tip moves most.
	vec2 bend = (NORMAL.xz * droop + sway_local) * blade_length * t * t;
	float reach = blade_length * t;
	vec3 position = base;
	position.xz += UV2 * blade_width * visible_amount + bend;
	// Leaning over lowers the blade, so it keeps roughly its length instead of stretching.
	position.y = sqrt(max(reach * reach - dot(bend, bend), reach * reach * 0.2));
	VERTEX = position;
	NORMAL = vec3(0.0, 1.0, 0.0);

	// Colour (per vertex, so the pixel shader has nothing to calculate).
	float patches = sin(base_world.x / patch_size * 2.1) * sin(base_world.z / patch_size * 1.7 + 1.3)
			+ sin((base_world.x - base_world.z) / patch_size * 0.9 + 2.0) * 0.4;
	vec3 tip = mix(tip_color.rgb, patch_color.rgb, smoothstep(-0.1, 0.8, patches) * patch_amount);
	vec3 color = mix(root_color.rgb, tip, smoothstep(0.0, 0.9, t));
	color *= 1.0 + (random - 0.5) * blade_variation;
	color += tip * (wind_sheen * t * t * smoothstep(0.2, 1.0, gust));
	blade_color = color;
}

void fragment() {
	ALBEDO = blade_color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Light every blade like the ground it grows from. This keeps the field soft and even, instead of
	// flickering light and dark as blades turn (and blades seen from behind don't go black).
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void light() {
	float facing = smoothstep(-0.2, 0.6, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += mix(shade_color.rgb, vec3(1.0), facing) * LIGHT_COLOR * (ATTENUATION * brightness / PI);
}
