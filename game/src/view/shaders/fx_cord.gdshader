// 하늘에서 내려 땅에 맨 시위: 선이 아니라 꼬아 만든 굵은 줄. 가닥 등은 그을린 금빛 쇠붙이, 가닥 사이 골에서 빛이 배어 나와 줄을 따라 흐른다.
shader_type spatial;
render_mode cull_back;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float pluck = 0.0;    // 튕긴 세기 0~1
uniform vec3 along = vec3(1.0, 0.0, 0.0);
varying vec3 v_at;

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = dot(v_at, along);
	float tw = UV.x * 6.28318 * 3.0 + s * 15.0;
	float ridge = 0.5 + 0.5 * sin(tw);                                   // 1 = 가닥 등, 0 = 골
	float flow = textureLod(noise3, vec3(s * 0.12 - clock * 0.9, dot(v_at, vec3(0.03, 0.0, 0.05)), clock * 0.05), 0.0).g;
	// 쉴 때는 그을린 어두운 줄이고, 빛 덩이가 띄엄띄엄 줄을 타고 달린다. 튕기면 줄 전체가 달아오른다.
	float lane = floor(dot(v_at, normalize(cross(along, vec3(0.0, 1.0, 0.0)))) * 0.6);
	float run = fract(s * 0.085 - clock * 0.75 + fract(sin(lane * 12.9) * 43758.5));
	float pulse = pow(abs(run), 14.0) * smoothstep(1.0, 0.93, run) * 3.0 + 0.12 * smoothstep(0.5, 0.75, flow) + 1.5 * pluck * (0.35 + flow);
	float groove = pow(abs(1.0 - ridge), 1.6);
	ALBEDO = mix(vec3(0.1, 0.06, 0.03), vec3(0.62, 0.42, 0.2), ridge);
	METALLIC = 0.6;
	ROUGHNESS = 0.38;
	EMISSION = vec3(1.0, 0.6, 0.22) * groove * (0.06 + 2.4 * pulse) + vec3(1.0, 0.82, 0.5) * pow(abs(pulse * 0.5), 2.0) * (0.25 + ridge) * 1.2;
}
