// 재로 굳고 부서지는 죽음(컨셉: 피 대신 룬을 잃고 돌·가루처럼 굳어 부서진다).
// 죽음 동작 도중 몸이 잿빛 돌로 굳고(stone 0→1), 위에서부터 불씨 테두리를 남기며 부서져 사라진다(crumble 0→1).
// 뼈대 메시에 material_override로 씌운다. 위치는 세계 좌표 높이(base_y~top_y) 기준.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform float crumble = 0.0;
uniform float base_y = 0.0;
uniform float top_y = 1.9;
uniform vec4 ash : source_color = vec4(0.2, 0.19, 0.18, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float vein = 1.0;   // 굳는 순간 남은 룬 핏줄 빛(사그라짐)
// 몸의 재질마다 다르게 죽는다(FoeFx.MATS): 결정 = 매끈하고 모난 면으로 굳어 조각째 깨짐, 돌 = 덩어리째 무너짐,
// 기계 = 회로 줄의 빛이 위에서부터 꺼짐, 그늘 = 발밑부터 옅어져 바닥으로 꺼짐.
uniform float gloss = 0.0;    // 0 재·돌 ~ 1 유리
uniform float cell = 0.0;     // 조각 크기(1m에 몇 칸). 0 = 가루로 부서짐
uniform float circuit = 0.0;  // 1 = 갈라진 결 대신 곧은 회로 줄
uniform float melt = 0.0;     // 1 = 발밑부터 옅어짐

varying vec3 wp;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = clamp((wp.y - base_y) / max(top_y - base_y, 0.01), 0.0, 1.0);
	float n = noise3(wp * 7.0) * 0.65 + noise3(wp * 19.0) * 0.35;
	// 위(머리)부터 부서진다: 값이 문턱보다 작으면 버림
	vec3 ci = floor(wp * max(cell, 0.001));
	float cn = hash3(ci + vec3(0.37, 0.11, 0.73));
	float pn = cell > 0.0 ? mix(cn, n, 0.2) : n;
	float d = (melt > 0.5 ? h : 1.0 - h) * 0.75 + pn * 0.45;
	float thr = crumble * 1.25;
	if (d < thr) {
		discard;
	}
	float vein_k = vein;
	float edge = smoothstep(0.09, 0.0, d - thr) * step(0.001, crumble);
	float cracks = smoothstep(0.47, 0.5, noise3(wp * 11.0)) * smoothstep(0.53, 0.5, noise3(wp * 11.0));
	if (circuit > 0.5) {
		// 회로 줄: 1m에 여섯 칸 격자에서 줄 몇 개만 골라 켠다. vein이 줄면 위에서부터 꺼진다
		vec3 q = wp * 6.0;
		vec3 f = abs(fract(q) - 0.5);
		float line = max(step(0.46, f.y) * step(0.55, hash3(floor(vec3(q.x, q.y + 0.5, 3.0)))),
			step(0.46, f.x) * step(0.6, hash3(floor(vec3(q.x + 0.5, q.y, 5.0)))));
		cracks = line * step(h, vein * 1.15) * 1.6;
		vec3 lit = vec3(step(0.001, vein));
		cracks *= lit.x;
		vein_k = 1.0;
	}
	ALBEDO = ash.rgb * (0.75 + 0.5 * (cell > 0.0 ? cn : n));
	ROUGHNESS = mix(1.0, 0.14, gloss);
	SPECULAR = mix(0.3, 0.8, gloss);
	if (gloss > 0.0) {
		vec3 tilt = vec3(cn, hash3(ci + vec3(4.1)), hash3(ci + vec3(8.3))) - vec3(0.5);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt, 0.0)).xyz * 1.1 * gloss);
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = ember.rgb * (edge * 3.0 + cracks * vein_k * 1.4 + gloss * fres * 0.8);
}
