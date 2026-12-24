// 바람 잔상(BoltFx 유령 보법·백 개의 그림자): 몸의 겉이 가로로 흐르는 결로 뜯겨 나가는 반투명한 몸.
// 테만 빛나는 유령이 아니라 옷 주름이 빛을 받고, 뒤쪽부터 흩어진다. form 1 = 또렷함, 0 = 다 풀림.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_always, shadows_disabled, specular_disabled;

#include "res://src/view/shaders/add_space.gdshaderinc"

uniform sampler3D noise3 : filter_linear, repeat_enable;
uniform vec3 tint = vec3(0.62, 0.8, 0.95);
uniform float form = 1.0;
uniform float flash = 0.0;
uniform float clock = 0.0;
uniform vec3 home = vec3(0.0);
uniform vec3 back = vec3(1.0, 0.0, 0.0);   // 흩어지는 쪽(몸이 가던 반대)
varying vec3 v_w;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lag = clamp(dot(w - home, back) + 0.35, 0.0, 1.4);
	float n = textureLod(noise3, vec3(w.y * 0.5, clock * 0.25, w.x * 0.2 + w.z * 0.2), 0.0).r;
	w += back * lag * lag * (0.25 + 1.6 * (1.0 - form)) * n;
	v_w = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec3 p = v_w - home;
	float along = dot(p, back);
	float n = textureLod(noise3, vec3(p.y * 1.5, along * 0.22 - clock * 0.5, 0.3), 0.0).r;
	float f = textureLod(noise3, vec3(p.y * 4.5, along * 0.5 - clock * 0.9, 0.7), 0.0).g;
	float rag = n * 0.65 + f * 0.35;
	float keep = form * 1.1 - max(along, 0.0) * 0.45;
	if (rag > keep) {
		discard;
	}
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fold = clamp(dot(normalize(NORMAL), normalize((VIEW_MATRIX * vec4(-0.4, 0.8, 0.3, 0.0)).xyz)) * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = tint * (0.1 + 0.32 * fold);
	ROUGHNESS = 1.0;
	EMISSION = tint * (0.06 + 0.4 * pow(1.0 - face, 2.0) + 0.7 * flash) * smoothstep(0.0, 0.2, keep - rag);
	ALPHA = clamp(0.5 + 0.3 * flash, 0.0, 1.0) * smoothstep(0.0, 0.1, keep - rag);
}
