shader_type spatial;

render_mode unshaded, cull_disabled, depth_draw_opaque;

// Source screen = the SubViewport render target.
// filter_linear keeps the modern dark-mode UI text smooth instead of hard-pixelated.
uniform sampler2D screen_texture : source_color, filter_linear, repeat_disable;

// Backward-compatible brightness / tint uniforms (still set from pc_mystery_system.gd).
uniform float emission_energy : hint_range(0.0, 1.5) = 0.95;
uniform float screen_brightness : hint_range(0.2, 1.2) = 0.95;
uniform vec3 screen_tint : source_color = vec3(0.90, 0.95, 1.0);
// Cool cyan-white glow (~#52d6e8) that spills onto the recessed bezel and keyboard.
uniform vec3 emission_tint : source_color = vec3(0.52, 0.84, 0.91);
uniform float crt_flicker : hint_range(0.75, 1.1) = 1.0;

// Kept for compatibility. Defaults are 0 so the modern UI stays razor-sharp;
// pc_mystery_system.gd currently pushes a small 0.045 scanline value, which stays subtle.
uniform float scanline_strength : hint_range(0.0, 0.2) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.3) = 0.12;
uniform float static_strength : hint_range(0.0, 0.04) = 0.0;
uniform float crt_time = 0.0;

// Clean-glass controls (new).
uniform float barrel_curvature : hint_range(0.0, 0.2) = 0.045;  // subtle bulge at the glass edges
uniform float glare_strength : hint_range(0.0, 0.5) = 0.10;     // soft specular glass glare
uniform float bottom_reflection : hint_range(0.0, 0.3) = 0.05;  // faint reflection on lower glass
uniform float bezel_darkness : hint_range(0.0, 1.0) = 1.0;      // darkness of the masked inner edge

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Subtle barrel warp around the screen center.
vec2 barrel(vec2 p, float amount) {
    vec2 centered = p - vec2(0.5);
    float r2 = dot(centered, centered);
    centered *= 1.0 + amount * r2;
    return centered + vec2(0.5);
}

void fragment() {
    // The imported CRT glass presents its horizontal UV axis reversed.
    // Correct that at the material boundary so the diegetic screen reads normally.
    vec2 screen_uv = vec2(1.0 - UV.x, UV.y);

    // 1. Gentle barrel curvature at the glass edges.
    vec2 uv = barrel(screen_uv, barrel_curvature);

    // Pixels warped outside the panel read as the dark inner bezel (no stretched edges).
    vec2 in_bounds = step(vec2(0.0), uv) * step(uv, vec2(1.0));
    float inside = in_bounds.x * in_bounds.y;

    vec3 display_color = texture(screen_texture, uv).rgb;

    // 2. Optional ultra-soft scanline (0 by default so text stays crisp).
    if (scanline_strength > 0.0001) {
        float scan = 0.5 + 0.5 * sin(uv.y * 360.0 * 3.14159265);
        display_color *= 1.0 - scan * scanline_strength;
    }

    // 3. Gentle vignette toward the inner bezel (no harsh crush).
    float edge_distance = length((uv - vec2(0.5)) * vec2(1.0, 1.12));
    float vignette = 1.0 - vignette_strength * smoothstep(0.55, 0.95, edge_distance);
    display_color *= vignette;

    // 4. Soft specular glass glare near top-center / top-right.
    float glare = 1.0 - smoothstep(0.0, 0.55, distance(uv, vec2(0.62, 0.15)));
    display_color += vec3(0.60, 0.78, 0.86) * glare * glare * glare_strength;

    // 5. Faint dim reflection along the bottom glass edge.
    float bottom = smoothstep(0.80, 1.0, uv.y);
    display_color += vec3(0.28, 0.44, 0.52) * bottom * bottom_reflection;

    // 6. Optional faint grain (off by default).
    if (static_strength > 0.0001) {
        vec2 pixel = floor(uv * vec2(480.0, 360.0));
        float grain = hash21(pixel + vec2(floor(crt_time * 19.0), floor(crt_time * 11.0)));
        display_color += (grain - 0.5) * static_strength;
    }

    display_color = max(display_color * crt_flicker, vec3(0.0));
    display_color *= screen_tint * screen_brightness;

    // Mask the warped-out edge into a dark bezel so the UI sits cleanly inside the glass.
    vec3 bezel = vec3(0.004, 0.006, 0.008) * (1.0 - bezel_darkness);
    display_color = mix(bezel, display_color, inside);

    ALBEDO = display_color;
    EMISSION = display_color * emission_tint * emission_energy * crt_flicker;
    ROUGHNESS = 0.82;
}
