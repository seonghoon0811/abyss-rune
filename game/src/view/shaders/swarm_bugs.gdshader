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
	return vec3(u * span, 0.35 + 1.5 * r.y + 0.22 * sin(t * 13.0 + r.w * 20.0), side + 0.35 * sin(u * 19.0 + r.w * 6.2832));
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
	drop = UV.y * step(0.72, r.w);
	vec3 v = VERTEX;
	v.y += wing * abs(v.z) * 1.1 * sin(TIME * 70.0 + r.x * 40.0);       // 날갯짓
	float on = step(r.z * 0.98 + 0.01, amount);
	if (mode == 1) {
		float at = run * 1.5 - r.x * 0.5;
		on *= smoothstep(0.0, 0.02, at) * (1.0 - smoothstep(0.98, 1.0, at));
	}
	VERTEX = p + (f * v.x + u * v.y + s * v.z) * on * mix(0.95, 1.75, r.x * r.w);
	NORMAL = u;
}

void fragment() {
	ALBEDO = mix(vec3(0.030, 0.021, 0.018), vec3(0.30, 0.26, 0.21), wing);
	EMISSION = vec3(1.0, 0.70, 0.28) * drop * drop * 1.5;
	ROUGHNESS = 0.45;
	SPECULAR = 0.5;
	ALPHA = mix(1.0, 0.45, wing);
}
