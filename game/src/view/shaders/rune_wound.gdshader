// 룬이 살과 돌을 뚫고 박힌 자리(g1.3.560): 룬 둘레의 겉면이 그을려 검게 죽고, 갈라진 금으로 룬의 빛이 샌다.
// 몸 위에 덧그리며 룬의 자리(wound = 세계 → 룬 좌표)로 셈하므로 몸이 움직여도 금이 미끄러지지 않는다. 1 = 룬의 반지름.
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform mat4 wound;
uniform float reach = 2.2;     // 금이 뻗는 끝(룬 반지름의 배)
uniform float power = 1.0;     // 룬이 꺼지면 0
varying vec3 wp;

float rnd(float n) {
	return fract(sin(n * 91.7) * 43758.5453);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = (wound * vec4(wp, 1.0)).xyz;
	float r = length(p.xy);
	if (r > reach || abs(p.z) > 1.5) {
		discard;
	}
	float away = atan(p.y, p.x);
	float ragged = r + 0.13 * sin(away * 5.0 + 1.3) + 0.09 * sin(away * 11.0);   // 그을음 끝이 둥글지 않게
	float burnt = 1.0 - smoothstep(0.95, 1.5, ragged);
	// 룬에서 별 모양으로 뻗는 금 아홉: 저마다 길이가 다르고 마디마다 꺾이며, 끝으로 갈수록 가늘고 식는다
	float turn = away * 9.0 / TAU + 4.5;
	float id = floor(turn);
	float seg = r * 4.5 + rnd(id + 9.0);
	float jag = mix(rnd(id * 7.0 + floor(seg)), rnd(id * 7.0 + floor(seg) + 1.0), fract(seg)) - 0.5;
	float len = 0.35 + 0.8 * rnd(id + 3.0);
	float along = clamp((r - 0.8) / len, 0.0, 1.0);
	float off = abs(fract(turn) - 0.5 + 0.5 * jag) * TAU / 9.0 * r;
	float w = 0.05 * (1.0 - along);
	float crack = (1.0 - smoothstep(w * 0.4, w + fwidth(r) * 0.7, off)) * step(along, 0.999) * smoothstep(0.62, 0.8, r);   // 룬 밑은 그을음만
	float heat = crack * (1.0 - along * 0.85) * power;
	vec3 glow = mix(vec3(0.34, 0.03, 0.004), vec3(0.86, 0.30, 0.05), smoothstep(0.35, 0.95, heat));
	ALBEDO = mix(vec3(0.014, 0.011, 0.010), glow, heat);
	ALPHA = clamp(max(burnt * 0.62, crack * 0.9), 0.0, 1.0);
}
