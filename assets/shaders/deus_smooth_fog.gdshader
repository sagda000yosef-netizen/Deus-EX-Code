shader_type canvas_item;

uniform vec2 tex_pixel_size = vec2(0.02, 0.02);
uniform vec4 fog_tint : source_color = vec4(0.02, 0.04, 0.09, 1.0);

void fragment() {
	float c = texture(TEXTURE, UV).r;
	float l = texture(TEXTURE, UV - vec2(tex_pixel_size.x, 0.0)).r;
	float r = texture(TEXTURE, UV + vec2(tex_pixel_size.x, 0.0)).r;
	float u = texture(TEXTURE, UV - vec2(0.0, tex_pixel_size.y)).r;
	float d = texture(TEXTURE, UV + vec2(0.0, tex_pixel_size.y)).r;

	float fog_alpha = c * 0.40 + (l + r + u + d) * 0.15;
	float mist = (sin(UV.x * 36.0 + TIME * 0.4) * cos(UV.y * 36.0 - TIME * 0.3)) * 0.025;
	mist *= smoothstep(0.05, 0.4, fog_alpha);

	COLOR = vec4(fog_tint.rgb + vec3(0.0, 0.015, 0.03) * mist, clamp(fog_alpha + mist, 0.0, 0.90));
}
