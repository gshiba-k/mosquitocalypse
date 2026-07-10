shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 base_color = tex.rgb * COLOR.rgb;
	ALBEDO = mix(base_color, vec3(1.0), flash_amount);
	ALPHA = tex.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.1;
}
