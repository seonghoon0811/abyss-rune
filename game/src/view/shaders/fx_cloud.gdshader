// 먹구름 한 덩이(기술 변화 「먹구름 화살」): 늘 화면을 보는 판에 뭉게 결. 속에서 번개가 치면(flash) 안쪽부터 밝아진다.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;
uniform float seed = 0.0;
uniform float gain = 1.0;
uniform float flash = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV - 0.5;
	vec2 p = q * 0.55 + vec2(seed, seed * 0.7);
	float n = texture(noise, p + vec2(clock * 0.05, 0.0)).r * 0.6 + texture(noise, p * 2.3 - vec2(clock * 0.08, clock * 0.03)).r * 0.4;
	float d = length(q) * 2.0;
	float a = smoothstep(0.12, 0.5, (1.0 - d) + (n - 0.5) * 0.9);
	float top = clamp(0.5 - q.y + (n - 0.5) * 0.8, 0.0, 1.0);
	vec3 c = mix(vec3(0.05, 0.058, 0.08), vec3(0.17, 0.19, 0.25), top * top);
	c += vec3(0.22, 0.36, 0.7) * flash * smoothstep(0.75, 0.2, d + (n - 0.5));
	ALBEDO = c;
	ALPHA = a * 0.55 * gain;
}
