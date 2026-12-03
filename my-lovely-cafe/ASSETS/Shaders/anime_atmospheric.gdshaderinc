// All of the anime shader. Edit it HERE: every version below uses this file, so they always match.
//                      Backface Culling on                    Backface Culling off
//   Opaque             anime_atmospheric.gdshader             anime_atmospheric_double_sided.gdshader
//   Cutout             anime_atmospheric_cutout.gdshader      anime_atmospheric_cutout_double_sided.gdshader
//   Transparent        anime_atmospheric_transparent.gdshader anime_atmospheric_transparent_double_sided.gdshader
// The "Transparency" dropdown and "Backface Culling" checkbox at the top of a material using any of them
// swap between them (addons/anime_shader_tools). Godot fixes both when a shader is compiled, so separate
// versions mean an opaque material never pays for transparency or double-sided drawing.
//   Opaque       solid; any transparency in the texture is ignored. The cheapest.
//   Cutout       holes where the texture is transparent (gates, fences, leaves). Hard edges, casts
//                correct shadows, no sorting problems. Almost as cheap as opaque. With NO texture,
//                Base Color's alpha decides instead: under Alpha Cutoff the whole thing disappears
//                (and is skipped entirely, which costs nothing).
//   Transparent  smooth see-through (glass, ghosts). Texture alpha x Base Color alpha. The most expensive,
//                can sort wrongly against other see-through things, and casts no shadow.

// Base look
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color;

#ifdef ANIME_CUTOUT
// Pixels whose alpha is below this are not drawn at all. The alpha is the texture's alpha; Base Color's
// alpha only counts when there is no texture (see below).
uniform float alpha_cutoff : hint_range(0.01, 1.0, 0.01) = 0.5;

// Cutout with NO texture has no holes to cut, so Base Color's alpha decides instead: under Alpha Cutoff
// the whole surface disappears. With a texture only the texture's alpha is used, whatever Base Color's
// alpha is, so a textured gate or leaf keeps working.
// An empty texture slot gives Godot's built-in 4x4 white texture (checked in Godot 4.6, both renderers),
// so that size means "no texture". Should Godot ever change it, this just falls back to texture alpha only.
varying flat float plain_cutout; // 1 = no texture, so Base Color's alpha is the alpha

void vertex() {
	plain_cutout = textureSize(albedo_texture, 0) == ivec2(4, 4) ? 1.0 : 0.0;
	// Nothing could survive the cutout: don't draw the mesh at all. Squashing every vertex to one point
	// makes every triangle flat, so the GPU throws the whole mesh away (the shadow pass too) instead of
	// testing and discarding every pixel one by one, which is far cheaper on Quest.
	if (plain_cutout > 0.5 && base_color.a < alpha_cutoff) {
		VERTEX = vec3(0.0);
	}
}
#endif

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

// Metal looks. Both are OFF by default and cost next to nothing while off. "Strength" is how much of the
// normal toon surface they replace (0 = none, 1 = all metal). The toon highlight, rim light and emission
// still go on top. With both on, the cubemap goes over the matcap.
//   Matcap    a painted picture of a shiny ball (see ASSETS/2D/Matcaps). You art-direct the look; it does
//             not reflect the room. It is worked out from the direction between your head and the surface
//             with "up" fixed to the world, so the shine doesn't turn when you tilt your head in VR.
//   Cubemap   a still snapshot of the room (make one with a CubemapBaker node), reflected properly, so it
//             slides across the surface as you move. Blur softens it; Tint colours it (gold, copper...).
group_uniforms Matcap;
uniform bool use_matcap = false;
uniform sampler2D matcap_texture : source_color, filter_linear_mipmap, repeat_disable, hint_default_white;
uniform float matcap_strength : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform vec4 matcap_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
group_uniforms Cubemap_Reflection;
uniform bool use_cubemap = false;
uniform samplerCube reflection_cubemap : source_color, filter_linear_mipmap;
uniform float cubemap_strength : hint_range(0.0, 1.0, 0.01) = 0.4;
uniform float cubemap_blur : hint_range(0.0, 7.0, 0.1) = 0.0;
uniform vec4 cubemap_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
group_uniforms;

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

// How much of the normal toon-lit surface is left after the matcap and cubemap have taken their share.
float lit_weight_left() {
	return (use_matcap ? 1.0 - matcap_strength : 1.0) * (use_cubemap ? 1.0 - cubemap_strength : 1.0);
}

void fragment() {
	vec4 albedo_sample = texture(albedo_texture, UV);
	vec3 surface = base_color.rgb * albedo_sample.rgb;
	ROUGHNESS = 1.0;

	// Writing ALPHA at all is what makes Godot treat a material as see-through, so the opaque versions
	// must not even contain these lines (that is why they are #ifdef'd and not a normal setting).
#ifdef ANIME_CUTOUT
	ALPHA = albedo_sample.a * mix(1.0, base_color.a, plain_cutout);
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
#endif
#ifdef ANIME_TRANSPARENT
	ALPHA = albedo_sample.a * base_color.a;
#endif

	// Rim light computed once here, reused for every light in light().
	vec3 view_dir = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, view_dir), 0.0, 1.0), rim_power);

	vec3 glow = vec3(0.0);
	if (use_emission) {
		glow = emission_color.rgb * texture(emission_texture, UV).rgb * emission_intensity;
	}

	// Matcap and cubemap. "metal" is the colour they put on the surface, already scaled by their strength.
	float lit_weight = lit_weight_left();
	vec3 metal = vec3(0.0);
	if (use_matcap || use_cubemap) {
		vec3 world_position = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 world_normal = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		// From the middle of your head, so both eyes see the same shine.
		vec3 to_camera = normalize(CAMERA_POSITION_WORLD - world_position);
		if (use_matcap) {
			vec3 right = cross(vec3(0.0, 1.0, 0.0), to_camera);
			right /= max(length(right), 0.0001); // looking straight down at it would otherwise divide by zero
			vec3 up = cross(to_camera, right);
			vec2 matcap_uv = vec2(dot(world_normal, right), -dot(world_normal, up)) * 0.495 + 0.5;
			metal = texture(matcap_texture, matcap_uv).rgb * matcap_tint.rgb * matcap_strength;
		}
		if (use_cubemap) {
			vec3 reflected = textureLod(reflection_cubemap, reflect(-to_camera, world_normal), cubemap_blur).rgb;
			metal = mix(metal, reflected * cubemap_tint.rgb, cubemap_strength);
		}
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
		// What glow and rim leave over is split between the metal look and the normal lit surface.
		float remaining = (1.0 - cover) - rim_share;
		BACKLIGHT = surface;
		ROUGHNESS = remaining * lit_weight;
		ALBEDO = vec3(1.0); // neutral: light() applies the surface colour itself (see the notes above)
		AO = 0.0;           // no ambient light on this material
		SPECULAR = 0.0;     // ...and no sky reflection
		EMISSION = glow + rim_color.rgb * limit * rim_share + soft_cap(metal, limit * (1.0 - lit_weight)) * remaining;
	} else {
		ALBEDO = surface;
		AO = lit_weight;             // ambient light fades out where the metal look takes over...
		SPECULAR = 0.5 * lit_weight; // ...and so does Godot's own sky reflection (0.5 is its default)
		EMISSION = rim_color.rgb * fresnel * rim_strength + glow + metal;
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
	diffuse *= lit_weight_left(); // less toon lighting where a matcap or cubemap has taken over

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
