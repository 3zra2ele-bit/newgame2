shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 pixel_resolution = vec2(480.0, 270.0);
uniform float color_levels : hint_range(8.0, 64.0, 1.0) = 32.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.12;
uniform float shadow_lift : hint_range(0.0, 0.06) = 0.035;

float bayer4(vec2 pixel) {
    int x = int(mod(pixel.x, 4.0));
    int y = int(mod(pixel.y, 4.0));
    int index = x + y * 4;

    float matrix[16] = float[16](
        0.0,  8.0,  2.0, 10.0,
        12.0, 4.0, 14.0, 6.0,
        3.0, 11.0, 1.0,  9.0,
        15.0, 7.0, 13.0, 5.0
    );

    return matrix[index] / 16.0 - 0.5;
}

void fragment() {
    vec2 safe_resolution = max(pixel_resolution, vec2(1.0));
    vec2 pixel = floor(SCREEN_UV * safe_resolution);
    vec2 pixel_uv = (pixel + vec2(0.5)) / safe_resolution;

    vec3 color = textureLod(screen_texture, pixel_uv, 0.0).rgb;

    // Lift only non-black shadow detail. A true #000000 background is left untouched.
    float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
    float shadow_mask = step(0.001, luminance)
        * (1.0 - smoothstep(0.12, 0.30, luminance));
    color = min(color + vec3(shadow_lift * shadow_mask), vec3(1.0));

    float levels = max(color_levels - 1.0, 1.0);
    float threshold = bayer4(pixel) * dither_strength;
    vec3 quantized = floor(color * levels + vec3(0.5 + threshold)) / levels;

    COLOR = vec4(clamp(quantized, vec3(0.0), vec3(1.0)), 1.0);
}
