// 대심연 가까운 돌(길·담·큰 벽, 기획서 20 · 시대 양식 기준서 「이음매 없는 검은 석재」): 삼면 투영 통돌 + 아주 가는 이음 금 +
// 위를 본 면과 벽 밑에 쌓인 금빛 모래(물결 결) + 어둠 속으로 사라지는 아래쪽. 창이 꺼진 거리(night)는 빛이 물러난다.
shader_type spatial;
render_mode cull_back;
#include "res://src/view/shaders/occlude.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform vec3 stone_tint : source_color = vec3(0.36, 0.34, 0.33);
uniform vec3 sand_col : source_color = vec3(0.50, 0.43, 0.34);
uniform vec3 haze_col : source_color = vec3(0.045, 0.050, 0.068);
uniform float sand_amount = 0.5;     // 0 = 없음 · 1 = 바닥이 다 덮임
uniform float slab = 3.2;            // 이음 금 간격(m)
uniform float flow = 0.0;            // 모래가 -z 쪽으로 흐르는 빠르기(모래 물길)
uniform float occ_on = 1.0;
uniform vec4 night_box[2];           // 밤이 온 거리(x0, z0, x1, z1)
uniform float night_k[2];

varying vec3 wpos;
varying vec3 wnrm;

float line(float v, float period, float w) {
	float d = abs(fract(v / period - 0.5) - 0.5) * period;
	float aa = fwidth(v) * 0.75;
	return 1.0 - smoothstep(w, w + aa + 0.004, d);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (occ_on > 0.5) {
		occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
	}
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= (w.x + w.y + w.z);
	vec3 p = wpos * 0.23;
	vec3 c = texture(albedo_tex, p.zy).rgb * w.x + texture(albedo_tex, p.xz).rgb * w.y + texture(albedo_tex, p.xy).rgb * w.z;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 stone = stone_tint * mix(0.55, 1.5, smoothstep(0.12, 0.55, lum));
	// 큰 얼룩(물때·그을음): 넓은 벽이 한 색 판으로 보이지 않게
	float big = texture(noise_rg, vec2(wpos.x + wpos.z, wpos.y * 0.6) * 0.035).r;
	stone *= mix(0.72, 1.18, big);
	// 이음 금: 아주 가늘고 곧다(고대 = 정밀한 기하). 세로 면은 층마다 반 칸 어긋난다
	float seam;
	if (w.y > 0.5) {
		seam = max(line(wpos.x, slab, 0.018), line(wpos.z, slab, 0.018));
	} else {
		float along = w.x > w.z ? wpos.z : wpos.x;
		float row = floor(wpos.y / slab);
		seam = max(line(wpos.y, slab, 0.018), line(along + row * slab * 0.5, slab * 1.5, 0.018));
	}
	stone *= 1.0 - 0.62 * seam;
	vec3 tx = texture(normal_tex, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(normal_tex, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(normal_tex, p.xy).xyz * 2.0 - 1.0;
	tx.xy *= 0.55; ty.xy *= 0.55; tz.xy *= 0.55;
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 wn = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);

	// 모래: 넓은 잡음으로 쌓인 자리 + 꼭짓점 색 R(벽 밑·구석) + 바람결 물결
	vec2 sp = wpos.xz + vec2(0.0, TIME * flow);
	float drift = texture(noise_rg, sp * 0.045).r * 0.65 + texture(noise_rg, sp * 0.19 + 0.37).g * 0.35;
	float cover = smoothstep(1.0 - sand_amount - 0.10, 1.0 - sand_amount + 0.16, drift + COLOR.r * 0.55);
	cover *= smoothstep(0.55, 0.85, n.y);
	float rip = sin((sp.x * 0.8 + sp.y * 1.7 + texture(noise_rg, sp * 0.06).g * 5.0) * 7.0) * smoothstep(0.3, 0.7, texture(noise_rg, sp * 0.031 + 0.6).r);
	float grain = texture(noise_rg, sp * 4.3).r;
	vec3 sand = sand_col * mix(0.86, 1.06, grain) * mix(0.86, 1.1, texture(noise_rg, sp * 0.11).r) * (1.0 + 0.035 * rip);
	vec3 sn = normalize(vec3(-0.04 * rip, 1.0, -0.07 * rip));
	vec3 col = mix(stone, sand, cover);
	wn = normalize(mix(wn, sn, cover));

	// 밤: 창이 꺼진 거리는 빛이 물러나 푸른 어둠이 된다
	float night = 0.0;
	for (int i = 0; i < 2; i++) {
		vec4 b = night_box[i];
		vec2 q = max(b.xy - wpos.xz, wpos.xz - b.zw);
		night = max(night, night_k[i] * (1.0 - smoothstep(-0.5, 5.0, max(q.x, q.y))));
	}
	col = mix(col, vec3(dot(col, vec3(0.33))) * vec3(0.42, 0.50, 0.72), night * 0.72);

	// 길 아래로 떨어지는 면은 먼지 속으로 사라진다
	float deep = smoothstep(-2.0, -13.0, wpos.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = col * (1.0 - deep) * COLOR.g;
	EMISSION = haze_col * deep;
	ROUGHNESS = mix(0.62, 0.95, cover);
	SPECULAR = mix(0.45, 0.15, cover);
}
