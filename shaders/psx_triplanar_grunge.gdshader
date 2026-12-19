shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 base_color : source_color = vec4(0.18, 0.16, 0.12, 1.0);
uniform float material_profile = 0.0;
uniform float texture_scale = 2.4;
uniform float grime_amount = 0.28;
uniform float vertex_grid = 280.0;

varying vec3 world_position;
varying vec3 world_normal;

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
    float value = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; i++) {
        value += noise2(p) * amp;
        p = p * 2.03 + vec2(11.7, 7.3);
        amp *= 0.5;
    }
    return value;
}

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);

}

void fragment() {
    vec3 w = pow(abs(normalize(world_normal)), vec3(4.0));
    w /= max(w.x + w.y + w.z, 0.0001);

    vec3 p = world_position * texture_scale;
    float nx = fbm2(p.yz);
    float ny = fbm2(p.xz);
    float nz = fbm2(p.xy);
    float broad = dot(vec3(nx, ny, nz), w);

    float fine = dot(vec3(
        fbm2(p.yz * 5.1 + 17.0),
        fbm2(p.xz * 5.1 + 31.0),
        fbm2(p.xy * 5.1 + 47.0)
    ), w);
    float flecks = dot(vec3(
        noise2(p.yz * 13.0 + 5.0),
        noise2(p.xz * 13.0 + 19.0),
        noise2(p.xy * 13.0 + 37.0)
    ), w);

    float profile_detail = 1.0;
    if (material_profile > 0.5 && material_profile < 1.5) {
        float grain = 0.5 + 0.5 * sin((world_position.y * 19.0 + world_position.x * 2.0) + broad * 5.0);
        profile_detail = mix(0.76, 1.12, grain * 0.72 + fine * 0.28);
    } else if (material_profile > 1.5 && material_profile < 2.5) {
        float stripe = 0.5 + 0.5 * sin(world_position.x * 18.0 + broad * 3.5);
        profile_detail = mix(0.82, 1.08, stripe * 0.55 + broad * 0.45);
    } else if (material_profile > 2.5 && material_profile < 3.5) {
        vec2 tile_uv = world_position.xz * 2.2;
        vec2 tile_edge = min(fract(tile_uv), 1.0 - fract(tile_uv));
        float grout = 1.0 - smoothstep(0.015, 0.055, min(tile_edge.x, tile_edge.y));
        profile_detail = 1.0 - grout * 0.22;
    } else if (material_profile > 3.5 && material_profile < 4.5) {
        float weave = abs(sin(world_position.x * 34.0)) * abs(sin(world_position.y * 34.0));
        profile_detail = mix(0.83, 1.08, weave * 0.55 + fine * 0.45);
    } else if (material_profile > 4.5 && material_profile < 5.5) {
        float scratch = 0.5 + 0.5 * sin(world_position.y * 75.0 + broad * 8.0);
        profile_detail = mix(0.88, 1.05, scratch * 0.35 + fine * 0.65);
    } else if (material_profile > 5.5) {
        float paper_fiber = 0.5 + 0.5 * sin(world_position.x * 43.0 + world_position.y * 27.0 + fine * 3.0);
        profile_detail = mix(0.87, 1.06, paper_fiber * 0.28 + broad * 0.72);
    }

    float stain = smoothstep(0.38, 0.82, broad) * grime_amount;
    float pits = smoothstep(0.72, 0.94, flecks) * grime_amount * 0.52;
    float variation = (0.82 + broad * 0.28) * (0.94 + fine * 0.12) * profile_detail;
    vec3 color = base_color.rgb * variation;
    color *= 1.0 - stain * 0.42 - pits * 0.55;
    ALBEDO = clamp(color, vec3(0.0), vec3(1.0));
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
    ALPHA = base_color.a;
}
