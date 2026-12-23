// 새긴 글자(살아 있는 문장 · 천 글자의 폭풍): 검은 돌결 몸에 깊게 판 홈, 불은 홈 바닥에만 있다(선에 빛을 두른 그림이 아니다).
// UV.x = 획 너비(0~1), UV.y = 쓰는 차례(0~1), COLOR.r = 홈 바닥 몫.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform float clock = 0.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;    // 쓴 데까지
uniform float gain = 1.0;                           // 1 → 0: 부스러져 사라짐
uniform float heat = 1.0;                           // 홈 속 불의 세기
uniform vec3 tint = vec3(1.0, 0.42, 0.1);

varying vec3 v_o;

void vertex() {
	v_o = VERTEX;
}

void fragment() {
	vec2 n = textureLod(noise3, v_o * 0.55, 0.0).rg;
	vec2 f = textureLod(noise3, v_o * 1.9 + 0.3, 0.0).rg;
	float ahead = grow * 1.04 - UV.y + (f.r - 0.5) * 0.05;
	float eaten = gain * 1.25 - (n.r * 0.6 + f.g * 0.4);      // 남은 두께(0 아래면 바스러짐)
	if (ahead < 0.0 || eaten < 0.0) {
		discard;
	}
	float fresh = exp(-ahead * 14.0) * (1.0 - smoothstep(0.97, 1.0, grow));   // 막 지나간 붓끝은 아직 하얗게 단다
	float bite = (1.0 - smoothstep(0.0, 0.07, eaten)) * step(gain, 0.995);     // 바스러지는 가장자리
	float flick = 0.72 + 0.5 * textureLod(noise3, vec3(v_o.xy * 0.8, clock * 0.55), 0.0).r;
	float core = pow(clamp(COLOR.r, 0.0, 1.0), 1.5);   // 가장자리에서 음수로 새면 흰 점이 번진다
	float vein = pow(clamp(1.0 - abs(f.r - 0.5) * 9.0, 0.0, 1.0), 3.0) * (1.0 - core) * 0.35;   // 몸에 간 잔금
	ALBEDO = mix(vec3(0.022, 0.019, 0.018), vec3(0.07, 0.058, 0.05), n.g * f.r * 1.6);
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	vec3 hot = tint * (core * (0.7 + 2.4 * smoothstep(0.36, 0.66, f.g)) * flick + vein * 0.6) * heat;
	hot += (tint * 0.8 + 0.2) * pow(core, 5.0) * 0.45 * heat * flick;
	hot += (tint * 0.5 + 0.5) * (fresh * 2.6 + bite * 1.6);
	EMISSION = clamp(hot, vec3(0.0), vec3(8.0));
}
