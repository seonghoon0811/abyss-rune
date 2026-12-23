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



## g1.3.117: 스킬 동작(작가 동작) — 칼이 맞는 순간이 규칙의 판정 순간(strikes[0].t)과 맞는다. 회오리는 한 바퀴 구간을 되풀이.
func test_skill_clips_match_rules() -> void:
	var d := default_data()
	d.class_id = "berserker"
	var skills: Dictionary = d.skill_pool()   # g1.3.178: 동작은 칸이 아니라 기술 id로
	for wid: String in d.kits():   # g1.3.324: 몸 기술은 쥔 무기 것만 나오므로 무기마다 쥐어 보고 모은다
		d.weapon_id = wid
		skills.merge(d.skill_pool())
	for key: StringName in ActorView.SKILL_CLIPS:
		var c: Dictionary = ActorView.SKILL_CLIPS[key]
		check(skills.has(str(key)), "%s: 규칙에 있는 기술" % key)
		if c.has("loop"):
			check(float(c["loop"][0]) < float(c["loop"][1]), "%s: 되풀이 구간" % key)
			check(float(c.get("until", 99.0)) <= 0.0, "%s: 끝나면 바로 걷기(되풀이 멈춤)" % key)
			continue
		var t := ActorView.clip_real_time(c, float(c["from"]), float(c["hit"]))
		if c.get("then") is Dictionary:   # 버티다 받아치기(E): 앞 동작 길이 + 이어 동작의 맞는 순간
			var nx: Dictionary = c["then"]
			t += ActorView.clip_real_time(nx, float(nx["from"]), float(nx["hit"]))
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


## g1.3.114: 길잡이·점등사 평타 동작 — 시작→놓는 순간 실제 시간 = 규칙 windup, 스킬 동작 = 첫 판정 시간, 동작이 묶음에 있음.
func test_class_clips_match_rules() -> void:
	var lib := CharacterModel._hero_library()
	for cid: String in ["hunter", "mage"]:
		var d := default_data()
		d.class_id = cid
		var hits: Array = d.section("combo")["hits"]
		var clips := ActorView.combo_clips(cid)
		check(clips.size() == hits.size(), "%s 평타 동작 수 = 규칙 타 수" % cid)
		for i in clips.size():
			var c: Dictionary = clips[i]
			var t := ActorView.clip_real_time(c, float(c["from"]), float(c["hit"]))
			check(absf(t - float(hits[i]["windup"])) < 0.015, "%s %d타 %s: 시작→놓음 %.3f초 = 준비 %.2f초" % [cid, i + 1, c["anim"], t, float(hits[i]["windup"])])
			check(lib.has_animation(StringName(str(c["anim"]))), "%s 동작 %s 있음" % [cid, c["anim"]])
			if c.has("chain"):   # g1.3.188 연사 판(set에서 시작)
				check(lib.has_animation(StringName(str(c["chain"]))), "%s 연사 동작 %s 있음" % [cid, c["chain"]])
			if c.has("then"):
				check(lib.has_animation(StringName(str(c["then"]))), "%s 이어 동작 %s 있음" % [cid, c["then"]])
		var skills: Dictionary = d.skill_pool(cid)
		for wid: String in d.kits(cid):   # 12-23 쌍석궁: 무기마다 쥐어 보고 기술을 모은다
			d.weapon_id = wid
			skills.merge(d.skill_pool(cid))
		d.weapon_id = ""
		var sc: Dictionary = ActorView.CLASS_CLIPS[cid]["skills"]
		for key: StringName in sc.keys():
			var c: Dictionary = sc[key]
			check(skills.has(str(key)), "%s %s: 규칙에 있는 기술" % [cid, key])
			var first := float((skills[str(key)]["strikes"] as Array)[0]["t"])
			var t := ActorView.clip_real_time(c, float(c["from"]), float(c["hit"]))
			check(absf(t - first) < 0.03, "%s %s: 동작 %.3f초 = 첫 판정 %.2f초" % [cid, key, t, first])
			check(lib.has_animation(StringName(str(c["anim"]))), "%s %s 동작 %s 있음" % [cid, key, c["anim"]])
			if c.has("chain"):
				check(lib.has_animation(StringName(str(c["chain"]))), "%s %s 연사 동작 %s 있음" % [cid, key, c["chain"]])


## 12-23(성훈 님 「저 모션인 채로 멈추고 앞으로 공중부양하듯이 날아가는데」): 되풀이 동작이 끝에 닿아 멈추면 몸이 그 자세로 굳어
## 미끄러진다(회리 b_whirl 0.767초 < 되풀이 끝 0.77초). 장 빠르기 10~144장마다 되감기가 늘 동작 끝보다 먼저 오는지 흉내 내 본다.
func test_loop_clips_never_run_out() -> void:
	var lib := CharacterModel._hero_library()
	var loops := {}
	for key: StringName in ActorView.SKILL_CLIPS:
		if ActorView.SKILL_CLIPS[key].has("loop"):
			loops["berserker " + str(key)] = ActorView.SKILL_CLIPS[key]
	for cid: String in ["hunter", "mage"]:
		var sc: Dictionary = ActorView.CLASS_CLIPS[cid]["skills"]
		for key: StringName in sc:
			if sc[key].has("loop"):
				loops[cid + " " + str(key)] = sc[key]
	check(loops.size() >= 4, "되풀이 동작이 있음(회리 무리 넷 이상)")
	for name: String in loops:
		var c: Dictionary = loops[name]
		var a := lib.get_animation(StringName(str(c["anim"])))
		check(a != null, "%s: 동작 %s 있음" % [name, c["anim"]])
		if a == null:
			continue
		var length := a.length
		for fps: int in [10, 20, 25, 30, 60, 144]:
			var dt := 1.0 / float(fps)
			var le := ActorView.loop_end(c, length, dt)
			check(le > float(c["loop"][0]) + 0.2, "%s %d장: 되풀이 구간이 0.2초보다 김(%.3f)" % [name, fps, le])
			var pos := float(c["loop"][0])
			var ran_out := false
			for f in int(3.0 * fps):   # 3초 = 가장 긴 회오리보다 김
				pos += dt * ActorView.clip_rate(c, pos)
				if pos >= length:
					ran_out = true
					break
				if pos >= le:
					pos = float(c["loop"][0]) + fmod(pos - float(c["loop"][0]), maxf(le - float(c["loop"][0]), 0.05))
			check(not ran_out, "%s %d장: 동작 끝(%.3f초)에 닿기 전에 되감음" % [name, fps, length])
