// 바닥에 붙는 스킬 자국(g1.3.53): 갈라진 땅·그을음·룬 원. 그림(assets/fx)의 R = 그을음, G = 틈 속 빛, B = 룬 선.
// heat 1 = 막 터져 흰빛에 가까운 호박빛 → 0 = 식어 검붉은 잿불 → fade로 사라짐. reveal = 룬 원이 둘레를 따라 그려지는 양.
// 색은 잿불·호박·금빛만(붉은 #d8344c는 적 공격 전용).
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float reveal = 1.0;
uniform float scorch = 0.85;
uniform float rune = 0.0;          // 룬 선(B) 세기
uniform vec4 hot : source_color = vec4(1.0, 0.55, 0.18, 1.0);
uniform vec4 white : source_color = vec4(1.0, 0.92, 0.72, 1.0);

void fragment() {
	vec4 m = texture(tex, UV);
	vec2 c = UV - vec2(0.5);
	float ang = fract(atan(c.y, c.x) / 6.2831853 + 0.25);
	float rv = smoothstep(ang - 0.02, ang, reveal);
	float h = clamp(heat, 0.0, 1.0);
	float core = clamp(m.g + m.b * rune * rv, 0.0, 1.0);
	float halo = m.r * (0.25 + 0.75 * h);
	// 어두운 그을음 → 틈 둘레 검붉은 잿불(halo) → 틈 속 호박빛 심(core) → 막 터진 순간만 흰빛 기운
	vec3 deep = hot.rgb * vec3(0.5, 0.26, 0.14);
	vec3 col = mix(vec3(0.02, 0.017, 0.015), deep, clamp(halo * 0.55 * h, 0.0, 1.0));
	vec3 lit = mix(hot.rgb * vec3(0.62, 0.42, 0.3), hot.rgb, smoothstep(0.0, 0.6, h));
	lit = mix(lit, white.rgb, smoothstep(0.85, 1.0, h) * 0.3 * core);
	col = mix(col, lit, core * (0.55 + 0.45 * h));
	ALBEDO = col;
	ALPHA = clamp(max(m.r * scorch, core * 0.95), 0.0, 1.0) * fade;
}
