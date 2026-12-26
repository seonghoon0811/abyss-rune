shader_type spatial;
// 통에 담긴 얕은 물(12-24, 「물이 납작한 판 같다」): 물동이·마을 물통.
// 위에서 내려다보므로 비치는 하늘보다 물 밑 널바닥이 먼저 보인다: 물결에 일렁이는 바닥 + 물결 등의 잿빛 하늘 + 벽 쪽 그늘 + 물방울 고리.

uniform float energy = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 lpos;
varying vec2 wpos;
varying vec2 origin;

void vertex() {
	lpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	origin = MODEL_MATRIX[3].xz;
}

// 잔물결의 기울기: 방향·길이가 다른 사인 물결 다섯(잡음 그림의 기울기는 8비트라 계단이 져 이끼 낀 돌처럼 보였다).
vec2 ripple(vec2 p, float t) {
	vec2 g = vec2(0.0);
	vec2 w = p + 0.05 * vec2(sin(p.y * 5.3 + t * 0.4), sin(p.x * 4.1 - t * 0.3));
	float a = 0.6;
	float k = 9.0;
	for (int i = 0; i < 5; i++) {
		vec2 d = vec2(cos(a), sin(a));
		g += d * cos(dot(w, d) * k + t * (0.9 + 0.35 * float(i))) * 0.30;
		a += 2.17;
		k *= 1.42;
	}
	return g;
}

void fragment() {
	float t = TIME;
	vec2 g = ripple(wpos, t);
	// 물방울 고리 둘(엇갈린 박자)
	float seed = fract(sin(dot(floor(origin * 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	for (int i = 0; i < 2; i++) {
		float ph = fract(t / 2.7 + seed + float(i) * 0.5);
		vec2 d = wpos - origin - vec2(float(i) * 0.36 - 0.18, 0.05 - float(i) * 0.1);
		float dist = length(d);
		float band = dist - ph * 0.55;
		g += (dist > 0.001 ? d / dist : vec2(0.0)) * sin(band * 70.0) * exp(-abs(band) * 22.0) * (1.0 - ph) * 0.9;
	}
	// 물 밑 널바닥(물결만큼 어긋나 보임)
	vec2 q = lpos.xz + g * 0.018;
	float plank = q.y / 0.15;
	float seam = smoothstep(0.0, 0.09, abs(fract(plank) - 0.5) * 2.0 - 0.02);
	float grain = texture(noise_tex, vec2(q.x * 0.7, q.y * 5.0) + floor(plank) * 0.37).r;
	vec3 floor_ = vec3(0.30, 0.245, 0.17) * (0.55 + 0.8 * grain) * mix(0.35, 1.0, seam);
	vec3 water = mix(floor_ * vec3(0.84, 0.86, 0.9), vec3(0.06, 0.085, 0.10), 0.45);
	// 물결 등에 비친 하늘, 마루의 가는 빛
	float slope = clamp(dot(g, normalize(vec2(0.7, -0.7))) * 0.42, -1.0, 1.0);
	float glint = smoothstep(0.32, 0.8, slope);
	ALBEDO = water * (1.0 + slope * 0.5) + vec3(0.17, 0.20, 0.225) * smoothstep(-0.25, 0.8, slope) * 0.6;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz * 0.16);
	EMISSION = vec3(0.085, 0.1, 0.12) * glint * 1.7 * energy;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.65;
}
