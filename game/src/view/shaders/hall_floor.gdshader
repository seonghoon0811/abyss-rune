// 건물 바닥(g1.3.200, 꺼진 등불 수도원): 방 쓰임새마다 다른 바닥을 셰이더 하나로. HallView가 방마다 재질을 하나씩 만든다.
//  mode 0 큰 판석(줄 어긋나게) · 1 고리 판석(가운데 center를 도는 돌 마디 + 합금 테 — 시안 p05 「바닥 원」)
//       2 널마루 · 3 고대 바닥(이음매 없는 검은 석재 + 합금 상감 + 금빛 홈, 시안 d03b·n04r) · 4 재벽돌
//  ash = 흰 재가 덮은 정도(벽 밑과 얼룩). 세계관 「꺼지지 않게 사람을 태운 재」 — 색은 재의 회색, 빛은 홈에서만.
//  홈(12-24): 끝에서 끝까지 같은 밝기의 주황 선이라 네온사인으로 보였다 → 돌에 판 자국(rune_carve). 벽은 어둡고, 바닥엔 먼지와 남은 룬 알갱이만 빛난다.
//  lit = 큰 등불이 켜진 정도(0 → 1): 죽어 있던 금 홈에 빛이 돌아온다.
// 꼭짓점 색 r = 벽까지 거리 / 4m. disc > 0이면 center 둘레 원만(건물이 아닌 뜰에 까는 덧판), 가장자리는 잡음으로 닳는다.
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 alloy : source_color = vec3(0.52, 0.51, 0.47);
uniform vec3 ash_col : source_color = vec3(0.5, 0.49, 0.48);
uniform vec3 glow_dead : source_color = vec3(0.62, 0.3, 0.1);
uniform vec3 glow_live : source_color = vec3(1.0, 0.74, 0.36);
uniform int mode = 0;
uniform vec2 center = vec2(0.0);
uniform float tex_s = 3.0;
uniform float sat = 0.25;
uniform float ash = 0.3;
uniform float lit = 0.0;
uniform float disc = 0.0;
// 옥탑 무너짐(g1.3.231, ArenaView): fall_c 둘레 fall_r 밖이 내려앉아 사라진다. fall_dir 쪽 fall_cos 안(계단)은 남는다.
uniform float fall_r = 0.0;
uniform vec2 fall_c = vec2(0.0);
uniform vec2 fall_dir = vec2(0.0, 1.0);
uniform float fall_cos = 0.95;

varying vec2 wxz;
varying float wall;

#include "res://src/view/shaders/rune_carve.gdshaderinc"

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	wall = COLOR.r * 4.0;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

// 홈까지의 거리를 홈 너비로 잰 값(1 = 홈 가장자리). on = 0이면 없는 홈
float cut_at(float d, float w, float on) {
	return abs(d) / w + (1.0 - on) * 99.0;
}

float line_at(float d, float w) {
	float aa = fwidth(d) + 0.002;
	return 1.0 - smoothstep(w - aa * 0.5, w + aa, abs(d));
}

// 칸 하나: 가장자리까지 거리(m)와 안쪽 방향, 칸 번호
void cell(vec2 p, vec2 sz, float shift, out float edge, out vec2 dir, out vec2 id) {
	float row = floor(p.y / sz.y);
	float x = p.x + shift * sz.x * hash21(vec2(row, 3.0));
	id = vec2(floor(x / sz.x), row);
	vec2 f = vec2(x, p.y) - (id + 0.5) * sz;
	vec2 e = sz * 0.5 - abs(f);
	edge = min(e.x, e.y);
	dir = e.x < e.y ? vec2(sign(f.x), 0.0) : vec2(0.0, sign(f.y));
}

void fragment() {
	const float S = 0.70710678;
	vec2 uv = vec2((wxz.x - wxz.y) * S, -(wxz.x + wxz.y) * S);   // 화면 가로·세로 축
	vec2 q = uv - vec2((center.x - center.y) * S, -(center.x + center.y) * S);
	float r = length(q);
	float big = texture(noise_rg, wxz / 90.0).g;
	float mid = texture(noise_rg, wxz / 22.0 + vec2(0.3, 0.7)).r;
	float fine = texture(noise_rg, wxz / 5.0).g;
	if (disc > 0.0 && r > disc - 0.35 + (mid - 0.5) * 0.9 + (fine - 0.5) * 0.5) {
		discard;
	}
	if (fall_r > 0.0) {
		vec2 fv = wxz - fall_c;
		float fl = length(fv);
		if (fl > fall_r + (mid - 0.5) * 1.1 + (fine - 0.5) * 0.7 && dot(fv / max(fl, 0.01), fall_dir) < fall_cos + (fine - 0.5) * 0.03) {
			discard;
		}
	}
	float edge = 1.0;
	vec2 dir = vec2(0.0);
	vec2 id = vec2(0.0);
	float joint_w = 0.022;
	float bevel = 0.07;
	float vary = 0.24;
	float metal = 0.0;    // 합금 상감
	float gd = 99.0;      // 금빛 홈까지(홈 너비 배)
	float hole = 0.0;     // 상감이 빠져 빈 홈
	vec2 t_uv = wxz / tex_s;
	if (mode == 0) {
		cell(uv, vec2(1.9, 1.15), 0.7, edge, dir, id);
	} else if (mode == 1) {
		float w = 1.45;
		float k = floor(r / w);
		float n = max(6.0, floor(6.2831853 * (k + 0.5) * w / 1.9 + 0.5));
		float a = atan(q.y, q.x) / 6.2831853 + 0.5 + hash21(vec2(k, 9.0));
		float c = a * n;
		id = vec2(floor(c), k);
		float ea = (0.5 - abs(fract(c) - 0.5)) * 6.2831853 * r / n;
		float er = w * 0.5 - abs(r - (k + 0.5) * w);
		edge = min(ea, er);
		vec2 rad = q / max(r, 0.01);
		dir = er < ea ? rad * sign(r - (k + 0.5) * w) : vec2(-rad.y, rad.x) * sign(fract(c) - 0.5);
		float k3 = floor(r / (w * 3.0) + 0.5);
		if (k3 > 0.0) {
			float keep = step(0.2, texture(noise_rg, vec2(a * 3.0, k3 * 0.37)).r);
			metal = line_at(r - k3 * w * 3.0, 0.075) * keep;
			hole = line_at(r - k3 * w * 3.0, 0.075) * (1.0 - keep);
			gd = cut_at(r - k3 * w * 3.0 - 0.19, 0.03, 1.0);
		}
		// 네 갈래 빛길: 가운데(등불)에서 벽으로
		float s = min(abs(q.x), abs(q.y));
		float spoke = step(w * 1.4, r);
		gd = min(gd, cut_at(s, 0.045, spoke));
		metal = max(metal, line_at(s - 0.13, 0.03) * spoke);
	} else if (mode == 2) {
		cell(uv, vec2(3.1, 0.36), 1.0, edge, dir, id);
		t_uv = vec2(uv.x / 2.2 + hash21(id) * 7.0, uv.y / 0.95 + hash21(id + 4.0));
		joint_w = 0.012;
		bevel = 0.03;
		vary = 0.3;
	} else if (mode == 3) {
		vec2 sz = vec2(4.4, 4.4);
		cell(uv, sz, 0.0, edge, dir, id);
		vec2 f = uv - (id + 0.5) * sz;
		joint_w = 0.012;
		bevel = 0.02;
		vary = 0.12;
		float h = hash21(id + vec2(5.0, 2.0));
		metal = line_at(edge - 0.2, 0.034);
		float rr = length(f);
		if (h < 0.34) {          // 일식 고리
			metal = max(metal, line_at(rr - 1.25, 0.05));
			gd = min(cut_at(rr - 0.78, 0.045, 1.0), cut_at(min(abs(f.x), abs(f.y)), 0.034, step(1.3, rr) * step(0.2, edge)));
		} else if (h < 0.75) {   // 한쪽으로 꺾여 흐르는 회로
			float m = h < 0.55 ? 1.0 : -1.0;
			gd = min(cut_at(f.x - clamp(f.y * m, -0.7, 0.7), 0.042, step(0.2, edge)), cut_at(f.x - 0.32 - clamp(f.y * m, -0.7, 0.7), 0.03, step(0.2, edge)));
		}
		float worn = step(0.34, texture(noise_rg, wxz / 13.0 + vec2(0.1, 0.55)).g);
		hole = metal * (1.0 - worn);
		metal *= worn;
	} else {
		cell(uv, vec2(0.62, 0.3), 0.5, edge, dir, id);
		joint_w = 0.014;
		bevel = 0.03;
		vary = 0.36;
	}
	vec3 col = texture(albedo_a, t_uv).rgb * tint;
	vec3 nrm = texture(normal_a, t_uv).rgb;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, sat);
	float hv = hash21(id + vec2(13.0, 31.0));
	col *= 1.0 - vary * 0.5 + vary * hv;
	// 줄눈: 멀리서는 옅게(깜빡임 없이), 깊은 곳엔 재가 찬다
	float joint = 1.0 - smoothstep(joint_w, joint_w + 0.025 + fwidth(edge), edge);
	col *= mix(1.0, 0.36, joint * (1.0 - metal));
	float lip = (1.0 - smoothstep(joint_w, joint_w + bevel, edge));
	vec2 b = dir * lip * 0.42;                                    // 화면 축 → 세계 축
	nrm.xy += vec2(b.x * S - b.y * S, b.x * S + b.y * S) * vec2(1.0, -1.0);
	col *= mix(0.8, 1.12, big) * mix(0.88, 1.08, mid);
	// 재: 벽 밑 쓸린 띠 + 큰 얼룩, 줄눈부터 찬다
	float drift = (1.0 - smoothstep(0.1, 2.4 + mid * 1.6, wall)) * 0.75;
	float grain = texture(noise_rg, wxz / 1.3).r;
	float a_f = smoothstep(0.5, 0.68, mid * 0.6 + fine * 0.25 + (grain - 0.5) * 0.16 + (0.5 - dot(col, vec3(1.4))) * 0.1 + big * 0.25 + drift * 0.45 + ash * 0.5 - 0.22 + joint * 0.1) * clamp(ash * 1.7, 0.0, 0.92);
	metal *= 1.0 - a_f * 0.8;
	hole *= 1.0 - a_f;
	float soft = (fwidth(uv.x) + fwidth(uv.y)) * 14.0;
	float groove = (1.0 - smoothstep(1.0 - soft, 1.0 + soft, gd)) * (1.0 - a_f * 0.85);
	float bed = 1.0 - smoothstep(0.35, 0.85 + soft, gd);          // 홈 바닥(나머지는 어두운 벽)
	vec4 cv = carve(vec3(wxz.x, 0.0, wxz.y));
	col = mix(col, ash_col * mix(0.7, 1.12, fine * 0.6 + grain * 0.4), a_f);
	col = mix(col, alloy * mix(0.75, 1.1, fine), metal);
	col *= 1.0 - 0.6 * hole;
	col = mix(col, mix(col * 0.22, cv.rgb, bed), groove);
	ALBEDO = col;
	METALLIC = metal * 0.7;
	ROUGHNESS = mix(mode == 3 ? 0.55 : 0.88, 0.42, metal);
	ROUGHNESS = mix(ROUGHNESS, 0.96, a_f);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), a_f * 0.6);
	NORMAL_MAP_DEPTH = mode == 3 ? 0.45 : 0.9;
	// 죽은 홈에도 군데군데 잔불이 남아 있다. 등불이 켜지면 가운데서 번져 나간다
	float live = smoothstep(0.0, 1.0, lit * 2.0 - r * 0.02);
	float beat = 0.8 + 0.2 * sin(TIME * 0.9 - r * 0.35);
	EMISSION = groove * bed * (glow_dead * cv.w * 2.2 * (1.0 - live) + glow_live * (cv.w * 2.6 + 0.10) * live) * beat;
}
