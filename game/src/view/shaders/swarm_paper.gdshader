// 군체의 종이 벌집(g1.3.706): 씹어 바른 나무 섬유. 결이 켜를 따라 흐르고 빛이 얇게 비친다. 정점 색 = 켜마다의 빛깔.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float fiber = texture(noise_tex, UV * vec2(0.7, 6.0)).r;
	float blot = texture(noise_tex, UV * 0.33).g;
	ALBEDO = COLOR.rgb * (0.62 + 0.62 * fiber) * mix(0.62, 1.12, smoothstep(0.3, 0.7, blot));
	ROUGHNESS = 0.94;
	SPECULAR = 0.15;
	NORMAL_MAP = vec3(0.5 + (fiber - 0.5) * 0.35, 0.5 + (blot - 0.5) * 0.2, 1.0);
	NORMAL_MAP_DEPTH = 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
