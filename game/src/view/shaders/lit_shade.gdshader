// 빛으로 된 몸(g1.3.943): 빛 먹은 큰 사슴이 부른 떼. 살도 테두리도 없이, 몸 모양에 갇힌 빛이 등 쪽으로 흐르며 끝부터 흩어진다.
// 전에는 산 몸을 노랗게 물들이고 밝은 윤곽을 둘러, 금빛 네온 선으로 그린 사슴이었다.
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.84, 0.5, 1.0);
uniform float seen = 1.0;       // 0 = 다 흩어짐
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 at;
varying float high;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	high = at.y;
}

float cloud(vec3 p) {
	return texture(noise_tex, p.xy * 0.21 + p.z * 0.13).r * 0.5 + texture(noise_tex, p.zy * 0.27 - p.x * 0.11).g * 0.5;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 p = at - vec3(0.0, TIME * 0.7, 0.0);
	float slow = clamp((cloud(p * 1.7) - 0.36) / 0.28, 0.0, 1.0);
	float fine = clamp((cloud(p * 5.2 + 3.1) - 0.34) / 0.32, 0.0, 1.0);
	float n = slow * 0.62 + fine * 0.38;
	float hem = smoothstep(0.05, 1.5, high);                                   // 발끝은 안개로 풀린다
	float cut = mix(0.86, mix(0.52, 0.24, hem), sqrt(seen));
	float body = max(smoothstep(cut, cut + 0.42, n), 0.26 * seen * hem);
	float core = smoothstep(0.15, 0.95, facing);                               // 가운데가 짙고 가장자리는 옅다(윤곽선이 서지 않는다)
	float mote = smoothstep(0.80, 0.94, fine) * smoothstep(0.45, 0.8, slow);
	vec3 dim = tint.rgb * vec3(0.30, 0.15, 0.05);
	ALBEDO = mix(dim, tint.rgb * 0.72, smoothstep(0.45, 1.0, n) * (0.30 + 0.70 * core)) + vec3(0.35, 0.30, 0.20) * mote;
	ALPHA = clamp(body * mix(0.10, 0.72, core), 0.0, 0.8) * smoothstep(0.0, 0.15, seen);
}
