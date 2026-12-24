shader_type spatial;
// 고인 물(g1.3.91, 성훈 님 12-20 「돌·나무·물」): 우물·담금 물통·텃밭 물통.
// 거의 검은 거울(아트 규칙 0 — 세상은 잿빛, 색은 빛에만): 잔물결이 불빛(옴니 빛)의 반짝임을 잘게 흩고,
// 비스듬히 볼수록 달빛 하늘의 잿빛이 비친다. 모델 원점 위(우물 두레박 밑)에는 몇 초마다 물방울 고리가 퍼진다.
// 예전(단색 0.12 거칠기 0.12)은 쿼터뷰에서 검은 구멍으로만 읽혔다.

uniform float energy = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky = vec3(0.085, 0.095, 0.115);   // 비친 밤하늘(달빛 색 0.8,0.84,0.95 쪽, 어둡게 — 우물 속은 그늘)
uniform float ripple = 0.22;
uniform vec3 deep_glow = vec3(0.0);           // 물 밑에서 올라오는 빛(g1.3.126 지하 샘 — 청록 결정이 비친 물, 시안 c04·g02)                 // 잔물결 기울기
uniform float drip_every = 3.6;              // 물방울 고리 사이(초)
uniform float drip_r = 0.75;                 // 고리가 퍼지는 끝 반지름(m)
// g1.3.188(성훈 님 지적 28 「지하 샘 = 형광 청록 판에 돌 둘러 놓은 것 — 물 질감·깊이·물가 없음」): pool_r > 0이면 깊이가 있는 못.
// 가운데(깊은 곳)만 물 밑 빛이 일렁이고, 가장자리로 갈수록 얕아져 빛이 빠지고 바닥 진흙·돌빛이 비쳐 물가가 생긴다.
uniform float pool_r = 0.0;

varying vec3 wpos;
varying vec2 origin;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	origin = MODEL_MATRIX[3].xz;
}

float hgt(vec2 p, float t) {
	float a = texture(noise_tex, p * 0.9 + vec2(0.021, 0.013) * t).r;
	float b = texture(noise_tex, p * 1.7 + vec2(-0.017, 0.029) * t).r;
	return a * 0.6 + b * 0.4;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	float e = 0.03;
	float h0 = hgt(p, t);
	vec2 g = vec2(hgt(p + vec2(e, 0.0), t) - h0, hgt(p + vec2(0.0, e), t) - h0) / e * ripple * 0.06;
	// 물방울 고리: 원점에서 퍼지며 옅어짐(여러 우물이 같이 떨어지지 않게 자리로 위상)
	vec2 d = p - origin;
	float dist = length(d);
	float seed = fract(sin(dot(floor(origin * 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	float ph = fract(t / drip_every + seed);
	float r = ph * drip_r;
	float band = (dist - r);
	float ring = sin(band * 46.0) * exp(-abs(band) * 14.0) * (1.0 - ph) * step(0.02, ph);
	g += (dist > 0.001 ? d / dist : vec2(0.0)) * ring * 0.35;
	vec3 nv = (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz;
	NORMAL = normalize(NORMAL - nv);
	float fr = pow(abs(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 4.0);
	ALBEDO = vec3(0.012, 0.014, 0.017);
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	float caust = hgt(p * 0.6, t * 0.6);
	EMISSION = vec3(0.0);
	float deep = 1.0;
	if (pool_r > 0.0) {
		float k = clamp(dist / pool_r, 0.0, 1.0);
		deep = 1.0 - 0.7 * smoothstep(0.3, 1.0, k);
		// 얕은 물가: 물 밑 진흙·돌이 비침(물결 따라 살짝 일렁) + 물 가장자리 젖은 띠
		float shallow = smoothstep(0.55, 0.98, k);
		ALBEDO = mix(ALBEDO, vec3(0.12, 0.11, 0.09) * (0.8 + 0.4 * h0), shallow);
		EMISSION += vec3(0.01, 0.022, 0.022) * shallow * energy;
		ROUGHNESS = mix(0.05, 0.3, shallow);
		caust = caust * caust * 1.6;
	}
	EMISSION += (sky * (0.06 + 0.6 * fr) + deep_glow * deep * deep * (1.0 - fr) * (0.35 + 0.9 * caust)) * energy;
}
