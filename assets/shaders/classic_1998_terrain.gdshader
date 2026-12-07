shader_type canvas_item;

uniform sampler2D tex_base : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_plateau : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_resource : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_water : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_shore : repeat_enable, filter_linear_mipmap;
uniform sampler2D splat_mask : filter_linear, repeat_disable;

uniform vec2 world_origin = vec2(0.0, 0.0);
uniform vec2 world_size = vec2(4608.0, 2304.0);
uniform float tile_world_size = 512.0;
uniform float macro_variation = 0.07;
uniform float outer_darken = 0.22;
uniform vec4 biome_tint = vec4(1.0, 1.0, 1.0, 1.0);

varying vec2 v_world_pos;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv_tile = v_world_pos / max(tile_world_size, 1.0);
	float n_macro = vnoise(v_world_pos * 0.0014);
	float n_edge = (vnoise(v_world_pos * 0.009) - 0.5) * 0.24;

	vec2 splat_uv = (v_world_pos - world_origin) / max(world_size, vec2(1.0));
	vec4 splat = texture(splat_mask, clamp(splat_uv, vec2(0.002), vec2(0.998)));

	vec2 dist_out = max(max(-splat_uv, splat_uv - vec2(1.0)), vec2(0.0));
	float out_f = smoothstep(0.0, 0.08, max(dist_out.x, dist_out.y));

	float w_plat = smoothstep(0.28, 0.68, splat.r + n_edge);
	float w_res = smoothstep(0.30, 0.68, splat.g + n_edge * 0.8);
	float w_shore = smoothstep(0.14, 0.42, splat.b + n_edge * 0.6);
	float w_water = smoothstep(0.45, 0.72, splat.b + n_edge * 0.5);

	vec3 c_base = texture(tex_base, uv_tile).rgb;
	vec3 c_plat = texture(tex_plateau, uv_tile * 1.15).rgb;
	vec3 c_res = texture(tex_resource, uv_tile * 1.1).rgb;
	vec3 c_shore = texture(tex_shore, uv_tile * 1.2).rgb;
	vec2 water_uv = uv_tile * 1.25 + vec2(TIME * 0.014, sin(TIME * 0.5 + uv_tile.x * 4.0) * 0.008);
	vec3 c_water = texture(tex_water, water_uv).rgb;

	vec3 col = mix(c_base, c_plat, w_plat);
	col = mix(col, c_res, w_res);
	col = mix(col, c_shore, w_shore * (1.0 - w_water));
	col = mix(col, c_water, w_water);

	col *= (1.0 + (n_macro - 0.5) * 2.0 * macro_variation);
	col *= biome_tint.rgb;
	col *= mix(1.0, 1.0 - outer_darken, out_f);

	COLOR = vec4(col, 1.0);
}
