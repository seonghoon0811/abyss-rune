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
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = vec3(0.012, 0.014, 0.017);
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	float caust = hgt(p * 0.6, t * 0.6);
	EMISSION = (sky * (0.06 + 0.6 * fr) + deep_glow * (1.0 - fr) * (0.65 + 0.7 * caust)) * energy;
}
