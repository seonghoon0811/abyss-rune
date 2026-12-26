// 보스 기술에서 피어오르는 것(g1.3.866): 0 = 솟는 기둥 · 1 = 땅에 깔린 안개 · 2 = 땅을 태우고 간 줄 · 3 = 땅을 타고 기는 그늘(g1.3.890) · 4 = 빛이 섞여 쏟아지는 물(g1.3.892) · 5 = 고인 그늘(g1.3.894) · 6 = 줄을 따라 솟는 벽(g1.3.896) · 7 = 줄을 따라 뿜는 김(g1.3.898) · 8 = 줄을 따라 옮겨붙는 불길, MultiMesh 한 덩이가 불 하나(g1.3.910) · 9 = 땅에서 풀려 나는 넋, 한 덩이가 하나(g1.3.916).
// 전에는 번진 그림 한 장을 더하기로 얹어, 기둥은 밑동이 칼로 자른 커튼이고 안개는 칠한 형광 원판이었다.
// 두 겹 잡음이 흐르며 찢기고, 나이(age)가 들수록 찢긴 데가 넓어져 스러진다. 덮는 섞기라 낮은 화질에서도 형광으로 뜨지 않는다.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int kind = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float power = 1.0;
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float long = 1.0;      // 줄의 길이(m)
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 own;              // 불 하나하나의 것(MultiMesh): x = 제 씨, y = 늦게 붙는 몫, z = 바깥으로 밀려 가는 거리(m, 넋)

void vertex() {
	own = kind == 8 || kind == 9 ? INSTANCE_CUSTOM.xyz : vec3(0.0);
	if (kind == 0 || kind == 8 || kind == 9) {           // 선 채로 카메라를 본다
		vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
		vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
		if (kind == 9) {   // 솟으면서 천천히 밀려 간다
			float gone = clamp((age - own.y * 0.35) * 1.54, 0.0, 1.0);
			vec2 away = MODEL_MATRIX[3].xz - NODE_POSITION_WORLD.xz;
			at.xz += away / max(length(away), 0.01) * own.z * sqrt(gone);
			at.y += 1.3 * gone;
		}
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

float grain(vec2 at) {
	return clamp((texture(noise_tex, at).r - 0.25) / 0.48, 0.0, 1.0);
}

float smooth_grain(vec2 at) {
	return clamp((textureLod(noise_tex, at, 3.5).r - 0.32) / 0.36, 0.0, 1.0);
}

void fragment() {
	float body;
	float n;
	float torn;
	if (kind == 0) {
		float up = 1.0 - UV.y;
		float u = UV.x * 2.0 - 1.0;
		float slow = grain(vec2(u * 0.10 + seed, up * 0.35 - TIME * 0.55)) - 0.5;
		u += slow * (0.15 + 0.55 * up);                                       // 위로 갈수록 휘청인다
		n = grain(vec2(u * 0.95 + seed * 1.7, up * 0.50 - TIME * 1.05)) * 0.65 + grain(vec2(u * 1.3 - seed, up * 1.6 - TIME * 1.7)) * 0.35;
		float w = mix(0.78, 0.30, up);
		body = 1.0 - smoothstep(w * 0.25, w, abs(u));
		float foot = up - 0.20 * (1.0 - sqrt(max(1.0 - u * u / (w * w), 0.0)));   // 밑동은 둥글게 땅에 앉는다
		body *= smoothstep(0.0, 0.13, foot) * (1.0 - smoothstep(0.55, 1.0, up));
		n = max(n, (1.0 - smoothstep(0.0, w, abs(u))) * mix(0.62, 0.10, up));   // 속이 비면 기둥 하나가 두 갈래로 쪼개져 보인다(g1.3.916)
		float cut = mix(0.06, 0.46, up) + age * 0.40;
		torn = smoothstep(cut, cut + 0.28, n);
	} else if (kind == 1) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float turn = (1.0 - r) * 1.6 + TIME * 0.35;
		vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
		n = grain(q * 0.38 + seed) * 0.6 + grain(p * 0.75 - seed + TIME * 0.06) * 0.4;
		body = (1.0 - smoothstep(0.55, 0.98, r + (n - 0.5) * 0.35)) * mix(0.55, 1.0, smoothstep(0.1, 0.6, r));
		float cut = 0.34 + age * 0.45;
		torn = smoothstep(cut, cut + 0.30, n);
	} else if (kind == 7) {
		float x = UV.x * long;
		float up = 1.0 - UV.y;
		n = grain(vec2(x * 0.15 + seed, up * 0.30 - TIME * 0.75)) * 0.6 + grain(vec2(x * 0.37 - seed, up * 0.75 - TIME * 1.3)) * 0.4;
		float crest = 0.55 + 0.45 * grain(vec2(x * 0.09 + seed * 3.0, 0.7));
		float foot = 0.17 * grain(vec2(x * 0.21 - seed, 0.2 + TIME * 0.4));   // 밑동이 들쭉날쭉해야 바닥에 자로 그은 줄이 안 남는다(g1.3.905)
		body = smoothstep(foot, foot + 0.26, up) * (1.0 - smoothstep(crest * 0.25, crest, up)) * smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.92, UV.x);
		float cut = mix(-0.04, 0.38, up) + age * 0.36;
		torn = smoothstep(cut, cut + 0.40, n);
	} else if (kind == 8) {
		float up = 1.0 - UV.y;
		float u = UV.x * 2.0 - 1.0;
		float since = (age - own.y * 0.38) * 1.5;                     // 이 불이 붙은 뒤 흐른 몫
		float lit = smoothstep(0.0, 0.10, since) * (1.0 - smoothstep(0.40, 0.92, since));
		u += (grain(vec2(own.x * 7.0, up * 0.30 - TIME * 0.8)) - 0.5) * (0.15 + 0.9 * up);
		float lick = grain(vec2(u * 0.34 + own.x * 5.0, up * 0.32 - TIME * 1.15)) * 0.6 + grain(vec2(u * 0.80 - own.x * 3.0, up * 0.62 - TIME * 1.9)) * 0.4;
		float rise = up / max(lit * mix(0.62, 0.92, fract(own.x * 9.7)), 0.02);
		float wide = abs(u) / mix(0.78, 0.30, min(rise, 1.0));
		n = clamp(lick * 1.15 + 0.34 - rise * 0.62 - wide * wide * 0.62, 0.0, 1.0);
		float foot = up - 0.32 * (1.0 - sqrt(max(1.0 - u * u, 0.0))) - 0.07 * lick;
		body = smoothstep(-0.02, 0.24, foot) * smoothstep(1.0, 0.85, up) * smoothstep(1.0, 0.8, abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.12, lit);
		torn = smoothstep(0.06, 0.40, n);
	} else if (kind == 9) {
		// 머리와 어깨만 남은 사람의 꼴이 위로 풀려 나고, 허리 아래는 연기처럼 찢겨 끌린다
		float up = 1.0 - UV.y;
		float u = UV.x * 2.0 - 1.0;
		float since = clamp((age - own.y * 0.35) * 1.54, 0.0, 1.0);
		u += sin(up * 5.0 + own.x * 40.0 - TIME * 3.0) * 0.20 * (1.0 - up);
		float slow = grain(vec2(own.x * 7.0 + up * 0.22, TIME * 0.25)) - 0.5;
		u += slow * 0.5 * (1.0 - up * 0.7);
		u -= (fract(own.x * 13.0) - 0.5) * 0.35 * smoothstep(0.55, 0.95, up);      // 고개를 떨구거나 젖힌다
		// 머리에서 어깨로 목 없이 이어지는 한 자락: 머리를 동그랗게 떼어 그리면 표지판의 사람 그림이 된다
		float wide = 0.30 * sqrt(clamp((0.97 - up) / 0.13, 0.0, 1.0)) + 0.26 * smoothstep(0.84, 0.64, up);
		wide *= mix(0.12, 1.0, pow(clamp(up / 0.62, 0.0, 1.0), 0.7));
		float frayed = grain(vec2(u * 0.55 + own.x * 5.0, up * 0.42 + TIME * 0.55)) * 0.55 + grain(vec2(u * 1.5 - own.x * 3.0, up * 0.9 + TIME * 1.0)) * 0.45;
		wide *= 0.72 + 0.56 * frayed;
		n = frayed * 0.8 + 0.25 * smoothstep(0.5, 0.8, up);
		vec2 brow = vec2(u, (up - 0.83) * 1.9);
		float hollow = 1.0 - smoothstep(0.03, 0.22, length(brow));                  // 두건 속은 비었다
		body = (1.0 - smoothstep(wide * 0.25, wide, abs(u))) * (1.0 - 0.75 * hollow) * smoothstep(0.0, 0.10, since) * smoothstep(0.0, 0.25, up);
		float cut = mix(0.50, 0.12, up) + since * since * 0.7;
		torn = smoothstep(cut, cut + 0.30, n);
	} else if (kind == 6) {
		float x = UV.x * long;
		float up = 1.0 - UV.y;
		n = grain(vec2(x * 0.42 + seed, up * 0.10 - TIME * 0.30)) * 0.65 + grain(vec2(x * 0.95 - seed, up * 0.24 - TIME * 0.62)) * 0.35;   // 결이 위로 길다: 구름이 아니라 솟는 빛
		float crest = 0.35 + 0.65 * grain(vec2(x * 0.09 + seed * 3.0, 0.7));      // 높이가 들쭉날쭉하다
		body = smoothstep(0.0, 0.20, up) * (1.0 - smoothstep(crest * 0.35, crest, up)) * smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.92, UV.x);
		float cut = mix(0.06, 0.60, up) + age * 0.34;
		torn = smoothstep(cut, cut + 0.36, n);
	} else if (kind == 5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		n = grain(p * 0.30 + seed + TIME * 0.05) * 0.6 + grain(p * 0.62 - seed - TIME * 0.09) * 0.4;
		body = 1.0 - smoothstep(0.50, 0.94, r + (n - 0.5) * 0.55);
		torn = smoothstep(age * 0.8, age * 0.8 + 0.22, n + 0.26);
	} else if (kind == 3) {
		float x = UV.x * long;
		float v = UV.y * 2.0 - 1.0;
		n = grain(vec2(x * 0.13 + TIME * 0.22 + seed, v * 0.16)) * 0.6 + grain(vec2(x * 0.31 + TIME * 0.4, v * 0.35 - seed)) * 0.4;
		body = (1.0 - smoothstep(0.42, 0.98, abs(v) + (n - 0.5) * 0.7)) * (1.0 - smoothstep(0.80, 0.98, abs(v))) * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.9, UV.x);
		torn = smoothstep(age * 0.8, age * 0.8 + 0.22, n + 0.12);
	} else {
		float x = UV.x * long;
		float v = UV.y * 2.0 - 1.0 + (grain(vec2(x * 0.11 + seed, 0.3)) - 0.5) * 0.55;
		n = grain(vec2(x * 0.17 - seed, v * 0.10 + seed));
		float w = mix(0.22, 0.80, grain(vec2(x * 0.23, seed * 2.3)));
		body = (1.0 - smoothstep(w * 0.12, w, abs(v))) * smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.93, UV.x);
		float cut = 0.12 + age * 0.75;
		torn = smoothstep(cut, cut + 0.30, n);
	}
	if (kind == 4) {
		// 쏟아지는 물: 물머리가 바깥으로 달려가고, 뒤로 물결이 끌리며, 삼킨 빛이 실처럼 풀려 흐른다
		float go = 1.0 - UV.x;      // 판은 끝이 0이다. 물은 몸에서 바깥으로
		float x = go * long;
		float v = UV.y * 2.0 - 1.0;
		float head = 0.06 + age * 4.2;
		float rag = grain(vec2(v * 0.22 + seed, x * 0.05 - TIME * 0.5));
		float wet = smoothstep(0.0, 0.03, head - go + (rag - 0.5) * 0.10) * (1.0 - smoothstep(0.52, 0.84, abs(v) + (rag - 0.5) * 0.40)) * smoothstep(0.0, 0.05, go) * (1.0 - smoothstep(0.90, 1.0, go));
		float a = smooth_grain(vec2(x * 0.060 - TIME * 0.95 + seed, v * 0.20));
		float b = smooth_grain(vec2(x * 0.095 - TIME * 1.35, v * 0.30 + 0.4 - seed));
		float bend = (a - 0.5) * 0.30 + (grain(vec2(x * 0.07 - TIME * 0.8, v * 0.2)) - 0.5) * 0.10;
		float drift = smooth_grain(vec2(x * 0.011 - TIME * 0.40, (v + bend) * 0.34 + seed));   // 흐름을 따라 길게 늘어난 결
		float vein = exp(-abs(drift - 0.45) * 17.0) + 0.7 * exp(-abs(drift - 0.80) * 22.0);
		vein *= 0.25 + 0.75 * b;                                                       // 삼킨 빛이 결을 따라 풀린다
		float foam = smoothstep(0.10, 0.0, abs(head - go)) * smoothstep(0.35, 0.75, b) + smoothstep(0.38, 0.72, abs(v)) * smoothstep(0.55, 0.85, a) * 0.6;
		ALBEDO = vec3(0.012, 0.024, 0.027) + vec3(0.018, 0.030, 0.030) * b + tint.rgb * vein * 1.25 + vec3(0.30, 0.32, 0.30) * foam;
		ALPHA = clamp(wet * (1.0 - smoothstep(0.55, 1.0, age + (1.0 - a) * 0.25)) * min(power * 3.0, 0.92), 0.0, 0.92);
	} else {
	float hot = body * torn;
	vec3 dull = mix(vec3(dot(tint.rgb, vec3(0.3, 0.59, 0.11))), tint.rgb, mix(0.62, 0.95, step(tint.b, tint.r * 0.6)));   // 형광으로 뜨지 않게 빛깔을 눅인다
	bool shade = kind == 3 || kind == 5;
	if (shade) {
		hot = min(hot * 1.4, 1.0);
	}
	ALBEDO = dull * (shade ? 0.10 + 0.35 * n * n : mix(0.16, 0.95, hot * n)) + vec3(0.22) * pow(hot, 3.0) * n * n * (kind == 1 || shade ? 0.0 : 1.0);
	if (kind == 7) {
		ALBEDO = tint.rgb * mix(0.35, 1.0, n * (0.4 + 0.6 * UV.y));
		hot *= 0.62;
	}
	if (kind == 6) {   // 불길처럼 불투명하지 않게: 겉은 짙은 제 빛깔, 속만 밝다
		ALBEDO = mix(tint.rgb * tint.rgb * 0.45, tint.rgb * 1.05, hot * n);
		hot *= 0.72;
	}
	if (kind == 8) {   // 식은 겉은 검붉고 속으로 갈수록 달다
		vec3 rim = tint.rgb * vec3(0.30, 0.09, 0.05);
		ALBEDO = mix(rim, tint.rgb * 0.82, smoothstep(0.10, 0.62, n));
		ALBEDO = mix(ALBEDO, vec3(1.0, 0.66, 0.26), smoothstep(0.55, 1.10, n) * 0.85);
		hot *= 0.95;
	}
	if (kind == 6 || kind == 7) {   // 세운 판이 화면에 모로 서면 결이 한 줄로 눌려 땅에 그은 금이 된다: 그 장만 지운다(g1.3.906)
		hot *= smoothstep(0.10, 0.40, abs(dot(normalize(NORMAL), VIEW)));
	}
	ALPHA = clamp(hot * (kind == 8 ? 1.0 : kind == 9 ? 0.75 : power), 0.0, 0.92);   // 불길은 제 나이로 꺼진다(age)
	}
}
