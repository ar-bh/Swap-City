shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 albedo : source_color = vec4(1.0, 0.85, 0.15, 1.0);
uniform float spacing = 0.42;
uniform float dot_size = 0.14;

varying float along;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[2].xyz;
	float axis_len = length(axis);
	if (axis_len > 0.0001) {
		axis /= axis_len;
	}
	along = dot(world - origin, axis);
}

void fragment() {
	float wrapped = mod(along + 1000.0, spacing);
	if (abs(wrapped - spacing * 0.5) > dot_size * 0.5) {
		discard;
	}
	ALBEDO = albedo.rgb;
}
