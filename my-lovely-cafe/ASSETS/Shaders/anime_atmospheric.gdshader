shader_type spatial;
render_mode cull_back, specular_disabled;

// Base look
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color;

// The shadow band is TINTED rather than just darkened — this is the
// single biggest thing that sells "anime" over generic toon shading.
// Cool blue-purple for daytime scenes, warm orange-red for sunset —
// just swap this per material instance, same shader everywhere.
uniform vec4 shade_color : source_color = vec4(0.55, 0.5, 0.68, 1.0);
uniform float shade_threshold : hint_range(-1.0, 1.0) = 0.0;
uniform float shade_softness : hint_range(0.01, 0.5) = 0.08;

// Rim light — the glowing edge look. Tint this warm/orange for sunset
// backlighting, cooler for daytime.
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.65, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.5;

// Small sharp specular dot, classic anime hair/eye/glossy-surface
// highlight. Leave at 0.0 for matte props (wood, fabric); turn up for
// ceramics, glass, ceramics, ceramic mugs, metal.
uniform float highlight_strength : hint_range(0.0, 2.0) = 0.0;
uniform float highlight_size : hint_range(1.0, 128.0) = 48.0;

// Real-time shadows from the world's main light (the sun / moon): the shadow shapes other objects
// and the model's own limbs and ears throw onto the surface.
//   OFF (default): the material is still lit by the real light (its direction, colour and
//                  strength drive the toon shade), but the light's shadow map is ignored, so
//                  no extra shadow shapes land on top of the toon shade.
//   ON:            the light's shadow map darkens the material like any other lit surface.
// This only covers directional lights. A point or spot light that has shadows turned on still
// casts its shadows here: for those, Godot gives light() a single combined number (range
// falloff times shadow) that can't be pulled apart.
uniform bool receive_world_shadows = false;

// Emission: makes the material glow on its own, regardless of lighting (lamps, screens, eyes,
// magic). OFF by default, so nothing changes until you tick "Use Emission".
//   emission_color      tints the glow.
//   emission_texture    optional mask or glow map (white = glows, black = doesn't). Leave empty to
//                       glow evenly across the whole surface.
//   emission_intensity  how strong the glow is. 1 = the colour at full strength; above 1 is brighter
//                       (and will bloom if the environment has Glow turned on, unless you tick
//                       "Unaffected By Bloom" below).
// When off, the emission code (and its texture lookup) is skipped entirely, so it costs nothing.
uniform bool use_emission = false;
uniform vec4 emission_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D emission_texture : source_color, hint_default_white;
uniform float emission_intensity : hint_range(0.0, 16.0, 0.01) = 1.0;

// Unaffected By Bloom: the WorldEnvironment's Glow makes any pixel brighter than its "HDR Threshold"
// bloom, and Godot has no way to exclude one object from it. So this keeps the WHOLE material (lit
// colour, highlight, rim light and emission together) under that threshold instead. It does NOT need
// Use Emission to be on: it also stops a bright white prop from blooming just because lights and
// ambient light add up past 1.0.
//   - Every pixel is limited to 70% of the threshold (Godot's glow fades in a little below the
//     threshold, so right at it you'd still see a faint halo).
//   - The lights are added up and then softly compressed to that limit, so the toon shading keeps its
//     look in normal brightness and only the too-bright part is squeezed. The highlight is part of this.
//   - Rim light, emission glow and the lit surface share one budget, so they BLEND instead of piling
//     up: a fully glowing pixel shows just the glow colour, and the rim fades the surface into the
//     rim colour at the edges.
//   - The environment's own ambient light and sky reflections are switched off for this material (they
//     get added after the shader and can't be capped). The tinted shadow band still gives
//     the toon shading, but a surface no light reaches will look dark.
// Set Bloom Threshold to your WorldEnvironment's Glow > HDR Threshold (1.0 is Godot's default; the
// shader's limit is then 0.7). Raising BOTH lets the material be brighter. It can't help if the
// environment's Glow > Bloom is above 0, because that makes every pixel glow.
uniform bool unaffected_by_bloom = false;
uniform float bloom_threshold : hint_range(0.1, 8.0, 0.01) = 1.0;


// With the bloom limit on, ALBEDO is set to 1 (the engine multiplies the light by it, so light() applies the
// surface colour itself) so fragment() hands light() what it needs through two spare inputs: BACKLIGHT carries the
// surface colour, and ROUGHNESS (it does nothing here, since specular and reflections are off) carries
// how much of the brightness limit the lit part of this pixel may use (0..1).

// Squeezes values above `limit` smoothly down toward it: unchanged below 60% of the limit, then
// compressed so the result never reaches the limit.
vec3 soft_cap(vec3 x, float limit) {
	float knee = limit * 0.6;
	float room = max(limit - knee, 0.00001);
	vec3 over = max(x - vec3(knee), vec3(0.0));
	return min(x, vec3(knee)) + room * (vec3(1.0) - exp(-over / room));
}

void fragment() {
	vec3 surface = base_color.rgb * texture(albedo_texture, UV).rgb;
	ROUGHNESS = 1.0;

	// Rim light computed once here, reused for every light in light().
	vec3 view_dir = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, view_dir), 0.0, 1.0), rim_power);

	vec3 glow = vec3(0.0);
	if (use_emission) {
		glow = emission_color.rgb * texture(emission_texture, UV).rgb * emission_intensity;
	}

	if (unaffected_by_bloom) {
		float limit = bloom_threshold * 0.7;
		// The pixel's brightness budget is shared three ways: glow, rim and lit surface.
		float cover = 0.0;
		if (use_emission) {
			glow *= min(1.0, limit / max(max(glow.r, max(glow.g, glow.b)), 0.0001)); // scale down, keeping the hue
			cover = clamp(max(glow.r, max(glow.g, glow.b)) / limit, 0.0, 1.0);
		}
		float rim_share = clamp(fresnel * rim_strength, 0.0, 1.0) * (1.0 - cover);
		BACKLIGHT = surface;
		ROUGHNESS = (1.0 - cover) - rim_share;
		ALBEDO = vec3(1.0); // neutral: light() applies the surface colour itself (see the notes above)
		AO = 0.0;           // no ambient light on this material
		SPECULAR = 0.0;     // ...and no sky reflection
		EMISSION = glow + rim_color.rgb * limit * rim_share;
	} else {
		ALBEDO = surface;
		EMISSION = rim_color.rgb * fresnel * rim_strength + glow;
	}
}

void light() {
	// ATTENUATION is the light's range falloff multiplied by its shadow map. A directional light
	// has no range falloff, so for the sun it is ONLY the shadow map: using 1.0 instead ignores
	// the shadows while the light's direction and colour still shape the toon shade below.
	float atten = ATTENUATION;
	if (!receive_world_shadows && LIGHT_IS_DIRECTIONAL) {
		atten = 1.0;
	}

	// Two-band toon diffuse: smoothstep instead of a hard if/else, so
	// the band edge is soft (no jagged aliasing) at negligible extra cost.
	float ndotl = dot(NORMAL, LIGHT);
	float band = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndotl);

	vec3 lit = unaffected_by_bloom ? BACKLIGHT : ALBEDO;
	vec3 shadowed = lit * shade_color.rgb;
	vec3 diffuse = mix(shadowed, lit, band) * atten * LIGHT_COLOR;
	if (unaffected_by_bloom) {
		diffuse *= lit; // normally the engine multiplies the diffuse light by ALBEDO afterwards; here ALBEDO is 1
	}

	vec3 specular = vec3(0.0);
	if (highlight_strength > 0.0) {
		float spec = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), highlight_size);
		float spec_band = smoothstep(0.5, 0.52, spec);
		specular = spec_band * highlight_strength * LIGHT_COLOR * atten;
	}

	if (unaffected_by_bloom) {
		// Add this light to the running total (highlight included), then compress the total.
		DIFFUSE_LIGHT = soft_cap(DIFFUSE_LIGHT + diffuse + specular, bloom_threshold * 0.7 * ROUGHNESS);
	} else {
		DIFFUSE_LIGHT += diffuse;
		SPECULAR_LIGHT += specular;
	}
}
