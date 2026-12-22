extends TestCase
## 전직(g1.3.289, 시트 02 「전직」 24갈래 → balance growth.paths): 레벨 15에 대표 기술을 배우면 그 갈래로 전직 · 다른 갈래 기술은 막힘 ·
## 레벨 45 둘째 기술은 대표 기술 뒤 · 야영지 단련 되돌리기로 바꿈 · 저장.
## 대검 전직 기술 넷(화톳지기 잿불 제단·겁화, 가름꾼 일도양단·천지 양단)의 규칙과 판정. 동작은 빌려 씀(연출 전) — 판정 박자만 잰다.


func _data(cid: String) -> GameData:
	var d := default_data()
	d.class_id = cid
	return d


func _world(cid := "berserker") -> World:
	var w := World.new(_data(cid), 1, "test_open")
	w.player.rune_regen = 0.0
	w.player.rune = w.player.rune_max
	return w


func _grow(cid := "berserker") -> Growth:
	var g := Growth.new(default_data().balance["growth"], cid)
	g.set_open_all(false)
	return g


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


func _hits_on(evs: Array[Dictionary], e: Enemy) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in evs:
		if ev["kind"] == &"hit" and int(ev.get("id", -1)) == e.id:
			out.append(ev)
	return out


func _art(id: String) -> Dictionary:
	return _data("berserker").skill_pool("berserker").get(id, {})


## 갈래 표 24개: 이름·무기·직업·레벨 15/45, 무기가 게임에 있는 갈래(대검)는 대표·둘째 기술이 그 직업 기술 목록에 있고 path·adv가 맞다.
func test_path_table() -> void:
	var g := _grow()
	var paths: Dictionary = g.cfg.get("paths", {})
	check(paths.size() == 24, "갈래 24 (%d)" % paths.size())
	var per := {}
	for pid: String in paths:
		var pd: Dictionary = paths[pid]
		check(str(pd.get("name", "")) != "" and str(pd.get("weapon", "")) != "", "%s: 이름·무기" % pid)
		check(int(pd.get("lv1", 0)) == 15 and int(pd.get("lv2", 0)) == 45, "%s: 레벨 15·45" % pid)
		check(pid.begins_with(str(pd["weapon"]) + "."), "%s: id 앞이 무기" % pid)
		per[str(pd["weapon"])] = int(per.get(str(pd["weapon"]), 0)) + 1
	for wpn: String in per:
		check(int(per[wpn]) == 2, "무기 %s: 갈래 둘 (%d)" % [wpn, per[wpn]])
	check(per.size() == 12, "무기 열둘 (%d)" % per.size())
	var pool := _data("berserker").skill_pool("berserker")
	for pid: String in ["gs.hwatotjigi", "gs.gareumkkun"]:
		var pd: Dictionary = paths[pid]
		for n: int in [1, 2]:
			var aid := str(pd["adv%d" % n])
			check(pool.has(aid), "%s adv%d = %s 가 파수꾼 기술에 있음" % [pid, n, aid])
			var a: Dictionary = pool.get(aid, {})
			check(str(a.get("path", "")) == pid and int(a.get("adv", 0)) == n, "%s: path·adv 맞음" % aid)
			check(int(a.get("lv", 0)) == (15 if n == 1 else 45), "%s: 레벨 %d" % [aid, 15 if n == 1 else 45])


## 고르기·막기·되돌리기·저장.
func test_path_choose_block_reset_save() -> void:
	var g := _grow()
	var hw := _art("hwatotbul")
	var dl := _art("deulbul")
	var hk := _art("hankal")
	g.level = 14
	g.set_open_all(false)
	check(g.item_blocked(hw).begins_with("레벨 15"), "레벨 14: 대표 기술 닫힘 (%s)" % g.item_blocked(hw))
	g.level = 15
	check(g.item_blocked(hw) == "" and g.item_blocked(hk) == "", "레벨 15: 두 갈래 대표 기술 모두 열림")
	check(g.path == "", "아직 전직 안 함")
	check(g.learn(&"hwatotbul", hw), "잿불 제단 배움")
	check(g.path == "gs.hwatotjigi", "배우는 순간 화톳지기로 전직 (%s)" % g.path)
	check(g.item_blocked(hk).contains("가름꾼"), "다른 갈래 대표 기술은 막힘 (%s)" % g.item_blocked(hk))
	check(not g.learn(&"hankal", hk), "막힌 기술은 못 배움")
	check(g.item_blocked(dl).begins_with("레벨 45"), "둘째 기술은 레벨 45 (%s)" % g.item_blocked(dl))
	g.level = 45
	check(g.item_blocked(dl) == "", "레벨 45: 같은 갈래 둘째 기술 열림")
	var g2 := _grow()
	g2.level = 45
	check(g2.item_blocked(dl).contains("대표 기술을 먼저"), "전직 전에는 둘째 기술 못 배움 (%s)" % g2.item_blocked(dl))
	var saved := g.to_dict()
	var g3 := _grow()
	g3.load_dict(saved)
	check(g3.path == "gs.hwatotjigi", "저장·불러오기 뒤에도 갈래 유지")
	saved["path"] = "없는갈래"
	var g4 := _grow()
	g4.load_dict(saved)
	check(g4.path == "", "모르는 갈래는 비움")
	g.reset_training()
	check(g.path == "" and g.item_blocked(hk) == "", "단련 되돌리기 = 전직 풀림, 다른 갈래 배울 수 있음")
	check(g.learn(&"hankal", hk) and g.path == "gs.gareumkkun", "가름꾼으로 다시 전직")


## 전직 시험을 켜면(growth.path_trial) 시험을 마쳐야 대표 기술을 배운다.
func test_path_trial_gate() -> void:
	var g := _grow()
	g.cfg = g.cfg.duplicate(true)
	g.cfg["path_trial"] = true
	g.level = 15
	var hw := _art("hwatotbul")
	check(g.item_blocked(hw).contains("꺼지지 않는 화로"), "시험 전에는 막힘 (%s)" % g.item_blocked(hw))
	g.flags["trial_gs"] = true
	check(g.item_blocked(hw) == "", "시험을 마치면 열림")


## 잿불 제단: 박는 자리 4.5m 피해·불기둥 여섯, 6초 불 자리, 안에 서면 불씨가 초당 하나, 안에서 쓴 다른 대검 기술은 친 자리에 불길을 남김.
func test_altar_embers_and_drag() -> void:
	var w := _world()
	check(w.player.equip_skill(&"skill_q", "hwatotbul"), "Q에 잿불 제단")
	check(w.player.equip_skill(&"skill_w", "neoseol"), "W에 너설")
	var p := w.player.pos
	var near := _dummy(w, p + Vector2(2.0, 0))
	var ring := _dummy(w, p + Vector2(0, 3.2))
	w.player.embers = 0
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_q"), 1.5)
	check(_hits_on(evs, near).size() >= 1, "박는 자리 2m 적 맞음")
	check(_hits_on(evs, ring).size() >= 2, "둘레 3.2m 적 = 박기 + 불기둥 (%d)" % _hits_on(evs, ring).size())
	var al := w.combat.altar_at(w.player.pos)
	check(not al.is_empty(), "발밑에 제단")
	var e0 := w.player.embers
	_run(w, _cmd(w.player.pos), 2.05)
	check(w.player.embers >= e0 + 2, "제단 안 2초에 불씨 +2 이상 (%d → %d)" % [e0, w.player.embers])
	var nz := w.combat.zones.size()
	evs = _run(w, _cmd(w.player.pos + Vector2(10, 0), &"skill_w"), 1.2)
	var drag := 0
	for z: Dictionary in w.combat.zones:
		if z["key"] == &"skill_w" and str(z["kind"]) == "fire":
			drag += 1
	check(drag >= 1 and w.combat.zones.size() > nz, "제단 안에서 쓴 너설이 불길을 끌고 나감 (%d)" % drag)
	_run(w, _cmd(w.player.pos), 6.0)
	check(w.combat.altar_at(w.player.pos).is_empty(), "6초 뒤 제단 꺼짐")


## 겁화: 내 자리 + 땅의 내 불에서 불의 벽이 퍼지고, 두 벽이 만나는 가운데 불기둥.
func test_deulbul_wakes_fires() -> void:
	var w := _world()
	check(w.player.equip_skill(&"skill_w", "deulbul"), "W에 겁화")
	var p := w.player.pos
	var fire_at := p + Vector2(0, 8.0)
	w.combat.add_zone({"kind": "fire", "r": 2.0, "time": 5.0, "tick": 0.5, "mul": 0.1}, fire_at, "skill", &"skill_q")
	var mid := _dummy(w, p + Vector2(-0.2, 4.0))   # 두 불 사이 가운데(앞으로 밀리지 않게 뒤쪽 조금)
	var far := _dummy(w, fire_at + Vector2(-6.0, 0))   # 놓인 불에서 6m(내 자리에선 10m)
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 2.2)
	var waves := 0
	for e in evs:
		if e["kind"] == &"ring_wave" and str(e.get("look", "")) == "fire_wall":
			waves += 1
	check(waves == 2, "불의 벽 둘(내 자리·놓인 불) (%d)" % waves)
	check(_hits_on(evs, far).size() >= 1, "놓인 불에서 퍼진 벽이 먼 적을 맞힘")
	check(_hits_on(evs, mid).size() >= 2, "가운데 적 = 벽 + 불기둥 (%d)" % _hits_on(evs, mid).size())
	var w2 := _world()
	w2.player.equip_skill(&"skill_w", "deulbul")
	var lone := _dummy(w2, w2.player.pos + Vector2(-0.2, 4.0))
	var evs2 := _run(w2, _cmd(w2.player.pos + Vector2(10, 0), &"skill_w"), 2.2)
	var waves2 := 0
	for e in evs2:
		if e["kind"] == &"ring_wave":
			waves2 += 1
	check(waves2 == 1, "놓인 불이 없으면 내 자리 하나 (%d)" % waves2)
	check(_hits_on(evs2, lone).size() < _hits_on(evs, mid).size(), "불기둥 없이 덜 맞음")


## 일도양단: 먼저 얕게 한 번, 0.3초 뒤 크게 갈라짐. 불씨를 태우고, 쓰러뜨리면 불씨 셋을 돌려받음.
func test_hankal_late_cut() -> void:
	var w := _world()
	check(w.player.equip_skill(&"skill_w", "hankal"), "W에 일도양단")
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(4.0, 0.5))
	w.player.embers = 0
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 1.6)
	var hs := _hits_on(evs, d)
	check(hs.size() == 2, "두 번 맞음 (%d)" % hs.size())
	if hs.size() == 2:
		var a := float(hs[0].get("amount", hs[0].get("dmg", 0.0)))
		var b := float(hs[1].get("amount", hs[1].get("dmg", 0.0)))
		check(b > a * 4.0, "뒤늦은 갈라짐이 첫 칼보다 훨씬 큼(값 11배, 치명 흔들림 감안 4배 넘음) (%.0f / %.0f)" % [b, a])
	var w2 := _world()
	w2.player.equip_skill(&"skill_w", "hankal")
	var weak := _dummy(w2, w2.player.pos + Vector2(4.0, 0), 30.0)
	w2.player.embers = 3
	var evs2 := _run(w2, _cmd(w2.player.pos + Vector2(10, 0), &"skill_w"), 1.6)
	var refund := 0
	for e in evs2:
		if e["kind"] == &"ember_refund":
			refund += int(e.get("v", 0))
	check(weak.hp <= 0.0, "약한 적 쓰러짐")
	check(refund == 3, "쓰러뜨려 불씨 셋 돌려받음 (%d)" % refund)
	check(w2.player.embers == 3, "태운 셋 → 돌려받은 셋 (%d)" % w2.player.embers)


## 천지 양단: 앞 24m를 두 박자로(0.4초 뒤 더 크게).
func test_gareuma_long_line() -> void:
	var w := _world()
	check(w.player.equip_skill(&"skill_w", "gareuma"), "W에 천지 양단")
	var p := w.player.pos
	var far := _dummy(w, p + Vector2(20.0, 0.5))
	var side := _dummy(w, p + Vector2(10.0, 4.0))
	var evs := _run(w, _cmd(p + Vector2(30, 0), &"skill_w"), 1.8)
	check(_hits_on(evs, far).size() == 2, "20m 앞 적 두 번 (%d)" % _hits_on(evs, far).size())
	check(_hits_on(evs, side).is_empty(), "옆 4m는 안 맞음")


## 빌린 동작의 타격 시간 = 첫 판정 시간(test_motions도 봄). 시트 02 기술_동작의 취소 시간.
func test_adv_cancel_times() -> void:
	for row: Array in [["hwatotbul", 1.17], ["deulbul", 1.34], ["hankal", 1.17], ["gareuma", 1.34]]:
		var a := _art(str(row[0]))
		check(absf(float(a.get("cancel", 0.0)) - float(row[1])) < 0.001, "%s: 취소 %.2f" % [row[0], row[1]])
		check(ActorView.SKILL_CLIPS.has(StringName(str(row[0]))), "%s: 동작 칸 있음(빌림)" % row[0])
