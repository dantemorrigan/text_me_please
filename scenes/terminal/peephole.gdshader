shader_type canvas_item;
render_mode unshaded;

uniform bool dimmed = false;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float radius = length(p);
	vec2 lens = vec2(0.5) + p * (0.41 + 0.035 * radius * radius);
	lens.y += sin(TIME * 1.4) * 0.003;
	vec3 scene = texture(TEXTURE, lens).rgb;
	float edge = 1.0 - smoothstep(0.65, 0.99, radius);
	float circle = 1.0 - smoothstep(0.94, 0.99, radius);
	vec3 rim = vec3(0.08, 0.067, 0.042) * smoothstep(0.92, 0.98, radius);
	vec3 shaded = scene * mix(0.28, 1.0, edge) * (dimmed ? 0.44 : 1.0);
	COLOR = vec4(shaded * circle + rim * (1.0 - smoothstep(0.98, 1.0, radius)), 1.0);
}
