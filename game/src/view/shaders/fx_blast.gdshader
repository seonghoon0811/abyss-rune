// 폭발 불덩이(룬과 엮은 기술 이펙트 — 폭발): 부피를 계산해 구운 6×6칸 묶음(tools/fx/blast_bake.py)을 카메라를 보는 판에 넘겨 그린다.
// 불은 더해서 빛나고 연기는 뒤를 가린다(미리 곱한 투명) — 옛 폭발은 얇은 고리와 흰 점뿐이라 덩어리가 없었다.
// 묶음: R = √뜨거움, G = 가림, B = 위에서 드는 빛.
// 개체 변환 칸: 원점 = 가운데, x축 길이 = 크기 m, y축 = (기울기 rad, 좌우 뒤집기 ±1, 앞으로 당기는 m)
// INSTANCE_CUSTOM: (태어난 때 — 큰 수라 z축 x에 둠) x = 묶음(0·1), y = 뜨거움 몫, z = 연기 몫 / z축 = (태어난 때, 수명, 떠오르는 m)
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler2D flip_a : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D flip_b : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float clock = 0.0;
uniform float grid = 6.0;
uniform vec3 c_lo = vec3(0.75, 0.07, 0.008);
uniform vec3 c_mid = vec3(2.6, 0.72, 0.09);
uniform vec3 c_hi = vec3(5.0, 2.7, 0.8);
uniform vec3 c_core = vec3(9.0, 7.0, 4.2);
uniform vec3 smoke = vec3(0.040, 0.034, 0.032);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#endif

#include "res://src/view/shaders/add_space.gdshaderinc"
#include "res://src/view/shaders/hero_gap.gdshaderinc"

varying float v_x;
varying vec3 v_k;
varying float v_vis;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 l = MODEL_MATRIX[2].xyz;
	float age = clock - l.x;
	v_x = clamp(age / max(l.y, 0.001), 0.0, 1.0);
	v_vis = age >= 0.0 && age < l.y ? 1.0 : 0.0;
	c.y += l.z * v_x;
	vec2 q = VERTEX.xy * size * v_vis;
	q = vec2(q.x * cos(k.x) - q.y * sin(k.x), q.x * sin(k.x) + q.y * cos(k.x));
	vec3 pv = (VIEW_MATRIX * vec4(c, 1.0)).xyz;
	pv += normalize(-pv) * k.z;     // 몸·땅에 묻히지 않게 카메라 쪽으로
	VERTEX = pv + vec3(q, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	UV.x = k.y < 0.0 ? 1.0 - UV.x : UV.x;
	v_k = INSTANCE_CUSTOM.xyz;
}

vec3 pick(float f, vec2 uv) {
	vec2 u = (clamp(uv, vec2(0.006), vec2(0.994)) + vec2(mod(f, grid), floor(f / grid))) / grid;
	return v_k.x < 0.5 ? texture(flip_a, u).rgb : texture(flip_b, u).rgb;
}

void fragment() {
	float n = grid * grid;
	float fr = min(pow(abs(v_x), 0.82) * n, n - 1.001);
	float f0 = floor(fr);
	vec3 s = mix(pick(f0, UV), pick(min(f0 + 1.0, n - 1.0), UV), fr - f0);
	float t = s.r * s.r * v_k.y * (0.3 + 0.7 * smoothstep(0.0, 0.16, v_x));   // 막 생긴 때 하얀 공으로 보이지 않게
	vec3 fire = mix(vec3(0.0), c_lo, smoothstep(0.02, 0.16, t));
	fire = mix(fire, c_mid, smoothstep(0.14, 0.38, t));
	fire = mix(fire, c_hi, smoothstep(0.36, 0.7, t));
	fire = mix(fire, c_core, smoothstep(0.7, 1.05, t));
	float a = s.g * v_k.z * (1.0 - smoothstep(0.32, 0.95, v_x));
	float fade = 1.0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	fade = clamp((-vw.z / vw.w + VERTEX.z) / 0.7, 0.0, 1.0);
#endif
	fire *= COLOR.rgb * (1.0 - smoothstep(0.6, 0.95, v_x));
	vec3 sm = smoke * (0.35 + 1.5 * s.b * s.b);
	fade *= hero_gap(VERTEX, VIEW_MATRIX, 0.12);
	ALBEDO = fx_space(sm * a + fire) * fade;
	ALPHA = a * fade;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	PREMUL_ALPHA_FACTOR = 1.0;   // 호환 그리기에는 이 칸이 없어 셰이더가 통째로 안 켜졌음(불덩이가 안 보임)
#endif
}
