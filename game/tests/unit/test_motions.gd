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
