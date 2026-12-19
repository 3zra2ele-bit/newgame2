shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, depth_draw_opaque, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.24, 0.21, 0.18, 1.0);

uniform bool use_albedo_texture = false;
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap, repeat_enable;

uniform bool use_roughness_texture = false;
uniform sampler2D roughness_texture : hint_default_white, filter_nearest_mipmap, repeat_enable;

uniform bool use_normal_texture = false;
uniform sampler2D normal_texture : hint_normal, filter_nearest_mipmap, repeat_enable;

uniform float roughness_value : hint_range(0.0, 1.0) = 0.92;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.28;

uniform vec2 vertex_snap_resolution = vec2(480.0, 270.0);
uniform float vertex_snap_strength : hint_range(0.0, 1.0) = 0.0;
uniform float vertex_jitter_pixels : hint_range(0.0, 1.0) = 0.0;
uniform float vertex_jitter_speed : hint_range(0.0, 30.0) = 8.0;

void vertex() {
    // Calculate the original clip position first. Keep it unchanged when snapping is off.
    vec4 clip_pos = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);

    // Never snap vertices behind or on the camera plane. This avoids invalid clip-space
    // division and the giant-triangle artifacts caused by negative clip.w values.
    if (clip_pos.w > 0.0001 && vertex_snap_strength > 0.0001) {
        vec2 safe_resolution = max(vertex_snap_resolution, vec2(1.0));
        vec2 ndc = clip_pos.xy / clip_pos.w;
        vec2 pixel_position = (ndc * 0.5 + vec2(0.5)) * safe_resolution;
        vec2 snapped_pixel = floor(pixel_position) + vec2(0.5);

        // Optional tiny screen-space wobble. Set to zero for a stable apartment walkthrough.
        vec2 jitter = vec2(
            sin(TIME * vertex_jitter_speed),
            cos(TIME * vertex_jitter_speed * 0.91)
        ) * vertex_jitter_pixels;

        vec2 snapped_ndc = ((snapped_pixel + jitter) / safe_resolution - vec2(0.5)) * 2.0;
        vec2 target_clip_xy = snapped_ndc * clip_pos.w;
        clip_pos.xy = mix(clip_pos.xy, target_clip_xy, clamp(vertex_snap_strength, 0.0, 1.0));
    }

    POSITION = clip_pos;
}

void fragment() {
	// Two-sided lighting: flip the interpolated normal on back-facing polygons.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}

    vec4 texel = vec4(1.0);
    if (use_albedo_texture) {
        texel = texture(albedo_texture, UV);
    }

    ALBEDO = base_color.rgb * texel.rgb * COLOR.rgb;
    ROUGHNESS = roughness_value;

    if (use_roughness_texture) {
        ROUGHNESS *= texture(roughness_texture, UV).r;
    }

    if (use_normal_texture) {
        NORMAL_MAP = texture(normal_texture, UV).rgb;
        NORMAL_MAP_DEPTH = normal_strength;
    }

    METALLIC = 0.0;
    SPECULAR = 0.22;
}
