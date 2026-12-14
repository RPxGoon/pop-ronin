shader_type canvas_item;
// Full-screen finishing pass: a soft vignette, a colour flash on big hits and a
// little colour split (chromatic aberration) when the screen shakes.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float flash = 0.0;
uniform vec4 flash_col : source_color = vec4(1.0);
uniform float aberration = 0.0;
uniform float vignette = 0.42;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;
	if (aberration > 0.01) {
		vec2 off = (uv - 0.5) * 0.008 * aberration;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	vec2 d = (uv - 0.5) * vec2(1.0, 0.8);
	float v = smoothstep(0.75, 0.2, length(d));
	col *= mix(1.0 - vignette, 1.0, v);
	col = mix(col, flash_col.rgb, clamp(flash, 0.0, 1.0) * 0.55);
	COLOR = vec4(col, 1.0);
}
