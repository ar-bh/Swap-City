shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 hot : source_color = vec4(1.0, 0.62, 0.12, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.24, 0.04, 1.0);
uniform vec4 cool : source_color = vec4(0.62, 0.04, 0.02, 1.0);
uniform float scale = 0.22;
uniform float speed = 0.5;

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world.xz * scale;
	float t = TIME * speed;
	float n = sin(p.x * 2.3 + t) * sin(p.y * 1.9 - t * 0.7);
	n += 0.6 * sin((p.x + p.y) * 3.7 + t * 1.3);
	n += 0.35 * sin(p.x * 7.1 - p.y * 5.3 - t * 2.1);
	n = n * 0.32 + 0.5;
	vec3 color = mix(cool.rgb, mid.rgb, smoothstep(0.15, 0.55, n));
	color = mix(color, hot.rgb, smoothstep(0.62, 0.9, n));
	ALBEDO = color;
}
