// 깎인 얼음(기술 변화 「얼음 이랑」·「서리 구슬」의 가시). 겉칠이 아니라 눈길을 꺾어 속으로 다섯 걸음 들어가며 금과 흰 기포층을 쌓는다
// (fx_crystal과 같은 속, 이쪽은 노드가 움직이는 조각용). COLOR = 면 안의 무게 중심 자리(모서리 찾기), UV.y = 높이 0~1
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler3D noise3 : filter_linear, repeat_enable;

varying vec3 v_o;        // 제 몸 자리(m) — 굴러가도 금이 몸에 붙어 있게
varying flat mat3 v_in;  // 세상 → 제 몸

void vertex() {
	vec3 k = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_o = VERTEX * k + vec3(dot(k, vec3(3.1, 7.7, 5.3)));
	v_in = transpose(mat3(MODEL_MATRIX[0].xyz / k.x, MODEL_MATRIX[1].xyz / k.y, MODEL_MATRIX[2].xyz / k.z));
}

void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	vec3 rd = v_in * (INV_VIEW_MATRIX * vec4(refract(normalize(-VIEW), NORMAL, 0.76), 0.0)).xyz;
	float crack = 0.0;
	float milk = 0.0;
	for (int i = 1; i <= 5; i++) {
		vec2 n = textureLod(noise3, (v_o + rd * 0.055 * float(i)) * vec3(0.8, 0.35, 0.8), 0.0).rg;
		crack += (1.0 - smoothstep(0.0, 0.035, abs(n.g - 0.5))) * (1.0 - float(i) * 0.14) * 0.42;
		milk += smoothstep(0.55, 0.85, n.r) * 0.2;
	}
	float e = min(COLOR.r, min(COLOR.g, COLOR.b));
	float edge = 1.0 - smoothstep(0.0, 0.035, e);
	float rim = pow(abs(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 2.2);
	float foot = 1.0 - smoothstep(0.0, 0.35, h);
	ALBEDO = mix(vec3(0.03, 0.10, 0.17), vec3(0.42, 0.55, 0.62), clamp(milk + foot * 0.55 + crack * 0.35, 0.0, 1.0));
	ROUGHNESS = mix(0.09, 0.6, clamp(milk + foot, 0.0, 1.0));
	SPECULAR = 0.75;
	EMISSION = vec3(0.4, 0.75, 1.0) * (0.16 * crack + 0.24 * rim + 0.06 * h + 0.12 * edge);
}
