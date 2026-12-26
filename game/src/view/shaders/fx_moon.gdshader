// 불러낸 달(만월 강림): 얽은 자리와 어두운 바다가 있는 돌덩이. phase 0 = 실눈썹달, 1 = 보름달. crack = 떨어지기 앞서 갈라지는 몫.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float phase : hint_range(0.0, 1.0) = 1.0;
uniform float crack = 0.0;
uniform float gain = 1.0;
uniform vec3 tint = vec3(0.74, 0.84, 1.0);

varying vec3 v_o;

void vertex() {
	v_o = normalize(VERTEX);
}

// 얽은 자리: 칸마다 하나씩, 둥근 둑과 그 안의 그늘
float pits(vec3 p, float k) {
	vec3 c = floor(p * k);
	float h = 0.0;
	for (int i = 0; i < 27; i++) {
		vec3 o = vec3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0;
		vec3 q = c + o;
		vec3 r = fract(sin(vec3(dot(q, vec3(127.1, 311.7, 74.7)), dot(q, vec3(269.5, 183.3, 246.1)), dot(q, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
		float rad = 0.18 + 0.34 * r.x * r.y;
		float d = length(p * k - q - r) / rad;
		h += exp(-pow(abs((d - 1.0) / 0.2), 2.0)) * 0.5 - smoothstep(1.0, 0.55, d) * 0.45;
	}
	return h;
}

float rise(vec3 p) {
	return pits(p, 2.3) + pits(p + 3.1, 5.2) * 0.5 + (textureLod(noise3, p * 0.8, 0.0).g - 0.5) * 0.7;
}

void fragment() {
	vec3 v = normalize(VIEW);
	vec3 nn = normalize(NORMAL);
	float h = rise(v_o);
	vec3 bump = vec3(dFdx(h), dFdy(h), 0.0);
	float px = length(dFdx(v_o)) + 0.0001;
	nn = normalize(nn - clamp(bump / px * 0.05, vec3(-0.7), vec3(0.7)));
	// 차오름: 빛이 옆 뒤에서 앞으로 돌아온다
	float a = mix(2.55, 0.85, phase);
	vec3 l = normalize(vec3(-sin(a), 0.42 * sin(a) + 0.12, cos(a)));
	float lit = smoothstep(-0.04, 0.75, dot(nn, l));
	float sea = smoothstep(0.44, 0.62, textureLod(noise3, v_o * 0.36 + 0.2, 0.0).r);
	vec3 c = mix(vec3(0.95, 0.96, 1.0), vec3(0.34, 0.4, 0.54), sea * 0.95) * tint * (0.72 + 0.4 * h);
	vec3 col = c * lit * 0.8 + tint * tint * 0.03;
	float rim = pow(abs(1.0 - clamp(dot(normalize(NORMAL), v), 0.0, 1.0)), 3.0);
	col += tint * rim * (0.05 + 0.2 * lit);
	float w = textureLod(noise3, v_o * 0.5 + 0.7, 0.0).g * 0.65 + textureLod(noise3, v_o * 1.7, 0.0).r * 0.35;
	col *= 0.55 + 0.75 * textureLod(noise3, v_o * 2.6, 0.0).r;
	float line = 1.0 - smoothstep(0.0, 0.012 + 0.03 * crack, abs(w - 0.5));
	col = mix(col, vec3(1.0, 0.97, 0.9) * 3.4, line * smoothstep(0.0, 0.5, crack));
	ALBEDO = col * gain;
}
