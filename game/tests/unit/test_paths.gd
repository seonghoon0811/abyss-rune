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


## 갈래 표 24개: 이름·무기·직업·레벨 15/45, 무기가 게임에 있는 갈래(대검·활)는 대표·둘째 기술이 그 직업 기술 목록에 있고 path·adv가 맞다.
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
	for row: Array in [["gs.hwatotjigi", "berserker"], ["gs.gareumkkun", "berserker"], ["bow.byeoljapi", "hunter"], ["bow.bitbalkkun", "hunter"]]:
		var pid := str(row[0])
		var pool := _data(str(row[1])).skill_pool(str(row[1]))
		var pd: Dictionary = paths[pid]
		check(str(pd["cls"]) == str(row[1]), "%s: 직업 %s" % [pid, row[1]])
		for n: int in [1, 2]:
			var aid := str(pd["adv%d" % n])
			check(pool.has(aid), "%s adv%d = %s 가 %s 기술에 있음" % [pid, n, aid, row[1]])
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


# ------------------------------------------------------------------ 진화·룬 변화(g1.3.289, 시트 02 기술_진화·기술_룬변화)

func _stone(kind: String, val: float) -> Dictionary:
	return {"id": "t_" + kind, "kind": "rune_mod", "mod": kind, "val": val, "lv": 40}


## W에 끼우고 진화(a·b 랭크 3, a2·b2 랭크 5)와 돌을 입힌다 — 레벨·갈래는 그 기술이 열리게.
func _form(w: World, id: String, key: String, stones := []) -> void:
	var g := w.player.growth
	w.player.equip_skill(&"skill_w", id)
	if key != "":
		g.evo[id] = key.substr(0, 1)
		if key.length() == 1:
			var def: Dictionary = w.player.skills[&"skill_w"]
			g.set_open_all(false)
			g.level = maxi(40, int(def.get("lv", 1)))
			g.path = str(def.get("path", ""))
			g.learned[id] = 3
	g.mods[id] = stones
	w.player.rebuild_skills()


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return evs.filter(func(e: Dictionary) -> bool: return e["kind"] == kind)


## 겁화 a 두 번 도는 불: 벽이 끝까지 갔다가 안으로 조여 오며 한 번 더. b 한 줄기: 벽 대신 앞 한 줄(불이 있으면 더 길게).
func test_deulbul_back_and_merge() -> void:
	var w := _world()
	_form(w, "deulbul", "a")
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(-0.3, 6.0))
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 2.6)
	var back := _of(evs, &"ring_wave").filter(func(e: Dictionary) -> bool: return float(e["r0"]) > float(e["r1"]))
	check(back.size() == 1, "되돌아오는 벽 하나 (%d)" % back.size())
	check(_hits_on(evs, d).size() == 2, "6m 적 = 나가는 벽 + 되돌아오는 벽 (%d)" % _hits_on(evs, d).size())
	var w2 := _world()
	_form(w2, "deulbul", "b")
	var p2 := w2.player.pos
	w2.combat.add_zone({"kind": "fire", "r": 2.0, "time": 5.0, "tick": 0.5, "mul": 0.0}, p2 + Vector2(0, 6.0), "skill", &"skill_q")
	var far := _dummy(w2, p2 + Vector2(16.0, 0.3))   # 기본 14m + 불 하나 3m = 17m
	var side := _dummy(w2, p2 + Vector2(-0.5, 7.0))
	var evs2 := _run(w2, _cmd(p2 + Vector2(20, 0), &"skill_w"), 2.2)
	check(_of(evs2, &"ring_wave").is_empty(), "합친 줄: 퍼지는 벽 없음")
	check(_hits_on(evs2, far).size() >= 1, "불 하나를 더해 앞 16m까지 닿음")
	check(_hits_on(evs2, side).is_empty(), "옆·뒤로는 안 퍼짐")


## 겁화 b2 불의 해일: 합친 줄 끝에서 터짐. a2 불타는 지평선: 벽이 지난 자리 8m가 3초 탐.
func test_deulbul_tide_and_scorch() -> void:
	var w := _world()
	_form(w, "deulbul", "b2")
	var p := w.player.pos
	var end_e := _dummy(w, p + Vector2(13.0, 2.5))   # 줄(너비 3.2) 밖, 끝 터짐(4.5m) 안
	var evs := _run(w, _cmd(p + Vector2(20, 0), &"skill_w"), 2.4)
	check(_hits_on(evs, end_e).size() == 1, "줄 끝 터짐이 줄 밖 적을 맞힘 (%d)" % _hits_on(evs, end_e).size())
	var w2 := _world()
	_form(w2, "deulbul", "a2")
	var n0 := w2.combat.zones.size()
	_run(w2, _cmd(w2.player.pos + Vector2(10, 0), &"skill_w"), 1.2)
	var burn := w2.combat.zones.filter(func(z: Dictionary) -> bool: return z["key"] == &"skill_w" and str(z["kind"]) == "fire")
	check(burn.size() == 1 and absf(float(burn[0]["r"]) - 8.0) < 0.01, "내 자리에 8m 불 자리 (%d)" % burn.size())
	check(w2.combat.zones.size() > n0, "불 자리가 생김")


## 잿불 제단 b: 제단이 몸을 따라옴. a2: 2·4·6초에 가운데 불기둥.
func test_altar_follow_and_geyser() -> void:
	var w := _world()
	_form(w, "hwatotbul", "b")
	_run(w, _cmd(w.player.pos + Vector2(10, 0), &"skill_w"), 1.5)
	var start := w.player.pos
	var mv := _cmd(start + Vector2(0, 12))
	mv.move_held = true
	_run(w, mv, 1.5)
	check(w.player.pos.distance_to(start) > 4.0, "걸어서 4m 넘게 옮김 (%.1f)" % w.player.pos.distance_to(start))
	check(not w.combat.altar_at(w.player.pos).is_empty(), "옮긴 자리에도 제단(따라옴)")
	var w2 := _world()
	_form(w2, "hwatotbul", "a2")
	var p2 := w2.player.pos
	_dummy(w2, p2 + Vector2(0.4, 0.4))
	var evs := _run(w2, _cmd(p2 + Vector2(10, 0), &"skill_w"), 7.2)
	var geysers := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e.get("look", "")) == "fire_geyser")
	check(geysers.size() == 3, "불기둥 셋 (%d)" % geysers.size())
	check(geysers.all(func(e: Dictionary) -> bool: return int(e["hits"]) >= 1), "가운데 적이 셋 다 맞음")


## 잿불 제단 룬: 서리 = 제단이 꺼질 때만 얼림 · 번개 = 제단 안 적에게 1초마다 튐 · 그림자 = 제단 안 적이 한 번 묶임.
func test_altar_runes() -> void:
	var w := _world()
	_form(w, "hwatotbul", "", [_stone("frost", 0.2)])
	var p := w.player.pos
	_dummy(w, p + Vector2(2.0, 0.5))
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 2.0)
	check(_of(evs, &"freeze").is_empty(), "박을 때는 안 얼림")
	evs = _run(w, _cmd(w.player.pos), 5.5)
	check(_of(evs, &"freeze").size() >= 1, "제단이 꺼질 때 안의 적이 얼음에 갇힘")
	var w2 := _world()
	_form(w2, "hwatotbul", "", [_stone("bolt", 0.2)])
	var p2 := w2.player.pos
	_dummy(w2, p2 + Vector2(2.0, 0.5))
	_dummy(w2, p2 + Vector2(-2.0, 0.5))
	var evs2 := _run(w2, _cmd(p2 + Vector2(10, 0), &"skill_w"), 4.0)
	var bolts := _of(evs2, &"hit").filter(func(e: Dictionary) -> bool: return str(e.get("rider", "")) == "bolt")
	check(bolts.size() >= 2, "제단 안 번개가 여러 번 튐 (%d)" % bolts.size())
	var w3 := _world()
	_form(w3, "hwatotbul", "", [_stone("shadow", 0.08)])
	var p3 := w3.player.pos
	_dummy(w3, p3 + Vector2(2.0, 0.5))
	var evs3 := _run(w3, _cmd(p3 + Vector2(10, 0), &"skill_w"), 4.0)
	check(_of(evs3, &"root_burst").size() == 1, "제단 안 적이 한 번만 묶임 (%d)" % _of(evs3, &"root_burst").size())


## 일도양단 b 끊긴 숨: 갈라지기까지 1초. b2 멈춘 세상: 세 번 베고 한꺼번에(같은 장면) 갈라짐.
func test_hankal_evolutions() -> void:
	var w := _world()
	_form(w, "hankal", "b")
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(4.0, 0.3))
	var t := 0.0
	var times: Array[float] = []
	var cmd := _cmd(p + Vector2(10, 0), &"skill_w")
	for i in int(2.2 / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		t += w.dt
		for e in w.events.drain():
			if e["kind"] == &"hit" and int(e.get("id", -1)) == d.id:
				times.append(t)
	check(times.size() == 2, "두 번 맞음 (%d)" % times.size())
	if times.size() == 2:
		check(absf(times[1] - times[0] - 1.0) < 0.05, "갈라짐이 1초 뒤 (%.2f)" % (times[1] - times[0]))
	var w2 := _world()
	_form(w2, "hankal", "b2")
	var p2 := w2.player.pos
	var d2 := _dummy(w2, p2 + Vector2(4.0, 0.3))
	var frames := {}
	var t2 := 0
	var cmd2 := _cmd(p2 + Vector2(10, 0), &"skill_w")
	var n := 0
	for i in int(2.4 / w2.dt):
		w2.step(cmd2)
		cmd2.clear_presses()
		t2 += 1
		for e in w2.events.drain():
			if e["kind"] == &"hit" and int(e.get("id", -1)) == d2.id and str(e.get("src", "")) != "rider":
				n += 1
				frames[t2] = int(frames.get(t2, 0)) + 1
	check(n == 4, "얕게 셋 + 한꺼번에 갈라짐 하나 (%d)" % n)
	check(frames.size() == 4, "네 번이 다른 장면 (%d)" % frames.size())
	var st: Array = (w2.player.skills[&"skill_w"] as Dictionary)["strikes"]
	check(st.size() == 3 and st.all(func(x: Dictionary) -> bool: return float(x.get("stun", 0.0)) >= 1.0), "세 칼 모두 1초 멎게 함")


## 천지 양단 a 엇갈린 하늘: ±12° 두 줄, 뒤 판정도 틀어진 쪽으로. 룬 잿불: 줄을 따라 불 다섯.
func test_gareuma_cross_and_along() -> void:
	var w := _world()
	_form(w, "gareuma", "a")
	var p := w.player.pos
	var up := _dummy(w, p + Vector2(18.0, 0).rotated(deg_to_rad(12.0)))
	var mid := _dummy(w, p + Vector2(18.0, 0))
	var evs := _run(w, _cmd(p + Vector2(30, 0), &"skill_w"), 2.0)
	check(_hits_on(evs, up).size() == 2, "+12° 줄 위 18m 적: 긋기 + 벌어짐 (%d)" % _hits_on(evs, up).size())
	check(_hits_on(evs, mid).size() == 0, "가운데 18m(두 줄 사이 3.7m)는 안 맞음 (%d)" % _hits_on(evs, mid).size())
	var w2 := _world()
	_form(w2, "gareuma", "", [_stone("ember", 0.15)])
	var n0 := w2.combat.zones.size()
	_run(w2, _cmd(w2.player.pos + Vector2(30, 0), &"skill_w"), 1.2)
	var fires := w2.combat.zones.filter(func(z: Dictionary) -> bool: return z["key"] == &"skill_w" and str(z["kind"]) == "fire")
	check(fires.size() == 5, "줄을 따라 불 다섯 (%d)" % fires.size())
	var xs: Array = fires.map(func(z: Dictionary) -> float: return (z["pos"] as Vector2).x - w2.player.pos.x)
	xs.sort()
	check(xs.size() == 5 and float(xs[4]) - float(xs[0]) > 15.0, "불이 줄 길이로 흩어짐 (%s)" % str(xs))
	check(w2.combat.zones.size() >= n0 + 5, "장판 늘어남")


## 제단 안에서 끌고 나간 불길은 그 기술의 끝 룬 효과를 다시 내지 않는다(불길마다 터지던 것 막음).
func test_drag_fire_no_rune_end() -> void:
	var w := _world()
	check(w.player.equip_skill(&"skill_q", "hwatotbul"), "Q 제단")
	_form(w, "me", "", [_stone("bolt", 0.2)])   # 메 번개 = 끝에 벼락
	_run(w, _cmd(w.player.pos + Vector2(10, 0), &"skill_q"), 1.5)
	var drops0 := 0
	var evs := _run(w, _cmd(w.player.pos + Vector2(10, 0), &"skill_w"), 4.5)
	for e in evs:
		if e["kind"] == &"delayed_strike" and str(e.get("sub", "")) == "bolt_drop":
			drops0 += 1
	check(drops0 <= 1, "메 끝 벼락은 한 번만(불길이 꺼질 때 또 안 남) (%d)" % drops0)
