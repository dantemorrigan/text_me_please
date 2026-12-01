shader_type canvas_item;
render_mode unshaded;

uniform bool upgraded = false;
uniform bool visitor_present = false;
uniform bool corridor_figure_visible = false;
uniform sampler2D corridor_figure : source_color, repeat_disable, filter_linear;

float grain_at(vec2 point) {
	vec3 p = fract(point.xyx * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 overlay_corridor_figure(vec3 background, vec2 uv) {
	if (!corridor_figure_visible) {
		return background;
	}
	float sway = 0.004 * sin(TIME * 1.7);
	vec2 actor_uv = (uv - vec2(0.744 + sway, 0.714)) / vec2(0.43, 0.79) + 0.5;
	actor_uv.x += (actor_uv.y - 0.5) * 0.06;
	float inside = step(0.0, actor_uv.x) * step(actor_uv.x, 1.0) * step(0.0, actor_uv.y) * step(actor_uv.y, 1.0);
	vec4 actor = texture(corridor_figure, actor_uv);
	return mix(background, actor.rgb * vec3(0.82, 0.91, 0.85), actor.a * inside);
}

void fragment() {
	if (upgraded) {
		vec4 source = texture(TEXTURE, UV);
		source.rgb = overlay_corridor_figure(source.rgb, UV);
		vec3 lifted = mix(source.rgb, sqrt(source.rgb), 0.28);
		COLOR = vec4(lifted, source.a);
	} else {
		vec2 grid = vec2(192.0, 144.0);
		vec2 cell = floor(UV * grid);
		float field = floor(TIME * 17.0);
		float row_noise = grain_at(vec2(cell.y, field));
		vec2 sample_uv = (cell + vec2(0.5 + (row_noise - 0.5) * 0.85, 0.5)) / grid;
		vec4 source = texture(TEXTURE, sample_uv);
		source.rgb = overlay_corridor_figure(source.rgb, sample_uv);
		float light = dot(source.rgb, vec3(0.299, 0.587, 0.114));
		float grain = grain_at(cell + vec2(field * 13.1, field * 5.9)) - 0.5;
		float scanline = 0.82 + 0.18 * step(0.38, fract(UV.y * grid.y));
		float edge = clamp(1.0 - dot(UV - 0.5, UV - 0.5) * 1.1, 0.55, 1.0);
		float signal = pow(light, visitor_present ? 0.97 : 1.16)
			* (visitor_present ? 0.63 : 0.52) * scanline * edge
			+ grain * (visitor_present ? 0.115 : 0.15) + (row_noise - 0.5) * 0.036;
		vec3 image = vec3(max(0.012, signal)) * vec3(0.84, 0.95, 0.9);
		COLOR = vec4(image, source.a);
	}
}
