// 땅에서 솟는 얼음 송곳(서리 기술). 겉만 칠한 판이 아니라 속을 들여다본다: 눈길을 꺾어 얼음 속으로 몇 걸음 들어가며
// 금과 흰 기포층을 쌓아서, 돌면 속의 금이 겉과 따로 움직인다. 옆 불빛은 겉면에 그대로 비친다.
// 개체 변환 칸: 원점 = 솟는 자리, x축 = 자라는 쪽(길이 = 키 m), y축 = (태어난 때, 서 있는 초, 굵기 m), z축 = (씨앗, 구른 각, 자라는 초)
// COLOR: 속빛, a = 세기.  메시: y 0(밑)~1(끝), 여섯 모 기둥이 비스듬히 깎인 결정
shader_type spatial;
render_mode cull_back, skip_vertex_transform, shadows_disabled, specular_schlick_ggx;

uniform float clock = 0.0;
uniform sampler3D noise3 : filter_linear, repeat_enable;

varying vec3 v_w;
varying flat vec4 v_d;   // 나이, 수명, 씨앗, 키
varying float v_h;

void vertex() {
	vec3 g = MODEL_MATRIX[0].xyz;
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 l = MODEL_MATRIX[2].xyz;
	float t = clock - k.x;
	float tall = length(g);
	vec3 up = g / max(tall, 0.001);
	vec3 sx = normalize(cross(up, vec3(0.13, 0.2, 0.97)));
	vec3 sz = cross(sx, up);
	float cs = cos(l.y);
	float sn = sin(l.y);
	float u = clamp(t / max(l.z, 0.01), 0.0, 1.0);
	float grow = t < 0.0 ? 0.0 : 1.0 - 1.70158 * pow(abs(1.0 - u), 3.0) * 1.6 + 1.6 * pow(abs(u - 1.0), 2.0) * 1.1;   // 확 솟아 살짝 넘쳤다 앉는다
	grow = max(grow, 0.0) * (t < k.y ? 1.0 : 0.0);
	vec2 q = mat2(vec2(cs, sn), vec2(-sn, cs)) * VERTEX.xz;
	vec2 nq = mat2(vec2(cs, sn), vec2(-sn, cs)) * NORMAL.xz;
	vec3 off = (sx * q.x + sz * q.y) * k.z * mix(0.5, 1.0, u) + up * (VERTEX.y * tall - 0.12) * grow;
	vec3 w = MODEL_MATRIX[3].xyz + off * step(0.001, grow);
	v_w = w;
	v_h = VERTEX.y;
	v_d = vec4(t, k.y, l.x, tall);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(sx * nq.x + sz * nq.y + up * NORMAL.y * k.z / max(tall, 0.1), 0.0)).xyz);
}

float hash(vec3 q) {
	return fract(sin(dot(floor(q), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float gone = smoothstep(v_d.y - 0.35, v_d.y, v_d.x);
	float h = hash(v_w * 11.0 + v_d.z);
	if (h < gone * 1.05 - 0.02) discard;
	vec3 seed = vec3(v_d.z * 1.7, v_d.z * 0.9, v_d.z * 2.3);
	vec3 rd = normalize((INV_VIEW_MATRIX * vec4(refract(normalize(-VIEW), NORMAL, 0.76), 0.0)).xyz);
	float crack = 0.0;
	float milk = 0.0;
	for (int i = 1; i <= 5; i++) {   // 속으로 다섯 걸음
		vec3 p = v_w + rd * 0.055 * float(i);
		vec2 n = textureLod(noise3, p * vec3(0.8, 0.35, 0.8) + seed, 0.0).rg;
		float a = 1.0 - smoothstep(0.0, 0.035, abs(n.g - 0.5));
		crack += a * (1.0 - float(i) * 0.14) * 0.42;
		milk += smoothstep(0.55, 0.85, n.r) * 0.2;
	}
	float rim = pow(abs(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 2.2);
	float foot = 1.0 - smoothstep(0.0, 0.35, v_h);
	ALBEDO = mix(vec3(0.03, 0.10, 0.17), vec3(0.42, 0.55, 0.62), clamp(milk + foot * 0.55 + crack * 0.35, 0.0, 1.0));   // 밑동에는 성에
	ROUGHNESS = mix(0.09, 0.6, clamp(milk + foot, 0.0, 1.0));
	SPECULAR = 0.75;
	METALLIC = 0.0;
	float born = exp(-max(v_d.x, 0.0) * 4.5);
	float edge = smoothstep(0.2, 0.0, h - gone) * step(0.01, gone);
	EMISSION = COLOR.rgb * COLOR.a * (0.1 * crack + 0.2 * rim + 0.05 * v_h + born * (0.4 * crack + 0.5 * rim + 0.2) + edge * 0.7);
}
