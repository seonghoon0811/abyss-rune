// 칼 궤적(대검 베기): 부채꼴 띠 메시(UV.x = 휘두른 순서 0→1, UV.y = 안쪽 0 → 칼끝 1)에 덧그리기.
// head(0→1.6)가 지금 칼끝: 칼끝 바로 뒤는 두껍고 밝으며, 꼬리로 갈수록 바깥 가장자리로 얇아지는 초승달.
// 바깥 가장자리 한 줄이 가장 밝다(칼날이 지나간 선). 색은 잿불 흰빛 → 호박색(아트 규칙: 붉은 #d8344c는 적 공격 전용).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float head = 0.0;
uniform float fade = 1.0;
uniform float tail = 0.6;
uniform vec4 core : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.55, 0.22, 1.0);
uniform float power = 1.5;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float behind = head - u;
	if (behind < -0.015) {
		discard;
	}
	float k = clamp(1.0 - behind / tail, 0.0, 1.0);          // 칼끝 1 → 꼬리 끝 0
	k *= smoothstep(-0.015, 0.01, behind);
	float w = mix(0.05, 0.62, k * k);                           // 띠 두께(칼끝 쪽 두껍게)
	float inner = 1.0 - w;
	float band = smoothstep(inner, inner + w * 0.7, v) * smoothstep(1.0, 0.955, v);
	float line = smoothstep(0.9, 0.965, v) * smoothstep(1.0, 0.972, v);
	float streak = 0.72 + 0.28 * hash(floor(v * 46.0));
	float a = (band * 0.42 * streak + line * 0.95) * k * fade;
	vec3 c = mix(edge.rgb, core.rgb, clamp(line * k * 1.2, 0.0, 1.0));
	ALBEDO = c * a * power;
}
