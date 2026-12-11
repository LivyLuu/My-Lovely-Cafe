shader_type spatial;

uniform float speed : hint_range(0.1, 10.0) = 3.0;
uniform float min_scale : hint_range(0.1, 2.0) = 0.8;
uniform float max_scale : hint_range(0.1, 5.0) = 1.2;
uniform vec3 base_color : source_color = vec3(1.0);

void vertex() {
	# Convert sin(TIME) from [-1, 1] to [0, 1]
	float wave = (sin(TIME * speed) + 1.0) * 0.5;
	
	#Interpolate between min and max scale
	float current_scale = mix(min_scale, max_scale, wave);
	
	#x` Scale the mesh relative to its local origin
	VERTEX *= current_scale;
}

void fragment() {
	ALBEDO = base_color;
}
