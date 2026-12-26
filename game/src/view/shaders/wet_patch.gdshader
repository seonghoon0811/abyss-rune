// 물자루가 터져 젖은 땅(FoeRules wet, 불 끄는 마딘): 흙이 어둡게 젖고 가운데엔 얇게 물이 고여 불빛을 되비춘다.
// 고인 물(water_still)과 달리 물 높이가 없는 얇은 막이라 가장자리가 흙에 스며들며 끊긴다.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;          // 0 = 말랐다, 1 = 막 젖었다
uniform float seed = 0.0;
uniform float reach = 1.9;        // 판의 반지름(m)

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - 0.06 / max(length(v.xyz), 0.5)), 1.0);
	POSITION.z = near.z / near.w * POSITION.w;   // 우툴두툴한 땅에 묻히지 않게
}

void fragment() {
	vec2 p = at + seed;
	float big = texture(noise_tex, p * 0.21).r;
	float fine = texture(noise_tex, p * 0.9).g;
	float d = length(at) / reach + (big - 0.5) * 0.95 + (fine - 0.5) * 0.22;
	float damp = 1.0 - smoothstep(0.70, 0.92, d);
	float pool = 1.0 - smoothstep(0.50, 0.60, d + (1.0 - wet) * 0.6);
	float t = TIME;
	vec2 rip = vec2(texture(noise_tex, p * 0.31 + t * 0.011).r, texture(noise_tex, p.yx * 0.47 - t * 0.013 + 0.4).r) - 0.5;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(rip.x, 0.0, rip.y, 0.0)).xyz * 0.30 * pool);
	ALBEDO = mix(vec3(0.020, 0.018, 0.016), vec3(0.010, 0.013, 0.017), pool);
	ROUGHNESS = mix(0.42, 0.06, pool);
	SPECULAR = 0.65;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.10, 0.125, 0.16) * pool * (0.10 + 0.9 * fr + max(rip.x + rip.y, 0.0) * 0.35);
	ALPHA = damp * mix(0.62, 0.90, pool) * smoothstep(0.0, 0.25, wet);
}
