shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 줄 칸: 네 귀퉁이만 남은 파인 테두리와 나란한 두 발자국. UV.y = 0이 앞.
uniform float fill = 0.0;
uniform float awake = 1.0;

float box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float foot(vec2 p) {
	float sole = length((p - vec2(0.0, -0.09)) * vec2(1.0, 0.62)) - 0.075;
	float heel = length(p - vec2(0.0, 0.13)) - 0.055;
	return min(sole, heel);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.5, 1.7);
	float edge = abs(box(p, vec2(0.62, 0.72))) - 0.022;
	float corner = step(0.34, abs(p.x)) * step(0.40, abs(p.y));
	float frame = (1.0 - smoothstep(-0.012, 0.012, edge)) * corner;
	float feet = 1.0 - smoothstep(-0.012, 0.016, min(foot(p - vec2(-0.17, 0.05)), foot(vec2(-p.x, p.y) - vec2(-0.17, -0.05))));
	float wash = (1.0 - smoothstep(-0.05, 0.02, box(p, vec2(0.60, 0.70)))) * fill * 0.20;
	float mark = max(frame, feet);
	ALBEDO = mix(vec3(0.56, 0.60, 0.62), vec3(1.0, 0.86, 0.55), fill);
	ALPHA = clamp(mark * mix(0.42, 0.95, fill) + wash, 0.0, 1.0) * awake;
}
