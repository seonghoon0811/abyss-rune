// 허공에 뜬 룬 문양 하나(g1.3.114 룬 귀환문) — 아트 기준 R02 문법 그대로: 고리로 감싼 핵 + 네 꼭짓점 별 +
// 마름모 끝 + 갈고리 가지. 선은 '가는 발광선'(흰빛에 가까운 금빛 심 + 호박 번짐), 바깥 고리는 천천히 돌고
// 핵은 숨 쉬듯 밝아진다. 카메라를 늘 마주 본다(빌보드). 색은 잿불 계열(호박·금빛)만 — 붉은 #d8344c는 적 공격 전용.
// reveal = 획이 그려진 양(0 → 1: 핵 → 별 → 안 고리 → 갈고리 → 바깥 고리 순), glow = 밝기, fade = 사라짐.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float reveal = 1.0;
uniform float glow = 1.0;
uniform float fade = 1.0;
uniform float spin = 0.12;          // 바깥 고리 도는 빠르기(바퀴/초)
uniform bool billboard = true;
uniform vec4 core_col : source_color = vec4(1.0, 0.93, 0.74, 1.0);
uniform vec4 halo_col : source_color = vec4(1.0, 0.52, 0.16, 1.0);

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * t);
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// 마름모(가로 반폭 w, 세로 반높이 h) 테두리까지 거리
float diamond(vec2 p, float w, float h) {
	vec2 q = abs(p);
	return abs((q.x / w + q.y / h) - 1.0) * min(w, h) * 0.7;
}

// 단계 k(0~4)가 reveal에서 얼마나 그려졌나
float stage(float k) {
	return clamp(reveal * 5.0 - k, 0.0, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;   // -1 ~ 1
	float r = length(p);
	if (r > 1.05) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float d = 10.0;
	// 0 핵: 고리로 감싼 작은 마름모
	if (stage(0.0) > 0.0) {
		d = min(d, diamond(p, 0.09, 0.13) + (1.0 - stage(0.0)) * 0.3);
	}
	// 1 네 꼭짓점 별: 대각선 넷, 끝이 가늘어지는 살(두 선이 끝에서 만남)
	float s1 = stage(1.0);
	if (s1 > 0.0) {
		for (int i = 0; i < 4; i++) {
			float a = 0.7853982 + float(i) * 1.5707963;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 nrm = vec2(-dir.y, dir.x);
			float L = 0.62 * s1;
			d = min(d, seg(p, dir * 0.16 + nrm * 0.05, dir * (0.16 + L)));
			d = min(d, seg(p, dir * 0.16 - nrm * 0.05, dir * (0.16 + L)));
		}
	}
	// 2 안 고리(핵을 감쌈)
	float s2 = stage(2.0);
	if (s2 > 0.0) {
		float arc = abs(r - 0.3);
		float a01 = fract(ang / 6.2831853 + 0.25);
		d = min(d, a01 < s2 ? arc : 10.0);
	}
	// 3 갈고리 가지: 가로·세로 살 넷, 중간에서 옆으로 꺾여 올라가는 갈고리
	float s3 = stage(3.0);
	if (s3 > 0.0) {
		for (int i = 0; i < 4; i++) {
			float a = float(i) * 1.5707963;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 nrm = vec2(-dir.y, dir.x);
			d = min(d, seg(p, dir * 0.3, dir * mix(0.3, 0.78, s3)));
			if (s3 > 0.5) {
				float h = (s3 - 0.5) * 2.0;
				vec2 k0 = dir * 0.52;
				vec2 k1 = dir * 0.6 + nrm * 0.12 * h;
				d = min(d, seg(p, k0, k1));
				d = min(d, seg(p, k1, k1 + dir * 0.1 * h));
			}
			// 마름모 끝
			d = min(d, diamond(rot(p - dir * 0.86, -a), 0.07 * s3, 0.045 * s3 + 0.001) + (1.0 - s3) * 0.3);
		}
	}
	// 4 바깥 고리: 천천히 돌며, 마디마다 짧은 눈금(룬 글자 띠 대신 — 작은 크기에서도 읽히게)
	float s4 = stage(4.0);
	if (s4 > 0.0) {
		float ra = ang + TIME * spin * 6.2831853;
		float a01 = fract(ra / 6.2831853);
		float ring = abs(r - 0.97);
		float gap = step(0.06, fract(a01 * 8.0));            // 여덟 마디(마디 사이 살짝 끊김)
		d = min(d, mix(10.0, ring, gap * step(fract(ang / 6.2831853 + 0.25), s4)));
		float tick = fract(a01 * 24.0);
		if (abs(r - 0.92) < 0.035 && tick < 0.12) {
			d = min(d, 0.004);
		}
	}
	float w = 0.016;
	float line = 1.0 - smoothstep(w * 0.5, w, d);
	float halo = exp(-d * 22.0) * 0.55 + exp(-d * 6.0) * 0.18;
	float core = exp(-r * 9.0) * (0.6 + 0.4 * sin(TIME * 2.4));
	float breathe = 0.85 + 0.15 * sin(TIME * 1.7);
	vec3 col = core_col.rgb * line * 1.4 + halo_col.rgb * (halo + core * 0.8) * breathe;
	ALBEDO = col * glow * fade;
}
