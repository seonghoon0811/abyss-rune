// 지하 벽(12-23): 큰 통돌을 이가 맞게 쌓은 벽. 돌마다 크기·색·기울기가 다르고 모서리가 깨져 있다.
// 예전 벽(자갈 벽 사진을 세계 좌표 삼면 투영)은 비스듬한 벽에서 두 방향 그림이 겹쳐 비늘처럼 보이고 옆으로 늘어났다.
// 여기서는 벽이 보는 쪽을 여덟 방향 가운데 하나로 골라, 벽을 따라 잰 길이로 그림을 바른다.
shader_type spatial;
render_mode cull_back;
#define OCCLUDE
#include "res://src/view/shaders/occlude.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float saturation = 0.5;
uniform vec2 block = vec2(1.75, 0.82);     // 돌 하나의 길이·높이(m)
uniform float joint = 0.02;                // 틈 반너비(m)
uniform float chip = 0.09;                 // 모서리 깨짐(m)
uniform float uv_scale = 0.42;
uniform float roughness = 0.88;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	occlude(VERTEX, VIEW_MATRIX, FRAGCOORD.xy);
	vec3 n = normalize(wnrm);
	bool top = n.y > 0.6;
	float ang = round(atan(n.z, n.x) / 0.785398) * 0.785398;
	vec3 side = vec3(-sin(ang), 0.0, cos(ang));                        // 벽을 따라가는 방향
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec2 q = vec2(dot(wpos, side), wpos.y + 0.05);
	if (top) {
		side = vec3(1.0, 0.0, 0.0);
		up = vec3(0.0, 0.0, -1.0);
		q = vec2(wpos.x, -wpos.z);
	}
	vec3 base = texture(albedo_tex, q * uv_scale).rgb;
	float fine = base.g;
	float row = floor(q.y / block.y);
	float u = q.x / block.x + h21(vec2(row, ang)) * 7.0;
	float cell = floor(u);
	// 이음 자리를 돌마다 흔들어 길이가 제각각이다
	float lo = cell + (h21(vec2(cell, row)) - 0.5) * 0.56;
	float hi = cell + 1.0 + (h21(vec2(cell + 1.0, row)) - 0.5) * 0.56;
	if (u < lo) {
		hi = lo;
		cell -= 1.0;
		lo = cell + (h21(vec2(cell, row)) - 0.5) * 0.56;
	} else if (u > hi) {
		lo = hi;
		cell += 1.0;
		hi = cell + 1.0 + (h21(vec2(cell + 1.0, row)) - 0.5) * 0.56;
	}
	float id = h21(vec2(cell * 1.7, row * 3.1 + ang));
	vec2 near_lo = vec2((u - lo) * block.x, q.y - row * block.y);
	vec2 near_hi = vec2((hi - u) * block.x, (row + 1.0) * block.y - q.y);
	vec2 e2 = min(near_lo, near_hi);
	float bite = (texture(albedo_tex, q * 0.23 + id).r - 0.35) * chip * 2.2;
	float e = min(e2.x, e2.y) - max(bite, 0.0);
	vec3 col = texture(albedo_tex, q * uv_scale + vec2(id * 3.7, id * 9.1)).rgb * albedo_color.rgb;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	vec3 tn = texture(normal_tex, q * uv_scale + vec2(id * 3.7, id * 9.1)).xyz * 2.0 - 1.0;
	vec2 g = tn.xy * 0.9;
	if (!top) {
		col *= mix(0.68, 1.22, id);
		g += (vec2(id, h21(vec2(id, 3.0))) - 0.5) * 0.24;                 // 돌마다 조금씩 틀어져 있다
		float bev = 1.0 - smoothstep(joint, joint + chip * 0.8, e);
		vec2 dir = e2.x < e2.y ? vec2(near_lo.x < near_hi.x ? -1.0 : 1.0, 0.0) : vec2(0.0, near_lo.y < near_hi.y ? -1.0 : 1.0);
		g += dir * bev * 0.95;
		float gap = 1.0 - smoothstep(joint * 0.4, joint * 1.5, e);
		col *= mix(1.0, 0.1, gap);
		col *= mix(1.0, 0.62, bev * (1.0 - gap) * step(0.45, fine));
		col *= mix(0.5, 1.0, smoothstep(0.0, 0.9, wpos.y));              // 발치에 앉은 때와 그늘
	} else {
		col *= 0.8;
	}
	vec3 wn = normalize(n * max(tn.z, 0.3) + side * g.x + up * g.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
}
