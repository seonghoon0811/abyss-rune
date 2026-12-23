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

uniform float burn = 0.0;   // 불에 타 죽은 몸: 숯덩이에 잉걸이 남아 부서지는 가장자리까지 달아오른다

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
	float d = (1.0 - h) * 0.75 + n * 0.45;
	float thr = crumble * 1.25;
	if (d < thr) {
		discard;
	}
	float edge = smoothstep(0.09, 0.0, d - thr) * step(0.001, crumble);
	float cracks = smoothstep(0.47, 0.5, noise3(wp * 11.0)) * smoothstep(0.53, 0.5, noise3(wp * 11.0));
	ALBEDO = ash.rgb * (0.75 + 0.5 * n);
	ROUGHNESS = 1.0;
	EMISSION = ember.rgb * (edge * 3.0 + cracks * vein * 1.4);
	if (burn > 0.0) {
		float lump = noise3(wp * 9.0 + 4.0) * 0.6 + noise3(wp * 23.0) * 0.4;
		float coal = smoothstep(0.56, 0.7, lump + 0.06 * sin(TIME * 5.0 + wp.x * 9.0));
		float lip = smoothstep(0.22, 0.0, d - thr);
		ALBEDO *= mix(1.0, 0.25, burn);
		EMISSION += (ember.rgb * ember.rgb * coal * 1.1 + ember.rgb * (coal * coal * 0.9 + lip * lip * 1.6 * step(0.001, crumble))) * burn;
	}
}
