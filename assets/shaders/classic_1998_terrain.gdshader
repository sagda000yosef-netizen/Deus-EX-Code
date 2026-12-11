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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv_tile = v_world_pos / max(tile_world_size, 1.0);
	vec2 splat_uv = (v_world_pos - world_origin) / max(world_size, vec2(1.0));
	vec4 splat = texture(splat_mask, clamp(splat_uv, vec2(0.002), vec2(0.998)));

	float n_macro = splat.a;
	float n_edge = (splat.a - 0.5) * 0.24;

	vec2 dist_out = max(max(-splat_uv, splat_uv - vec2(1.0)), vec2(0.0));
	float out_f = smoothstep(0.0, 0.08, max(dist_out.x, dist_out.y));

	float w_plat = smoothstep(0.28, 0.68, splat.r + n_edge);
	float w_res = smoothstep(0.30, 0.68, splat.g + n_edge * 0.8);
	float w_shore = smoothstep(0.14, 0.42, splat.b + n_edge * 0.6);
	float w_water = smoothstep(0.45, 0.72, splat.b + n_edge * 0.5);

	vec3 col = texture(tex_base, uv_tile).rgb;
	if (w_plat > 0.01) {
		col = mix(col, texture(tex_plateau, uv_tile * 1.15).rgb, w_plat);
	}
	if (w_res > 0.01) {
		col = mix(col, texture(tex_resource, uv_tile * 1.1).rgb, w_res);
	}
	float shore_mix = w_shore * (1.0 - w_water);
	if (shore_mix > 0.01) {
		col = mix(col, texture(tex_shore, uv_tile * 1.2).rgb, shore_mix);
	}
	if (w_water > 0.01) {
		vec2 water_uv = uv_tile * 1.25 + vec2(TIME * 0.014, sin(TIME * 0.5 + uv_tile.x * 4.0) * 0.008);
		col = mix(col, texture(tex_water, water_uv).rgb, w_water);
	}

	col *= (1.0 + (n_macro - 0.5) * 2.0 * macro_variation);
	col *= biome_tint.rgb;
	col *= mix(1.0, 1.0 - outer_darken, out_f);

	COLOR = vec4(col, 1.0);
}
