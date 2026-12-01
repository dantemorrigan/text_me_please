shader_type canvas_item;
render_mode unshaded;

uniform sampler2D figure_layer : source_color, filter_linear, repeat_disable;
uniform float motion = 0.0;

void fragment() {
	vec2 upper_left = vec2(mix(0.87, 0.53, smoothstep(0.0, 1.0, motion)), 0.04);
	vec2 figure_uv = (UV - upper_left) / vec2(0.48, 1.18);
	float inside = step(0.0, figure_uv.x) * step(figure_uv.x, 1.0) * step(0.0, figure_uv.y) * step(figure_uv.y, 1.0);
	float opacity = smoothstep(0.0, 0.22, motion) * (1.0 - smoothstep(0.50, 1.0, motion));
	vec4 figure = texture(figure_layer, figure_uv);
	COLOR = vec4(figure.rgb * 0.40, figure.a * inside * opacity * 0.86);
}
