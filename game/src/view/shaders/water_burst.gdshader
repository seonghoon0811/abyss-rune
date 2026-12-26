// 솟았다 부서지는 물(g1.3.941): MultiMesh 한 덩이가 물 한 자락이거나 물방울 하나. 저마다 던져진 대로 날아올랐다가 떨어진다.
// 전에는 물을 다루는 적 여럿의 공격 열네 가지가 모두 흰 불티 몇 개로만 튀었다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;

uniform float time = 0.0;       // 터진 뒤 흐른 시간(초)
uniform vec4 tint : source_color = vec4(0.30, 0.36, 0.38, 1.0);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
const float FALL = 13.0;

varying vec4 own;               // x = 제 씨 · y = 늦게 솟는 몫(초) · z = 크기(m) · w = 0 자락 / 1 방울 / 2 물안개
varying float age;              // 떠 있는 동안 0 → 1

// 처음 속도는 기저의 셋째 축에 담겨 온다(BossFx._gush)
void vertex() {
	own = INSTANCE_CUSTOM;
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[2].xyz;
	float t = time - own.y;
	bool mist = own.w > 1.5;
	float fall = mist ? 2.4 : FALL;                     // 안개는 천천히 가라앉는다
	float stay = (v0.y + sqrt(v0.y * v0.y + 2.0 * fall * max(from.y - 0.02, 0.0))) / fall;    // 땅에 닿을 때까지
	age = clamp(t / max(stay, 0.05), 0.0, 1.0);
	float live = step(0.0, t) * step(t, stay);
	t = clamp(t, 0.0, stay);
	vec3 at = from + v0 * t - vec3(0.0, 0.5 * fall * t * t, 0.0);
	vec3 v = v0 - vec3(0.0, fall * t, 0.0);
	vec3 eye = normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 along = v - eye * dot(v, eye);                 // 화면에서 날아가는 쪽
	float fast = length(along);
	along = fast > 0.05 ? along / fast : INV_VIEW_MATRIX[1].xyz;
	vec3 side = cross(eye, along);
	float size = own.z * live * (own.w == 1.0 ? 1.0 : mix(0.55, 1.35, sqrt(age)));      // 자락은 날며 퍼진다
	float len = size * (mist ? 1.0 : own.w > 0.5 ? 1.0 + fast * 0.34 : 1.15 + fast * 0.10);
	at += along * VERTEX.y * len + side * VERTEX.x * size;
	NORMAL = normalize((VIEW_MATRIX * vec4(vec3(0.0, 1.0, 0.0) + side * VERTEX.x * 1.4, 0.0)).xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	vec4 near = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + eye * size * 1.2, 1.0);      // 아랫단이 땅에 칼로 자른 듯 잘리지 않게 깊이만 당긴다
	POSITION.z = near.z / near.w * POSITION.w;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	float foam;
	if (own.w > 1.5) {      // 부서진 물이 뿌옇게 남는다
		float puff = texture(noise_tex, UV * 0.22 + own.x * 9.0 + vec2(0.0, time * 0.05)).r;
		a = smoothstep(1.0, 0.1, length(p) + (puff - 0.5) * 0.7) * 0.22 * smoothstep(0.0, 0.18, age) * (1.0 - age);
		foam = 0.55;
	} else if (own.w > 0.5) {
		a = smoothstep(1.0, 0.45, length(p));
		foam = 0.55 + 0.45 * smoothstep(0.6, 0.1, length(p - vec2(-0.2, -0.3)));
	} else {
		// 길게 늘어진 결을 따라 찢긴다. 날수록 구멍이 나고 끝이 갈라져 방울이 된다
		float strand = texture(noise_tex, vec2(UV.x * 0.21 + own.x * 7.0, UV.y * 0.20 + own.x * 3.0)).r;
		float clot = texture(noise_tex, vec2(UV.x * 0.15 - own.x * 5.0, UV.y * 0.17 + own.x)).g;
		float bead = texture(noise_tex, UV * vec2(0.9, 0.55) + own.x * 11.0).r;
		float n = clamp((strand * 0.42 + clot * 0.30 + bead * 0.28 - 0.32) / 0.36, 0.0, 1.0);
		float body = smoothstep(1.0, 0.25, length(p * vec2(1.0, 0.92)) + (n - 0.5) * 0.5);
		float cut = mix(0.16, 0.66, age);
		a = body * smoothstep(cut, cut + 0.13, n) * mix(0.76, 0.50, age);
		foam = clamp(smoothstep(cut + 0.20, cut + 0.05, n) * 0.8 + smoothstep(0.54, 0.66, bead) * 0.75, 0.0, 1.0);    // 찢긴 가장자리가 희다
	}
	a *= smoothstep(1.0, 0.86, age);
	if (a < 0.02) {
		discard;
	}
	ALBEDO = mix(tint.rgb * 0.38, tint.rgb * 2.2 + 0.14, foam);
	EMISSION = tint.rgb * (0.22 + 1.45 * foam);          // 어두운 들판에서도 하늘빛이 어린다
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
	ALPHA = a;
}
