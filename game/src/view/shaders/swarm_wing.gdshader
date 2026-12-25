// 군체 어미의 찢긴 날개(g1.3.706): 눈으로 셀 수 없이 떤다. UV.x = 뿌리에서 끝, UV.y = 앞에서 뒤.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float buzz = 1.0;        // 0 = 멈춤

void vertex() {
	VERTEX += NORMAL * UV.x * UV.x * 0.16 * buzz * sin(TIME * 91.0 + UV.x * 2.0);
}

void fragment() {
	float ribs = 0.0;
	for (int i = 0; i < 4; i++) {
		float c = 0.04 + float(i) * 0.24 + 0.10 * sin(UV.x * (3.0 + float(i)));
		ribs = max(ribs, 1.0 - smoothstep(0.012, 0.030, abs(UV.y - c)));
	}
	ribs = max(ribs, (1.0 - smoothstep(0.05, 0.11, abs(fract(UV.x * 9.0 + UV.y * 0.8) - 0.5))) * 0.55);
	float n = texture(noise_tex, UV * vec2(1.4, 0.7)).r;
	ALBEDO = mix(vec3(0.13, 0.105, 0.085), vec3(0.035, 0.026, 0.022), ribs);
	ALPHA = mix(0.16 + 0.24 * n, 0.88, ribs) * smoothstep(0.0, 0.05, UV.x);
	ROUGHNESS = 0.35;
	SPECULAR = 0.5;
}
