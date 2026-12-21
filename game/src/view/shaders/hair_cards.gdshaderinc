// 판(카드) 머리카락 공용 — 메타휴먼 머리카락 카드(가닥 다발을 그린 얇은 판)를 Godot에서 그리는 법.
// 실시간 게임 머리카락의 정석(Kajiya-Kay 두 겹 윤기): 머리카락은 결을 따라 빛이 길게 늘어나는 띠로 반짝인다.
//   1차 윤기 = 빛 색 그대로, 뿌리 쪽으로 조금 밀림 / 2차 윤기 = 머리 색이 묻은 넓은 띠, 끝 쪽으로 밀림(가닥 속을 지나온 빛).
// 확산은 감싼 빛(wrap) — 가닥 다발은 빛이 스며 그림자 경계가 부드럽다. 가닥마다 씨앗(seed)으로 밝기·윤기 자리를 흔든다.
// 비용(GTX 1060 기준): 질감 최대 4장 + 빛마다 pow 두 번. 불투명 판(가위 알파)은 그림자·깊이를 쓰고, 부드러운 가장자리 판은
// 상 단계에서만 덧그린다(hair_cards_soft).
//
// 질감(메타휴먼 카드 질감 묶음에 맞춤 — 없으면 끄고 균일 값):
//   coverage_tex : 덮임(알파). 필수.
//   tangent_tex  : 가닥 방향(접선 공간, rgb = xyz*0.5+0.5). 없으면 strand_axis 로 UV 방향.
//   attribute_tex: r,g = 뿌리 UV / b = 뿌리→끝(0→1) / a = 가닥 씨앗. 없으면 끝 방향은 UV.y, 씨앗은 상수.
//   albedo_tex   : 색(있으면). 없으면 hair_color + 뿌리·끝 색 차이.

uniform sampler2D coverage_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tangent_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D attribute_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int coverage_channel : hint_range(0, 3) = 0;   // 덮임을 읽을 채널(0 r … 3 a — 보통 재질 알파에서 옮겨 오면 3)
uniform bool use_tangent_tex = false;
uniform bool use_attribute_tex = false;
uniform bool use_albedo_tex = false;
uniform int strand_axis : hint_range(0, 1) = 0;      // 0 = 가닥이 UV 세로(v), 1 = 가로(u)
uniform bool tip_at_v1 = true;                       // attribute 없을 때: UV v=1 쪽이 끝

uniform vec4 hair_color : source_color = vec4(0.16, 0.11, 0.08, 1.0);   // 짙은 밤색(시안 full_warrior_m 머리)
uniform vec4 root_tint : source_color = vec4(0.75, 0.72, 0.70, 1.0);    // 뿌리는 조금 어둡게(곱)
uniform vec4 tip_tint : source_color = vec4(1.12, 1.06, 1.0, 1.0);      // 끝은 조금 바래게(곱)
uniform float seed_value_var : hint_range(0.0, 0.5) = 0.18;            // 가닥마다 밝기 흔들림

uniform float spec1_strength : hint_range(0.0, 4.0) = 0.22;
uniform float spec1_exponent : hint_range(4.0, 400.0) = 140.0;
uniform float spec1_shift : hint_range(-1.0, 1.0) = -0.12;
uniform float spec2_strength : hint_range(0.0, 4.0) = 0.3;
uniform float spec2_exponent : hint_range(2.0, 200.0) = 24.0;
uniform float spec2_shift : hint_range(-1.0, 1.0) = 0.18;
uniform float shift_noise : hint_range(0.0, 1.0) = 0.4;               // 씨앗으로 윤기 자리 흔들기(가닥이 한 줄 띠로 안 보이게)
uniform float wrap : hint_range(0.0, 1.0) = 0.45;                      // 감싼 확산
uniform float backlit : hint_range(0.0, 1.0) = 0.25;                   // 역광에 가닥 끝이 비치는 정도
uniform float hair_roughness : hint_range(0.0, 1.0) = 0.6;             // 주변광(하늘·반사) 몫

varying vec3 v_dir;      // 가닥 방향(뷰 공간)
varying float v_tip;     // 0 뿌리 → 1 끝
varying float v_seed;

float hair_coverage(vec2 uv) {
	return texture(coverage_tex, uv)[coverage_channel];
}

// fragment 공용: 색·가닥 방향·끝 정도·씨앗을 정한다(varying 은 함수 안에서 못 써서 out 으로 내보내고 fragment 가 넣는다).
vec3 hair_surface(vec2 uv, vec3 n, vec3 t, vec3 b, out vec3 o_dir, out float o_tip, out float o_seed) {
	vec3 dir = strand_axis == 0 ? b : t;
	if (use_tangent_tex) {
		vec3 ts = texture(tangent_tex, uv).xyz * 2.0 - 1.0;
		dir = t * ts.x + b * ts.y + n * ts.z;
	}
	o_dir = normalize(dir);
	if (use_attribute_tex) {
		vec4 at = texture(attribute_tex, uv);
		o_tip = at.b;
		o_seed = at.a;
	} else {
		float along = strand_axis == 0 ? uv.y : uv.x;
		o_tip = tip_at_v1 ? along : 1.0 - along;
		o_seed = fract(sin(dot(floor(uv * vec2(97.0, 3.0)), vec2(12.9898, 78.233))) * 43758.5453);
	}
	vec3 c = use_albedo_tex ? texture(albedo_tex, uv).rgb : hair_color.rgb;
	c *= mix(root_tint.rgb, tip_tint.rgb, smoothstep(0.0, 1.0, o_tip));
	c *= 1.0 + (o_seed - 0.5) * 2.0 * seed_value_var;
	return c;
}

float kk(vec3 t, vec3 h, float e) {
	float th = dot(t, h);
	float s = sqrt(max(1.0 - th * th, 0.0));
	return smoothstep(-1.0, 0.0, th) * pow(s, e);
}

// light 공용: 감싼 확산 + 두 겹 윤기 + 역광 비침
void hair_light(vec3 n, vec3 l, vec3 v, vec3 lc, float att, vec3 albedo, vec3 dir, float tip, float seed,
		inout vec3 diff, inout vec3 spec) {
	float ndl = dot(n, l);
	float wl = clamp((ndl + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0, 1.0);
	float back = pow(clamp(dot(v, -l), 0.0, 1.0), 4.0) * backlit * tip;
	diff += lc * att * (wl + back) / PI;
	vec3 h = normalize(l + v);
	float jitter = (seed - 0.5) * shift_noise;
	vec3 t1 = normalize(dir + n * (spec1_shift + jitter));
	vec3 t2 = normalize(dir + n * (spec2_shift + jitter));
	float vis = clamp(ndl * 0.5 + 0.5, 0.0, 1.0);   // 뒤에서 오는 빛의 윤기는 줄임
	vec3 s1 = vec3(kk(t1, h, spec1_exponent)) * spec1_strength;
	vec3 s2 = albedo * 2.2 * kk(t2, h, spec2_exponent) * spec2_strength * (0.6 + 0.8 * seed);
	spec += lc * att * vis * (s1 + s2) / PI;
}
