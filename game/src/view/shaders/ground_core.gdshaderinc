// 바닥(공통 본문 — ground.gdshader·ground_solid.gdshader가 불러 씀): 세계 좌표(x,z)로 질감을 깐다. 질감 A 위에 잡음 모양으로 질감 B(이끼·흙 등)를 섞고,
// 아주 큰 잡음으로 밝기를 흔들어 반복 무늬가 덜 보이게 한다.
// 화면 전체를 덮는 셰이더라 가볍게: 잡음은 계산하지 않고 미리 만든 그림(noise_rg.png) 한 장에서 읽고,
// 거칠기는 고정값(어두운 장면에서 차이가 거의 안 보임).
// 가장자리: 꼭짓점 색 R = '이 바닥 모양 안쪽 정도'(0~1, 흐린 값). 여기에 잡음을 더해 0.5 밑은 잘라 내서
// 다각형 모서리 직선 대신 들쭉날쭉한 경계가 된다(필드 바닥). 색이 없는 메시(던전 바닥·바깥 판)는 1이라 안 잘림.
// 채도: 잿빛 세계 규칙(아트 규칙 0장) — 바닥은 채도를 낮추고 색은 빛에만 준다.
uniform sampler2D albedo_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D albedo_b : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform float scale_a = 3.0;      // 질감 한 장이 덮는 길이(m)
uniform float scale_b = 4.0;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float mix_b = 0.0;        // 0 = B 안 씀, 1에 가까울수록 B가 넓게
uniform float mix_size = 14.0;    // 섞임 얼룩 크기(m)
uniform float macro = 0.22;       // 큰 얼룩 밝기 차이
uniform float normal_depth = 1.0;
uniform float roughness = 0.9;
uniform float saturation = 1.0;   // 0 = 회색, 1 = 원래 색
uniform float edge_noise = 0.55;  // 가장자리 흔들림 세기
uniform float edge_size = 7.0;    // 가장자리 굽이 크기(m)

varying vec2 wxz;
varying float edge;

void vertex() {
	wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	edge = COLOR.r;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float rim = 1.0;
#ifdef GROUND_EDGE
	if (edge < 0.999) {
		float wob = texture(noise_rg, wxz / (edge_size * 8.0)).g - 0.5;
		float grain = texture(noise_rg, wxz / 9.0).r - 0.5;
		float e = edge + wob * edge_noise * 2.0 + grain * edge_noise * 0.7;
		if (e < 0.5) {
			discard;
		}
		// 경계 바로 안쪽을 조금 어둡게: 닳은 길 가장자리·흙이 덮인 턱처럼 보여 '칠한 띠' 느낌이 줄어든다
		rim = mix(0.78, 1.0, smoothstep(0.5, 0.66, e));
	}
#endif
	vec2 uva = wxz / scale_a;
	vec3 col = texture(albedo_a, uva).rgb * tint_a;
	vec3 nrm = texture(normal_a, uva).rgb;
	float n = texture(noise_rg, wxz / (mix_size * 8.0)).r;
	float m = mix_b > 0.0 ? smoothstep(0.62 - mix_b * 0.45, 0.78 - mix_b * 0.45, n) : 0.0;
	if (m > 0.004) {
		vec2 uvb = wxz / scale_b;
		col = mix(col, texture(albedo_b, uvb).rgb * tint_b, m);
		nrm = mix(nrm, texture(normal_b, uvb).rgb, m);
	}
	float big = texture(noise_rg, wxz / 260.0).g;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	ALBEDO = col * mix(1.0 - macro, 1.0 + macro * 0.35, big) * rim;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness;
}
