shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_mask : filter_linear;
uniform sampler2D grain_tex : repeat_enable, filter_nearest;
uniform sampler2D scanlines_tex : repeat_enable, filter_linear;
uniform vec2 raster_size = vec2(800.0, 600.0);
uniform bool use_screen_mask = true;
// Player settings (GameSettings): overall overlay strength and the rolling tracking band.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float tracking_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 pixels = UV * raster_size;
	float frame = floor(TIME * 12.0);
	vec2 grain_offset = vec2(fract(frame * 0.617), fract(frame * 0.381));
	float grain = texture(grain_tex, pixels / 256.0 + grain_offset).r - 0.5;
	float scanline = texture(scanlines_tex, pixels / 32.0).a;
	float band_position = fract(UV.y - TIME * 0.16);
	float tracking = smoothstep(0.0, 0.015, band_position)
		* (1.0 - smoothstep(0.015, 0.065, band_position)) * tracking_strength;
	float tracking_edge = smoothstep(0.014, 0.019, band_position)
		* (1.0 - smoothstep(0.019, 0.024, band_position)) * tracking_strength;
	float darken = max(-grain, 0.0) * (0.17 + tracking * 0.10)
		+ scanline * 0.22 + tracking_edge * 0.025;
	float lighten = max(grain, 0.0) * (0.10 + tracking * 0.11)
		+ tracking * 0.038;
	float mask = use_screen_mask ? texture(screen_mask, UV).r : 1.0;
	vec3 tint = mix(vec3(0.0), vec3(0.48, 0.61, 0.51), lighten / max(darken + lighten, 0.001));
	COLOR = vec4(tint, (darken + lighten) * mask * strength);
}
