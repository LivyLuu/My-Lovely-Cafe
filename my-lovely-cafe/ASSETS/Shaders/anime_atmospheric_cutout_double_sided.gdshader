shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The code lives in anime_atmospheric.gdshaderinc. This is the CUTOUT, Backface Culling OFF version.
#define ANIME_CUTOUT
#include "anime_atmospheric.gdshaderinc"
