// 몸을 끄는 룬 결정(g1.3.409): 성훈 님이 고른 「폭발의 룬」과 같은 재질 — 거친 검은 돌, 갈라진 금과 모서리로만 새는 달군 금빛.
// 좌표는 tools/assets/rune_husks.py가 넣는다: u = 면 번호 + 면을 가로지른 자리(0~1), 밑동 0 ~ 끝 1(glTF가 위아래를 뒤집어 여기서 되돌린다). 몸이 움직여도 금이 돌에 붙어 있다.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 stone : source_color = vec4(0.09, 0.082, 0.078, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.62, 0.27, 1.0);
uniform float energy = 1.1;   // 이름 있는 적의 큰 룬이 화면에서 가장 밝은 룬이 되게(g1.3.557, 1.6에서 내림)
uniform sampler2D noise_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

void fragment() {
	float id = floor(UV.x);
	float across = UV.x - id;
	float along = 1.0 - UV.y;
	vec2 p = vec2(across * 0.16 + id * 0.37, along * 0.55 + id * 0.13);
	float n = texture(noise_tex, p).g;
	float grit = texture(noise_tex, p * 5.0).r;
	float crack = 1.0 - smoothstep(0.0, 0.035 + fwidth(n), abs(n - 0.5));
	float px = min(max(fwidth(across), 0.001), 0.3);   // 멀리서는 줄이 한 점보다 얇아져 반짝거린다 → 넓히고 그만큼 어둡게
	float edge = (1.0 - smoothstep(0.02 + px * 0.5, 0.07 + px * 1.5, min(across, 1.0 - across))) * 0.07 / (0.07 + px);
	edge *= smoothstep(0.42, 0.62, texture(noise_tex, vec2(id * 0.21, along * 0.8)).r + 0.12);   // 모서리도 군데군데만 샌다
	float root = smoothstep(0.34, 0.02, along);   // 살에 박힌 밑동이 가장 뜨겁다
	float beat = 0.8 + 0.2 * sin(TIME * 2.3 + id * 0.9 - along * 5.0);
	// 모서리마다 고른 주황 선이 둘려 네온 테두리로 보였다(g1.3.933): 밑동에서 끝으로 식고, 닳아 끊기고, 식은 금은 잿불빛이다
	float warm = mix(1.0, 0.16, smoothstep(0.05, 0.80, along + (grit - 0.5) * 0.25));
	edge *= smoothstep(0.40, 0.66, grit) * 0.55;
	crack *= 0.45 + 0.75 * smoothstep(0.32, 0.62, grit);
	float hot = max(crack * (0.55 + 0.45 * root), edge) * warm + root * root * 0.35;
	vec3 ember = mix(glow.rgb * vec3(0.80, 0.60, 0.40), glow.rgb, smoothstep(0.12, 0.55, hot));
	ALBEDO = stone.rgb * (0.6 + 0.8 * grit);
	// 돌의 거친 결: 잡음의 기울기로 면을 울퉁불퉁하게(면이 매끈하면 종이로 접은 결정처럼 보인다)
	float dx = texture(noise_tex, p * 5.0 + vec2(0.012, 0.0)).r - grit;
	float dy = texture(noise_tex, p * 5.0 + vec2(0.0, 0.012)).r - grit;
	NORMAL = normalize(NORMAL + vec3(dx, dy, 0.0) * 2.5);
	ROUGHNESS = 0.55;
	SPECULAR = 0.45;
	EMISSION = mix(ember, vec3(1.0, 0.93, 0.8), clamp(hot - 0.75, 0.0, 0.6)) * hot * energy * beat;
}
