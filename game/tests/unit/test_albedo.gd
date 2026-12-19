extends TestCase
## 바탕색 시험(g1.3.81, knowledge/claude/야영지-그래픽-원인-기준서-v1.md 1장):
## 재질 바탕색이 석탄 수준(sRGB 중간 48)이라 빛을 받아도 무늬가 안 읽히던 것을 다시 막는다.
## 사진 질감 재질 = 질감 중간 밝기 × 곱색이 sRGB 70~200, 빛나지 않는 단색 = sRGB 45 이상(일부러 검은 것은 dark_ok).

const TEX_LO := 70.0
const TEX_HI := 200.0
const FLAT_LO := 45.0


func _final(tex: String, tint: Color) -> float:
	var st: Dictionary = EnvKit.albedo_stats().get(tex, {})
	var med := float(st.get("med", 0.0))
	var y := 0.2126 * EnvKit.to_lin(tint.r) + 0.7152 * EnvKit.to_lin(tint.g) + 0.0722 * EnvKit.to_lin(tint.b)
	return EnvKit.to_srgb(clampf(med * y, 0.0, 1.0)) * 255.0


func _srgb_luma(c: Color) -> float:
	var y := 0.2126 * EnvKit.to_lin(c.r) + 0.7152 * EnvKit.to_lin(c.g) + 0.0722 * EnvKit.to_lin(c.b)
	return EnvKit.to_srgb(y) * 255.0


func test_stats_cover_textures() -> void:
	var st := EnvKit.albedo_stats()
	check(st.size() >= 20, "albedo_stats.json이 있다(%d)" % st.size())
	for k: String in EnvKit.MATS:
		var d: Dictionary = EnvKit.MATS[k]
		var tex := str(d.get("uvtex", d.get("tex", ""))).trim_prefix("env:")
		if tex != "":
			check(st.has(tex), "%s의 질감 %s 밝기가 albedo_stats.json에 있다" % [k, tex])
			check(d.has("alb"), "%s에 바탕색 목표(alb)가 있다" % k)
	for k: String in EnvKit.GROUND:
		var g: Dictionary = EnvKit.GROUND[k]
		check(st.has(str(g["a"])) and st.has(str(g.get("b", g["a"]))), "바닥 %s 질감 밝기가 있다" % k)


func test_textured_mats_in_range() -> void:
	for k: String in EnvKit.MATS:
		var d: Dictionary = EnvKit.MATS[k]
		var tex := str(d.get("uvtex", d.get("tex", ""))).trim_prefix("env:")
		if tex == "":
			continue
		var v := _final(tex, EnvKit.mat_tint(d))
		between(v, TEX_LO, TEX_HI, "재질 %s 바탕색 중간값(sRGB)" % k)
		near(v, float(d["alb"]), 6.0, "재질 %s가 목표에 맞다" % k)


func test_ground_in_range() -> void:
	for k: String in EnvKit.GROUND:
		var g: Dictionary = EnvKit.GROUND[k]
		var t := EnvKit.ground_tints(g)
		between(_final(str(g["a"]), t[0]), TEX_LO - 10.0, TEX_HI, "바닥 %s A 바탕색" % k)
		between(_final(str(g.get("b", g["a"])), t[1]), TEX_LO - 10.0, TEX_HI, "바닥 %s B 바탕색" % k)


func test_flat_colors_not_coal() -> void:
	for k: String in EnvKit.MATS:
		var d: Dictionary = EnvKit.MATS[k]
		if not d.has("color") or d.has("emit") or d.has("shader") or bool(d.get("dark_ok", false)):
			continue
		check(_srgb_luma(d["color"]) >= FLAT_LO, "단색 재질 %s가 석탄처럼 어둡지 않다(%.0f)" % [k, _srgb_luma(d["color"])])


func test_model_tint_clamped() -> void:
	for stem: String in EnvKit.albedo_stats():
		var v := _final(stem, EnvKit.model_tint("_none", stem))
		between(v, EnvKit.MODEL_ALB_MIN - 3.0, EnvKit.MODEL_ALB_MAX + 3.0, "사진 질감 %s 모델 바탕색" % stem)
	for m: String in EnvKit.MODEL_ALB:
		check(float(EnvKit.MODEL_ALB[m]) >= 60.0, "모델 %s 목표가 60 이상" % m)


## g1.3.84: 큰길 포장 돌(road.gdshader)은 MATS 밖이라 g1.3.81에서 빠졌다(화면 바탕색 중간 51) — 목표로 맞춘 곱색을 쓴다.
func test_road_paving_albedo() -> void:
	between(MapView.ROAD_ALB, TEX_LO, 130.0, "큰길 포장 돌 바탕색 목표")
	near(_final("road_cobble", MapView.road_tint()), MapView.ROAD_ALB, 6.0, "큰길 포장 돌 곱색이 목표에 맞다")
