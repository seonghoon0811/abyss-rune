shader_type spatial;
// 밟은 이끼(빛 결정 숲): 이끼 알갱이가 늦게 켜졌다 스러진다. 테두리도 고리도 없다 — 알갱이 무늬가 바깥으로 갈수록 성기다.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise_rg : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.24, 0.62, 0.56);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float grain = texture(noise_rg, wpos.xz * 0.9).r;
	float patch_k = texture(noise_rg, wpos.xz * 0.23 + vec2(0.3, 0.7)).g;
	float k = smoothstep(0.30 + r * 0.42, 0.62 + r * 0.42, grain * 0.6 + patch_k * 0.55);
	ALBEDO = tint * k * (1.0 - smoothstep(0.55, 1.0, r)) * COLOR.a * 0.55;
}
