// 몸에서 뿜는 빛줄기(g1.3.373). 카메라를 보는 판 한 장(BodyFx가 세운다).
// UV.x = 뿌리 0 → 끝 1, UV.y = 가로(가운데 0.5).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.66, 0.24, 1.0);
uniform float power = 1.0;
uniform float len = 8.0;
uniform float soft = 0.0;   // 1 = 등불이 비추는 빛(g1.3.831): 심이 없고, 멀어질수록 퍼지며 옅어지고, 빛 속에 먼지가 떠간다
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

float grain(vec2 at) {
	return clamp((texture(noise_tex, at).g - 0.25) / 0.48, 0.0, 1.0);
}

// 룬 줄기(g1.3.891): 앞으로 쏟아지는 달군 빛의 급류. 굵기가 고른 흰 심과 매끈한 테두리는 광선검으로 보였다.
// 겉은 잡음에 찢긴 불길이고, 속은 엇갈리는 세 가닥이 끊기며 흐른다.
vec3 torrent(vec2 uv, float t) {
	float x = uv.x * len;
	float v = uv.y * 2.0 - 1.0;
	float open = smoothstep(0.0, 0.22, uv.x);
	v += (grain(vec2(x * 0.09 - t * 1.5, 0.37)) - 0.5) * 0.55 * open;
	float g = grain(vec2(x * 0.07 - t * 1.9, v * 0.62 + 0.2)) * 0.6 + grain(vec2(x * 0.19 - t * 3.1, v * 1.35)) * 0.4;   // 결이 흐르는 쪽으로 길어야 칠한 띠가 아니라 쏟아지는 빛이다(g1.3.907)
	float reach = abs(v) / mix(0.34, 0.86, open);
	float skin = smoothstep(reach - 0.10, reach + 0.34, g) * (1.0 - smoothstep(0.75, 1.0, abs(uv.y - 0.5) * 2.0));
	float veins = 0.0;
	for (int k = 0; k < 3; k++) {
		float way = float(k) * 2.094;
		float mid = (grain(vec2(x * 0.075 - t * 1.2, 0.11 + way * 0.17)) - 0.5) * 1.05 * open;
		float bead = grain(vec2(x * 0.16 - t * 2.6 + way, way));
		float thick = mix(0.02, 0.11, bead * bead);
		veins += exp(-pow((v - mid) / thick, 2.0)) * smoothstep(0.32, 0.80, bead);
	}
	float ends = smoothstep(0.0, 0.025, uv.x) * (1.0 - smoothstep(0.78, 0.92, uv.x + (g - 0.5) * 0.16));
	vec3 deep = tint.rgb * tint.rgb;                       // 겉은 식어 짙고, 안으로 갈수록 제 빛깔
	return (mix(deep * 0.55, tint.rgb, g * g) * skin * (0.10 + 1.15 * g * g) + mix(tint.rgb, vec3(1.0, 0.95, 0.86), 0.55 * skin) * min(veins, 1.0) * mix(0.35, 1.05, skin)) * ends;
}

void fragment() {
	float v = abs(UV.y - 0.5) * 2.0;
	if (soft > 0.5) {
		float open = mix(0.22, 1.0, UV.x);
		float slow = texture(noise_tex, vec2(UV.x * len * 0.07 - TIME * 0.10, UV.y * 0.35 + TIME * 0.05)).g;
		float shaft = pow(max(1.0 - v / open, 0.0), 1.3) / open * 0.42;
		float fall = smoothstep(0.0, 0.03, UV.x) * pow(1.0 - UV.x * 0.86, 1.4);
		ALBEDO = tint.rgb * shaft * fall * (0.35 + 1.25 * slow) * 1.5 * power;
	} else {
		ALBEDO = torrent(UV, TIME) * power * tint.a;
	}
}
