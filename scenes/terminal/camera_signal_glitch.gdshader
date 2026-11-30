shader_type canvas_item;
render_mode unshaded;

float noise(vec2 point) {
	return fract(sin(dot(point, vec2(39.34, 17.71))) * 37451.73);
}

void fragment() {
	float field = floor(TIME * 24.0);
	float row = floor(UV.y * 185.0);
	float band_position = fract(UV.y + TIME * 2.9);
	float dropout = 1.0 - smoothstep(0.06, 0.18, band_position);
	float row_noise = noise(vec2(row, field));
	float snow = noise(vec2(floor(UV.x * 260.0) + field * 31.0, row));
	float level = mix(0.08, 0.72, snow * snow) + step(0.94, row_noise) * 0.24;
	float opacity = 0.13 + dropout * 0.58 + step(0.94, row_noise) * 0.28;
	COLOR = vec4(vec3(level) * vec3(0.92, 1.0, 0.96), opacity);
}
