shader_type canvas_item;
// 화면 가장자리 어둠(아트 규칙 0-6 「불빛 밖은 어둠」): 플레이어(화면 가운데) 둘레는 맑고 바깥으로 갈수록 어둡다.
// 디아블로의 빛 반경 · 디아블로4·POE2의 가장자리 어둠과 같은 역할. 화면 한 장 덮개라 비용이 거의 없다.
uniform vec2 center = vec2(0.5, 0.5);
uniform float inner = 0.36;      // 이 반지름(화면 높이 기준)까지는 맑음
uniform float outer = 1.0;       // 여기서 가장 어두움
uniform float strength = 0.68;
uniform vec3 tint = vec3(0.004, 0.004, 0.008);

void fragment() {
	vec2 d = SCREEN_UV - center;
	d.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float a = smoothstep(inner, outer, length(d));
	COLOR = vec4(tint, a * a * (3.0 - 2.0 * a) * strength);
}
