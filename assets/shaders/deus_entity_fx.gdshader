shader_type canvas_item;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.90, 1.0);
uniform float standby_amount : hint_range(0.0, 1.0) = 0.0;
uniform float build_progress : hint_range(0.0, 1.0) = 1.0;
uniform vec4 holo_color : source_color = vec4(0.0, 0.85, 1.0, 1.0);
uniform float scan_speed : hint_range(0.0, 10.0) = 3.2;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	if (tex.a <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec4 out_col = tex;

		if (build_progress < 0.999) {
			float reveal_y = 1.0 - build_progress;
			float scan = 0.5 + 0.5 * sin(UV.y * 90.0 - TIME * scan_speed * 4.0);
			if (UV.y < reveal_y) {
				out_col.rgb = mix(out_col.rgb * 0.25, holo_color.rgb, 0.78) * (0.65 + 0.35 * scan);
				out_col.a *= 0.38 * (0.6 + 0.4 * scan);
			}
			float edge_dist = abs(UV.y - reveal_y);
			if (edge_dist < 0.035) {
				float edge_k = 1.0 - (edge_dist / 0.035);
				out_col.rgb = mix(out_col.rgb, mix(holo_color.rgb, vec3(1.0), 0.55), edge_k * 0.9);
				out_col.a = max(out_col.a, tex.a * 0.9);
			}
		}

		if (standby_amount > 0.001) {
			float luma = dot(out_col.rgb, vec3(0.299, 0.587, 0.114));
			float scan_sb = 0.85 + 0.15 * sin(UV.y * 80.0 + TIME * 6.0);
			vec3 sb_rgb = mix(vec3(luma * 0.7), holo_color.rgb * 0.85, 0.55) * scan_sb;
			out_col.rgb = mix(out_col.rgb, sb_rgb, standby_amount);
			out_col.a = mix(out_col.a, out_col.a * 0.62, standby_amount);
		}

		if (hit_flash > 0.001) {
			out_col.rgb = mix(out_col.rgb, flash_color.rgb, hit_flash * 0.85);
		}

		COLOR = out_col;
	}
}
