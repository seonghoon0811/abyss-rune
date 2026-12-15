// 땅 충격 고리(3타 휩쓸기·큰 적의 내려찍기): 납작한 원판(UV 가운데 0.5,0.5)에 빠르게 퍼지는 얇은 흙먼지·불씨 고리.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float t = 0.0;      // 0 → 1
uniform vec4 color : source_color = vec4(1.0, 0.62, 0.3, 1.0);

float hash(float n) { return fract(sin(n * 91.7) * 43758.5453); }

void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;
	float ang = atan(c.y, c.x);
	float front = mix(0.35, 1.0, 1.0 - (1.0 - t) * (1.0 - t));
	float width = mix(0.05, 0.11, t);
	float ring = smoothstep(width, 0.0, front - r) * step(r, front);   // 앞쪽이 날카롭고 안쪽으로 옅게 끌림
	float jag = 0.55 + 0.45 * hash(floor(ang * 22.0));
	float life = (1.0 - t) * (1.0 - t);
	ALBEDO = color.rgb * ring * jag * life * 0.9;
}
