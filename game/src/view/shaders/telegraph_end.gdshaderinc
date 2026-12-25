// 공격 예고 셰이더의 뒷머리: 재질이 정한 dark·glow·heart·base를 판정선·달아오름과 합친다.
	if (mode >= 10) {      // 물건의 무늬는 이음매가 고르다. 다 같은 밝기로 비치면 네온으로 그린 격자가 된다 → 군데군데 깊은 곳에서만 샌다(g1.3.804)
		float leak = smoothstep(0.44, 0.68, textureLod(flow_tex, w * 0.075 + seed, 1.0).g + 0.05 * surge);
		glow *= mix(0.12, 1.15, leak);
		heart *= leak;
	}
	if (mode == 0 || mode == 6) {      // 갈라진 땅·낙석 자리도 틈이 다 고르게 타면 용암 벌집으로 보인다. 얕은 틈은 식혀 둔다(g1.3.807)
		float deep_k = smoothstep(0.46, 0.66, textureLod(flow_tex, w * 0.055 + seed, 1.0).g + 0.05 * surge);
		glow *= mix(mode == 6 ? 0.06 : 0.22, 1.0, deep_k);
		heart *= deep_k;
	}
	glow *= calm;
	heart *= calm;

	// ── 가장자리: 판정선. 밝은 심 + 안쪽으로 스미는 빛 ──
	float ew = (mode == 7 ? 0.030 : mix(0.016, 0.042, smoothstep(0.3, 0.7, fl.g))) * edge_w;
	float line = smoothstep(ew, ew * 0.35, abs(de - 0.03));
	float nick = mode == 7 ? 1.0 : mix(0.6, 1.0, smoothstep(0.28, 0.5, fl.b));
	if (mode == 7) {      // 룬: 안쪽에 얇은 둘째 줄 + 눈금
		float along_e = shape == 3 ? lp.x + lp.y : ang * reach;
		float tick = step(0.86, fract(along_e * 2.0)) * smoothstep(0.17, 0.16, de) * smoothstep(0.03, 0.05, de);
		line = max(line, max(smoothstep(0.014, 0.006, abs(de - 0.17)) * 0.7, tick * 0.8));
	}
	float seep = exp(-max(de, 0.0) * 5.5) * in_k + exp(min(de, 0.0) * 16.0) * (1.0 - in_k) * 0.5;
	float fuse = 1.0;
	if (mode == 5 && hold < 0.5) {     // 심지: 둘레를 따라 타들어 감
		float a01 = fract(ang / 6.2831853 + 0.25);
		fuse = mix(0.45, 1.0, smoothstep(0.0, 0.02, fill - a01));
		heart += smoothstep(0.035, 0.0, abs(a01 - fill)) * smoothstep(0.22, 0.0, abs(de)) * 2.0;
	}
	if (mode == 9 || mode == 19) {      // 물·기름: 붉은빛이 안으로 스미면 용암처럼 보인다 → 판정선만 남긴다
		seep *= mix(0.45, 0.12, hold);
	}
	float edge = line * nick * fuse;
	float breathe = 1.0 + hold * (0.12 * sin(TIME * 3.0 + seed) + 0.55 * beat);
	float cool = exp(-after * 9.0);           // 빛은 바로 꺼짐

	// 세상은 잿빛, 빛은 틈에만(그래픽 컨셉 대조표): 평소엔 낮게 타다가 때리기 직전에만 확 오른다
	// 넓은 자리일수록 안쪽 무늬를 더 가라앉힌다: 우두머리의 큰 자리가 화면을 붉게 덮어 정작 몸이 안 보였다(g1.3.473). 판정선 밝기는 그대로
	float low = mix(mix(0.52, 0.2, smoothstep(2.4, 4.5, shape == 3 ? half_w * 1.6 : reach)), 1.0, surge * surge);
	float g_all = (glow * grown + lead * (0.03 + glow * 0.9)) * in_k * low * (mode == 3 || mode == 4 ? 0.85 : 1.0 + 0.7 * surge) * breathe
		+ edge * (0.62 + 0.75 * surge) * mix(1.0, 0.85, hold) + seep * (0.085 + 0.26 * surge + 0.05 * hold) * breathe;
	float h_all = (heart * grown * in_k * low + edge * (0.34 + 0.42 * surge)) * breathe;
	vec3 lit = hot * g_all * 1.2 + core * h_all;
	lit *= cool * shown;

	float body = dark * in_k * mix(0.86, 1.0, grown);
	body = max(body, edge * 0.85) + seep * 0.10 * (1.0 - in_k);
	float gone = 1.0 - smoothstep(0.25, 1.0, after);
	ALBEDO = base;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	// 섞기가 '덮기'라 투명도가 낮은 곳의 빛은 그만큼 옅어진다 → 빛난 만큼 투명도를 올려 되돌림
	float lum = max(max(lit.r, lit.g), lit.b);
	float a_out = clamp(max(body * gone * shown, min(lum, 1.0) * 0.92), 0.0, 0.96);
	EMISSION = fx_space(lit) / max(a_out, 0.08) * smoothstep(0.0, 0.08, a_out);
	ALPHA = a_out;
}
