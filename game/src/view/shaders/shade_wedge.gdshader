// 사제장의 그림자(g1.3.671): 그의 발밑에서 켜진 등의 반대쪽으로 눕는 어둠. 빛을 더하지 않고 바닥을 가린다(그림자이므로).
// 가장자리는 자로 그은 줄이 아니라 천이 끌린 듯 너울거리고, 안쪽 끝단만 남빛으로 조금 옅다.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float half_a = 1.047;      // 반쪽 각(rad). PI면 온 바닥
uniform float dark = 0.80;
uniform vec3 rim : source_color = vec3(0.11, 0.10, 0.23);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float n = texture(noise_tex, p * 1.6 + vec2(TIME * 0.018, -TIME * 0.012)).r;
	float n2 = texture(noise_tex, p * 5.0 - vec2(TIME * 0.03, 0.0)).g;
	float full = smoothstep(2.6, 3.1, half_a);
	// 가장자리에서 안쪽으로 들어온 길이(원판 반지름 = 1)
	float a = abs(atan(p.y, p.x));
	float inside = mix((half_a - a) * d, 1.0, full) - (n - 0.5) * 0.030 - (n2 - 0.5) * 0.012;
	float body = smoothstep(-0.012, 0.030, inside);
	float hem = body * (1.0 - smoothstep(0.022, 0.060, inside)) * (1.0 - full);
	float far = 1.0 - smoothstep(0.72, 1.0, d + (n - 0.5) * 0.12);
	float near = smoothstep(0.015, 0.05, d);
	ALBEDO = mix(vec3(0.006, 0.005, 0.014), rim, hem * 0.35);
	ALPHA = clamp(body * far * near * (dark + (n - 0.5) * 0.22), 0.0, 0.9);
}
