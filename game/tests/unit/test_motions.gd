extends TestCase
## 대검 열쇠 자세 동작(g1.3.50, data/motions.json → MotionLib → MotionRig.sample):
## 모든 동작이 읽히고, 열쇠 시간이 앞으로만 가고, 뽑은 자세 값이 유한하고, 칼 방향은 단위 길이인지.


func test_all_motions_build() -> void:
	MotionLib.load_all()
	var names := MotionLib.names()
	check(names.size() > 0, "동작이 하나 이상 있다")
	check(MotionLib.has("guard_idle") and MotionLib.has("guard_walk"), "서기·걷기 겨눔 동작이 있다")
	for n: String in names:
		var m := MotionLib.get_motion(n)
		var keys: Array = m["keys"]
		check(keys.size() >= 2, "%s: 열쇠가 두 개 이상" % n)
		var prev := -1.0
		var ordered := true
		for k: Dictionary in keys:
			ordered = ordered and float(k["t"]) > prev
			prev = float(k["t"])
		check(ordered, "%s: 열쇠 시간이 앞으로만 간다" % n)
		check(float(m["length"]) > 0.0, "%s: 길이가 0보다 크다" % n)


func test_sample_is_finite_and_blade_unit() -> void:
	MotionLib.load_all()
	for n: String in MotionLib.names():
		var m := MotionLib.get_motion(n)
		var ok := true
		var unit := true
		for i in 25:
			var t := float(m["length"]) * float(i) / 24.0
			var p := MotionRig.sample(m, t)
			for f: String in MotionRig.FIELDS_VEC:
				var v: Vector3 = p[f]
				ok = ok and v.is_finite()
			for f: String in MotionRig.FIELDS_NUM:
				ok = ok and is_finite(float(p[f]))
			unit = unit and absf((p["blade"] as Vector3).length() - 1.0) < 1e-3
		check(ok, "%s: 뽑은 자세 값이 모두 유한" % n)
		check(unit, "%s: 칼 방향은 단위 길이" % n)


func test_loop_wraps() -> void:
	var m := MotionLib.get_motion("guard_idle")
	var a := MotionRig.sample(m, 0.3)
	var b := MotionRig.sample(m, 0.3 + float(m["length"]))
	check((a["grip"] as Vector3).is_equal_approx(b["grip"]), "되풀이 동작은 길이만큼 지나면 같은 자세")


## g1.3.107: 평타 열쇠 자세는 규칙 시간과 1:1 — hit 열쇠 = 준비(windup), 길이 = 준비 + 판정 + 마무리(어긋나면 칼이 앞을 지나기 전에 맞는다).
func test_combo_motions_match_rules() -> void:
	MotionLib.load_all()
	var hits: Array = default_data().section("combo")["hits"]
	for i in ActorView.COMBO_MOTIONS.size():
		var name := str(ActorView.COMBO_MOTIONS[i])
		check(MotionLib.has(name), "%s 동작이 있다" % name)
		var m := MotionLib.get_motion(name)
		var h: Dictionary = hits[i]
		check(absf(MotionLib.mark_time(m, "hit") - float(h["windup"])) < 0.005, "%s: hit 열쇠 = 준비 %.2f초" % [name, float(h["windup"])])
		var total := float(h["windup"]) + float(h["active"]) + float(h["recovery"])
		check(absf(float(m["length"]) - total) < 0.005, "%s: 길이 = 준비 + 판정 + 마무리 %.2f초" % [name, total])


## g1.3.107: 동작 바꿈 섞기 — 바뀐 순간 자세가 튀지 않고, 섞기 시간이 지나면 새 동작 그대로.
func test_motion_crossfade_no_pop() -> void:
	MotionLib.load_all()
	var a := MotionLib.get_motion("slash_1")
	var b := MotionLib.get_motion("guard_idle")
	var pa := MotionRig.sample(a, 0.3)
	var pb := MotionRig.sample(b, 0.0)
	var mid := MotionRig._mix(pa, pb, 0.0)
	check((mid["grip"] as Vector3).is_equal_approx(pa["grip"]), "섞기 0 = 앞 동작 자세")
	var end := MotionRig._mix(pa, pb, 1.0)
	check((end["grip"] as Vector3).is_equal_approx(pb["grip"]), "섞기 1 = 새 동작 자세")
	var sa := pa.duplicate()
	sa["spin"] = 350.0
	var sb := pb.duplicate()
	sb["spin"] = 0.0
	var half := MotionRig._mix(sa, sb, 0.5)
	check(absf(float(half["spin"]) - (-5.0)) < 0.01, "몸째 돌기는 가까운 쪽으로 섞는다(350° → 0°는 10°만)")
