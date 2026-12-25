shader_type spatial;
// 봉인이 열린 뒤 문 너머로 내려다보이는 곳(7막 끝): 납작한 원판 하나에 아래로 뚫린 깊이를 그린다.
// 눈에서 나간 빛줄기를 따라가 먼저 문 밑의 돌목(반지름 throat_r, 깊이 throat_h), 그다음 넓게 트인 굴의 벽(반지름 cave_r)에 닿은 자리를 찾는다.
// 벽에는 층층이 박힌 도시: 층마다 어두운 턱, 높이가 다른 집, 드문드문 켜진 창. 멀수록 어둠에 묻힌다.
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;

uniform float throat_r = 3.0;
uniform float throat_h = 0.9;
uniform float cave_r = 520.0;
uniform float bright = 1.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.66, 0.34);
uniform vec3 haze : source_color = vec3(0.075, 0.105, 0.125);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.y);
}

// 빛줄기가 반지름 r의 둥근 벽에 닿는 거리
float reach(vec2 o, vec2 d, float r) {
	float a = max(dot(d, d), 1e-5);
	float b = dot(o, d);
	return (-b + sqrt(max(b * b - a * (dot(o, o) - r * r), 0.0))) / a;
}

void fragment() {
	vec3 d = normalize(at - CAMERA_POSITION_WORLD);
	vec3 o = at - NODE_POSITION_WORLD;
	float t = reach(o.xz, d.xz, throat_r);
	float y = d.y * t;
	vec3 c;
	if (y > -throat_h) {   // 문 밑 돌목
		vec2 w = o.xz + d.xz * t;
		float ang = atan(w.y, w.x) * 7.0;
		float course = step(0.12, fract(-y * 2.2)) * step(0.06, fract(ang + 0.5 * floor(-y * 2.2)));
		c = vec3(0.06, 0.056, 0.052) * (0.45 + 0.55 * course) * mix(1.0, 0.25, -y / throat_h);
	} else {
		t = reach(o.xz, d.xz, cave_r);
		vec3 h = o + d * t;
		float around = atan(h.z, h.x) * cave_r;
		const float TIER = 11.0;
		float ti = floor(h.y / TIER);
		float up = h.y - ti * TIER;   // 층 바닥에서 잰 높이
		float shift = hash(vec2(ti, 3.0)) * 40.0;
		float wide = 5.0 + 4.0 * hash(vec2(ti, 9.0));
		float bi = floor((around + shift) / wide);
		float bx = fract((around + shift) / wide) * wide;
		float tall = 3.0 + 6.5 * hash(vec2(bi, ti));
		float house = step(up, tall) * step(0.35, bx) * step(1.2, up);
		c = vec3(0.007, 0.009, 0.011) * (0.6 + 0.8 * hash(floor(vec2(around, h.y) * 0.8)));      // 바위
		c = mix(c, vec3(0.020, 0.0185, 0.018) * (0.55 + 0.7 * hash(vec2(bi, ti + 5.0))), house);
		c *= mix(0.35, 1.0, step(1.2, up));                                         // 층 밑 그늘
		// 켜진 창과 그 밑 길에 고인 빛. 층마다, 집마다 켜진 만큼이 다르다
		float lived = smoothstep(0.3, 0.85, hash(vec2(floor(bi / 3.0), ti + 11.0)));
		c += lamp * lived * 0.10 * exp(-max(up - 1.2, 0.0) / 1.6) * step(1.2, up);
		vec2 cell = vec2(1.5, 2.1);
		vec2 q = vec2(bx, up) / cell;
		vec2 id = floor(q);
		vec2 f = (fract(q) - 0.5) * cell;
		float seed = hash(id + vec2(bi * 7.0, ti * 13.0));
		float lit = house * step(1.0 - 0.5 * lived, seed) * step(up, tall - 0.8);
		float beat = (0.6 + 0.7 * hash(vec2(seed * 91.0, ti))) * (0.88 + 0.12 * sin(TIME * (0.5 + seed) + seed * 40.0));
		float win = smoothstep(0.62, 0.30, abs(f.x)) * smoothstep(0.85, 0.45, abs(f.y));
		c += lamp * lit * win * beat * 1.25;
		c = mix(c, haze * 0.16, 0.3) * mix(1.0, 0.55, smoothstep(cave_r, cave_r * 1.7, -h.y));
	}
	ALBEDO = c * bright;
}
