// 군체의 떼(g1.3.706): 벌레 하나하나를 정점 셰이더가 움직인다. INSTANCE_CUSTOM = 저마다의 고른 수 넷.
// mode 0 = 어미 둘레를 돈다(core가 가운데) · 1 = 줄지어 지나간다(run 0에서 1, 길이 span, 너비 wide)
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform int mode = 0;
uniform vec3 core = vec3(0.0);
uniform float spread = 1.0;      // 도는 자리의 크기
uniform float amount = 1.0;      // 보이는 몫
uniform float run = 0.0;
uniform float span = 34.0;
uniform float wide = 3.0;
varying float wing;
varying vec2 span_at;              // 날개 위의 자리
varying float tone;
varying float drop;                // 배 끝에 나르는 빛

vec3 where(vec4 r, float t) {
	if (mode == 0) {
		float k = floor(r.y * 3.0), own = fract(r.y * 3.0);                 // 세 갈래 띠가 저마다 기울어 돈다: 몸을 덮지 않고 감는다
		float turn = (TIME * (2.5 - 0.35 * k) + own * 0.5) * (k == 1.0 ? -1.0 : 1.0);
		float w = turn + r.z * r.z * 5.2 + k * 2.1;                          // 앞이 빽빽하고 뒤가 성긴 꼬리
		float thick = 0.10 + 0.55 * r.z;
		vec3 off = vec3(sin(r.x * 40.0 + t * 1.9), sin(r.w * 40.0 + t * 2.3), sin(own * 40.0 + t * 1.6)) * thick * r.x;
		float q = (1.45 + 0.50 * k) * spread;
		return core + vec3(cos(w) * q, (-1.25 + 0.75 * k + sin(w + k * 2.4) * (0.45 + 0.22 * k)) * spread, sin(w) * q) + off;
	}
	float u = run * 1.5 - r.x * 0.5;                                    // 앞선 놈과 처진 놈
	float side = (r.z - 0.5) * wide;
	return vec3(u * span, 0.35 + 1.5 * r.y * r.w + 0.22 * sin(t * 13.0 + r.w * 20.0), side + 0.35 * sin(u * 19.0 + r.w * 6.2832));
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float t = TIME + r.w * 7.0;
	vec3 p = where(r, t), q = where(r, t + 0.03);
	vec3 f = normalize(q - p + vec3(1e-4, 0.0, 0.0));
	if (mode == 1) {
		f = normalize(vec3(1.0, 0.10 * sin(t * 13.0), 0.25 * cos(t * 9.0 + r.w * 9.0)));
	}
	vec3 s = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(s, f);
	wing = UV.x;
	drop = UV.y * step(0.86, r.w);
	vec3 v = VERTEX;
	span_at = UV2;
	v.y += wing * abs(v.z) * 1.1 * sin(TIME * 70.0 + r.x * 40.0);       // 날갯짓
	v.yz += (1.0 - wing) * step(v.y, -0.06) * step(UV.y, 0.0) * vec2(0.0, 0.012) * sin(t * 9.0);   // 늘어진 다리
	float on = step(r.z * 0.98 + 0.01, amount);
	if (mode == 1) {
		float at = run * 1.5 - r.x * 0.5;
		on *= smoothstep(0.0, 0.02, at) * (1.0 - smoothstep(0.98, 1.0, at));
	}
	VERTEX = p + (f * v.x + u * v.y + s * v.z) * on * mix(0.72, 1.35, r.x * r.w) * (mode == 1 ? mix(1.25, 2.1, r.y) : 1.0);        // 지나가는 떼는 굵은 놈이 섞인다
	NORMAL = normalize(f * NORMAL.x + u * NORMAL.y + s * NORMAL.z);
	tone = r.y;
}

void fragment() {
	if (wing > 0.5) {
		// 날개: 끝이 둥근 얇은 막. 뿌리에서 뻗는 맥만 짙고, 떠는 동안은 반쯤 비친다
		vec2 w = span_at;
		float half_w = 0.46 * sqrt(clamp(w.x * (1.0 - w.x) * 4.0, 0.0, 1.0)) * mix(0.62, 1.0, w.x);
		float in_w = half_w - abs(w.y - 0.5);
		float vein = smoothstep(0.05, 0.0, abs(w.y - 0.30)) + 0.6 * smoothstep(0.04, 0.0, abs(w.y - 0.5 - 0.22 * w.x));
		ALBEDO = mix(vec3(0.20, 0.17, 0.13), vec3(0.05, 0.035, 0.025), clamp(vein, 0.0, 1.0));
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // 얇은 막이라 앞뒤가 같다
		ROUGHNESS = 0.35;
		SPECULAR = 0.3;
		ALPHA = step(0.0, in_w) * mix(0.30, 0.85, clamp(vein, 0.0, 1.0));
	} else {
		// 몸: 등은 검은 껍질, 배 쪽은 갈색. 몇 마리만 배 끝에 빛을 나른다
		float back = 0.5 + 0.5 * dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		ALBEDO = mix(vec3(0.090, 0.052, 0.030), vec3(0.028, 0.021, 0.019), back) * mix(0.8, 1.5, tone) * (mode == 1 ? 1.7 : 1.0);
		EMISSION = vec3(1.0, 0.70, 0.28) * drop * drop * 0.55;
		ROUGHNESS = 0.42;
		SPECULAR = 0.5;
		ALPHA = 1.0;
	}
	ALPHA_HASH_SCALE = 1.0;
}
