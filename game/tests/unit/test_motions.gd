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


## g1.3.111: 평타 작가 동작의 박자(감기 빠르게·정점 버팀·휘두름) — 시작에서 칼이 앞을 지나는 순간까지의 실제 시간 = 규칙의 준비 시간
## (어긋나면 칼이 앞을 지나기 전·후에 맞는다). 1·2타는 한 손, 3타는 두 손.
func test_combo_clips_match_rules() -> void:
	var hits: Array = default_data().section("combo")["hits"]
	check(ActorView.COMBO_CLIPS.size() == hits.size(), "평타 동작 수 = 규칙 타 수")
	for i in ActorView.COMBO_CLIPS.size():
		var c: Dictionary = ActorView.COMBO_CLIPS[i]
		var t := ActorView.clip_real_time(c, float(c["from"]), float(c["hit"]))
		check(absf(t - float(hits[i]["windup"])) < 0.015, "%s: 시작→칼 지남 %.3f초 = 준비 %.2f초" % [c["anim"], t, float(hits[i]["windup"])])
		check(float(c["from"]) < float(c["hit"]), "%s: 시작 < 칼 지남" % c["anim"])
	check(bool(ActorView.COMBO_CLIPS[0]["one_hand"]) and bool(ActorView.COMBO_CLIPS[1]["one_hand"]), "1·2타 한 손")
	check(not bool(ActorView.COMBO_CLIPS[2]["one_hand"]), "3타 두 손")



## g1.3.128: 스킬 동작(작가 동작) — 칼이 맞는 순간이 규칙의 판정 순간(strikes[0].t)과 맞는다. 회오리는 한 바퀴 구간을 되풀이.
func test_skill_clips_match_rules() -> void:
	var skills: Dictionary = default_data().section("skills")
	for key: StringName in ActorView.SKILL_CLIPS:
		var c: Dictionary = ActorView.SKILL_CLIPS[key]
		check(skills.has(str(key)), "%s: 규칙에 있는 스킬" % key)
		if c.has("loop"):
			check(float(c["loop"][0]) < float(c["loop"][1]), "%s: 되풀이 구간" % key)
			check(float(c.get("until", 99.0)) <= 0.0, "%s: 끝나면 바로 걷기(되풀이 멈춤)" % key)
			continue
		var t := ActorView.clip_real_time(c, float(c["from"]), float(c["hit"]))
		var st := float(skills[str(key)]["strikes"][0]["t"])
		check(absf(t - st) < 0.015, "%s: 시작→맞음 %.3f초 = 판정 %.2f초" % [key, t, st])

## g1.3.107: 동작 바꿈 섞기 — 바뀐 순간 자세가 튀지 않고, 섞기 시간이 지나면 새 동작 그대로.
func test_motion_crossfade_no_pop() -> void:
	MotionLib.load_all()
	var a := MotionLib.get_motion("execute")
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
