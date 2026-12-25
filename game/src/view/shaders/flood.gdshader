shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// 고인 얕은 물(12-23): 강이 넘쳐 마을과 들을 덮은 물. 꼭짓점 색 r = 깊이(0 물가 ~ 1 물 가운데).
// 물가는 젖은 진흙이 비치고, 안쪽은 거의 검다. 위에서 내려다보는 화면이라 물낯에 뜬 재와 물때로 물을 읽게 한다.
// 주인공이 서 있으면 발에서 물결 고리가 퍼진다.

uniform float energy = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky = vec3(0.2, 0.235, 0.29);
uniform float roof = 0.0;            // 1 = 지붕 밑(던전·굴). 비칠 하늘이 없으니 바닥이 비치는 맑고 짙은 물로
global uniform vec3 player_pos;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hgt(vec2 p, float t) {
	return texture(noise_tex, p * 0.11 + vec2(0.006, 0.004) * t).r * 0.55 + texture(noise_tex, p * 0.43 + vec2(-0.013, 0.017) * t).r * 0.45;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	float h = hgt(p, t);
	float e = 0.09;
	vec2 g = vec2(hgt(p + vec2(e, 0.0), t) - h, hgt(p + vec2(0.0, e), t) - h) / e * 0.16;
	vec2 d = p - player_pos.xz;
	float r = length(d);
	float ring = 0.0;
	for (int i = 0; i < 2; i++) {
		float ph = fract(t * 0.55 + float(i) * 0.5);
		float b = r - 0.25 - ph * 2.1;
		ring += sin(b * 20.0) * exp(-abs(b) * 7.0) * (1.0 - ph);
	}
	g += (r > 0.01 ? d / r : vec2(0.0)) * ring * 0.3;
	if (roof > 0.5) {   // 잔물결: 서로 엇갈리는 물마루 넷. 발밑 등과 벽 등이 여기에 길게 부서진다
		vec2 k = p + (vec2(h, texture(noise_tex, p.yx * 0.09).r) - 0.5) * 1.8;
		g += vec2(2.9, 1.2) * cos(dot(k, vec2(2.9, 1.2)) + t * 1.1) * 0.022 + vec2(-1.7, 3.3) * cos(dot(k, vec2(-1.7, 3.3)) - t * 0.9) * 0.02
			+ vec2(5.4, -3.6) * cos(dot(k, vec2(5.4, -3.6)) + t * 1.6) * 0.009 + vec2(0.9, 7.1) * cos(dot(k, vec2(0.9, 7.1)) - t * 1.4) * 0.008;
	}
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz);
	float edge = texture(noise_tex, p * 0.071).r * 0.6 + texture(noise_tex, p * 0.31).r * 0.4;
	float deep = COLOR.r + (edge - 0.5) * 0.45;
	float wet = smoothstep(0.02, 0.12, deep);                          // 젖은 진흙 띠
	float water = smoothstep(0.12, 0.3, deep);                         // 물
	float full = smoothstep(0.3, 0.85, deep);
	// 물때: 바람에 밀려 줄지어 뜬 재와 썩은 잎. 천천히 흐른다
	vec2 w = p + vec2(t * 0.03, t * 0.012);
	float film = texture(noise_tex, vec2(w.x * 0.045 + w.y * 0.02, w.y * 0.13 - w.x * 0.03)).r;
	// 한 장을 1m마다 되풀이하면 비늘무늬가 된다(12-24) → 서로 안 맞는 각과 크기로 셋을 섞고 큰 물결로 비튼다
	vec2 q = w + (vec2(texture(noise_tex, w * 0.083).r, texture(noise_tex, w.yx * 0.071 + 0.37).r) - 0.5) * 2.6;
	float fleck = texture(noise_tex, mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * q * 0.79).r * 0.4
		+ texture(noise_tex, mat2(vec2(0.28, -0.96), vec2(0.96, 0.28)) * q * 1.31).r * 0.34 + texture(noise_tex, mat2(vec2(-0.71, 0.7), vec2(-0.7, -0.71)) * q * 0.37).r * 0.26;
	fleck = clamp((fleck - 0.5) * 1.75 + 0.5, 0.0, 1.0);                // 섞으면 흐려지는 만큼 되살린다
	float scum = smoothstep(0.52, 0.66, film) * smoothstep(0.42, 0.62, fleck) * water;
	scum *= mix(1.0, smoothstep(0.6, 0.8, film) * 0.7, roof);           // 바람이 없는 곳엔 뜬 것이 적다
	float lip = smoothstep(0.1, 0.17, deep) * (1.0 - smoothstep(0.19, 0.3, deep));     // 물가에 밀려 쌓인 거품 줄
	vec3 col = mix(vec3(0.03, 0.026, 0.021), vec3(0.008, 0.012, 0.014), water);
	col = mix(col, vec3(0.16, 0.165, 0.13) * (0.6 + 0.7 * fleck), scum * 0.75);
	col = mix(col, vec3(0.2, 0.2, 0.19), lip * smoothstep(0.5, 0.66, fleck) * 0.6);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.42, mix(0.09, 0.2, roof), water), 0.85, scum);
	SPECULAR = 0.6;
	float fr = pow(abs(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.0);
	float crest = smoothstep(0.54, 0.68, h);
	vec3 open = sky * (0.055 + 0.11 * crest + 0.3 * fr);
	// 지붕 밑: 얕은 데는 바닥이 비치고 깊은 데는 검푸르다. 물이라는 것은 둘레 등불이 물마루에 부서지는 것으로 읽힌다
	vec3 under = vec3(0.004, 0.012, 0.018) * (0.6 + 0.7 * full);
	EMISSION = mix(open, under, roof) * water * (1.0 - scum * 0.8) * energy;
	ALPHA = wet * mix(0.5, mix(mix(0.8, 0.95, full), mix(0.5, 0.86, full), roof), water);
}
