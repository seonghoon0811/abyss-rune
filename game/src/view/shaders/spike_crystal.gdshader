// 땅을 뚫고 솟는 결정(g1.3.908). 전에는 면마다 고른 하늘빛이라 파란 플라스틱 조각으로 보였다.
// 탁한 돌이 섞인 밑동, 안쪽에 비치는 금 간 면, 닳아서 끊기는 모서리, 맑아지는 끝으로 나눈다.
// UV = 옆면마다 0~1(가로·세로), COLOR.r = 높이.
shader_type spatial;
render_mode cull_disabled;
#include "res://src/view/shaders/tumble.gdshaderinc"

uniform vec4 body : source_color = vec4(0.185, 0.222, 0.255, 1.0);
uniform vec4 glow : source_color = vec4(0.56, 0.70, 0.82, 1.0);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 lpos;
varying float mark;

float grain(vec2 at) {
	return clamp((texture(noise_tex, at).g - 0.25) / 0.48, 0.0, 1.0);
}

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = VERTEX * size;                 // 잰 크기(m)로 결을 입혀 늘어나지 않게
	mark = fract(dot(MODEL_MATRIX[3].xyz, vec3(1.7, 0.0, 2.3)));
	VERTEX = tumbled(VERTEX, INSTANCE_CUSTOM.x);
	NORMAL = tumbled(NORMAL, INSTANCE_CUSTOM.x);
}

void fragment() {
	float up = clamp((COLOR.r - 0.28) / 0.72, 0.0, 1.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 deep = lpos + (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz * 0.22;      // 살갗보다 안쪽에 있는 결
	float skin = grain(vec2(lpos.x + lpos.z, lpos.y) * 0.45 + mark);
	float cloud = grain(vec2(deep.x - deep.z, deep.y * 0.55) * 0.34 - mark);
	// 안쪽에 비스듬히 갈라진 면 몇 장
	float cut = (deep.y * 0.9 + deep.x * 1.3 - deep.z * 0.8) * 1.1 + cloud * 2.6 + mark * 7.0;
	float crack = smoothstep(0.90, 0.995, abs(fract(cut) * 2.0 - 1.0)) * smoothstep(0.35, 0.7, cloud);
	vec2 side = min(UV, 1.0 - UV) * vec2(1.0, 1.6);
	float edge = (1.0 - smoothstep(0.0, 0.015 + 0.05 * skin, side.x)) * smoothstep(0.45, 0.85, skin);   // 닳은 모서리는 끊긴다
	float dirt = smoothstep(0.62, 0.18, up + (skin - 0.5) * 0.5);
	vec3 clear = mix(body.rgb * 0.22, body.rgb * 2.6, cloud * cloud * mix(0.4, 1.0, up));
	ALBEDO = mix(clear + glow.rgb * edge * 0.10, vec3(0.10, 0.092, 0.082) * (0.55 + 0.7 * skin), dirt);
	ROUGHNESS = mix(0.20 + 0.40 * skin, 0.92, dirt);
	SPECULAR = 0.6;
	float through = pow(1.0 - ndv, 2.5) * 0.10 + crack * 0.24 + cloud * cloud * up * 0.22;
	EMISSION = glow.rgb * (through + edge * 0.05) * (1.0 - dirt);
}
