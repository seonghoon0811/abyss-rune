extends TestCase
## 기술 진화·룬 변형(g1.3.194, src/sim/art_forge.gd · Growth 진화 갈래·변형 칸 · World 판정 뒤에 잇는 것):
## 시트 03 룬변형 16종 그대로 · 돌이 기술 꼴을 바꿈(날림·남김·두름·이음·되돌아옴·터짐·갈라짐·꿰뚫음) · 속성(잿불·서리·번개·그림자) ·
## 형태(커짐·늘어남·오래감·빨라짐) · 진화 갈래 고르기(랭크 문턱·무료로 바꿈·완성형) · 더함으로 셈 · 저장.


func _world(cid := "berserker") -> World:
	var d := default_data()
	d.class_id = cid
	var w := World.new(d, 1, "test_open")
	w.player.rune_regen = 0.0
	w.player.rune = w.player.rune_max
	return w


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


func _mods() -> Dictionary:
	return default_data().balance["mods"]


func _stone(kind: String, val: float) -> Dictionary:
	return {"id": "t_" + kind, "kind": "rune_mod", "mod": kind, "val": val, "lv": 10}


func _art(cid: String, id: String) -> Dictionary:
	return default_data().skill_pool(cid)[id]


## 기술 id를 W 칸에 끼우고 돌을 박는다(시험은 모두 열기라 변형 칸 둘).
func _equip(w: World, id: String, stones: Array) -> void:
	w.player.equip_skill(&"skill_w", id)
	w.player.growth.mods[id] = stones
	w.player.rebuild_skills()


func test_mod_table_matches_sheet() -> void:
	var m := _mods()
	var groups := {}
	for k: String in m:
		if k.begins_with("_"):
			continue
		var row: Dictionary = m[k]
		groups[row["group"]] = int(groups.get(row["group"], 0)) + 1
		check(float(row["min"]) <= float(row["max"]) and int(row["steps"]) >= 1, "%s 값 범위·칸" % k)
	check(groups == {"shape": 8, "elem": 5, "form": 4}, "형상 8 · 속성 5(칼날 더함) · 형태 4 = 17종(시트 03 룬변형)")
	for k: String in ArtForge.SHAPES + ArtForge.ELEMS + ArtForge.FORMS:
		check(m.has(k), "규칙이 아는 종류 %s가 표에 있음" % k)
	var lo := Growth.roll_mod(m, "leave", 0.0, 7)
	var hi := Growth.roll_mod(m, "leave", 1.0, 7)
	check(float(lo["val"]) == 2.0 and float(hi["val"]) == 4.0 and lo["kind"] == "rune_mod", "남김 2~4초를 굴림")
	var mid := Growth.roll_mod(m, "link", 0.5, 7)
	check(float(mid["val"]) == roundf(float(mid["val"])), "튀는 수는 정수")
	var t2 := Growth.roll_mod(m, "split", 0.6, 2)
	check(int(t2["val"]) in [2, 3], "갈라짐 2~3갈래(두 칸)")
	check(not Growth.mod_table(m, 6).has("leave") and Growth.mod_table(m, 7).has("leave"), "남김은 7레벨부터 떨어짐")
	check(Growth.mod_table(m, 2).keys().size() < Growth.mod_table(m, 16).keys().size(), "레벨이 오를수록 떨어지는 종류가 는다")


func test_shapes_change_the_skill() -> void:
	var m := _mods()
	var ne := _art("berserker", "neoseol")
	var wr := ArtForge.build(ne, [], [_stone("wrap", 3.0)], m)
	var all_round := true
	for s: Dictionary in wr["strikes"]:
		all_round = all_round and str(s["shape"]) == "circle" and float(s["at"]) == 0.0 and float(s["radius"]) >= 3.0
	check(all_round, "대지 분쇄 + 두름: 앞으로 번지던 바위가 몸 둘레 3m로")
	var fl := ArtForge.build(ne, [], [_stone("fly", 0.8)], m)
	var s0: Dictionary = fl["strikes"][0]
	check(str(s0["shape"]) == "proj" and s0["flown"] == "circle" and absf(float(s0["mul"]) - 0.8 * float(ne["strikes"][0]["mul"])) < 1e-4,
		"대지 분쇄 + 날림: 판정이 날아가는 탄(피해 0.8배)")
	var sp := ArtForge.build(ne, [], [_stone("split", 3.0)], m)
	check((sp["strikes"] as Array).size() == 9 and absf(float(sp["dmg_k"]) - 0.65) < 1e-4, "갈라짐 3: 판정 셋 → 아홉, 한 갈래 피해 −35%")
	var turns := {}
	for s: Dictionary in sp["strikes"]:
		turns[float(s.get("turn", 0.0))] = true
	check(turns.size() == 3, "좌·가운데·우 세 갈래")
	var dg := _art("hunter", "dolgae")
	var dsp := ArtForge.build(dg, [], [_stone("split", 2.0)], m)
	check(int(dsp["strikes"][0]["count"]) == 2 and float(dsp["strikes"][0]["spread"]) > 0.0, "회오리 화살 + 갈라짐 2: 두 발 부채꼴")
	var dwr := ArtForge.build(dg, [], [_stone("wrap", 3.0)], m)
	check(int(dwr["strikes"][0]["count"]) >= 8 and float(dwr["strikes"][0]["spread"]) == 360.0, "화살 + 두름: 둘레 전체로 여덟 발")
	var bi := _art("hunter", "bitsal")
	var bpi := ArtForge.build(bi, [], [_stone("pierce", 2.0)], m)
	check(int(bpi["strikes"][0]["pierce"]) == int(bi["strikes"][0].get("pierce", 0)) + 2, "꿰뚫음 +2")
	var bre := ArtForge.build(bi, [], [_stone("return", 0.5)], m)
	check(bool(bre["strikes"][0]["back"]), "되돌아옴: 화살이 끝에서 돌아옴")
	var bpo := ArtForge.build(bi, [], [_stone("pop", 0.3)], m)
	check(float(bpo["strikes"][0]["explode_r"]) > 0.0, "터짐: 화살이 끝에서 터짐")
	var gr := ArtForge.build(ne, [], [_stone("grow", 0.2)], m)
	check(absf(float(gr["strikes"][2]["radius"]) - 2.0 * 1.2) < 1e-4 and float(gr["strikes"][2]["at"]) == float(ne["strikes"][2]["at"]),
		"커짐 20%: 크기만 커지고 앞 거리는 그대로")
	var mo := ArtForge.build(ne, [], [_stone("more", 1.0)], m)
	check(int(mo["more"]) == 1 and absf(float(mo["dmg_k"]) - 0.85) < 1e-4, "늘어남(근접): 앞으로 한 번 더, 하나당 −15%")
	var de := _art("hunter", "deot")
	var dmo := ArtForge.build(de, [], [_stone("more", 2.0)], m)
	check(int(dmo["strikes"][0]["max"]) == int(de["strikes"][0]["max"]) + 2, "바람 덫 + 늘어남 2: 최대 덫 +2")
	var la := ArtForge.build(de, [], [_stone("last", 0.4)], m)
	check(absf(float(la["strikes"][0]["time"]) - float(de["strikes"][0]["time"]) * 1.4) < 1e-3, "오래감 40%: 덫이 40% 오래")
	var ho := _art("berserker", "hoeri")
	var hla := ArtForge.build(ho, [], [_stone("last", 0.25)], m)
	check(absf(float(hla["time"]) - float(ho["time"]) * 1.25) < 1e-3, "잿불 폭풍 + 오래감: 도는 시간 25% 길게")
	var qu := ArtForge.build(ne, [], [_stone("quick", 0.1)], m)
	check(absf(float(qu["speed"]) - 1.1) < 1e-4 and absf(float(qu["cd"]) - float(ne["cd"]) * 0.9) < 1e-3, "빨라짐 10%: 빠르기 1.1배·대기 0.9배")
	var el := ArtForge.build(ne, [], [_stone("frost", 0.2), _stone("ember", 0.15)], m)
	check(el["elem"] == "frost" and absf(float(el["elem_v"]) - 0.2) < 1e-4, "첫 속성 돌(서리)이 계열을 정함")
	var el2 := ArtForge.build(ne, [], [_stone("ember", 0.1), _stone("ember", 0.15)], m)
	check(absf(float(el2["elem_v"]) - 0.25) < 1e-4, "같은 계열 둘은 값이 더해짐")
	check(ne["strikes"][0]["shape"] == "circle" and not ne.has("mech"), "원래 정의는 그대로(복사본에 입힘)")


## 진화는 고른 갈래의 마지막 줄 하나만(시트 진화_낱말 g1.3.195 — a2·b2는 원래 대비 최종값, a + a2를 더하지 않음) · 갈래 고르기 · 계열 줄(fam).
func test_evolution_rows_and_branches() -> void:
	var m := _mods()
	var def: Dictionary = _art("berserker", "neoseol").duplicate(true)
	def["evo"] = {
		"a": {"rank": 3, "name": "용암 분쇄", "hit_k": 1.2, "cost_add": 2.0},
		"b": {"rank": 3, "name": "산맥 분쇄", "hit_k": 1.0, "size": 1.3},
		"a2": {"rank": 5, "name": "화산 분쇄", "hit_k": 1.3, "cd_mul": 1.1, "add": [{"t": 0.7, "shape": "circle", "at": 6.0, "radius": 2.0, "mul": 1.0}]},
		"c": {"rank": 5, "name": "끝", "cd_mul": 0.8},
	}
	def["fam"] = {"frost": {"name": "서리 분쇄", "when": "hit", "eff": "freeze", "v": 0.8, "unit": "초"}}
	var a2 := ArtForge.build(def, ["a2"], [], m)
	check(absf(float(a2["dmg_k"]) - 1.3) < 1e-4 and a2["evo_name"] == "화산 분쇄", "완성형 a2만 읽음: 한 대 1.3배(a의 1.2를 더하지 않음)")
	check((a2["strikes"] as Array).size() == 4 and absf(float(a2["cd"]) - float(def["cd"]) * 1.1) < 1e-4, "완성형이 판정을 덧붙이고 대기를 바꿈")
	check(absf(float(a2["cost"]) - float(def["cost"])) < 1e-4, "a의 룬빛 값 더함은 a2에 안 남음")
	var b1 := ArtForge.build(def, ["b"], [], m)
	check(absf(float(b1["strikes"][0]["radius"]) - float(def["strikes"][0]["radius"]) * 1.3) < 1e-4, "크기 1.3배")
	var fr := ArtForge.build(def, [], [_stone("frost", 0.2)], m)
	check(str((fr["fam_row"] as Dictionary).get("eff", "")) == "freeze" and absf(float(fr["fam_row"]["v"]) - 0.8) < 1e-4,
		"서리 돌을 끼우면 기술의 서리 룬 변화 줄이 켜짐")
	var fr2 := ArtForge.build(def, [], [_stone("frost", 0.2), _stone("frost", 0.15)], m)
	check(absf(float(fr2["fam_row"]["v"]) - 1.2) < 1e-4 and absf(float((fr2["elems"] as Dictionary)["frost"]) - 0.35) < 1e-4,
		"같은 계열 둘: 룬 변화 값 ×1.5, 기본 효과 값은 더함")
	var fr3 := ArtForge.build(def, [], [_stone("frost", 0.2), _stone("ember", 0.15)], m)
	check(fr3["elem"] == "frost" and absf(float(fr3["fam_row"]["v"]) - 0.8) < 1e-4 and (fr3["elems"] as Dictionary).has("ember"),
		"다른 계열 둘째 돌: 기본 효과(잿불)만 붙고 룬 변화는 첫 돌(서리)")
	var g := Growth.new(default_data().balance["growth"], "berserker")
	g.set_open_all(false)
	g.level = 30
	g.learned["neoseol"] = 2
	check(g.evo_choices(def) == {"a": 3, "b": 3}, "고를 갈래 a·b, 랭크 3에 열림")
	check(not g.pick_evo("neoseol", "a", def), "랭크 2에선 못 고름")
	g.learned["neoseol"] = 3
	check(g.pick_evo("neoseol", "a", def) and g.evo_keys("neoseol", def) == ["a"], "랭크 3에 a를 고르면 a만")
	g.learned["neoseol"] = 5
	check(g.evo_keys("neoseol", def) == ["c", "a2"], "랭크 5: a 완성형 하나만(+ 갈래 없는 줄)")
	check(g.pick_evo("neoseol", "b", def) and g.evo_keys("neoseol", def) == ["c", "b"], "언제든 b로 바꿈(무료) — b 완성형이 없으면 b")
	check(not g.pick_evo("neoseol", "z", def), "없는 갈래는 안 됨")
	var g2 := Growth.new(default_data().balance["growth"], "berserker")
	g2.set_open_all(false)
	g2.load_dict(g.to_dict())
	check(g2.evo.get("neoseol", "") == "b", "고른 갈래가 저장됨")


func test_mod_slots_socket_and_save() -> void:
	var g := Growth.new(default_data().balance["growth"], "berserker")
	g.set_open_all(false)
	g.level = 6
	check(g.mod_slots() == 0, "6레벨: 변형 칸 없음")
	g.level = 7
	check(g.mod_slots() == 1, "7레벨: 첫 칸(시트 lv007.2)")
	g.level = 36
	check(g.mod_slots() == 2, "36레벨: 둘째 칸(시트 lv036.1)")
	g.bag_add(_stone("leave", 3.0))
	g.bag_add(_stone("frost", 0.2))
	check(g.socket_mod("neoseol", 0, 0) and g.bag.size() == 1 and g.mods_of("neoseol").size() == 1, "짐의 돌을 칸에 끼움")
	check(g.socket_mod("neoseol", 0, 0) and str(g.mods_of("neoseol")[0]["mod"]) == "frost" and str(g.bag[0]["mod"]) == "leave",
		"같은 칸에 다른 돌 → 먼저 것은 짐으로")
	check(not g.socket_mod("neoseol", 2, 0), "안 열린 칸엔 못 끼움")
	var g2 := Growth.new(default_data().balance["growth"], "berserker")
	g2.set_open_all(false)
	g2.load_dict(g.to_dict())
	check(g2.mods_of("neoseol").size() == 1 and str(g2.mods_of("neoseol")[0]["mod"]) == "frost", "끼운 돌이 저장됨")
	check(g.unsocket_mod("neoseol", 0) and g.mods_of("neoseol").is_empty() and g.bag.size() == 2, "빼면 짐으로")
	g.level = 6
	g.mods["neoseol"] = [_stone("leave", 3.0)]
	check(g.mods_of("neoseol").is_empty(), "칸이 닫힌 레벨이면 끼운 돌도 꺼짐")


## 게임 안에서: 남김 장판 · 이음 · 터짐 · 되돌아옴 · 잿불 불탐 · 서리 · 그림자 · 번개 · 갈라진 판정 · 빨라짐.
func test_runtime_riders_and_after_strikes() -> void:
	var w := _world()
	var p := w.player.pos
	var aim := p + Vector2(4.0, 0.0)
	for i in 4:
		_dummy(w, p + Vector2(2.0 + i * 1.4, (i % 2) * 0.6))
	_equip(w, "neoseol", [_stone("leave", 3.0), _stone("ember", 0.2)])
	var evs := _run(w, _cmd(aim, &"skill_w"), 1.4)
	var zones := _of(evs, &"zone_add").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w")
	check(zones.size() >= 3, "남김: 바위 셋 자리마다 장판(%d)" % zones.size())
	var burns := _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return str(e.get("rider", "")) == "burn")
	check(burns.size() > 0, "잿불: 맞은 적이 불탐")
	w = _world()
	p = w.player.pos
	var far := [_dummy(w, p + Vector2(2.0, 0.0)), _dummy(w, p + Vector2(2.0, 4.5)), _dummy(w, p + Vector2(2.0, -4.5))]
	_equip(w, "neoseol", [_stone("link", 2.0), _stone("bolt", 0.3)])
	evs = _run(w, _cmd(p + Vector2(4.0, 0.0), &"skill_w"), 1.2)
	var links := _of(evs, &"skill_link")
	check(links.filter(func(e: Dictionary) -> bool: return e["how"] == "link").size() > 0, "이음: 맞은 적에서 다음 적으로 튐")
	check(links.filter(func(e: Dictionary) -> bool: return e["how"] == "bolt").size() > 0 and links[0]["elem"] == "bolt", "번개: 곁 적에게 번개")
	check((far[1] as Enemy).hp < (far[1] as Enemy).hp_max or (far[2] as Enemy).hp < (far[2] as Enemy).hp_max, "판정 밖 옆 적도 맞음")
	w = _world()
	p = w.player.pos
	var e1 := _dummy(w, p + Vector2(2.0, 0.0))
	_equip(w, "neoseol", [_stone("frost", 0.25), _stone("pop", 0.4)])
	evs = _run(w, _cmd(p + Vector2(4.0, 0.0), &"skill_w"), 1.4)
	check(e1.slow_k >= 0.24 or e1.slow_t > 0.0, "서리: 느려짐")
	check(_of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "pop").size() == 1, "터짐: 마지막 바위 자리에서 한 번 터짐")
	w = _world()
	p = w.player.pos
	var e2 := _dummy(w, p + Vector2(2.0, 0.0))
	_equip(w, "neoseol", [_stone("shadow", 0.1), _stone("return", 0.5)])
	evs = _run(w, _cmd(p + Vector2(4.0, 0.0), &"skill_w"), 1.4)
	check(e2.hex_t > 0.0 and absf(w.combat.dmg_k(e2) - 1.1) < 1e-3, "그림자: 맞은 적이 10% 더 아픔")
	check(_of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "return").size() == 1, "되돌아옴: 끝자리에서 몸 쪽으로 되짚음")
	# 갈라짐: 옆으로 틀어진 판정이 옆 적을 침
	w = _world()
	p = w.player.pos
	var side := _dummy(w, p + Vector2(3.0, 2.6))
	_equip(w, "neoseol", [_stone("split", 3.0)])
	_run(w, _cmd(p + Vector2(4.0, 0.0), &"skill_w"), 1.2)
	check(side.hp < side.hp_max, "갈라짐: 옆으로 갈라진 바위가 옆 적을 침")
	# 빨라짐: 기술이 일찍 끝남
	w = _world()
	p = w.player.pos
	_equip(w, "neoseol", [_stone("quick", 0.15)])
	_run(w, _cmd(p + Vector2(4.0, 0.0), &"skill_w"), float(_art("berserker", "neoseol")["time"]) / 1.15 + 0.08)
	check(w.player.act != Player.Act.SKILL, "빨라짐 15%: 동작 시간이 줄어 일찍 끝남")


## 화살: 끝난 자리에 남김 · 이음.
func test_runtime_projectile_mods() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	_dummy(w, p + Vector2(6.0, 0.0))
	_dummy(w, p + Vector2(6.0, 3.5))
	_equip(w, "dolgae", [_stone("leave", 3.0), _stone("link", 1.0)])
	var evs := _run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 3.0)   # 끝에서 1초 머문 뒤 끝남(g1.3.294)
	check(_of(evs, &"zone_add").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w").size() == 1, "회오리 화살 + 남김: 끝난 자리에 장판")
	check(_of(evs, &"skill_link").size() > 0, "화살 + 이음: 맞은 적에서 곁 적으로")


## 룬 엮기 1판(g1.3.387, 기획서 스레드 12-23 확정): 연쇄·폭발·숨등이 직업마다 다른 자리에서 일어남.
func test_rune_weave_v1() -> void:
	# 폭발 + 단죄(파수꾼 300° 베기) = 칼이 지난 호 위 세 자리에서 0.07초 간격으로, 몫은 셋으로 나눔
	var w := _world()
	var p := w.player.pos
	_dummy(w, p + Vector2(2.0, 0.0))
	_equip(w, "gareum", [_stone("pop", 0.3)])
	var evs := _run(w, _cmd(p + Vector2(4.0, 0.0), &"skill_w"), 1.6)
	var pops := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "pop")
	check(pops.size() == 3, "단죄 + 터짐: 호 위 세 번(%d)" % pops.size())
	if pops.size() == 3:
		var a: Vector2 = pops[0]["pos"]
		var c: Vector2 = pops[2]["pos"]
		check(a.distance_to(c) > 3.0, "세 자리가 호를 따라 벌어짐(%.1fm)" % a.distance_to(c))
	# 몫: 한 자리 = 옛 한 번의 1/3
	var sd: Dictionary = w.player.skills[&"skill_w"]
	var spots := w.pop_spots((sd["strikes"] as Array)[0], {"a": p, "r": 4.4, "center": p}, Vector2.RIGHT)
	check(spots.size() == 3, "pop_spots: 넓은 부채꼴은 셋")
	# 연쇄: 먼저 맞은 적(이음 값만큼)에게서 각각 둘에게, 50%
	w = _world()
	p = w.player.pos
	_dummy(w, p + Vector2(2.0, 0.0))
	for j in 5:
		_dummy(w, p + Vector2(6.0 + 2.5 * j, 0.0))
	_equip(w, "neoseol", [_stone("link", 2.0)])
	evs = _run(w, _cmd(p + Vector2(3.0, 0.0), &"skill_w"), 1.4)
	var links := _of(evs, &"skill_link").filter(func(e: Dictionary) -> bool: return e["how"] == "link")
	var firsts := _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return e["src"] != "rider" and e["skill"] == &"skill_w")
	check(firsts.size() > 0 and links.size() == 2 * firsts.size(), "연쇄: 먼저 맞은 적마다 둘에게 튐(맞음 %d, 줄 %d)" % [firsts.size(), links.size()])
	# 2단: 넷, 처음 맞은 적에서 두 갈래
	w = _world()
	p = w.player.pos
	var e0 := _dummy(w, p + Vector2(20.0, 0.0))
	for v: Vector2 in [Vector2(3, 1), Vector2(3, -1), Vector2(6, 2), Vector2(6, -2), Vector2(9, 3)]:
		_dummy(w, e0.pos + v)
	w.step(_cmd(p))   # 새 적은 한 번 돌아야 찾는 칸(hash)에 듦
	w.player.skills[&"skill_w"] = {"mech": {"link": 2.0, "link_tier": 2}}
	w.events.drain()
	w.skill_rider(e0, &"skill_w", 100.0)
	links = _of(w.events.drain(), &"skill_link").filter(func(e: Dictionary) -> bool: return e["how"] == "link")
	check(links.size() == 4, "2단 연쇄: 넷에게(%d)" % links.size())
	var from_first := links.filter(func(e: Dictionary) -> bool: return (e["from"] as Vector2).distance_to(e0.pos) < 0.01)
	check(from_first.size() == 2, "2단: 처음 맞은 적에서 두 갈래로 갈라짐(%d)" % from_first.size())
	# 번개 줄은 한 번 쓸 때 16개까지(피해는 그대로)
	w.player.cast_n += 1
	var drawn := 0
	for j in 20:
		if w._link_line_ok("link"):
			drawn += 1
	check(drawn == 16, "번개 줄 16개까지만 그림(%d)" % drawn)
	# 폭발 + 화살(갈래바람) = 박히고 0.25초 뒤 터짐
	w = _world("hunter")
	p = w.player.pos
	_dummy(w, p + Vector2(5.0, 0.0))
	_dummy(w, p + Vector2(6.0, 1.0))
	_equip(w, "bitsal", [_stone("pop", 0.3)])
	evs = _run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 1.5)
	var sticks := _of(evs, &"proj_stick")
	var bursts := _of(evs, &"proj_burst")
	check(sticks.size() > 0 and bursts.size() == sticks.size(), "갈래바람 + 터짐: 박힌 화살마다 늦게 터짐(박힘 %d, 터짐 %d)" % [sticks.size(), bursts.size()])
	var i_stick := evs.find(sticks[0]) if sticks.size() > 0 else -1
	var i_burst := evs.find(bursts[0]) if bursts.size() > 0 else -1
	check(i_stick >= 0 and i_burst > i_stick, "박힘 뒤에 터짐")
	# 폭발 + 문자 장판 = 장판이 끝날 때 터짐(end_hit)
	var d := ArtForge.build(_art("mage", "ingeol"), [], [_stone("pop", 0.3)], _mods())
	var eh := {}
	for s: Dictionary in d["strikes"]:
		if str(s.get("shape", "")) == "zone":
			eh = s.get("end_hit", {})
	check(not eh.is_empty() and float(eh.get("mul", 0.0)) > 0.0, "잿불 각인 + 터짐: 문자가 사라질 때 터짐")
	# 숨등(남김) + 돌진 = 달린 길이 띠 장판
	w = _world()
	p = w.player.pos
	_equip(w, "chidaleum", [_stone("leave", 4.0)])
	evs = _run(w, _cmd(p + Vector2(8.0, 0.0), &"skill_w"), 1.4)
	var strips := w.combat.zones.filter(func(z: Dictionary) -> bool: return float(z.get("length", 0.0)) > 3.0)
	check(strips.size() == 1, "성문 돌파 + 남김: 달린 길에 띠 장판 하나(%d)" % strips.size())


## 연쇄는 한 번 칠 때 먼저 맞은 적 몇(이음 값 = 룬 단)에서만 시작한다. 다음에 칠 때는 다시 시작한다.
func test_link_starts() -> void:
	for most: int in [1, 2, 3]:
		var w := _world()
		var p := w.player.pos
		var foes: Array[Enemy] = []
		for i in 8:
			foes.append(_dummy(w, p + Vector2(20.0, 0.0) + Vector2.from_angle(TAU * i / 8.0) * 3.0))
		w.step(_cmd(p))
		w.player.skills[&"skill_w"] = {"mech": {"link": float(most)}}
		w.events.drain()
		for e in foes:
			w.skill_rider(e, &"skill_w", 100.0)
		var links := _of(w.events.drain(), &"skill_link").filter(func(e: Dictionary) -> bool: return e["how"] == "link")
		check(links.size() == 2 * most, "%d단: 먼저 맞은 %d마리에게서만(줄 %d)" % [most, most, links.size()])
		_run(w, _cmd(p), 0.3)
		w.events.drain()
		w.skill_rider(foes[0], &"skill_w", 100.0)
		links = _of(w.events.drain(), &"skill_link").filter(func(e: Dictionary) -> bool: return e["how"] == "link")
		check(links.size() == 2, "다음에 칠 때 다시 시작")


## 폭발 룬을 걸어도 꿰뚫는 탄이 첫 적에서 사라지지 않는다: 터짐은 처음 맞힌 자리에서 한 번, 뒤의 적도 모두 맞는다.
func test_pop_keeps_pierce() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var foes: Array[Enemy] = []
	for i in 5:
		foes.append(_dummy(w, p + Vector2(4.0 + 2.5 * i, 0.0)))
	_equip(w, "dolgae", [_stone("pop", 0.3)])
	var evs := _run(w, _cmd(p + Vector2(16.0, 0.0), &"skill_w"), 2.5)
	var hurt := foes.filter(func(e: Enemy) -> bool: return e.hp < e.hp_max)
	check(hurt.size() == 5, "꿰뚫는 화살 + 터짐: 다섯 모두 맞음(%d)" % hurt.size())
	check(_of(evs, &"proj_burst").size() == 1, "터짐은 한 번(%d)" % _of(evs, &"proj_burst").size())
