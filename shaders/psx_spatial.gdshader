shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(0.55, 0.52, 0.46, 1.0);
uniform float vertex_grid = 320.0;
uniform float texture_wobble = 0.0015;
uniform float surface_grain = 0.022;

void vertex() {
}

void fragment() {
	vec2 uv = UV;
	float wobble = sin((uv.y + TIME * 0.015) * 72.0) * texture_wobble;
	uv.x += wobble;
	vec3 tex = texture(albedo_tex, uv * 2.0).rgb;
	float grain = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 base = tex * tint.rgb;
	base *= 1.0 + (grain - 0.5) * surface_grain;
	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	// Tiny baked-looking lift preserves silhouettes in unlit corners without flattening the scene.
	EMISSION = base * 0.018;
	ROUGHNESS = 1.0;
}
