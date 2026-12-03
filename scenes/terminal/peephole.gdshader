shader_type canvas_item;
render_mode unshaded;

uniform bool dimmed = false;
uniform float signal_tear : hint_range(0.0, 1.0) = 0.0;
uniform bool fill_cup = false;
uniform sampler2D coffee_atlas : source_color, filter_linear, repeat_disable;
uniform bool cup_overflow = false;
uniform float cup_level : hint_range(0.0, 1.0) = 0.0;
uniform float pour_progress : hint_range(0.0, 1.0) = 0.0;
uniform ivec2 visible_stock = ivec2(0);
uniform sampler2D stock_atlas : source_color, filter_linear, repeat_disable;
uniform vec4 stock_region = vec4(423.0, 282.0, 570.0, 254.0);
uniform int pantry_view = 0;
uniform bool pantry_replace_thermos = false;
uniform bool pantry_cooler = false;
uniform sampler2D pantry_models : source_color, filter_linear, repeat_disable;
uniform vec4 wall_clock_face = vec4(0.0);
uniform float wall_clock_minutes = 0.0;
// Center and horizontal/vertical falloff in the source photograph.
uniform vec4 room_light = vec4(0.0);
uniform vec4 emergency_light = vec4(0.0);
uniform bool peephole = true;
uniform bool occupied = false;
uniform bool figure_visible = false;
uniform float figure_time = 0.0;
uniform float preview_time = -1.0;
uniform float output_aspect = 1.6;
uniform float image_aspect = 1.6;
uniform sampler2D figure_layer : source_color, filter_linear, repeat_disable;
uniform bool phantom_visible = false;
uniform float phantom_time = 0.0;
uniform float phantom_dissolve : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D phantom_atlas : source_color, filter_linear, repeat_disable;
// Hover light: the silhouette of the object under the pointer (in the photograph's pixels) glows.
uniform sampler2D hover_mask : hint_default_black, filter_linear, repeat_disable;
uniform float hover_light : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hover_tint : source_color = vec3(0.89, 0.86, 0.79);
// The pantry models and stock painted over the counter light up with it.
uniform bool hover_props = false;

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

vec4 phantom_sample(vec2 lens) {
	float d = clamp(phantom_dissolve, 0.0, 1.0);
	float d2 = d * d;
	float sway = 0.010 * sin(phantom_time * 4.0);
	float wave = sin(lens.y * 46.0 + phantom_time * 16.0) * 0.042 * d
		+ sin(lens.y * 118.0 - phantom_time * 26.0) * 0.020 * d2;
	float band = floor(lens.y * 54.0);
	float tear_seed = fract(sin(dot(vec2(band, floor(phantom_time * 14.0)), vec2(127.1, 311.7))) * 43758.5453);
	float tear = (tear_seed - 0.5) * 0.13 * d2;
	vec2 warped = lens + vec2(wave + tear, -0.040 * d2);
	vec2 local = (warped - vec2(0.52 + sway, 0.97)) / vec2(0.79 * (1.0 + 0.12 * d), 1.60 * (1.0 + 0.18 * d2)) + 0.5;
	float frame = floor(mod(max(0.0, phantom_time - 0.60) * 8.0, 10.0));
	vec2 cell = vec2(mod(frame, 5.0), floor(frame / 5.0));
	vec2 cell_uv = clamp(local, vec2(0.004), vec2(0.996));
	vec4 actor = texture(phantom_atlas, (cell_uv + cell) / vec2(5.0, 2.0));
	if (d > 0.001) {
		vec2 shift = vec2(0.024 * d, 0.006 * d2);
		vec2 uv_r = clamp(local + shift, vec2(0.004), vec2(0.996));
		vec2 uv_b = clamp(local - shift, vec2(0.004), vec2(0.996));
		actor.r = texture(phantom_atlas, (uv_r + cell) / vec2(5.0, 2.0)).r;
		actor.b = texture(phantom_atlas, (uv_b + cell) / vec2(5.0, 2.0)).b;
	}
	float inside = step(0.0, local.x) * step(local.x, 1.0) * step(0.0, local.y) * step(local.y, 1.0);
	float grain = fract(sin(dot(floor(local * vec2(74.0, 52.0)) + vec2(floor(phantom_time * 12.0), 3.0), vec2(127.1, 311.7))) * 43758.5453);
	float erode = smoothstep(d * 1.15 - 0.22, d * 1.15 + 0.16, grain);
	float fade = (1.0 - smoothstep(0.0, 1.0, d)) * mix(1.0, erode, 0.58 * d);
	actor.a *= inside * fade;
	actor.rgb *= vec3(0.40, 0.55, 0.55) * mix(1.0, 0.42, d);
	return actor;
}

float hover_ring(vec2 lens, float radius) {
	vec2 pixel = radius / vec2(1008.0, 630.0);
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * TAU / 8.0;
		sum += texture(hover_mask, lens + vec2(cos(angle), sin(angle)) * pixel).r;
	}
	return sum / 8.0;
}

// The object itself brightens, its own edge catches a rim of light and a faint halo spills
// past the silhouette: no frame is drawn, so the shape is always exactly the object's.
vec3 light_up(vec3 scene, vec2 lens, float props, float clock) {
	float body = texture(hover_mask, lens).r;
	if (hover_props) {
		body = max(body, props);
	}
	float around = (hover_ring(lens, 2.5) + 0.6 * hover_ring(lens, 6.0)) / 1.6;
	float halo = clamp(around - body, 0.0, 1.0);
	float rim = clamp(body - around, 0.0, 1.0);
	float strength = hover_light * (0.93 + 0.07 * sin(clock * 3.2));
	return scene * (1.0 + 0.45 * body * strength) + hover_tint * (0.085 * body + 0.42 * rim + 0.20 * halo) * strength;
}

float tape_noise(vec2 coordinate) {
	return fract(sin(dot(coordinate, vec2(127.1, 311.7))) * 43758.5453);
}

float light_pool_mask(vec2 lens, vec4 beam) {
	vec2 offset = (lens - beam.xy) / beam.zw;
	return 1.0 - smoothstep(0.0, 1.0, dot(offset, offset));
}

float drifting_dust(vec2 lens, float now, vec2 velocity, float scale) {
	vec2 field = lens * scale + velocity * now;
	vec2 tile = floor(field);
	float seed = tape_noise(tile + vec2(scale, 9.0));
	vec2 center = vec2(0.15) + 0.70 * vec2(seed, tape_noise(tile + vec2(21.0, 7.0)));
	center += 0.066 * vec2(sin(now * 0.82 + seed * TAU), cos(now * 0.62 + seed * TAU));
	float distance_to_mote = length((fract(field) - center) * vec2(1.6, 1.0));
	float mote = 1.0 - smoothstep(0.014, 0.045 + 0.018 * seed, distance_to_mote);
	return mote * smoothstep(0.72, 0.93, seed) * (0.53 + 0.47 * sin(now * 1.03 + seed * 41.0));
}

vec3 room_atmosphere(vec3 scene, vec2 lens, float now) {
	if (room_light.z > 0.0 && !dimmed) {
		float beam = light_pool_mask(lens, room_light);
		if (beam > 0.0) {
			float interval = mod(now, 12.0);
			float flutter = smoothstep(0.04, 0.15, interval) * (1.0 - smoothstep(0.40, 0.68, interval));
			float exposure = 0.025 * sin(now * 1.4) - flutter * (0.12 + 0.045 * sin(now * 33.0));
			float dust = drifting_dust(lens, now, vec2(-0.057, -0.089), 26.0);
			dust += drifting_dust(lens, now, vec2(0.16, -0.13), 15.0) * 0.65;
			scene *= 1.0 + beam * exposure;
			scene += vec3(0.49, 0.45, 0.36) * dust * beam * 0.30;
		}
	}
	if (emergency_light.z > 0.0) {
		float beam = light_pool_mask(lens, emergency_light);
		float pulse = smoothstep(0.14, 0.84, 0.5 + 0.5 * sin(now * 2.3));
		scene += vec3(0.16, 0.048, 0.013) * beam * pulse * (dimmed ? 1.10 : 0.35);
	}
	return scene;
}

vec4 stock_layer(vec2 lens, int quantity, float row) {
	// Both rows share the same crop of the original room render.
	vec2 local = (lens * vec2(1008.0, 630.0) - stock_region.xy) / stock_region.zw;
	vec2 atlas_uv = (local + vec2(float(quantity - 1), row)) / vec2(3.0, 2.0);
	if (any(lessThanEqual(local, vec2(0.0))) || any(greaterThanEqual(local, vec2(1.0)))) {
		return vec4(0.0);
	}
	return texture(stock_atlas, atlas_uv);
}

float clock_hand(vec2 point, float angle, float length, float width) {
	vec2 direction = vec2(sin(angle), -cos(angle));
	vec2 segment = direction * clamp(dot(point, direction), -0.09, length);
	return 1.0 - smoothstep(width, width + 0.024, distance(point, segment));
}

vec3 paint_wall_clock(vec3 scene, vec2 lens) {
	vec2 point = (lens - wall_clock_face.xy) / wall_clock_face.zw;
	if (length(point) > 1.0) {
		return scene;
	}
	float hour = clock_hand(point, wall_clock_minutes * TAU / 720.0, 0.58, 0.050);
	float minute = clock_hand(point, wall_clock_minutes * TAU / 60.0, 0.82, 0.031);
	float pivot = 1.0 - smoothstep(0.065, 0.097, length(point));
	return mix(scene, vec3(0.037, 0.043, 0.043), max(max(hour, minute), pivot));
}

vec3 coffee_frame(vec2 local, float column) {
	return texture(coffee_atlas, (local + vec2(column, 0.0)) / vec2(7.0, 2.0)).rgb;
}

vec3 coffee_in_cup(vec3 scene, vec2 lens, float clock) {
	vec2 local = (lens * vec2(1008.0, 630.0) - vec2(217.0, 262.0)) / vec2(563.0, 352.0);
	vec2 margins = min(local, 1.0 - local);
	float patch = smoothstep(0.0, 0.035, min(margins.x, margins.y));
	if (patch <= 0.0 || (cup_level <= 0.0 && pour_progress <= 0.0)) {
		return scene;
	}
	float surface_y = min(mix(0.717, 0.541, cup_level), 0.582);
	vec2 impact = vec2(0.493, surface_y);
	vec2 surface_delta = (lens - impact) * vec2(1.0, 3.0);
	float ripple_dist = length(surface_delta);
	float ripple = sin(ripple_dist * 590.0 - clock * 22.0);
	float impact_strength = smoothstep(0.70, 1.0, pour_progress) * exp(-ripple_dist * 78.0);
	vec2 disturbed = local + vec2(0.0, ripple * impact_strength * 0.0036);
	float level_frame = cup_level * 5.0;
	float previous = floor(level_frame);
	vec3 liquid = mix(coffee_frame(disturbed, previous), coffee_frame(disturbed, min(previous + 1.0, 5.0)), fract(level_frame));
	if (cup_overflow) {
		liquid = coffee_frame(local, 6.0);
	}
	vec3 result = mix(scene, liquid, patch);
	if (pour_progress <= 0.0) {
		return result;
	}

	// Trace the stream in the photograph's coordinates so it shares the VHS lighting and noise.
	vec2 spout = vec2(0.498, 0.421);
	float fall = clamp((lens.y - spout.y) / (impact.y - spout.y), 0.0, 1.0);
	float travel = clock * 28.0 - fall * 17.0;
	float sideways = smoothstep(0.0, 0.30, fall) * (0.0013 * sin(travel) + 0.00045 * sin(2.3 * travel));
	float width = mix(0.0041, 0.0025, fall) * (1.0 + 0.17 * sin(travel * 1.3));
	float cross_section = (lens.x - mix(spout.x, impact.x, fall) - sideways) / width;
	float aa = max(fwidth(lens.x) / width, 0.16);
	float silhouette = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, abs(cross_section));
	float start = smoothstep(spout.y, spout.y + 0.002, lens.y);
	float end_y = mix(spout.y, impact.y, pour_progress);
	float end = 1.0 - smoothstep(end_y - 0.002, end_y + 0.0015, lens.y);
	vec2 coffee_sample = (vec2(0.476, 0.559) * vec2(1008.0, 630.0) - vec2(217.0, 262.0)) / vec2(563.0, 352.0);
	vec3 coffee_tone = coffee_frame(coffee_sample, 5.0);
	float highlight = (cross_section + 0.32 + 0.08 * sin(travel)) * 3.2;
	float sheen = exp(-highlight * highlight);
	float glint = 0.14 + 0.12 * sin(travel * 1.4);
	vec3 flow = coffee_tone * (0.38 + 0.29 * (1.0 - clamp(abs(cross_section), 0.0, 1.0))) + vec3(1.0, 0.86, 0.67) * sheen * glint;
	return mix(result, flow, silhouette * start * end * 0.96);
}

void fragment() {
	float clock = preview_time >= 0.0 ? preview_time : TIME;
	vec2 p = (UV - vec2(0.5)) * vec2(output_aspect, 1.0) * 2.5;
	float radius = length(p);
	vec2 crop = min(vec2(output_aspect / image_aspect, image_aspect / output_aspect), vec2(1.0));
	vec2 lens = peephole ? vec2(0.5) + p * (0.41 + 0.035 * radius * radius) : (UV - 0.5) * crop + 0.5;
	if (!figure_visible && peephole) {
		lens.y += sin(clock * 1.4) * 0.002;
	}
	if (occupied) {
		vec2 torso = (lens - vec2(0.643, 0.555)) / vec2(0.070, 0.061);
		float breath = exp(-dot(torso, torso) * 2.4);
		lens.y += sin(clock * 2.15) * 0.004 * breath;
	}
	float frame = floor(clock * 18.0);
	float row = floor(UV.y * 325.0);
	float drop = smoothstep(0.978, 1.0, tape_noise(vec2(row * 0.15, floor(frame * 0.22))));
	lens.x += (tape_noise(vec2(row, frame)) - 0.5) * (0.0013 + 0.007 * drop);
	if (signal_tear > 0.0) {
		float band = tape_noise(vec2(floor(UV.y * 27.0), frame));
		lens.x += (band - 0.5) * signal_tear * 0.022;
	}
	vec3 scene = texture(TEXTURE, lens).rgb;
	scene.r = texture(TEXTURE, lens + vec2(0.0013, 0.0)).r;
	scene.b = texture(TEXTURE, lens - vec2(0.0013, 0.0)).b;
	vec2 pantry_fit = max(vec2(output_aspect / image_aspect, image_aspect / output_aspect), vec2(1.0));
	vec2 fitted_pantry_uv = (UV - vec2(0.5)) * pantry_fit + vec2(0.5);
	float props = 0.0;
	if (pantry_view == 4) {
		// Use the unobstructed edge of the existing wall and worktop behind the new model.
		float worktop = 1.0 - abs(fract(lens.x * 1.45 + 0.27) * 2.0 - 1.0);
		scene = texture(TEXTURE, vec2(mix(0.81, 0.98, worktop), fitted_pantry_uv.y)).rgb;
		float brewer_shadow = light_pool_mask(fitted_pantry_uv, vec4(0.41, 0.85, 0.19, 0.051));
		float mug_shadow = light_pool_mask(fitted_pantry_uv, vec4(0.77, 0.91, 0.075, 0.020));
		scene *= 1.0 - 0.42 * max(brewer_shadow, mug_shadow);
	}
	if (pantry_replace_thermos) {
		vec4 area = pantry_view == 1 ? vec4(0.629, 0.402, 0.687, 0.587) : vec4(0.247, 0.214, 0.408, 0.857);
		vec2 edge = min(lens - area.xy, area.zw - lens);
		float mask = smoothstep(0.0, 0.015, min(edge.x, edge.y));
		float plaster_edge = pantry_view == 1 ? 0.622 : 0.228;
		vec3 left = texture(TEXTURE, vec2(max(plaster_edge, 2.0 * area.x - lens.x), lens.y)).rgb;
		vec3 right = texture(TEXTURE, vec2(2.0 * area.z - lens.x, lens.y)).rgb;
		vec3 patch = mix(left, right, smoothstep(area.x, area.z, lens.x));
		scene = mix(scene, patch, mask);
	}
	if (fill_cup) {
		scene = coffee_in_cup(scene, lens, clock);
	}
	if (pantry_view != 0) {
		if (pantry_view == 3 || pantry_view == 4) {
			vec4 models = texture(pantry_models, fitted_pantry_uv);
			vec2 inside = step(vec2(0.0), fitted_pantry_uv) * step(fitted_pantry_uv, vec2(1.0));
			if (pantry_view == 3) {
				scene *= 0.24;
			}
			scene = mix(scene, models.rgb, models.a * inside.x * inside.y);
		} else {
			vec4 models = texture(pantry_models, lens);
			vec2 machine_base = pantry_view == 1 ? vec2(0.661, 0.571) : vec2(0.322, 0.795);
			vec2 cooler_base = pantry_view == 1 ? vec2(0.769, 0.565) : vec2(0.687, 0.770);
			vec2 feet = pantry_view == 1 ? vec2(0.049, 0.018) : vec2(0.105, 0.032);
			float shadow = (pantry_replace_thermos ? light_pool_mask(lens, vec4(machine_base, feet)) : 0.0)
				+ (pantry_cooler ? light_pool_mask(lens, vec4(cooler_base, feet * 0.65)) : 0.0);
			scene *= 1.0 - 0.36 * min(shadow, 1.0);
			scene = mix(scene, models.rgb, models.a);
			props = models.a;
		}
	}
	if (visible_stock.y > 0) {
		vec4 sandwiches = stock_layer(lens, visible_stock.y, 1.0);
		scene = mix(scene, sandwiches.rgb, sandwiches.a);
		props = max(props, sandwiches.a);
	}
	if (visible_stock.x > 0) {
		vec4 water = stock_layer(lens, visible_stock.x, 0.0);
		scene = mix(scene, water.rgb, water.a);
		props = max(props, water.a);
	}
	if (wall_clock_face.z > 0.0) {
		scene = paint_wall_clock(scene, lens);
	}
	if (figure_visible) {
		vec2 pose = figure_sample(lens);
		vec4 figure = texture(figure_layer, pose);
		float inside = step(0.0, pose.x) * step(pose.x, 1.0) * step(0.0, pose.y) * step(pose.y, 1.0);
		scene = mix(scene, figure.rgb, figure.a * inside);
	}
	if (phantom_visible) {
		vec4 phantom = phantom_sample(lens);
		scene = mix(scene, phantom.rgb, phantom.a);
	}
	if (hover_light > 0.0) {
		scene = light_up(scene, lens, props, clock);
	}
	scene = room_atmosphere(scene, lens, clock);
	float light_pool = exp(-dot(lens - vec2(0.60, 0.14), lens - vec2(0.60, 0.14)) * 7.0);
	float hum = figure_visible || room_light.z > 0.0 ? 0.0 : (sin(clock * 3.1) + 0.36 * sin(clock * 14.0)) * 0.04 * light_pool;
	float edge = 1.0 - smoothstep(0.53, 1.22, peephole ? radius : length((UV - 0.5) * 1.8));
	float circle = peephole ? 1.0 - smoothstep(0.94, 0.99, radius) : 1.0;
	vec3 rim = peephole ? vec3(0.08, 0.067, 0.042) * smoothstep(0.92, 0.98, radius) : vec3(0.0);
	float luminance = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	scene = mix(scene, vec3(luminance) * vec3(0.90, 0.96, 1.01), peephole ? 0.28 : 0.48);
	float scanline = 0.97 + 0.03 * cos(UV.y * 660.0 * PI);
	float grain = tape_noise(floor(UV * vec2(720.0, 425.0)) + vec2(frame * 17.0, frame * 13.0)) - 0.5;
	vec3 shaded = scene * mix(0.34, 0.87, edge) * (dimmed ? 0.38 : 1.0 + hum) * scanline;
	shaded += grain * (dimmed ? 0.036 : 0.024) + drop * 0.012;
	COLOR = vec4(max(shaded, vec3(0.0)) * circle + rim * (1.0 - smoothstep(0.98, 1.0, radius)), COLOR.a);
}
