// 하늘에서 떨어져 땅에 꽂히는 진짜 화살(화살비·기둥 화살). 그림이 아니라 빛을 받는 입체라 옆 폭발·번개 불빛이 살과 깃에 비친다.
// 떨어지고, 꽂혀서 부르르 떨고, 달아오른 촉이 식고, 끝에는 촉부터 재처럼 부서지는 것까지 여기서 움직인다(MultiMesh 하나).
// 개체 변환 칸: 원점 = 꽂히는 자리, x축 = 떨어지는 속도(m/s), y축 = (꽂히는 때, 꽂혀 있는 초, 길이 m), z축 = (구른 각, 씨앗, 굵기 배)
// COLOR: 촉과 살에 깃든 빛, a = 세기.  메시: x = -1(깃) ~ 0(촉 끝), UV.y = 부분(0 살 · 1 촉 · 2 깃 · 3 돌창 · 4 돌창의 홈 · 5 쇠 테)
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, shadows_disabled;

uniform float clock = 0.0;

varying flat float v_t;     // 꽂힌 뒤 흐른 때(꽂히기 전은 0보다 작음)
varying flat vec2 v_life;   // 꽂혀 있는 초, 씨앗
varying vec3 v_m;

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 l = MODEL_MATRIX[2].xyz;
	float t = clock - k.x;
	vec3 fx = normalize(v + vec3(1e-5, -1e-5, 0.0));
	vec3 fy = normalize(cross(fx, vec3(0.31, 0.2, 0.93)));
	vec3 fz = cross(fx, fy);
	float cs = cos(l.x);
	float sn = sin(l.x);
	vec3 p = VERTEX;
	p.yz = mat2(vec2(cs, sn), vec2(-sn, cs)) * p.yz * l.z;
	vec3 n = NORMAL;
	n.yz = mat2(vec2(cs, sn), vec2(-sn, cs)) * n.yz;
	if (t > 0.0) {   // 꽂힌 살이 떨린다: 깃 쪽일수록 크게
		float w = exp(-t * 7.0) * 0.09 * p.x * p.x;
		p.y += w * sin(t * 95.0 + l.y);
		p.z += w * 0.6 * cos(t * 81.0 + l.y);
	}
	p.x += 0.13;   // 촉은 땅에 묻힌다
	vec3 at = MODEL_MATRIX[3].xyz + v * min(t, 0.0);
	float show = t > -0.6 && t < k.y ? 1.0 : 0.0;
	show *= smoothstep(5.0, 9.0, -(VIEW_MATRIX * vec4(at, 1.0)).z);   // 카메라 코앞을 지나는 살은 화면을 덮으니 감춤
	vec3 w3 = at + (fx * p.x + fy * p.y + fz * p.z) * k.z * show;
	VERTEX = (VIEW_MATRIX * vec4(w3, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(fx * n.x + fy * n.y + fz * n.z, 0.0)).xyz);
	v_t = t;
	v_life = vec2(k.y, l.y);
	v_m = vec3(p.x, p.yz * 3.0) * k.z;
}

float hash(vec3 q) {
	return fract(sin(dot(floor(q), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float out_ = smoothstep(v_life.x - 0.55, v_life.x, v_t);
	float h = hash(v_m * 26.0 + v_life.y);
	float burn = out_ * 1.2 - (1.0 - UV.x) + (h - 0.5) * 0.12;   // 촉부터 깃까지 불길이 타 올라가며 사라진다(점으로 흩어지지 않게)
	if (burn > 0.0 && out_ > 0.0) discard;
	bool head = UV.y > 0.5 && UV.y < 1.5;
	bool fletch = UV.y > 1.5 && UV.y < 2.5;
	bool stone = UV.y > 2.5;
	bool groove = UV.y > 3.5 && UV.y < 4.5;
	float barb = 0.65 + 0.35 * sin(v_m.x * 260.0 + length(v_m.yz) * 90.0);   // 깃가지 결
	ALBEDO = head ? vec3(0.09, 0.085, 0.08) : (fletch ? vec3(0.12, 0.1, 0.08) * barb : vec3(0.16, 0.11, 0.07));
	ROUGHNESS = head ? 0.35 : 0.8;
	METALLIC = head ? 0.7 : 0.0;
	if (stone) {
		float g = hash(v_m * 9.0) * 0.35 + hash(v_m * 23.0) * 0.4 + 0.45;
		ALBEDO = UV.y > 4.5 ? vec3(0.13, 0.12, 0.11) : vec3(0.075, 0.07, 0.066) * g * (groove ? 0.5 : 1.0);
		METALLIC = UV.y > 4.5 ? 0.85 : 0.0;
		ROUGHNESS = UV.y > 4.5 ? 0.38 : 0.85;
	}
	float hot = v_t < 0.0 ? 1.0 : 0.16 + 0.84 * exp(-v_t * 3.2);
	float run = pow(abs(UV.x), 2.0) * (head ? 0.85 : 0.26);
	float edge = smoothstep(-0.14, 0.0, burn) * step(0.001, out_);   // 타 들어가는 가장자리가 마지막으로 빛난다
	if (stone) {   // 돌창은 홈 바닥만 탄다: 촉 쪽이 희고 위로 갈수록 식은 불빛
		run = groove ? 0.12 + 0.75 * UV.x * UV.x : 0.0;
		hot = v_t < 0.0 ? 1.0 : 0.3 + 0.7 * exp(-v_t * 1.6);
	}
	EMISSION = COLOR.rgb * COLOR.a * (run * hot * 1.6 + edge * 1.4);
}
