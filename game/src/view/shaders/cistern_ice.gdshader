// 얼음 군주의 바닥(g1.3.676): 저수조를 덮은 묵은 얼음 한 장. 가운데의 금은 칸마다 벌어지고, 떨어져 나간 가장자리는 검은 물이 된다.
// 판정이 아니라 자리를 알려 주는 그림이다(찬물의 안쪽 끝 = rim, BossRules와 같은 값).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float reach = 13.0;       // 처음 얼음의 반지름(m)
uniform float rim = 13.0;         // 남은 얼음의 반지름
uniform float gape = 0.0;         // 금이 벌어진 칸 0 ~ 4
uniform float warm = 0.0;         // 메우는 동안 금에서 나는 빛
uniform float wake = 1.0;

const float OUT = 1.12;           // 판을 넉넉히 그려 가장자리가 저절로 스러지게
varying vec2 lp;

void vertex() {
	lp = VERTEX.xz * reach * OUT;
	VERTEX = vec3(lp.x, 0.0, lp.y);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - 0.10 / max(length(v.xyz), 0.5)), 1.0);
	POSITION.z = near.z / near.w * POSITION.w;
}

float n1(vec2 p) {
	return texture(noise_tex, p).r;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// 깨진 얼음판의 맞닿은 줄까지의 거리와 판 번호
vec2 cracks(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	vec2 near = vec2(0.0);
	float best = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 h = hash2(c + g);
			vec2 r = g + h - f;
			float d = dot(r, r);
			if (d < best) {
				best = d;
				near = r;
				id = h.x;
			}
		}
	}
	float edge = 9.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + hash2(c + g) - f;
			if (dot(r - near, r - near) > 0.0001) {
				edge = min(edge, dot(0.5 * (near + r), normalize(r - near)));
			}
		}
	}
	return vec2(edge, id);
}

// 가운데를 가로지르는 금 하나와 곁가지 넷까지의 거리(m)
float fissure(vec2 p, out float len) {
	float d = 1e3;
	len = 0.0;
	for (int k = 0; k < 7; k++) {
		float a = 0.35 + float(k) * 2.23;
		float ln = (k < 2 ? 6.4 : 2.6 + 0.45 * float(k)) * (0.66 + 0.14 * gape);
		if (k == 1) a = 0.35 + 3.02;
		vec2 u = vec2(cos(a), sin(a));
		float t = dot(p, u);
		float s = dot(p, vec2(-u.y, u.x));
		s += (n1(vec2(t * 0.11 + float(k) * 0.37, 0.3)) - 0.5) * 1.5 * smoothstep(0.0, 1.2, t) + (n1(vec2(t * 0.45 + float(k) * 0.17, 0.7)) - 0.5) * 0.35;
		float w = 1.0 - smoothstep(0.0, ln, t);
		float e = t < 0.0 ? length(p) : abs(s) / max(w, 0.02);
		if (e < d) {
			d = e;
			len = w;
		}
	}
	return d;
}

void fragment() {
	float r = length(lp);
	float a = atan(lp.y, lp.x);
	float wob = (n1(vec2(a * 0.32, 0.12)) - 0.5) * 1.1 + (n1(lp * 0.21) - 0.5) * 0.7;
	float outer = 1.0 - smoothstep(reach - 0.9, reach + 0.3, r + wob);
	float edge = r + wob * 0.55 - rim;                                       // + = 떨어져 나간 물
	float water = rim < reach - 0.05 ? smoothstep(-0.05, 0.07, edge) : 0.0;

	// 묵은 얼음: 속의 흰 켜, 갇힌 기포, 실금
	float milk = smoothstep(0.42, 0.78, n1(lp * 0.055 + 0.2) * 0.7 + n1(lp * 0.17) * 0.4);
	vec2 cell = cracks(lp * 0.36 + (textureLod(noise_tex, lp * 0.06, 4.0).r - 0.5) * 1.6 + (n1(lp * 0.5) - 0.5) * 0.06);                // 호수 얼음을 가르는 긴 금: 곧은 흰 켜
	vec2 cell2 = cracks(lp * 1.05 + 7.3);
	float web = (1.0 - smoothstep(0.004, 0.030, cell.x)) + 0.42 * (1.0 - smoothstep(0.0, 0.16, cell.x));
	float web2 = (1.0 - smoothstep(0.0, 0.035, cell2.x)) * smoothstep(0.45, 0.75, n1(lp * 0.13 + 0.4));
	float dust = smoothstep(0.62, 0.80, n1(lp * 0.9)) * milk;
	vec3 ice = mix(vec3(0.055, 0.115, 0.145), vec3(0.36, 0.46, 0.51), milk * 0.75 + dust * 0.3);
	ice = mix(ice * (0.86 + 0.28 * cell.y), vec3(0.62, 0.74, 0.79), clamp(web * 0.55 + web2 * 0.40, 0.0, 0.9));

	// 떨어져 나간 자리: 검은 물과 떠다니는 얼음 조각
	float drift = n1(lp * 0.13 + vec2(TIME * 0.006, -TIME * 0.004));
	float floe = smoothstep(0.60, 0.63, drift);
	vec3 deep = mix(vec3(0.006, 0.014, 0.020), vec3(0.24, 0.33, 0.38), floe * 0.75);
	float lip = exp(-pow(edge / 0.10, 2.0)) * float(rim < reach - 0.05);      // 부러진 턱

	float ln;
	float f = fissure(lp, ln);
	float open = 0.15 + 0.115 * gape;
	float split = (1.0 - smoothstep(open * 0.7, open, f)) * step(0.02, ln);
	float shoulder = exp(-f / (0.24 + 0.08 * gape)) * ln;

	vec3 col = mix(ice, deep, water);
	col = mix(col, vec3(0.55, 0.66, 0.72), max(lip, shoulder * 0.8) * (1.0 - split));
	col = mix(col, vec3(0.004, 0.010, 0.014), split);
	ALBEDO = col;
	float wave = n1(lp * 0.35 + TIME * 0.03) - 0.5;
	NORMAL = normalize(NORMAL + vec3(wave, 0.0, n1(lp.yx * 0.33 - TIME * 0.027) - 0.5) * 0.10 * water * (1.0 - floe) + vec3(milk - 0.5, 0.0, web - 0.5) * 0.05 * (1.0 - water));
	ROUGHNESS = mix(mix(0.16, 0.55, milk), mix(0.05, 0.5, floe), water);
	SPECULAR = 0.55;
	EMISSION = vec3(0.35, 0.72, 0.88) * (split * (0.03 + 0.12 * warm + (0.10 + 0.62 * warm) * pow(clamp(f / max(open, 0.01), 0.0, 1.0), 2.5)) + shoulder * 0.45 * warm + lip * 0.05);
	ALPHA = outer * mix(mix(0.93, 0.98, milk), 1.0, max(water, split)) * wake;
}
