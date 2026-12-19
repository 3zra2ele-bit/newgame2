shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 internal_resolution = vec2(640.0, 480.0);
uniform float dither_strength = 0.018;
uniform float scanline_strength = 0.075;
uniform float chromatic_aberration = 0.00045;
uniform float panic = 0.0;
uniform float grain_strength = 0.010;
uniform bool scanlines_enabled = true;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int index = x + y * 4;
	float values[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return values[index] / 16.0 - 0.5;
}

void fragment() {
	vec2 pixel_uv = floor(SCREEN_UV * internal_resolution) / internal_resolution;
	float ca = chromatic_aberration * (1.0 + panic * 5.0);
	vec3 col;
	col.r = texture(screen_texture, pixel_uv + vec2(ca, 0.0)).r;
	col.g = texture(screen_texture, pixel_uv).g;
	col.b = texture(screen_texture, pixel_uv - vec2(ca, 0.0)).b;
	float d = bayer4(floor(SCREEN_UV * internal_resolution));
	col += d * dither_strength;
	float grain = fract(sin(dot(floor(SCREEN_UV * internal_resolution) + TIME * 31.0, vec2(12.9898, 78.233))) * 43758.5453);
	col += (grain - 0.5) * grain_strength * (1.0 + panic * 2.0);
	if (scanlines_enabled) {
		float scan = 0.5 + 0.5 * sin(SCREEN_UV.y * internal_resolution.y * 3.14159);
		col *= 1.0 - scan * scanline_strength;
	}
	float vignette = 1.0 - smoothstep(0.22, 0.92, distance(SCREEN_UV, vec2(0.5)));
	col *= mix(0.78, 1.0, vignette);
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
