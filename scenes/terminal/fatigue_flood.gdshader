shader_type canvas_item;
render_mode unshaded;

uniform sampler2D monitor : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D whale : source_color, repeat_disable, filter_linear;
uniform float elapsed = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float tide = smoothstep(0.12, 1.65, elapsed) * (1.0 - smoothstep(4.65, 6.1, elapsed));
	float swell = 0.018 * sin(uv.x * 13.0 + elapsed * 2.6) + 0.009 * sin(uv.x * 31.0 - elapsed * 3.8);
	float waterline = mix(1.09, -0.09, tide) + swell;
	float submerged = smoothstep(-0.018, 0.020, uv.y - waterline);
	vec2 distortion = vec2(sin(uv.y * 34.0 + elapsed * 2.4), sin(uv.x * 21.0 - elapsed * 2.1));
	distortion *= submerged * vec2(0.012, 0.009);
	vec3 scene = texture(monitor, uv + distortion).rgb;
	float gray = dot(scene, vec3(0.20, 0.69, 0.11));
	vec2 lens = (uv - vec2(0.5)) * vec2(aspect * 0.66, 1.0);
	float vignette = 1.0 - smoothstep(0.09, 0.70, length(lens));
	float ripple = sin(uv.x * 36.0 + sin(uv.y * 43.0 + elapsed) * 1.4 + elapsed * 3.3);
	vec3 depths = gray * vec3(0.10, 0.28, 0.31) * (0.45 + vignette * 0.55);
	depths += vec3(0.016, 0.044, 0.051) * (0.55 + 0.45 * ripple) * vignette;
	float travel = smoothstep(0.86, 5.05, elapsed);
	vec2 swimmer = uv - vec2(mix(-0.46, 1.62, travel), 0.48 + 0.036 * sin(elapsed * 1.5));
	swimmer.x *= aspect / 1.6;
	swimmer.y += swimmer.x * (0.10 + 0.06 * sin(elapsed * 2.0));
	swimmer.y += 0.023 * sin(swimmer.x * 18.0 - elapsed * 4.0) * (0.4 + abs(swimmer.x));
	vec2 fish_uv = swimmer / vec2(0.88, 0.57) + 0.5;
	vec4 fish = texture(whale, fish_uv);
	float inside = step(0.0, fish_uv.x) * step(fish_uv.x, 1.0) * step(0.0, fish_uv.y) * step(fish_uv.y, 1.0);
	float emerged = smoothstep(1.05, 2.15, elapsed) * (1.0 - smoothstep(4.1, 5.16, elapsed));
	vec3 body = fish.rgb * vec3(0.38, 0.67, 0.71) * (0.65 + 0.29 * vignette);
	depths = mix(depths, body, fish.a * inside * emerged * 0.91);
	float edge = 1.0 - smoothstep(0.0, 0.015, abs(uv.y - waterline));
	COLOR = vec4(mix(scene, depths, submerged) + vec3(0.08, 0.19, 0.20) * edge * 0.8, 1.0);
}
