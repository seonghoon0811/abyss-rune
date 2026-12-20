// 세계 좌표 삼면 투영 돌 재질 본문(벽·건물·폐허). env_tri.gdshader(가림 없음) · env_occ_tri.gdshader(가림 처리)가 불러 씀.
// 법선 지도는 whiteout 섞기(세 방향 투영의 법선을 세계 법선에 얹어 섞음). 거칠기는 고정값(어두운 장면에서 차이 작음).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float uv_scale = 0.4;        // 1m에 질감 몇 장
uniform float sharpness = 4.0;
uniform float roughness = 0.9;
uniform float specular = 0.3;
uniform float saturation = 1.0;
uniform float sky_fill = 0.0;        // g1.3.95: 흐린 하늘빛 채움(달이 안 닿는 세운 면이 검게 죽지 않게) — 무너진 성 돌만 씀
#include "res://src/view/shaders/env_grime.gdshaderinc"

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	g_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	g_wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
#ifdef OCCLUDE
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
#endif
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(sharpness));
	w /= (w.x + w.y + w.z);
	vec3 p = wpos * uv_scale;
	vec3 cx = texture(albedo_tex, p.zy).rgb;
	vec3 cy = texture(albedo_tex, p.xz).rgb;
	vec3 cz = texture(albedo_tex, p.xy).rgb;
	vec3 col = (cx * w.x + cy * w.y + cz * w.z) * albedo_color.rgb;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	// g1.3.79: 꼭짓점 색(가림 × 돌 덩이마다 색 차이, tools/assets/weather.py) + 아랫단 때 — 꼭짓점 색 없는 메시는 흰색(1)
	col *= COLOR.rgb * grime_factor(dot(col, vec3(0.333)) / max(dot(albedo_color.rgb, vec3(0.333)), 0.05));
	vec3 tx = texture(normal_tex, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(normal_tex, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(normal_tex, p.xy).xyz * 2.0 - 1.0;
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 wn = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = col;
	// 하늘빛은 위에서 온다 — 법선 지도 결(wn.y)로 세기를 바꿔 그늘 면에서도 돌 결·줄이 읽히게(평평한 채움은 민판처럼 보였다)
	EMISSION = col * sky_fill * clamp(0.5 + 1.5 * wn.y, 0.1, 1.2);   // 0이면 다른 돌 재질은 그대로
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
