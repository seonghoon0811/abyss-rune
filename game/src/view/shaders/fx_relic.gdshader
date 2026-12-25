// 기술이 터지는 순간 솟는 입체 룬: 검은 고대 돌 껍질 + 깊이 판 홈 + 속에서 타는 핵(세 겹). 빛은 홈 바닥에만 있고 바깥 테두리 빛은 없다.
// 꼭짓점 칸은 tools/fx/rune_mesh_pack.py 머리말. 핵 → 굵은 홈 → 가는 새김 차례로 켜지고, 조각이 갈라져 날아가며 식어 부서진다.
shader_type spatial;
render_mode cull_disabled;

#include "res://src/view/shaders/hero_gap.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform float lit : hint_range(0.0, 1.3) = 1.0;    // 켜진 데까지
uniform float open = 0.0;                          // 조각이 밀려난 거리(룬 반지름의 몇 배)
uniform float melt : hint_range(0.0, 1.0) = 0.0;   // 1 = 다 부서져 사라짐
uniform float heat = 1.0;
uniform float seed = 0.0;
uniform float pale = 1.0;                          // 돌결이 드러나는 밝기(큰 돌덩이는 높여야 검게 뭉개지지 않는다)

varying vec3 v_m;
varying vec3 v_n;

void vertex() {
	vec3 o = vec3(UV, UV2.x);
	float far = length(o);
	vec3 p = VERTEX;
	v_m = p;
	v_n = NORMAL;
	if (far > 0.01) {   // 조각마다 제 가운데를 축으로 구르며 밀려난다
		vec3 ax = normalize(cross(o, vec3(0.31, 0.77, 0.52)) + 0.001);
		float a = open * (0.7 + 0.8 * fract(far * 17.3 + seed));
		vec3 q = p - o;
		p = o + q * cos(a) + cross(ax, q) * sin(a) + ax * dot(ax, q) * (1.0 - cos(a));
		p += normalize(o) * open * (0.6 + 0.8 * fract(far * 31.7 + seed)) + vec3(0.0, -0.35 * open * open, 0.0);
		NORMAL = NORMAL * cos(a) + cross(ax, NORMAL) * sin(a) + ax * dot(ax, NORMAL) * (1.0 - cos(a));
	} else {
		p *= 1.0 + open * 0.25;
	}
	VERTEX = p;
}

void fragment() {
	// 주인공 앞(카메라 쪽)을 막아선 판은 몸 둘레만 성기게 뚫어 주인공이 보이게
	if (VERTEX.z > (VIEW_MATRIX * vec4(player_pos, 1.0)).z + 0.2) {
		float veil = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (hero_gap(VERTEX, VIEW_MATRIX, 0.12) < veil) {
			discard;
		}
	}
	float n = textureLod(noise3, v_m * 0.42 + seed, 0.0).r;
	float f = textureLod(noise3, v_m * 1.7 + seed, 0.0).g;
	float gone = melt * 1.25 - 0.12 - (n * 0.7 + f * 0.3) * 0.95;
	gone += COLOR.b * smoothstep(0.02, 0.4, open) * 1.3;   // 껍질이 벌어지면 핵은 곧바로 타서 흩어진다(노란 공이 떠다니지 않게)
	// 사슬 룬의 고리처럼 통째로 떨어져 나온 조각은 타이어로 보인다 → 벌어지자마자 굵은 토막으로 끊어진다
	float hunk = smoothstep(0.36, 0.64, textureLod(noise3, v_m * 0.95 + seed * 1.7, 0.0).b);
	gone = max(gone, smoothstep(0.0, 0.5, open) * 1.05 - hunk - 0.12);
	if ((melt > 0.0 || open > 0.02) && gone > 0.0) {
		discard;
	}
	vec3 w = pow(abs(v_n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 st = texture(rock, v_m.zy * 0.7).rgb * w.x + texture(rock, v_m.xz * 0.7).rgb * w.y + texture(rock, v_m.xy * 0.7).rgb * w.z;
	float g = dot(st, vec3(0.333));
	ALBEDO = mix(vec3(0.010, 0.011, 0.013) + 0.2 * pale * vec3(g * g) * (0.35 + 1.2 * f) * vec3(0.86, 0.94, 1.06), vec3(0.055, 0.045, 0.036) * (0.5 + f), COLOR.a);
	METALLIC = COLOR.a * 0.45;
	ROUGHNESS = mix(0.82 - 0.2 * g, 0.58, COLOR.a);
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + (vec3(n, f, g) - 0.5) * 0.7);
	// 바위 결만큼 겉을 울퉁불퉁하게(매끈하면 등불빛을 받아 황토색 찰흙으로 보인다)
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * 0.09 * (dFdx(g) * r1 + dFdy(g) * r2));
	float on = smoothstep(COLOR.g - 0.22, COLOR.g, lit);
	float h = COLOR.r * on;
	// 핵은 굳은 껍질 사이로 비친다: 한 덩이의 흰 공이 되지 않게
	float seam = smoothstep(0.2, 0.0, abs(textureLod(noise3, v_m * 2.2 + seed, 0.0).g - 0.5));
	h *= mix(1.0, 0.1 + 0.72 * seam, COLOR.b);   // 굳은 겉은 어둡고 갈라진 금만 탄다
	h *= mix(1.0, 0.85 * smoothstep(0.5, 0.66, f), smoothstep(0.02, 0.2, open));   // 벌어진 조각은 안쪽 벽이 통째로 주황 고리·원판이 되지 않게 딱지 사이로만 탄다
	vec3 c = mix(vec3(0.5, 0.04, 0.004), vec3(1.9, 0.52, 0.06), smoothstep(0.12, 0.6, h));
	c = mix(c, vec3(3.6, 1.9, 0.62), smoothstep(0.62, 1.05, h));
	float edge = smoothstep(-0.05, 0.0, gone) * step(0.001, melt);
	EMISSION = c * smoothstep(0.03, 0.25, h) * heat + vec3(2.2, 0.55, 0.07) * edge * (0.4 + f);
}

// 바로 곁에서 터진 불빛에 돌이 허옇게 떠 황토색 찰흙으로 보이지 않게 센 빛은 눌러 받는다
void light() {
	vec3 e = LIGHT_COLOR * ATTENUATION / PI;
	e /= 1.0 + 0.5 * max(e.r, max(e.g, e.b));
	DIFFUSE_LIGHT += e * max(dot(NORMAL, LIGHT), 0.0);
	SPECULAR_LIGHT += e * pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), mix(28.0, 10.0, ROUGHNESS)) * 0.02;
}
