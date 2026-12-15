shader_type spatial;
// 담 밖 검은 안개(아트 규칙 0-6 「불빛 밖은 어둠」): 땅 위에 낮게 깔려 천천히 흐르는 어둠. 판 가장자리는 옅게.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.006, 0.007, 0.01);
uniform float density = 0.9;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 0.045;
	float n = texture(noise_rg, p + vec2(TIME * 0.006, TIME * 0.0035)).r * 0.6
		+ texture(noise_rg, p * 2.3 - vec2(TIME * 0.011, 0.0)).g * 0.4;
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x)
		* smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = color;
	ALPHA = clamp(n * 1.4 - 0.2, 0.0, 1.0) * density * edge;
}
