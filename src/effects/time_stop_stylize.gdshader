shader_type canvas_item;

// Fullscreen post-process for the Time-Stop Slash execution beat:
// desaturate + contrast punch + red edge vignette, eased in/out via `amount`.
// Runs on a ColorRect inside a layer=1025 CanvasLayer so it reads the fully
// composited game + HUD frame.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;   // driven by stylize_amount_changed
uniform float contrast = 1.6;
uniform vec4 tint : source_color = vec4(0.9, 0.1, 0.1, 1.0);
uniform float vignette_strength = 1.2;

void fragment() {
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;
	float luma = dot(src, vec3(0.299, 0.587, 0.114));            // desaturate
	vec3 styl = vec3(luma);
	styl = (styl - 0.5) * contrast + 0.5;                        // contrast
	float vig = 1.0 - distance(SCREEN_UV, vec2(0.5)) * vignette_strength;
	styl *= mix(vec3(1.0), tint.rgb, 1.0 - clamp(vig, 0.0, 1.0)); // red edge vignette
	COLOR = vec4(mix(src, styl, amount), 1.0);                   // ease in/out via amount
}
