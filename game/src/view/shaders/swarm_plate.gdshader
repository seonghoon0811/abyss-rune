// 군체 어미의 등판(g1.3.706): 얇고 단단한 껍질. 안쪽 면도 보인다. 정점 색 = 껍질과 닳은 단.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float pit = texture(noise_tex, UV * 2.6).r;
	float wash = texture(noise_tex, UV * 0.5).g;
	ALBEDO = COLOR.rgb * (0.70 + 0.5 * wash) * (0.8 + 0.3 * pit) * (FRONT_FACING ? 1.0 : 0.45);
	ROUGHNESS = mix(0.34, 0.62, pit);
	SPECULAR = 0.5;
	NORMAL_MAP = vec3(0.5 + (pit - 0.5) * 0.4, 0.5 + (wash - 0.5) * 0.3, 1.0);
	NORMAL_MAP_DEPTH = 0.6;
}
