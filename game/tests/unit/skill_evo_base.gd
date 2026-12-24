extends TestCase
## 기술 진화·룬 변화 시험의 공용 칸(g1.3.353 — test_skill_evo가 혼자 4분이라 무기별 파일로 나눔, 합치기 쪽 부탁).
## 이 파일은 test_로 시작하지 않아 실행기가 따로 돌리지 않는다. test_skill_evo(첫 무기 셋 + 진화가 바꾸는 것) ·
## test_skill_evo_<무기>(새 무기 아홉, 무기마다 진화 48·룬 변화 60)가 이어받는다.
## 줄 원본: 시트 02 「기술_진화」·「기술_룬변화」 → tools/skills/evo_import.py → balance arts.*.evo·fam.

const CLASSES := ["berserker", "hunter", "mage"]
const KEYS := ["a", "b", "a2", "b2"]
const FAMS := ["ember", "blade", "frost", "bolt", "shadow"]


func _world(cid := "berserker", wid := "") -> World:
	var d := default_data()
	d.class_id = cid
	var w := World.new(d, 1, "test_open")
	if wid != "":
		w.set_weapon(wid)   # 새 무기(검과 방패 등)의 기술
	w.player.rune_regen = 0.0
	w.player.rune = w.player.rune_max
	return w


## [직업, 무기] 묶음(무기 "" = 첫 무기). 이어받는 파일이 자기 무기만 고른다.
func _sets_of(wanted: Array) -> Array:
	var out: Array = []
	var d := default_data()
	for cid: String in CLASSES:
		for wid: String in [""] + d.kits(cid).keys():
			if wid != "" and wid == d.default_weapon(cid):
				continue
			if wanted.has(wid) or (wid == "" and wanted.has("first")):
				out.append([cid, wid])
	return out


func _cmd(cursor: Vector2, key: StringName = &"") -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	if key != &"":
		c.presses[key] = true
	return c


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(seconds / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func _dummy(w: World, at: Vector2, hp := 50000.0) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	e.hp_max = hp
	e.hp = hp
	return e


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in evs:
		if e["kind"] == kind:
			out.append(e)
	return out


## 「다른 기술」이 된 변화(def.form)가 세운 장판의 모습 이름들.
func _forms(evs: Array[Dictionary]) -> Array:
	return _of(evs, &"zone_add").map(func(e: Dictionary) -> String: return str(e.get("form", ""))).filter(func(f: String) -> bool: return f != "")


func _stone(kind: String, val: float) -> Dictionary:
	return {"id": "t_" + kind, "kind": "rune_mod", "mod": kind, "val": val, "lv": 40}


## 기술을 W에 끼우고 진화 key(a·b = 랭크 3, a2·b2 = 랭크 5)와 돌을 입힌다.
func _form(w: World, id: String, key: String, stones := []) -> void:
	var g := w.player.growth
	w.player.equip_skill(&"skill_w", id)
	if key != "":
		g.evo[id] = key.substr(0, 1)
		if key.length() == 1:
			g.set_open_all(false)
			var def: Dictionary = w.player.skills[&"skill_w"]
			g.level = maxi(40, int(def.get("lv", 1)))   # 전직 둘째 기술(g1.3.289)은 레벨 45 + 그 갈래로 전직한 뒤
			g.path = str(def.get("path", ""))
			g.learned[id] = 3
	g.mods[id] = stones
	w.player.rebuild_skills()


## 앞줄 넷 + 둘레 여덟(써 보기 과녁).
func _targets(w: World, n_ring := 8) -> Array[Enemy]:
	var p := w.player.pos
	var out: Array[Enemy] = []
	for i in 4:
		out.append(_dummy(w, p + Vector2(2.5 + i * 2.6, (i % 2) * 0.5)))
	for i in n_ring:
		out.append(_dummy(w, p + Vector2.RIGHT.rotated(TAU * i / n_ring + 0.3) * 3.0))
	for e in out:
		e.add_wound(5, 10, 6.0)   # 쌍도끼: 상처 난 적만 치는 기술(상흔 개화·마지막 황혼)도 써 볼 수 있게(다른 무기는 상처를 안 씀)
	return out


func _skill_hits(evs: Array[Dictionary]) -> int:
	return _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["skill"] == &"skill_w").size()


func _arts(cid: String, wid := "") -> Dictionary:
	var out := {}
	var d := default_data()
	d.class_id = cid
	d.weapon_id = wid
	var pool := d.skill_pool(cid)
	for id: String in pool:
		if (pool[id] as Dictionary).has("evo"):
			out[id] = pool[id]
	return out


## 줄이 다 들어왔나: 진화 넷·룬 변화 다섯이 기술마다, 한 대 배 = 시트 피해 × 원래 합 ÷ 새 합. 돌려줌: [진화 줄 수, 룬 변화 줄 수].
func _check_rows(sets: Array) -> Array:
	var n_evo := 0
	var n_fam := 0
	for cw: Array in sets:
		var cid := str(cw[0])
		var arts := _arts(cid, str(cw[1]))
		for id: String in arts:
			var a: Dictionary = arts[id]
			for k: String in KEYS:
				var e: Dictionary = (a["evo"] as Dictionary).get(k, {})
				check(e.has("name") and e.has("hit_k") and int(e.get("rank", 0)) == (3 if k.length() == 1 else 5),
					"%s.%s %s: 이름·한 대 배·랭크" % [cid, id, k])
				if (e.get("def", {}) as Dictionary).has("form"):   # 「다른 기술」이 된 변화: 판정이 통째로 달라 합으로 견줄 수 없음 → 세기는 evo_bot으로 재서 적음
					check(float(e["hit_k"]) > 0.1 and float(e["hit_k"]) < 4.0 and ActorView.FORM_CLIPS.has(str((e["def"] as Dictionary)["form"])),
						"%s.%s %s: 바뀐 기술의 한 대 배와 제 몸동작" % [cid, id, k])
					n_evo += 1
					continue
				var want := float(e["mul"]) * float(e["sum0"]) / float(e["sum1"])
				check(absf(float(e["hit_k"]) - want) < 0.002, "%s.%s %s: 한 대 배 = 시트 피해 × 원래 합 ÷ 새 합" % [cid, id, k])
				n_evo += 1
			for f: String in FAMS:
				var r: Dictionary = (a["fam"] as Dictionary).get(f, {})
				check(r.has("eff") and r.has("when") and r.has("v"), "%s.%s %s: 룬 변화 줄" % [cid, id, f])
				n_fam += 1
	return [n_evo, n_fam]


## 줄마다 써 보기: 진화 모두 오류 없이 맞히고, 입힌 한 대 배가 그 줄 값.
func _cast_every_evo(sets: Array) -> void:
	for cw: Array in sets:
		var cid := str(cw[0])
		for id: String in _arts(cid, str(cw[1])):
			for k: String in KEYS:
				var w := _world(cid, str(cw[1]))
				_targets(w)
				_form(w, id, k)
				var sd: Dictionary = w.player.skills[&"skill_w"]
				var row: Dictionary = sd["evo"][k]
				check(absf(float(sd["dmg_k"]) - float(row["hit_k"])) < 1e-4 and sd["evo_name"] == row["name"],
					"%s.%s %s %s: 입힌 정의" % [cid, id, k, row["name"]])
				var c := _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w")
				c.attack_held = (sd.get("strikes", []) as Array).any(func(st: Dictionary) -> bool: return st.has("struck"))   # 쏘아 맞혀야 터지는 봉화: 평타도 누름
				var evs := _run(w, c, _cast_t(sd))
				check(_skill_hits(evs) > 0, "%s.%s %s %s: 써서 맞힘(%d)" % [cid, id, k, row["name"], _skill_hits(evs)])
				World.release_made()   # 판 하나에 ~23MB — 파일 끝까지 쥐고 있으면 메모리 한도를 넘음(g1.3.328)


## 룬 변화 모두: 그 계열 돌을 끼워 써 보면 오류 없이 맞힌다.
func _cast_every_fam(sets: Array) -> void:
	var mid := {"ember": 0.15, "blade": 0.2, "frost": 0.2, "bolt": 0.22, "shadow": 0.08}
	for cw: Array in sets:
		var cid := str(cw[0])
		for id: String in _arts(cid, str(cw[1])):
			for f: String in FAMS:
				var w := _world(cid, str(cw[1]))
				_targets(w)
				_form(w, id, "", [_stone(f, float(mid[f]))])
				var fr: Dictionary = w.player.skills[&"skill_w"]["fam_row"]
				check(str(fr.get("fam", "")) == f, "%s.%s %s: 룬 변화 줄 켜짐" % [cid, id, f])
				var evs := _run(w, _cmd(w.player.pos + Vector2(6.0, 0.0), &"skill_w"), _cast_t(w.player.skills[&"skill_w"]))
				check(_skill_hits(evs) > 0, "%s.%s %s %s: 써서 맞힘" % [cid, id, f, fr.get("name", "")])
				World.release_made()


## 써 보는 시간: 4초, 줄이 끝에 튕기는 기술(하늘을 매는 시위)은 줄이 풀릴 때까지, 만월 강림은 달이 내려앉을 때까지,
## 끝에만 쏘는 잔상(백 개의 그림자)은 장판이 끝날 때까지.
func _cast_t(sd: Dictionary) -> float:
	var t := 4.0
	for s: Dictionary in sd.get("strikes", []):
		if s.get("strings") is Dictionary:
			t = maxf(t, float(s.get("t", 0.5)) + float(s.get("time", 4.0)) + 0.4)
		if str(s.get("kind", "")) == "full_moon":   # 만월 강림: 달이 끝에 내려앉아야 크게 침(문자가 없으면 그 전엔 기둥 없음)
			t = maxf(t, float(s.get("t", 0.5)) + float(s.get("time", 8.0)) + 0.6)
		if s.get("ghosts") is Dictionary and float((s["ghosts"] as Dictionary).get("shot", {}).get("mul", 1.0)) <= 0.0:
			# 백 개의 그림자: 잔상은 겨누기만 하고 끝에 한꺼번에 쏨(4초 장판이 끝나야 맞음)
			t = maxf(t, float(s.get("t", 0.5)) + float(s.get("time", 4.0)) + 0.6)
	return t


# ------------------------------------------------------------------ 기본 판정 합(tools/skills/evo_import.py strike_sum와 같은 셈)

const WOUND_REF := 5.0   ## 쌍도끼 상처 셈 기준 수(balance kits.da.wounds.ref — evo_import.WOUND_REF)

func _one_sum(s: Dictionary, glyph_burst: float) -> float:
	var sh := str(s.get("shape", "circle"))
	if sh == "proj":
		var m := float(s.get("mul", 1.0))
		var per := m
		var b := int(s.get("bounce", 0))
		if b > 0:
			var bm := float(s.get("bounce_mul", 1.0))
			per = 0.0
			for k in b + 1:
				per += m * pow(bm, k)
		if bool(s.get("back", false)):
			per += float(s.get("back_mul", m))
		var hd: Dictionary = s.get("hold", {})
		if not hd.is_empty():
			per += float(hd.get("mul", 0.0)) * floorf(float(hd["t"]) / float(hd["tick"]) + 1e-6) + float(hd.get("end_mul", 0.0))
		var tp: Dictionary = s.get("then_proj", {})
		if not tp.is_empty():
			per += float(tp.get("mul", 0.0)) + float(tp.get("explode_mul", 0.0))
		if s.get("on_hit_pop") is Dictionary:
			per += float(s["on_hit_pop"]["mul"])
		if s.get("sky_rain") is Dictionary:
			per += float(s["sky_rain"]["mul"])
		var stq: Variant = s.get("star")   # 샛별 터짐(+ 초신성)
		while stq is Dictionary:
			per += float((stq as Dictionary).get("mul", 1.0))
			stq = (stq as Dictionary).get("then")
		if s.get("hop_pop") is Dictionary:
			per += float(s["hop_pop"]["mul"]) * (b + 1)
		var tz: Dictionary = s.get("trail_z", {})
		if not tz.is_empty() and float(tz.get("mul", 0.0)) > 0.0:
			per += float(tz["mul"]) * floorf(float(tz["t"]) / float(tz.get("tick", 0.5)) + 1e-6)
		if s.has("retrace"):
			per *= 1.0 + float(s["retrace"])
		if s.has("rehit"):
			per *= 1.0 + float(s["rehit"])
		if s.has("split_hop"):
			per = m + 2.0 * (per - m)
		if s.get("catch") is Dictionary:
			per += float((s["catch"] as Dictionary).get("mul", 0.0))
		var cnt := float(s.get("count", 1))
		if float(s.get("spread", 0.0)) > 300.0:   # 둘레 사방으로 흩는 살(330° 이상): 한 적에 한 발
			cnt = 1.0
		if s.get("seek_spread") is Dictionary:
			var ss: Dictionary = s["seek_spread"]
			cnt = cnt if bool(ss.get("one", false)) else minf(cnt, float(ss.get("max", 3)))
		return per * cnt
	if sh == "zone":
		if s.get("snap") is Dictionary:
			var sp: Dictionary = s["snap"]
			var t0 := float(sp.get("mul", 1.0)) * float(s.get("n_ref", 1)) * (2.0 if sp.get("revive") is Dictionary else 1.0)
			if s.get("rewind") is Dictionary:
				t0 += float(s["rewind"]["mul"])
			if sp.get("linger") is Dictionary:
				var lg: Dictionary = sp["linger"]
				t0 += float(lg["mul"]) * floorf(float(lg["t"]) / float(lg["tick"]) + 1e-6)
			if sp.get("then") is Dictionary:
				t0 += float(sp["then"].get("mul", 1.0))
			return t0
		var t := _hx_zone(s)
		if float(s.get("tick", 0.0)) > 0.0 and float(s.get("mul", 0.0)) > 0.0 and not (s.get("wind") is Dictionary):
			t += float(s["mul"]) * floorf(minf(float(s["time"]), float(s.get("burn", s["time"]))) / float(s["tick"]) + 1e-6)
		if str(s.get("glyph", "")) != "":
			t += glyph_burst
			var bu: Dictionary = s.get("burst", {})
			if bu.get("spike") is Dictionary:
				t += float(bu["spike"]["mul"])
			if bu.get("ring") is Dictionary:
				t += float(bu["ring"]["mul"])
			if bu.get("pillar") is Dictionary:
				var pl: Dictionary = bu["pillar"]
				t += float(pl["mul"]) * floorf(float(pl["t"]) / float(pl["tick"]) + 1e-6)
		if s.get("link_fire") is Dictionary and not bool((s["link_fire"] as Dictionary).get("ov", false)):
			var lf: Dictionary = s["link_fire"]
			t += float(lf["mul"]) * floorf(minf(float(s["time"]), float(s.get("burn", s["time"]))) / float(lf["tick"]) + 1e-6)
		if s.get("jolt") is Dictionary:
			t += float(s["jolt"]["mul"])
		if s.get("staff") is Dictionary:
			t += _staff_sum(s, s["staff"])
		if s.get("wall") is Dictionary:   # 천벽: 쏟아짐 n번
			t += float(((s["wall"] as Dictionary).get("shatter", {}) as Dictionary).get("mul", 0.0)) * float((s["wall"] as Dictionary).get("n", 3))
		if s.get("posts") is Dictionary:   # 돌기둥 처형장: 기둥마다 깨지며 한 번
			t += float(((s["posts"] as Dictionary).get("shatter", {}) as Dictionary).get("mul", 0.0)) * float(((s["posts"] as Dictionary).get("pts", []) as Array).size())
		if s.get("strings") is Dictionary:   # 하늘을 매는 시위
			var sg: Dictionary = s["strings"]
			t += float(sg["mul"]) * float(sg.get("max", 8))
			if float(sg.get("auto", 0.0)) > 0.0:
				t += float(sg["mul"]) * floorf(float(s["time"]) / float(sg["auto"]) + 1e-6)
			t += float((sg.get("snap", {}) as Dictionary).get("mul", 0.0))
			if sg.get("final") is Dictionary:
				t += float(sg["final"]["mul"])
		var ec: Dictionary = s.get("echo_combo", {})
		if int(ec.get("n_ref", 0)) > 0:   # 쌍도끼 광란의 장단: 평타 n_ref번(큰 울림은 big_every마다)
			var en := int(ec["n_ref"])
			var nb := en / int(ec.get("big_every", 9999))
			t += float(ec["mul"]) * float(en - nb) + float((ec.get("big", {}) as Dictionary).get("mul", 0.0)) * float(nb)
		t += float((s.get("tick_q", {}) as Dictionary).get("per_wound", 0.0)) * WOUND_REF   # 긴 저녁: 틱이 상처를 터뜨림
		if s.get("end_hit") is Dictionary:
			var eh: Dictionary = s["end_hit"]
			t += float(eh["mul"]) * (float(ec.get("n_ref", 1)) if bool(eh.get("per_beat", false)) else 1.0) + float(eh.get("per_wound", 0.0)) * WOUND_REF
			if eh.get("hand") is Dictionary:
				t += float(eh["hand"]["mul"])
		if s.get("end_zone") is Dictionary:
			var ez: Dictionary = s["end_zone"]
			if float(ez.get("tick", 0.0)) > 0.0:
				t += float(ez.get("mul", 0.0)) * floorf(minf(float(ez["time"]), float(ez.get("burn", ez["time"]))) / float(ez["tick"]) + 1e-6)
			if str(ez.get("glyph", "")) != "":
				t += glyph_burst
		if int(s.get("count", 1)) > 1:
			t *= float(s["count"])
		return t
	if sh == "ring_wave":
		return float(s.get("mul", 1.0))
	if sh == "lanterns":
		if s.get("merge") is Dictionary:
			return float(s["merge"].get("mul", 0.0)) + float(s["merge"].get("explode_mul", 0.0))
		var ln := float(s.get("n", 24))
		return float(s["mul"]) * (ln if bool(s.get("one", false)) else minf(ln, float(s.get("max", 8))))
	if sh == "beam":
		var bt := float(s.get("open_mul", 0.0)) + float(s["mul"]) * floorf(float(s["time"]) / float(s["tick"]) + 1e-6)
		if s.get("sun") is Dictionary:
			bt += float(s["sun"].get("mul", 0.0)) + float(s["sun"].get("explode_mul", 0.0))
		return bt
	if sh == "hops":
		var ht := float(s["mul"]) * float(s["n"]) + float((s.get("end", {}) as Dictionary).get("mul", 0.0))
		if s.get("linger") is Dictionary:
			ht += float(s["linger"]["mul"]) * floorf(float(s["linger"]["time"]) / float(s["linger"]["tick"]) + 1e-6)
		if s.get("rain") is Dictionary:
			ht += float(s["rain"]["mul"]) * float(s["n"])
		return ht
	if sh == "sentence":
		var stt := float(s["mul"]) * floorf(float(s["time"]) / float(s["cd"]) + 1e-6) + float((s.get("end", {}) as Dictionary).get("mul", 0.0))
		if s.get("slam") is Dictionary:
			stt += float(s["slam"]["mul"])
		return stt
	if sh == "letters":
		var lt := float(s["wave"]["mul"]) * float((s.get("waves", [1, 1, 1, 1]) as Array).size())
		if s.get("one") is Dictionary:
			return lt + float(s["one"]["mul"])
		var ld: Dictionary = s["letter"]
		return lt + float(ld["mul"]) * minf(float(s["n"]), float(ld.get("cap", 3))) * (2.0 if s.get("again") is Dictionary else 1.0)
	if sh == "storm":   # 멸망의 화살비
		var wv: Dictionary = s.get("wave", {})
		var pl2: Dictionary = s.get("pillars", {})
		var st2 := float(wv.get("mul", 0.0)) * float(wv.get("n", 1)) + float(pl2.get("mul", 0.0)) * float(pl2.get("n", 0))
		if s.get("linger") is Dictionary:
			var lg2: Dictionary = s["linger"]
			st2 += float(lg2["mul"]) * floorf(float(lg2["time"]) / float(lg2["tick"]) + 1e-6)
		if s.get("final") is Dictionary:
			st2 += float(s["final"]["mul"])
		return st2
	if sh == "wake_fires":
		var wm := float(s.get("mul", 3.0))
		if s.get("merge") is Dictionary:
			var mg: Dictionary = s["merge"]
			return wm * (1.0 + float(mg.get("per_fire", 0.35))) + float((mg.get("pop", {}) as Dictionary).get("mul", 0.0))
		var wt := wm * 2.0 + float((s.get("pillar", {}) as Dictionary).get("mul", 0.0))
		if bool(s.get("back", false)):
			wt += float(s.get("back_mul", wm)) * 2.0
		if s.get("scorch") is Dictionary:
			var sc: Dictionary = s["scorch"]
			wt += float(sc.get("mul", 0.0)) * floorf(float(sc["time"]) / float(sc.get("tick", 0.5)) + 1e-6)
		return wt
	var tt := float(s.get("mul", 1.0)) + float(s.get("per_wound", 0.0)) * WOUND_REF   # 쌍도끼 상처 터뜨림(셈 기준 상처 수)
	if s.get("crack") is Dictionary:   # 천 개의 상처: 남긴 상처마다 금이 한 번씩
		tt += float(s["crack"]["mul"]) * float(1 + int(s.get("wound_add", 0)))
	var q: Variant = s.get("then")
	while q is Dictionary:
		tt += float((q as Dictionary).get("mul", 1.0)) + float((q as Dictionary).get("per_wound", 0.0)) * WOUND_REF
		q = (q as Dictionary).get("then")
	return tt


## evo_import.staff_sum 옮김: 탑·달·벼락 문자.
func _staff_sum(z: Dictionary, st: Dictionary) -> float:
	var t := 0.0
	var tm := float(z.get("time", 8.0))
	if st.get("sweep") is Dictionary:
		var sw: Dictionary = st["sweep"]
		if bool(sw.get("aim", false)):
			t += float(sw["mul"]) * floorf(tm / float(sw.get("every", 1.0)) + 1e-6)
		else:
			t += float(sw["mul"]) * float(sw.get("n", 1)) * floorf(tm * float(sw.get("speed", 90.0)) / 360.0 + 1e-6)
	if st.get("echo") is Dictionary:
		t += float(st["echo"]["mul"]) * float(st["echo"].get("max", 6))
	if st.get("pulse") is Dictionary:
		t += float(st["pulse"]["mul"]) * floorf(tm / float(st["pulse"].get("every", 2.0)) + 1e-6)
	if st.get("moon") is Dictionary:
		var mo: Dictionary = st["moon"]
		t += float(mo["mul"]) * float(mo.get("max", 4))
		if float(mo.get("auto", 0.0)) > 0.0:
			t += float(mo["mul"]) * floorf(tm / float(mo["auto"]) + 1e-6)
	if st.get("jolts") is Dictionary:
		var jl: Dictionary = st["jolts"]
		t += float(jl["mul"]) * floorf(minf(tm, float(jl.get("time", tm))) / float(jl["every"]) + 1e-6)
	if st.get("fall") is Dictionary:
		t += float(st["fall"]["mul"])
	if st.get("shards") is Dictionary:
		var sh: Dictionary = st["shards"]
		t += float(sh["mul"]) * minf(float(sh.get("count", 8)), float((sh.get("seek_spread", {}) as Dictionary).get("max", 3)))
	return t


## 쌍석궁 장판(evo_import.hx_zone_sum과 같게): 잔상 · 유탄 · 별 · 끝 탄 · 훑은 자리 · 바람(단계마다 틱).
func _hx_zone(s: Dictionary) -> float:
	var t := 0.0
	if s.get("ghosts") is Dictionary:
		var gh: Dictionary = s["ghosts"]
		var en: Dictionary = gh.get("end", {})
		var times := 1.0 + (1.0 if bool(en.get("swap", false)) else 0.0) + (1.0 if float(en.get("again", 0.0)) > 0.0 else 0.0)
		t += (float((gh.get("shot", {}) as Dictionary).get("mul", 0.0)) + float(en.get("mul", 0.0)) * times) * float(gh["max"])
		if gh.get("end_dash") is Dictionary:
			t += float(gh["end_dash"]["mul"])
	if s.get("hops") is Dictionary:
		for m: Variant in s["hops"]["muls"]:
			t += float(m)
	if s.get("stars") is Dictionary:
		var st: Dictionary = s["stars"]
		t += float(st["pop"]["mul"]) + float((st.get("flash", {}) as Dictionary).get("mul", 0.0)) + float((st.get("fall", {}) as Dictionary).get("mul", 0.0))
	if s.get("end_proj") is Dictionary:
		var ep: Dictionary = s["end_proj"]
		t += float(ep["mul"]) * (1.0 if float(ep.get("spread", 0.0)) > 300.0 else float(ep.get("count", 1)))
	if s.get("sweep_pop") is Dictionary:
		t += float(s["sweep_pop"]["mul"]) * float((s["sweep_pop"] as Dictionary).get("max", 5))
	if s.get("wind") is Dictionary:
		var wd: Dictionary = s["wind"]
		var nt := int(floorf(float(s["time"]) / float(s["tick"]) + 1e-6))
		var ms: Array = wd["muls"]
		for k in nt:
			t += float(ms[mini(int(float(k) * float(s["tick"]) / float(wd["stage_t"])), 2)])
		var bm: Array = wd["burst"]["muls"]
		t += float(bm[bm.size() - 1])
		if wd.get("trail") is Dictionary:
			var tr: Dictionary = wd["trail"]
			t += float(tr["mul"]) * floorf(float(tr["t"]) / float(tr.get("tick", 0.5)) + 1e-6)
	return t


func _strike_sum(d: Dictionary, glyph_burst: float) -> float:
	var st: Array = d.get("strikes", [])
	if str(d.get("shape", "")) == "spin":
		var s0: Dictionary = st[0]
		var ticks := floorf((float(d["time"]) - float(d.get("first", 0.08))) / float(s0.get("gap", d["tick"])) + 1e-6) + 1.0   # gap = 한 적은 gap초마다 한 번
		var tot := ticks * float(s0.get("mul", 1.0))
		for i in range(1, st.size()):
			tot += float((st[i] as Dictionary).get("mul", 1.0))
		return tot
	var t := 0.0
	var thorn := 0.0
	var last := 0.0
	for s: Dictionary in st:
		if bool(s.get("ext_only", false)):   # 늘어난 동안만 나가는 판정: 합에 안 넣음
			continue
		var sn: Dictionary = s.get("snap", {})
		thorn = maxf(thorn, float((sn.get("thorn", {}) as Dictionary).get("mul", 0.0)))   # 가시: 한 적에 한 번
		if float(s.get("last_k", 0.0)) > 0.0:   # 도화선 마지막 뇌관은 last_k배
			last = float(sn["mul"]) * (float(s["last_k"]) - 1.0)
		if str(s.get("shape", "")) == "zig":   # 꺾어 달린 길: 마디마다 + 번개의 별
			var zn := float((d.get("zig", {}) as Dictionary).get("n", 3))
			t += float(s.get("mul", 1.0)) * zn + float((s.get("star", {}) as Dictionary).get("mul", 0.0)) * maxf(zn - 1.0, 0.0)
			continue
		t += _one_sum(s, glyph_burst)
	return t + thorn + last


## 기본 판정이 바뀌면(밸런스 스레드가 배수를 고치면) 진화 한 대 배도 다시 셈해야 한다 —
## 저장된 sum0 = 지금 기본 판정의 합이 아니면 떨어짐(g1.3.293, 12-23 진화 39줄이 시트 약속과 어긋났던 것).
## 고치는 법: game/에서 python3 tools/skills/evo_import.py
func _check_sum0(sets: Array) -> void:
	var gb := float((default_data().balance["classes"]["mage"] as Dictionary).get("glyph", {}).get("burst_mul", 2.4))
	for cw: Array in sets:
		var cid := str(cw[0])
		var d := default_data()
		var want_w := str(cw[1]) if str(cw[1]) != "" else d.default_weapon(cid)
		var aw := d.art_weapons(cid)
		var arts: Dictionary = d.balance["classes"][cid]["arts"]
		for id: String in arts:
			if id.begins_with("_") or not (arts[id] is Dictionary) or not (arts[id] as Dictionary).has("evo") or str(aw.get(id, "")) != want_w:
				continue
			var base: Dictionary = (arts[id] as Dictionary).duplicate(true)
			var now := _strike_sum(base, gb)
			for k: String in KEYS:
				var e: Dictionary = (base["evo"] as Dictionary).get(k, {})
				if (e.get("def", {}) as Dictionary).has("form"):
					continue
				check(absf(float(e.get("sum0", -1.0)) - now) < 0.01,
					"%s.%s %s: 저장된 원래 합 %.3f = 지금 기본 판정 합 %.3f (다르면 evo_import.py를 다시 돌릴 것)" % [cid, id, k, float(e.get("sum0", -1.0)), now])
