// 튀는 불덩이·불티·번개 불티(룬과 엮은 기술 이펙트): 던진 자리와 속도만 받아 포물선과 꼬리를 여기서 그린다(MultiMesh 하나).
// 개체 변환 칸: 원점 = 던진 자리, x축 = 처음 속도, y축 = (중력, 저항, 꼬리 초), z축 = (태어난 때, 수명, 굵기 m)
// INSTANCE_CUSTOM: x = 흔들림(재·불티가 바람에 떠도는 폭 m), y = 식는 정도(0 = 끝까지 제 색, 1 = 검붉게 식음), z = 씨앗
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform float clock = 0.0;

varying float v_x;

vec3 at(vec3 p0, vec3 v0, float g, float k, float t, float wob, float seed) {
	float e = k > 0.01 ? (1.0 - exp(-k * t)) / k : t;
	vec3 p = p0 + v0 * e + vec3(0.0, -0.5 * g * t * t, 0.0);
	p += vec3(sin(t * 5.1 + seed * 7.0) + 0.5 * sin(t * 11.0 + seed * 3.0), 0.3 * sin(t * 7.0 + seed), cos(t * 4.3 + seed * 5.0) + 0.5 * cos(t * 9.7 + seed)) * wob * min(t * 2.0, 1.0);
	if (p.y < 0.04) {   // 땅에 닿으면 낮게 한 번 튄다
		p.y = 0.04 + min(-p.y * 0.18, 0.25);
	}
	return p;
}

void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 l = MODEL_MATRIX[2].xyz;
	float age = clock - l.x;
	float x = clamp(age / max(l.y, 0.001), 0.0, 1.0);
	float vis = age >= 0.0 && age < l.y ? 1.0 : 0.0;
	float back = VERTEX.x * min(k.z, age);     // 0 = 머리, 1 = 꼬리 끝
	vec3 p = at(p0, v0, k.x, k.y, max(age - back, 0.0), INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.z);
	vec3 q = at(p0, v0, k.x, k.y, max(age - back - 0.012, 0.0), INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.z);
	vec3 pv = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 tv = (VIEW_MATRIX * vec4(p - q + v0 * 1e-4, 0.0)).xyz;
	vec3 side = normalize(cross(tv, pv) + vec3(1e-5, 0.0, 0.0));
	// 물방울 꼴: 앞은 둥글게 모이고 뒤로 가늘게
	float w = l.z * smoothstep(-0.03, 0.2, VERTEX.x) * pow(max(1.0 - VERTEX.x, 0.0), 0.7) * 1.5 * (1.0 - 0.6 * x);
	VERTEX = pv + side * (UV.y - 0.5) * w * vis;
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_x = x;
	COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * vec3(0.7, 0.62, 0.5), INSTANCE_CUSTOM.y * max(x, VERTEX.x * 0.8));
	COLOR.a *= pow(abs(1.0 - x), 0.8);
}

void fragment() {
	float v = abs(UV.y - 0.5) * 2.0;
	float body = exp(-pow(abs(v / 0.42), 2.0));
	float along = max(1.0 - UV.x, 0.0);   // 띠 끝에서 1을 살짝 넘으면 pow가 NaN → 빛 번짐이 흰 공으로 퍼뜨린다
	float core = exp(-pow(abs(v / 0.18), 2.0)) * pow(abs(along), 3.0);
	float tail = pow(abs(along), 1.6) * smoothstep(0.0, 0.06, UV.x + 0.03);
	ALBEDO = fx_space((COLOR.rgb * body * 1.4 + mix(vec3(1.0), COLOR.rgb, 0.4) * core * 1.3 * (1.0 - v_x)) * tail * COLOR.a);
}
