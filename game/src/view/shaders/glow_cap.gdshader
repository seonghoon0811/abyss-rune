// 빛 버섯 갓(g1.3.59, 아트 규칙 0-6 자연 발광). 갓 윗면은 어두운 회청 + 작은 빛 점, 아랫면(주름)이 은은하게 빛나
// 땅을 물들인다 — 첫 시범의 '통째로 빛나는 청록 원판'(위에서 보면 납작한 동그라미)을 고침.
shader_type spatial;
render_mode cull_back;

uniform vec4 cap : source_color = vec4(0.1, 0.15, 0.16, 1.0);
uniform vec4 glow : source_color = vec4(0.35, 0.95, 0.85, 1.0);
uniform float energy = 1.0;
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform float spot_k = 3.2;     // 빛 점 촘촘함(큰 버섯 갓은 높여 잔 점으로 — g1.3.126 큰 갓에 큰 물방울 무늬가 찍혔다)
uniform float spot_amt = 1.0;   // 빛 점 세기
uniform float top_glow = 0.2;   // 윗면 은은한 빛
uniform float wave_k = 1.0;     // 숨 쉬는 빛의 물결 촘촘함(큰 갓에서는 천 주름처럼 줄무늬가 졌다 → 작게)
uniform float mottle = 0.0;     // 큰 갓의 살결: 넓은 얼룩과 가운데에서 가장자리로 뻗는 결
uniform float see_through = 0.0;   // 1 = 주인공을 가리면 둘레를 뚫는다(큰 버섯)
#include "res://src/view/shaders/occlude.gdshaderinc"

varying vec3 lpos;
varying vec3 wnrm;

void vertex() {
	lpos = VERTEX;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (see_through > 0.5) {
		occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
	}
	float under = smoothstep(0.15, -0.55, wnrm.y);
	float top = 1.0 - under;
	float spots = smoothstep(0.66, 0.74, texture(noise_tex, lpos.xz * spot_k).r) * top * spot_amt;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float pulse = 0.8 + 0.2 * sin(TIME * 0.9 + (lpos.x * 5.0 + lpos.z * 3.0) * wave_k);
	float patchy = texture(noise_tex, lpos.xz * 0.21).r;
	float ribs = texture(noise_tex, vec2(atan(lpos.z, lpos.x) * 0.95, length(lpos.xz) * 0.06)).r;
	float skin = mix(1.0, 0.45 + 0.75 * smoothstep(0.3, 0.7, patchy) + 0.35 * (ribs - 0.5), mottle * top);
	ALBEDO = mix(cap.rgb, cap.rgb * 1.6, spots) * skin;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	// g1.3.85(시안 g01 버섯 숲·a02): 쿼터뷰는 갓 윗면만 보여 어두운 원판으로 읽혔다 → 윗면도 은은하게 + 빛 점 더 밝게
	EMISSION = glow.rgb * energy * (under * 0.9 + top * top_glow * skin + spots * 0.85 + fres * top * 0.28) * pulse;
}
