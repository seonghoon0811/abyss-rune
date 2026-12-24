// 번개 줄기(룬과 엮은 기술 이펙트 — 연쇄): 두 끝만 받아 꺾인 길을 여기서 만든다(MultiMesh 하나로 줄기 수백, CPU 계산 없음).
// 참고작 번개(POE2 번개 창 · D4 연쇄 번개 · TQ2 전기 줄기)를 견주어 잡은 것:
//   ① 매끈한 호가 아니라 마디마다 꺾인 길(크게 휜 마디 위에 잘게 떨리는 마디 네 겹) ② 1/22초마다 새 길로 다시 침
//   ③ 머리카락만 한 흰 심 + 푸른 둘레 ④ 옆으로 갈라지는 가지(부모 줄기 위의 한 점에서 나옴) ⑤ 켜졌다 두세 번 다시 번쩍이며 꺼짐
// 개체 변환 칸에 값을 담는다: 원점 = 시작점 a, x축 = b - a, y축 = (굵기 m, 꺾임, 씨앗), z축 = (태어난 때, 수명, 뻗는 데 걸리는 초)
// INSTANCE_CUSTOM: 가지면 (부모 위 자리 0~1, 길이 몫, 벌어진 각, 1), 줄기면 (0, 0, 0, 0). COLOR = 둘레 색(a = 세기)
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/hash.gdshaderinc"
#include "res://src/view/shaders/add_space.gdshaderinc"

uniform float clock = 0.0;
uniform float core_k = 5.0;
uniform float halo_k = 1.0;

varying float v_age;    // 0~1
varying float v_glow;   // 지금 밝기
varying float v_cut;    // 아직 안 뻗은 곳을 버림
varying float v_thin;

float zig(float t, float n, float s) {
	float x = t * n + s * 3.7;
	float i = floor(x);
	return mix(hash21(vec2(i, s * 17.3)), hash21(vec2(i + 1.0, s * 17.3)), x - i) - 0.5;
}

vec3 path(vec3 a, vec3 d, float t, float jag, float seed, float tick) {
	float len = length(d);
	vec3 f = d / max(len, 0.001);
	vec3 s = normalize((abs(f.y) > 0.9 ? cross(f, vec3(1.0, 0.0, 0.0)) : cross(f, vec3(0.0, 1.0, 0.0))) + vec3(0.0, 0.0, 1e-5));
	vec3 u = cross(s, f);
	float slow = floor(tick * 0.5);          // 큰 마디는 두 번에 한 번만 바뀌어 같은 줄기로 읽힌다
	float amp = min(len * 0.17, 1.5) * jag;
	float m = max(len, 1.5);
	vec2 o = vec2(zig(t, m * 0.55 + 1.0, seed + slow * 1.37), zig(t, m * 0.55 + 1.0, seed + 5.1 + slow * 1.37));
	o += 0.55 * vec2(zig(t, m * 1.6, seed + 9.2 + slow), zig(t, m * 1.6, seed + 12.7 + slow));
	o += 0.26 * vec2(zig(t, m * 4.1, seed + 21.0 + tick * 1.91), zig(t, m * 4.1, seed + 27.0 + tick * 1.91));
	o += 0.11 * vec2(zig(t, m * 8.7, seed + 33.0 + tick * 2.3), zig(t, m * 8.7, seed + 39.0 + tick * 2.3));
	float env = smoothstep(0.0, 0.14, t) * smoothstep(1.0, 0.86, t);
	return a + d * t + (s * o.x + u * o.y * 0.75) * amp * 2.0 * env;
}

void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz;
	vec3 d = MODEL_MATRIX[0].xyz;
	float width = MODEL_MATRIX[1].x;
	float jag = MODEL_MATRIX[1].y;
	float seed = MODEL_MATRIX[1].z;
	float born = MODEL_MATRIX[2].x;
	float life = MODEL_MATRIX[2].y;
	float grow = MODEL_MATRIX[2].z;
	float age = clock - born;
	float tick = floor(age * 22.0);
	float t = VERTEX.x;
	float start = 0.0;
	if (INSTANCE_CUSTOM.w > 0.5) {
		// 가지: 부모 줄기의 지금 길 위 한 점에서 비껴 나간다
		float pf = INSTANCE_CUSTOM.x;
		vec3 p0 = path(a, d, pf, jag, seed, tick);
		vec3 f = normalize(d);
		vec3 s = normalize(abs(f.y) > 0.9 ? cross(f, vec3(1.0, 0.0, 0.0)) : cross(f, vec3(0.0, 1.0, 0.0)));
		vec3 u = cross(s, f);
		float roll = hash21(vec2(seed, pf * 31.0 + floor(tick * 0.5))) * 6.283;
		vec3 out_d = s * cos(roll) + u * sin(roll) * 0.8;
		float L = length(d) * INSTANCE_CUSTOM.y * (0.7 + 0.6 * hash21(vec2(tick, pf * 13.0 + seed)));
		d = normalize(f * cos(INSTANCE_CUSTOM.z) + out_d * sin(INSTANCE_CUSTOM.z)) * L;
		a = p0;
		seed += pf * 41.0 + 3.0;
		start = pf;
	}
	const float DT = 0.012;
	vec3 p = path(a, d, t, jag, seed, tick);
	vec3 q0 = path(a, d, max(t - DT, 0.0), jag, seed, tick);
	vec3 q1 = path(a, d, min(t + DT, 1.0), jag, seed, tick);
	vec3 pv = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 tv = (VIEW_MATRIX * vec4(q1 - q0, 0.0)).xyz;
	vec3 side = normalize(cross(tv, pv) + vec3(1e-5, 0.0, 0.0));
	float x = clamp(age / max(life, 0.001), 0.0, 1.0);
	float taper = INSTANCE_CUSTOM.w > 0.5 ? 1.0 - 0.85 * t : 1.0;
	float vis = age >= 0.0 && age < life ? 1.0 : 0.0;
	VERTEX = pv + side * (UV.y - 0.5) * width * taper * vis * (1.0 - 0.45 * x);
	NORMAL = vec3(0.0, 0.0, 1.0);
	// 켜질 때 가장 밝고, 다시 치는 칸마다 밝기가 튄다
	float fl = 0.45 + 0.75 * hash21(vec2(tick, seed));
	v_glow = COLOR.a * fl * pow(abs(1.0 - x), 1.3) * (1.0 + 0.7 * exp(-age * 40.0));
	v_cut = grow > 0.0 ? age / grow - (start + (1.0 - start) * t) : 1.0;
	v_age = x;
	v_thin = taper;
}

void fragment() {
	if (v_cut < 0.0) {
		discard;
	}
	float v = abs(UV.y - 0.5) * 2.0;
	float core = exp(-pow(abs(v / 0.085), 2.0));
	float mid = exp(-pow(abs(v / 0.22), 2.0));
	float halo = pow(max(1.0 - v, 0.0), 3.0);
	float head = 1.0 + 1.2 * exp(-v_cut * 9.0) * step(v_cut, 0.6);   // 뻗어 가는 끝이 더 밝다
	vec3 white = mix(vec3(1.0), COLOR.rgb, 0.18);
	vec3 col = white * core * core_k + COLOR.rgb * (mid * 2.2 + halo * 0.22) * halo_k;
	ALBEDO = fx_space(col * v_glow * head);
}
