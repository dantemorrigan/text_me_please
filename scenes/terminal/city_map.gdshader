shader_type canvas_item;
render_mode unshaded;

uniform float outage_amount : hint_range(0.0, 1.0) = 0.0;
uniform float crt_strength : hint_range(0.0, 1.0) = 1.0;
uniform float soften : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	float out_amt = clamp(outage_amount, 0.0, 1.0);
	float calm = mix(1.0, 0.35, soften);

	vec3 col = vec3(0.0);
	if (out_amt > 0.001) {
		float band = floor(uv.y * 42.0 + floor(t * 20.0));
		float tear_rand = hash12(vec2(band, floor(t * 18.0)));
		float tear = (hash12(vec2(band * 1.9, floor(t * 26.0))) - 0.5) * 0.11 * out_amt * calm * step(0.55, tear_rand);
		float jitter = (hash12(vec2(floor(uv.y * 220.0), floor(t * 36.0))) - 0.5) * 0.012 * out_amt * calm;
		vec2 base_uv = vec2(clamp(uv.x + tear + jitter, 0.002, 0.998), uv.y);

		// Heavy multi-tap blur so the map is completely washed out during outage
		float radius = 0.018 * out_amt;
		vec3 acc = vec3(0.0);
		acc += texture(TEXTURE, clamp(base_uv, vec2(0.002), vec2(0.998))).rgb * 0.24;
		acc += texture(TEXTURE, clamp(base_uv + vec2(radius, 0.0), vec2(0.002), vec2(0.998))).rgb * 0.14;
		acc += texture(TEXTURE, clamp(base_uv - vec2(radius, 0.0), vec2(0.002), vec2(0.998))).rgb * 0.14;
		acc += texture(TEXTURE, clamp(base_uv + vec2(0.0, radius * 1.3), vec2(0.002), vec2(0.998))).rgb * 0.12;
		acc += texture(TEXTURE, clamp(base_uv - vec2(0.0, radius * 1.3), vec2(0.002), vec2(0.998))).rgb * 0.12;
		acc += texture(TEXTURE, clamp(base_uv + vec2(radius * 1.6, radius * 0.8), vec2(0.002), vec2(0.998))).rgb * 0.06;
		acc += texture(TEXTURE, clamp(base_uv - vec2(radius * 1.6, radius * 0.8), vec2(0.002), vec2(0.998))).rgb * 0.06;
		acc += texture(TEXTURE, clamp(base_uv + vec2(-radius * 1.6, radius * 0.8), vec2(0.002), vec2(0.998))).rgb * 0.06;
		acc += texture(TEXTURE, clamp(base_uv + vec2(radius * 1.6, -radius * 0.8), vec2(0.002), vec2(0.998))).rgb * 0.06;

		float lum = dot(acc, vec3(0.299, 0.587, 0.114));
		col = mix(acc, vec3(lum) * vec3(0.32, 0.36, 0.34), out_amt * 0.85);

		float grain = hash12(floor(uv * vec2(460.0, 290.0)) + vec2(fract(t * 29.0) * 113.0, fract(t * 43.0) * 97.0));
		float snow = mix(grain * 0.42, step(0.54, grain) * 0.58, 0.45 * calm);
		float band_glow = smoothstep(0.92, 1.0, sin(uv.y * 14.0 - t * 6.0) * 0.5 + 0.5) * 0.10 * calm;
		float snow_mix = mix(0.78, 0.52, soften);
		col = mix(col, vec3(snow * 0.72, snow * 0.78, snow * 0.74) + vec3(band_glow, band_glow * 0.35, band_glow * 0.30), out_amt * snow_mix);
		col *= mix(1.0, 0.45, out_amt);
	} else {
		float ab = 0.0012 * crt_strength;
		col.r = texture(TEXTURE, clamp(uv + vec2(ab, 0.0), vec2(0.001), vec2(0.999))).r;
		col.g = texture(TEXTURE, uv).g;
		col.b = texture(TEXTURE, clamp(uv - vec2(ab, 0.0), vec2(0.001), vec2(0.999))).b;
	}

	// Subtle retro CRT scanlines & vignette
	float scan = 1.0 - (0.045 * crt_strength) * (0.5 + 0.5 * sin(uv.y * 540.0));
	col *= scan;
	float dist = length((uv - vec2(0.5)) * vec2(1.12, 1.0));
	float vig = 1.0 - smoothstep(0.45, 1.08, dist) * (0.42 + 0.25 * out_amt);
	col *= vig;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
