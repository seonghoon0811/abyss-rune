// 돌과 쇠에 판 홈 속에서 타는 룬의 빛(g1.3.561): 드랄의 성문·볏, 돌 거상의 홈. 고른 색 띠는 붙인 색종이로 읽혔다.
// 면은 평평하고 홈의 깊이는 눈길을 따라 셈한다: 입술은 그을려 검고, 벽은 깊을수록 달고, 바닥은 식은 딱지가 갈라져 속이 비친다.
// UV = 면 안의 자리(0~1), UV2 = (반폭, 1 - 반높이) m. 반폭이 1을 넘으면 1을 뺀 것이 둥근 면의 반지름(tools/assets/stone_giant.py _groove_uv).
shader_type spatial;

uniform vec3 hot : source_color = vec3(1.0, 0.56, 0.22);   // 가장 단 자리
uniform vec3 warm : source_color = vec3(0.62, 0.13, 0.03);  // 벽과 식어 가는 딱지
uniform float power = 1.0;

float hash1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float gap(vec2 p) {   // 가장 가까운 두 낟알까지 거리의 차이(0 = 금)
	vec2 i = floor(p);
	vec2 f = p - i;
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + vec2(hash1(i + g), hash1(i + g + 19.0)) - f);
			b = d < a ? a : min(b, d);
			a = min(a, d);
		}
	}
	return b - a;
}

void fragment() {
	bool disc = UV2.x > 1.0;
	vec2 h = disc ? vec2(UV2.x - 1.0) : vec2(UV2.x, 1.0 - UV2.y);
	vec2 p = (UV * 2.0 - 1.0) * h;
	float thin = min(h.x, h.y);
	float lip = disc ? h.x * 0.92 - length(p) : min(h.x - abs(p.x), h.y - abs(p.y));
	float rim = thin * 0.22 * (0.7 + 0.6 * hash1(floor(p / thin * 2.5)));   // 고르지 않게 깨진 입술
	// 면의 두 축을 눈 좌표에서 구해 눈길이 홈 속으로 들어가는 쪽을 안다
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec2 ux = dFdx(p);
	vec2 uy = dFdy(p);
	float det = ux.x * uy.y - ux.y * uy.x;
	vec2 slide = vec2(0.0);
	if (abs(det) > 1e-12) {
		vec3 t = normalize((dx * uy.y - dy * ux.y) / det);
		vec3 b = normalize((dy * ux.x - dx * uy.x) / det);
		slide = -vec2(dot(VIEW, t), dot(VIEW, b)) / max(dot(VIEW, NORMAL), 0.35);
	}
	float deep = min(thin * 1.1, 0.05);
	vec2 floor_at = p + slide * deep;
	vec2 inside = h - vec2(rim);
	vec2 reach = (sign(slide) * inside - p) / (slide * deep + sign(slide) * 1e-6 + vec2(1e-7));
	float down = clamp(min(reach.x, reach.y), 0.0, 1.0);   // 1 = 바닥에 닿음, 그 전이면 벽
	if (disc) {
		down = 1.0 - smoothstep(0.80, 0.98, length(floor_at) / h.x);
	}
	float crack = 1.0 - smoothstep(0.05, 0.42, gap(floor_at / max(thin * 0.75, 0.012) + 3.7));
	float slow = 0.5 + 0.5 * sin(TIME * 1.3 + (floor_at.x + floor_at.y) * 26.0);
	vec3 bed = mix(warm * 0.30, hot, clamp(crack * (0.75 + 0.25 * slow) + 0.10, 0.0, 1.0));
	vec3 wall = mix(vec3(0.02, 0.008, 0.004), warm, down * down);
	vec3 glow = mix(wall, bed, smoothstep(0.90, 1.0, down));
	float open = smoothstep(rim * 0.6, rim * 1.1, lip);
	ALBEDO = vec3(0.022, 0.018, 0.016);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = glow * open * power;
}
