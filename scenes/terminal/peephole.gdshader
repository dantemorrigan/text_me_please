shader_type canvas_item;
render_mode unshaded;

uniform bool dimmed = false;
uniform bool peephole = true;
uniform bool occupied = false;
uniform bool figure_visible = false;
uniform float figure_time = 0.0;
uniform float preview_time = -1.0;
uniform sampler2D figure_layer : source_color, filter_linear, repeat_disable;

vec2 figure_sample(vec2 lens) {
	float phase = figure_time * TAU / 8.0;
	float breath = sin(phase * 2.0) + 0.18 * sin(phase * 5.0 + 0.7);
	float sway = sin(phase) + 0.20 * sin(phase * 3.0);
	vec2 neck = vec2(0.45, 0.34);
	float above_hem = 1.0 - smoothstep(0.43, 0.98, lens.y);
	vec2 pose = lens - vec2(0.004 * sway, 0.003 * breath) * above_hem;
	float collar = 1.0 - smoothstep(0.27, 0.49, pose.y);
	float turn = (0.026 * sin(phase + 0.5) + 0.008 * sin(phase * 3.0)) * collar;
	vec2 from_neck = pose - neck;
	return neck + mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * from_neck;
}

void fragment() {
	float clock = preview_time >= 0.0 ? preview_time : TIME;
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float radius = length(p);
	vec2 lens = peephole ? vec2(0.5) + p * (0.41 + 0.035 * radius * radius) : UV;
	if (!figure_visible && peephole) {
		lens.y += sin(clock * 1.4) * 0.002;
	}
	if (occupied) {
		vec2 torso = (lens - vec2(0.643, 0.555)) / vec2(0.070, 0.061);
		float breath = exp(-dot(torso, torso) * 2.4);
		lens.y += sin(clock * 2.15) * 0.004 * breath;
	}
	vec3 scene = texture(TEXTURE, lens).rgb;
	if (figure_visible) {
		vec2 pose = figure_sample(lens);
		vec4 figure = texture(figure_layer, pose);
		float inside = step(0.0, pose.x) * step(pose.x, 1.0) * step(0.0, pose.y) * step(pose.y, 1.0);
		scene = mix(scene, figure.rgb, figure.a * inside);
	}
	float light_pool = exp(-dot(lens - vec2(0.60, 0.14), lens - vec2(0.60, 0.14)) * 7.0);
	float hum = figure_visible ? 0.0 : (sin(clock * 3.1) + 0.36 * sin(clock * 14.0)) * 0.04 * light_pool;
	float edge = peephole ? 1.0 - smoothstep(0.65, 0.99, radius) : 1.0;
	float circle = peephole ? 1.0 - smoothstep(0.94, 0.99, radius) : 1.0;
	vec3 rim = peephole ? vec3(0.08, 0.067, 0.042) * smoothstep(0.92, 0.98, radius) : vec3(0.0);
	vec3 shaded = scene * mix(0.28, 1.0, edge) * (dimmed ? 0.44 : 1.0 + hum);
	COLOR = vec4(shaded * circle + rim * (1.0 - smoothstep(0.98, 1.0, radius)), 1.0);
}
