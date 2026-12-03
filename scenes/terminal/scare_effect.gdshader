shader_type canvas_item;

uniform float output_aspect = 1.6;
uniform float source_aspect = 1.6;
uniform float darkness : hint_range(0.0, 1.0) = 0.92;
uniform float vignette : hint_range(0.0, 2.0) = 1.15;
uniform float flash_amount : hint_range(0.0, 1.5) = 0.0;
uniform float aberration : hint_range(0.0, 0.08) = 0.004;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.08;
uniform float static_noise : hint_range(0.0, 1.0) = 0.10;
uniform float lunge_blur : hint_range(0.0, 1.0) = 0.0;
uniform float collapse : hint_range(0.0, 1.0) = 0.0;
uniform float anim_alive : hint_range(0.0, 1.0) = 0.0;
uniform vec2 focal_point = vec2(0.5, 0.44);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 cover_uv(vec2 uv) {
	vec2 centered = uv - vec2(0.5);
	if (output_aspect > source_aspect) {
		centered.y *= source_aspect / max(output_aspect, 0.01);
	} else {
		centered.x *= output_aspect / max(source_aspect, 0.01);
	}
	return centered + vec2(0.5);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// CRT vertical collapse at the end of the scare
	float inside = 1.0;
	if (collapse > 0.001) {
		float half_h = mix(0.5, 0.004, clamp(collapse * 1.15, 0.0, 1.0));
		float dy = abs(uv.y - 0.5);
		inside = step(dy, half_h);
		uv.y = 0.5 + (uv.y - 0.5) / max(half_h * 2.0, 0.004);
	}

	// Living 11-FPS cursed GIF micro-animation (head snap, lunging facial swell, jaw shudder)
	if (anim_alive > 0.001) {
		float gif_t = floor(t * 11.0) / 11.0;
		vec2 rel = uv - focal_point;
		float face_mask = exp(-dot(rel * vec2(1.45, 1.15), rel * vec2(1.45, 1.15)) * 6.5);
		float body_mask = exp(-dot(rel * vec2(0.95, 0.72), rel * vec2(0.95, 0.72)) * 2.4);
		// Stepped stop-motion tilt around the neck/shoulders
		float tilt = (sin(gif_t * 19.0) * 0.045 + cos(gif_t * 31.0) * 0.025) * anim_alive * body_mask;
		float ct = cos(tilt);
		float st = sin(tilt);
		vec2 rot_rel = vec2(rel.x * ct - rel.y * st, rel.x * st + rel.y * ct);
		// Lunging facial swell & erratic twitch
		float swell = (0.065 * sin(gif_t * 15.0) + 0.032 * sin(gif_t * 37.0)) * anim_alive * face_mask;
		vec2 twitch = vec2(sin(gif_t * 43.0) * 0.012, cos(gif_t * 29.0) * 0.010) * anim_alive * face_mask;
		uv = focal_point + rot_rel * (1.0 - swell) + twitch;
	}

	// Horizontal VHS tearing & glitch bands
	float band = floor(uv.y * 48.0 + floor(t * 28.0));
	float tear_rand = hash12(vec2(band, floor(t * 24.0)));
	float tear_mask = step(1.0 - glitch_intensity * 0.45, tear_rand);
	float tear_shift = (hash12(vec2(band * 1.7, floor(t * 36.0))) - 0.5) * 0.09 * glitch_intensity * tear_mask;
	float fine_jitter = (hash12(vec2(floor(uv.y * 240.0), floor(t * 50.0))) - 0.5) * 0.006 * glitch_intensity;

	vec2 sample_uv = cover_uv(vec2(uv.x + tear_shift + fine_jitter, uv.y));
	vec2 dir = sample_uv - vec2(0.5);

	// Subtle chromatic aberration + radial lunge motion blur (5 taps, GL Compatibility safe)
	vec3 col = vec3(0.0);
	float blur_step = lunge_blur * 0.022;
	float ab = aberration + glitch_intensity * 0.004;
	for (int i = 0; i < 5; i++) {
		float k = (float(i) - 2.0) * 0.5;
		vec2 buv = sample_uv - dir * (blur_step * (float(i) * 0.45));
		float r = texture(TEXTURE, clamp(buv + vec2(ab, 0.0), vec2(0.001), vec2(0.999))).r;
		float g = texture(TEXTURE, clamp(buv, vec2(0.001), vec2(0.999))).g;
		float b = texture(TEXTURE, clamp(buv - vec2(ab, 0.0), vec2(0.001), vec2(0.999))).b;
		col += vec3(r, g, b) * (0.28 - abs(k) * 0.08);
	}

	// Gritty horror contrast + subtle sickly CRT tint
	col = pow(max(col, vec3(0.0)), vec3(1.18));
	col *= vec3(0.96, 1.02, 0.94);

	// Harsh flash exposure (cold pale flash with slight blood/amber edge)
	col += vec3(0.95, 0.96, 0.92) * flash_amount;

	// Scanlines & fine analog film grain / static snow
	float scan = 0.93 + 0.07 * sin(uv.y * 540.0 + t * 18.0);
	col *= scan;
	float grain = hash12(floor(uv * vec2(760.0, 460.0)) + vec2(fract(t * 37.0) * 97.0, fract(t * 53.0) * 131.0));
	float snow = mix(grain, step(0.5, grain), static_noise * 0.5);
	col = mix(col, vec3(snow * 0.78, snow * 0.84, snow * 0.80), static_noise);

	// Deep suffocating vignette + overall darkness envelope
	float dist = length((uv - vec2(0.5)) * vec2(1.15, 1.0));
	float vig = smoothstep(0.92, 0.18, dist * vignette);
	col *= vig;
	col *= (1.0 - darkness);

	// Brighten the collapsing CRT horizontal line right before blackout
	if (collapse > 0.15) {
		float line_glow = smoothstep(0.15, 0.85, collapse) * (1.0 - smoothstep(0.85, 1.0, collapse));
		col += vec3(0.85, 0.95, 0.90) * line_glow * 0.9;
	}

	COLOR = vec4(clamp(col * inside, 0.0, 1.0), 1.0);
}
