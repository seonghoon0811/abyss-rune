extends TestCase
## 직업 3종(g1.3.113, knowledge/claude/직업-3종-스킬-기준서-v1.md): 직업 수치 바꿔 끼우기 · 활·지팡이 평타(날아가는 판정) ·
## 사냥감 표식(옮아감) · 신호 화살 빛(잠식) · 점멸 · 물러서며 쏘기 · 새긴 문자(겹치면 터짐·서리 낭독) · 등불막 · 자동 룬.


func _data(cid: String) -> GameData:
	var d := default_data()
	d.class_id = cid
	return d


func _world(cid: String, auto := false) -> World:
	World.auto_default = auto
	var w := World.new(_data(cid), 1, "test_open")
	World.auto_default = false
	w.player.rune_regen = 0.0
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


func _dummy(w: World, at: Vector2, hp := 5000.0) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	e.hp_max = hp
	e.hp = hp
	return e


func _count(evs: Array[Dictionary], kind: StringName, key := &"") -> int:
	var n := 0
	for e in evs:
		if e["kind"] == kind and (key == &"" or e.get("skill", e.get("key", &"")) == key):
			n += 1
	return n


func test_class_data_complete() -> void:
	var d := default_data()
	check(d.ok(), "데이터 검사 통과: " + d.describe_problems())
	check(d.class_ids() == ["berserker", "hunter", "mage"], "직업 차례 셋")
	for cid: String in d.class_ids():
		var info := d.class_info(cid)
		for k: String in ["name", "origin", "role", "verb", "quote", "card", "weapon", "vessel", "light", "bark"]:
			check(info.has(k), "%s.%s 있음" % [cid, k])
		d.class_id = cid
		var sk := d.section("skills")
		for k: String in ["skill_q", "skill_w", "skill_e", "skill_r", "ult"]:
			check(sk.has(k), "%s 손 칸 %s" % [cid, k])
			for st: Dictionary in (sk[k] as Dictionary).get("strikes", []):
				check(str(st.get("shape", "circle")) in ["circle", "cone", "line", "path", "proj", "zone"], "%s %s 모양" % [cid, k])
		check(d.section("auto").size() >= 4, "%s 그릇 룬 4" % cid)
	d.class_id = "berserker"
	check(d.section("player")["name"] == "파수꾼", "광전사 자리 이름 = 파수꾼(12-21)")


func test_class_stats_swap() -> void:
	var b := _world("berserker").player
	var h := _world("hunter").player
	var m := _world("mage").player
	check(b.weapon == "greatsword" and h.weapon == "bow" and m.weapon == "staff", "무기")
	check(b.hp_max > h.hp_max and h.hp_max > m.hp_max, "생명: 파수꾼 > 길잡이 > 필경사 (%d·%d·%d)" % [b.hp_max, h.hp_max, m.hp_max])
	check(h.speed > b.speed and b.speed > m.speed, "빠르기: 길잡이가 가장 빠름")
	check(m.ward_max > 0.0 and b.ward_max == 0.0 and h.ward_max == 0.0, "등불막은 필경사만")
	check(m.dash_blink and not h.dash_blink, "점멸은 필경사")


func test_hunter_combo_shoots_and_marks() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(10, 0))
	var c := _cmd(d.pos)
	c.attack_held = true
	c.target_id = d.id
	var evs := _run(w, c, 2.0)
	check(_count(evs, &"proj_fire") >= 3, "화살을 쏜다 (%d)" % _count(evs, &"proj_fire"))
	var hits := 0
	for e in evs:
		if e["kind"] == &"hit" and int(e["id"]) == d.id:
			hits += 1
	check(hits >= 3, "10m 떨어진 적을 다가가지 않고 맞힌다 (%d)" % hits)
	check(w.player.pos.distance_to(p) < 0.5, "제자리에서 쏨")
	check(w.combat.mark_id == d.id, "3타 꿰는 화살이 표식을 남긴다")
	# 표식 적은 25% 더 아프게
	var k := w.combat.dmg_k(d)
	check(is_equal_approx(k, 1.25), "표식 배수 1.25 (%.2f)" % k)


func test_mark_hops_on_kill() -> void:
	var w := _world("hunter")
	var a := _dummy(w, w.player.pos + Vector2(8, 0), 10.0)
	var b := _dummy(w, w.player.pos + Vector2(12, 3))
	w.step(PlayerCmd.new())   # 공간 해시에 넣음
	w.combat.set_mark(a)
	var before := w.player.rune
	w.hit_enemy(a, 5.0, 0.0, Vector2.RIGHT, "combo", &"combo")
	check(not a.targetable(), "표식 적 쓰러짐")
	check(w.combat.mark_id == b.id, "표식이 가까운 적에게 옮아감")
	check(w.player.rune > before, "룬빛이 참")


func test_hunter_fan_hits_crowd() -> void:
	var w := _world("hunter")
	w.player.equip_skill(&"skill_q", "bitsal")   # g1.3.191부터 기본 Q = 돌개
	var p := w.player.pos
	var ds: Array[Enemy] = []
	for i in 5:
		ds.append(_dummy(w, p + Vector2(6, 0).rotated(deg_to_rad(-20 + 10 * i))))
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_q"), 1.2)
	var hit := {}
	for e in evs:
		if e["kind"] == &"hit" and e.get("skill", &"") == &"skill_q":
			hit[int(e["id"])] = true
	check(hit.size() >= 4, "갈래 화살 다섯 대가 앞 무리를 맞힘 (%d)" % hit.size())


## 갈래바람 화살은 줄지어 선 적 둘을 꿰뚫고 셋째에 박힌다(넷째는 안 맞음).
func test_hunter_fan_pierces_two() -> void:
	var w := _world("hunter")
	w.player.equip_skill(&"skill_q", "bitsal")
	var p := w.player.pos
	var row: Array[Enemy] = []
	for i in 4:
		row.append(_dummy(w, p + Vector2(5.0 + 2.0 * i, 0.0)))
	var evs := _run(w, _cmd(p + Vector2(12, 0), &"skill_q"), 1.2)
	var hit := {}
	for e in evs:
		if e["kind"] == &"hit" and e.get("skill", &"") == &"skill_q":
			hit[int(e["id"])] = true
	check(hit.has(row[0].id) and hit.has(row[1].id) and hit.has(row[2].id), "앞의 셋이 맞음 (%d)" % hit.size())
	check(not hit.has(row[3].id), "넷째는 안 맞음")


func test_flare_lights_dark_and_slows() -> void:
	var w := _world("hunter")
	w.player.equip_skill(&"skill_w", "hwae")   # g1.3.191부터 기본 W = 빗살
	var p := w.player.pos
	var aim := p + Vector2(8, 0)
	var d := _dummy(w, aim + Vector2(2, 0))
	check(not w.in_light(aim), "처음엔 빛 밖")
	_run(w, _cmd(aim, &"skill_w"), 0.6)
	check(w.in_light(aim), "신호 화살 자리가 빛 안")
	check(w.combat.dmg_k(d) > 1.1, "빛 기둥 안 적은 더 아프게")
	_run(w, PlayerCmd.new(), 0.2)
	check(d.slow_t > 0.0, "빛 기둥 안 적은 느려짐")
	_run(w, PlayerCmd.new(), 8.5)
	check(not w.in_light(aim), "8초 뒤 꺼짐")


func test_disengage_jumps_back() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	_dummy(w, p + Vector2(4, 0))
	_run(w, _cmd(p + Vector2(10, 0), &"skill_e"), 0.7)
	check(w.player.pos.x < p.x - 3.5, "커서 반대로 뜀 (%.1fm)" % (p.x - w.player.pos.x))


func test_pierce_shot_goes_through() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var ds: Array[Enemy] = []
	for i in 4:
		ds.append(_dummy(w, p + Vector2(4 + i * 3, 0)))
	var evs := _run(w, _cmd(p + Vector2(20, 0), &"skill_r"), 1.6)
	var hit := {}
	for e in evs:
		if e["kind"] == &"hit" and e.get("skill", &"") == &"skill_r":
			hit[int(e["id"])] = true
	check(hit.size() == 4, "관통 사격이 한 줄 넷을 다 꿰뚫음 (%d)" % hit.size())
	check(w.combat.mark_id == ds[0].id, "처음 맞은 적에게 표식")


func test_mage_bolt_explodes() -> void:
	var w := _world("mage")
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(9, 0))
	var side := _dummy(w, p + Vector2(9, 0.9))
	var c := _cmd(d.pos)
	c.attack_held = true
	c.target_id = d.id
	var evs := _run(w, c, 1.4)
	var side_hit := false
	for e in evs:
		if e["kind"] == &"hit" and int(e["id"]) == side.id:
			side_hit = true
	check(_count(evs, &"proj_burst") >= 1, "룬 탄이 터짐")
	check(side_hit, "곁의 적도 폭발에 맞음")


func test_blink() -> void:
	var w := _world("mage")
	var p := w.player.pos
	var c := _cmd(p + Vector2(10, 0), &"dash")
	_run(w, c, 0.05)
	check(absf(w.player.pos.x - p.x - 6.0) < 0.5, "점멸 6m 순간이동 (%.1f)" % (w.player.pos.x - p.x))


func test_glyph_read_by_other_skill() -> void:
	var w := _world("mage")
	w.player.rune = 200.0
	w.player.rune_max = 200.0
	var p := w.player.pos
	var aim := p + Vector2(7, 0)
	var d := _dummy(w, aim)
	_run(w, _cmd(aim, &"skill_q"), 0.8)   # 서리 문자 새김
	check(w.combat.zones.size() == 1, "문자 하나 남음")
	_run(w, _cmd(aim, &"skill_w"), 0.8)   # 새기는 기술은 다른 문자를 읽지 않음(새기는 박자와 읽는 박자, class_device)
	check(w.combat.zones.size() == 2, "문자 둘이 함께 남음")
	var evs := _run(w, _cmd(aim, &"skill_r"), 1.0)   # 연쇄 점화가 덮침 → 둘이 이어 읽힘
	check(_count(evs, &"glyph_read") == 2, "다른 기술이 덮친 문자가 읽혀 터짐")
	var got := false
	for e in evs:
		if e["kind"] == &"hit" and e.get("src", "") == "glyph" and int(e["id"]) == d.id:
			got = true
	check(got, "문자 폭발이 적을 침")
	check(w.combat.zones.is_empty(), "읽힌 문자는 사라짐")


func test_recital_reads_all_glyphs() -> void:
	var w := _world("mage")
	w.player.rune = 200.0
	w.player.rune_max = 200.0
	var p := w.player.pos
	_run(w, _cmd(p + Vector2(6, 0), &"skill_q"), 0.8)
	w.player.skill_cd[&"skill_q"] = 0.0
	_run(w, _cmd(p + Vector2(-6, 2), &"skill_w"), 0.8)
	check(w.combat.zones.size() == 2, "문자 둘")
	var evs := _run(w, _cmd(p, &"skill_r"), 1.0)
	check(_count(evs, &"glyph_read") == 2, "서리 낭독이 둘 다 읽음 (%d)" % _count(evs, &"glyph_read"))


func test_glyph_cap() -> void:
	var w := _world("mage")
	w.player.rune = 500.0
	w.player.rune_max = 500.0
	for i in 4:
		w.player.skill_cd[&"skill_q"] = 0.0
		_run(w, _cmd(w.player.pos + Vector2(4, -9 + i * 6), &"skill_q"), 0.8)
		check(w.combat.zones.size() <= 3, "문자는 최대 셋 (%d)" % w.combat.zones.size())
	check(w.combat.zones.size() == 1, "넷째를 새기면 앞의 셋이 읽히고 새 문자만 남음 (%d)" % w.combat.zones.size())


func test_ward_soaks_first() -> void:
	var w := _world("mage")
	var pl := w.player
	var hp0 := pl.hp
	var k := pl.growth.early_hurt_k()   # 초반에 받는 피해 줄임(g1.3.221)을 걷어 낸 크기로 맞춘다
	pl.take_hit(pl.ward_max * 0.5 / k)
	check(pl.hp == hp0, "등불막이 먼저 깎임")
	pl.take_hit(pl.ward_max / k)
	check(pl.ward == 0.0 and pl.hp < hp0, "막이 깨지면 생명이 깎임")
	_run(w, PlayerCmd.new(), 3.0)
	check(pl.ward == 0.0, "맞은 뒤 잠깐은 안 참")
	_run(w, PlayerCmd.new(), 6.0)
	check(pl.ward > 0.0, "delay 뒤 다시 참")


func test_lantern_lights_and_boosts_ward() -> void:
	var w := _world("mage")
	var pl := w.player
	_run(w, _cmd(pl.pos, &"skill_e"), 0.7)
	check(w.in_light(pl.pos), "등불 결계 안은 빛")
	check(pl.ward_k > 1.0, "등불막이 빨리 참")


func test_hunter_auto_runes() -> void:
	var w := _world("hunter", true)
	var p := w.player.pos
	var c := PlayerCmd.new()
	c.cursor = p + Vector2(-5, 0)
	c.presses[&"dash"] = true
	var evs := _run(w, c, 0.5)
	check(_count(evs, &"auto_dash_mark") == 1, "구르면 덫 룬")
	var q := w.player.pos
	_dummy(w, q + Vector2(4, 1))
	_dummy(w, q + Vector2(3.5, -2))
	evs = _run(w, PlayerCmd.new(), 3.5)
	var wave_hits := 0
	for e in evs:
		if e["kind"] == &"hit" and e.get("auto", &"") == &"wave":
			wave_hits += 1
	check(wave_hits >= 2, "추적 깃 화살이 둘을 맞힘 (%d)" % wave_hits)


func test_mage_auto_runes() -> void:
	var w := _world("mage", true)
	w.data.section("auto")["spark"]["chance"] = 1.0   # 확률은 아래 시험에서 따로 봄
	var p := w.player.pos
	var a := _dummy(w, p + Vector2(2.2, 0), 30.0)
	var b := _dummy(w, p + Vector2(5, 3))
	var evs := _run(w, PlayerCmd.new(), 3.0)
	var orbit := 0
	var spark := false
	for e in evs:
		if e["kind"] == &"hit" and e.get("auto", &"") == &"blades":
			orbit += 1
		if e["kind"] == &"delayed_strike" and e["key"] == &"spark":
			spark = true
	check(orbit >= 1, "등불 궤도가 곁의 적을 태움 (%d)" % orbit)
	check(not a.targetable() and spark, "쓰러지면 잿불 자국이 튐")
	check(b.hp < b.hp_max, "튄 불씨·책이 다른 적을 맞힘")


## 불씨 튐은 「가끔」만 튄다: 튄 불씨에 쓰러진 적이 다시 튀므로, 늘 튀면 무리가 저절로 다 타 손으로 쏠 까닭이 없어진다.
func test_mage_spark_is_sometimes() -> void:
	var w := _world("mage", true)
	w.data.section("auto")["spark"]["chance"] = 0.0
	var p := w.player.pos
	var a := _dummy(w, p + Vector2(2.2, 0), 30.0)
	_dummy(w, p + Vector2(5, 3))
	var spark := 0
	for e in _run(w, PlayerCmd.new(), 3.0):
		if e["kind"] == &"delayed_strike" and e["key"] == &"spark":
			spark += 1
	check(not a.targetable() and spark == 0, "확률이 0이면 쓰러져도 안 튐 (%d)" % spark)
	var real := _world("mage", true)
	var ch := float(real.data.section("auto")["spark"].get("chance", 1.0))
	check(ch > 0.0 and ch < 1.0, "게임 값은 가끔 튐 (%.2f)" % ch)


func test_projectile_stops_at_wall() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var pr := w.combat.fire(p, Vector2.RIGHT, {"speed": 40, "range": 500, "width": 0.4}, "combo", &"combo")
	_run(w, PlayerCmd.new(), 20.0)
	check(not w.combat.projectiles.has(pr), "벽·끝에서 사라짐")


func test_set_class_keeps_world_links() -> void:
	# g1.3.115: 게임 중 직업을 바꾸면 새 몸이 길(nav)을 잃어 물러서며 쏘기(미끄러지는 스킬)에서 멈췄다
	var w := World.new(default_data(), 1, "test_open")
	w.player.set_level(4, 0.0)
	w.set_class("hunter")
	check(w.player.class_id == "hunter", "길잡이로 바뀜")
	check(w.player.nav != null, "새 몸도 길을 안다")
	check(w.player.level == 4, "레벨은 그대로")
	var p := w.player.pos
	w.player.rune = 100.0
	var c := PlayerCmd.new()
	c.cursor = p + Vector2(4, 0)
	c.presses[&"skill_e"] = true
	for i in 40:
		w.step(c)
		c.clear_presses()
	check(w.player.pos.distance_to(p) > 2.0, "물러서며 쏘기가 뒤로 뛴다 (%.1fm)" % w.player.pos.distance_to(p))


## g1.3.181 파수꾼 몸 기술 새 여섯(직업-기술-전체-목록-v1 2장): W에 끼워 쓰면 판정이 나가고 앞 적을 맞힌다.
func test_berserker_new_arts_hit() -> void:
	for id: String in ["neoseol", "chidaleum", "paengi", "kalbaram", "me", "dorikkae"]:
		var w := _world("berserker")
		w.player.rune = w.player.rune_max
		check(w.player.equip_skill(&"skill_w", id), "%s: W에 끼움" % id)
		check(str((w.player.skills[&"skill_w"] as Dictionary).get("id", "")) == id, "%s: W = 이 기술" % id)
		var p := w.player.pos
		var d := _dummy(w, p + Vector2(3.0, 0))
		var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 2.2)
		check(_count(evs, &"skill_strike") >= 1, "%s: 판정이 나감" % id)
		check(d.hp < d.hp_max, "%s: 앞 3m 적을 맞힘 (%.0f/%.0f)" % [id, d.hp, d.hp_max])


## 선회검「팽이」: 사거리 끝에서 꺾여 돌아오며 다시 베고, 손에 닿으면 끝(받음).
func test_spin_blade_returns_and_hits_twice() -> void:
	var w := _world("berserker")
	w.player.rune = w.player.rune_max
	check(w.player.equip_skill(&"skill_w", "paengi"), "W에 선회검")
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(4.0, 0))
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 2.5)
	var hits := 0
	var caught := false
	for e in evs:
		if e["kind"] == &"hit" and int(e.get("id", -1)) == d.id:
			hits += 1
		if e["kind"] == &"proj_end" and bool(e.get("caught", false)):
			caught = true
	check(hits == 2, "가며 한 번 · 돌아오며 한 번 (%d)" % hits)
	check(_count(evs, &"proj_turn") == 1, "사거리 끝에서 한 번 꺾임")
	check(caught, "돌아와 손에 닿아 끝남")
	check(w.combat.projectiles.is_empty(), "남은 칼 없음")


## 파성추「메」의 break: 같은 피해라도 무력화 게이지가 break배 찬다.
func test_break_multiplies_stagger() -> void:
	var w := _world("berserker")
	var a := _dummy(w, w.player.pos + Vector2(20, 0), 100000.0)
	var b := _dummy(w, w.player.pos + Vector2(-20, 0), 100000.0)
	a.stagger_max = 1.0e9
	b.stagger_max = 1.0e9
	a.take_hit(100.0, Vector2.RIGHT, 0.0, 0.0, 0.0, 0.0, 1.0)
	b.take_hit(100.0, Vector2.RIGHT, 0.0, 0.0, 0.0, 0.0, 3.0)
	check(absf(b.stagger - a.stagger * 3.0) < 0.01, "break 3 = 게이지 세 배 (%.1f · %.1f)" % [a.stagger, b.stagger])

## 길잡이 몸 기술 새 여섯(g1.3.189): 끼워서 쓰면 앞 적을 맞힌다(덫은 적 발밑에 놓아 밟히게).
func test_hunter_new_arts_hit() -> void:
	for id: String in ["sonagi", "deot", "dolgae", "mulsujebi", "maenun", "jachwi"]:
		var w := _world("hunter")
		w.player.rune = w.player.rune_max
		check(w.player.equip_skill(&"skill_w", id), "%s: W에 끼움" % id)
		var p := w.player.pos
		var d := _dummy(w, p + Vector2(4.0, 0))
		var aim := d.pos if id == "deot" else p + Vector2(10, 0)
		var evs := _run(w, _cmd(aim, &"skill_w"), 2.4)
		check(_count(evs, &"skill_strike") >= 1, "%s: 판정이 나감" % id)
		check(d.hp < d.hp_max, "%s: 앞 4m 적을 맞힘 (%.0f/%.0f)" % [id, d.hp, d.hp_max])


## 질풍 연사「소나기」: 1초 남짓에 화살 여덟 대.
func test_rapid_fires_eight() -> void:
	var w := _world("hunter")
	w.player.rune = w.player.rune_max
	w.player.equip_skill(&"skill_w", "sonagi")
	var evs := _run(w, _cmd(w.player.pos + Vector2(10, 0), &"skill_w"), 1.6)
	var n := 0
	for e in evs:
		if e["kind"] == &"proj_fire" and e.get("skey", &"") == &"skill_w":
			n += 1
	check(n == 8, "여덟 대 (%d)" % n)


## 바람 덫「덫」: 적이 밟으면 터져 둘레를 치고 묶는다 — 묶인 동안 밀어도 제자리. 셋까지, 넷째를 놓으면 가장 오래된 것이 거둬짐.
func test_trap_snaps_and_roots() -> void:
	var w := _world("hunter")
	w.player.rune = w.player.rune_max
	w.player.equip_skill(&"skill_w", "deot")
	var d := _dummy(w, w.player.pos + Vector2(6.0, 0))
	var evs := _run(w, _cmd(d.pos, &"skill_w"), 1.2)
	check(_count(evs, &"trap_snap") == 1, "밟혀 터짐")
	check(d.hp < d.hp_max, "덫이 침")
	check(d.root_t > 0.5, "묶임 (%.2f초)" % d.root_t)
	var at := d.pos
	d.take_hit(1.0, Vector2.RIGHT, 6.0)
	_run(w, _cmd(w.player.pos), 0.3)
	check(d.pos.distance_to(at) < 0.01, "묶인 동안 밀려도 제자리 (%.2fm)" % d.pos.distance_to(at))
	# 빈 땅에 넷 — 셋만 남음
	for i in 4:
		w.player.skill_cd[&"skill_w"] = 0.0
		w.player.rune = w.player.rune_max
		_run(w, _cmd(w.player.pos + Vector2(-3.0, -3.0 + 2.0 * i), &"skill_w"), 0.9)
	var traps := w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == "trap")
	check(traps.size() == 3, "덫은 셋까지 (%d)" % traps.size())


## 도탄 사격「물수제비」: 맞힌 적에서 다음 적으로 튕겨 가며 한 줄 넷을 다 맞힘.
func test_skip_arrow_bounces() -> void:
	var w := _world("hunter")
	w.player.rune = w.player.rune_max
	w.player.equip_skill(&"skill_w", "mulsujebi")
	var p := w.player.pos
	var ds: Array[Enemy] = []
	for i in 4:
		ds.append(_dummy(w, p + Vector2(4.0, 0) + Vector2(1.5, 4.5 * i)))
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 2.0)
	var hit_all := true
	for e: Enemy in ds:
		hit_all = hit_all and e.hp < e.hp_max
	check(hit_all, "넷 다 맞음")
	check(_count(evs, &"proj_bounce") == 3, "세 번 튕김 (%d)" % _count(evs, &"proj_bounce"))
	check(ds[3].hp_max - ds[3].hp > ds[0].hp_max - ds[0].hp, "튕길수록 세짐")


## 매의 눈「매눈」: 반드시 급소, 처음 맞은 적에게 표식.
func test_hawk_always_crits() -> void:
	var w := _world("hunter")
	w.player.rune = w.player.rune_max
	w.player.crit = 0.0
	w.player.equip_skill(&"skill_w", "maenun")
	var d := _dummy(w, w.player.pos + Vector2(8.0, 0), 100000.0)
	var evs := _run(w, _cmd(w.player.pos + Vector2(10, 0), &"skill_w"), 1.6)
	var crit := false
	for e in evs:
		if e["kind"] == &"hit" and int(e["id"]) == d.id:
			crit = bool(e["crit"])
	check(crit, "급소")
	check(w.combat.mark_id == d.id, "표식")


## 회오리 화살「돌개」: 길 위 적을 길 밖으로 쳐낸다.
func test_whirl_pushes_aside() -> void:
	var w := _world("hunter")
	w.player.rune = w.player.rune_max
	w.player.equip_skill(&"skill_w", "dolgae")
	var p := w.player.pos
	var d := _dummy(w, p + Vector2(5.0, 0.6))
	_run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 1.4)
	check(d.hp < d.hp_max, "맞음")
	check(d.pos.y - p.y > 1.2, "길 밖(옆)으로 밀림 (%.2fm)" % (d.pos.y - p.y))


## 바람의 추적「자취」: 엉뚱한 쪽을 겨눠도 세 발이 휘어 사냥감 표식 적을 쫓는다.
func test_seek_follows_mark() -> void:
	var w := _world("hunter")
	w.player.rune = w.player.rune_max
	w.player.equip_skill(&"skill_w", "jachwi")
	var p := w.player.pos
	var marked := _dummy(w, p + Vector2(0, 9.0), 100000.0)
	w.combat.set_mark(marked)
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_w"), 2.6)
	var n := 0
	for e in evs:
		if e["kind"] == &"hit" and int(e["id"]) == marked.id:
			n += 1
	check(n == 3, "열두 발 가운데 셋이 표식 적에게(한 적에 셋까지) (%d)" % n)


## 얼려 깨기: 점등사가 때린 언 적은 피해를 더 받고, 얼지 않은 적과 다른 직업은 그대로.
func test_frozen_takes_more() -> void:
	for cls: String in ["mage", "hunter"]:
		var w := _world(cls)
		var d := _dummy(w, w.player.pos + Vector2(5, 0))
		var plain := w.combat.dmg_k(d)
		d.freeze(1.0)
		var want := float(w.data.section("glyph").get("frozen_bonus", 0.0)) if cls == "mage" else 0.0
		check(absf(w.combat.dmg_k(d) - plain - want) < 1e-4, "%s: 언 적 피해 +%.2f" % [cls, want])
	check(float(default_data().balance["classes"]["mage"]["glyph"]["frozen_bonus"]) > 0.0, "점등사 칸이 있음")
