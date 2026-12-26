extends TestCase
## 숨등 심지(g1.3.354, 12-23 성훈 님 A안 — UI·UX 기획서 v2 「숨등 칸」): 장비 창 "lamp" 칸 심지의 접사를 숨등 붓기가 읽는다.
## 심지 장비 자체(떨굼·등급·풍선·대장간 빛 붓기)는 창·장비 스레드 몫 — 여기서는 칸에 끼운 장비 사전을 바로 넣어 규칙만 본다.


func _world() -> World:
	var w := World.new(default_data(), 1, "test_open")
	w.player.since_fight = 99.0
	return w


## 심지 하나를 lamp 칸에 낌(장비 사전 꼴 = Gear 첫머리, lines [{stat, val}]).
func _wick(p: Player, lines: Dictionary) -> void:
	var ls: Array = []
	for k: String in lines:
		ls.append({"rune": "", "stat": k, "tier": 1, "val": float(lines[k])})
	p.growth.equip["lamp"] = {"uid": 1, "slot": "lamp", "kind": "lamp", "grade": 3, "ilvl": 20, "name": "시험 심지", "base": {}, "lines": ls}
	p.growth._recount_gear()


## 부어서 생긴 회복 전체(바로 + 퍼질 몫).
func _healed(p: Player, hp0: float) -> float:
	return p.hp - hp0 + p._heal_left


func test_no_wick_is_unchanged() -> void:
	var w := _world()
	var p := w.player
	p.hp = p.hp_max * 0.3
	var hp0 := p.hp
	var l0 := p.light
	check(p.pour(), "심지 없이 부음")
	near(l0 - p.light, p.light_sip, 0.001, "심지 없음: 한 번에 바탕 양(sip)")
	near(_healed(p, hp0), p.hp_max * p.flask_heal, 0.01, "심지 없음: 최대 생명 × heal")
	near(p.pour_wait, float(default_data().section("flask")["wait"]), 0.001, "심지 없음: 다시 붓기 바탕")
	World.release_made()


func test_wick_pour_lines() -> void:
	var w := _world()
	var p := w.player
	_wick(p, {"sip": 10.0, "burst": 0.3, "wait": -0.2})
	check(p.growth.gear("sip") == 0.0 and p.growth.lamp("sip") == 10.0, "심지 접사는 다른 장비 능력치와 안 섞임")
	p.hp = p.hp_max * 0.3
	var hp0 := p.hp
	var l0 := p.light
	check(p.pour(), "심지 끼고 부음")
	near(l0 - p.light, p.light_sip + 10.0, 0.001, "sip +10: 한 번에 35")
	var heal := p.hp_max * p.flask_heal * (p.light_sip + 10.0) / p.light_sip
	near(_healed(p, hp0), heal, 0.01, "더 부은 만큼 더 나음(빛 하나당 회복은 같음)")
	near(p.hp - hp0, heal * (float(default_data().section("flask")["burst"]) + 0.3), 0.01, "burst +0.3: 바로 낫는 몫")
	near(p.pour_wait, float(default_data().section("flask")["wait"]) - 0.2, 0.001, "wait −0.2: 다시 붓기")
	World.release_made()


func test_wick_fill_and_boon_lines() -> void:
	var w := _world()
	var p := w.player
	_wick(p, {"gain_k": 0.2, "trickle": 0.1, "boon_t": 1.0, "boon_rune": 10.0})
	var f := default_data().section("flask")
	p.light = 10.0
	var got := p.on_kill()
	near(got, float((f["gain"] as Dictionary)["normal"]) * 1.2, 0.001, "gain_k +0.2: 처치 담김 1.2배")
	p.light = 10.0
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos
	for i in int(10.0 / w.dt):
		w.step(cmd)
	near(p.light - 10.0, (float(f["trickle"]) + 0.1) * 10.0, 0.05, "trickle +0.1: 10초에 저절로")
	p.light = p.light_cap
	p.hp = p.hp_max * 0.3
	p.rune = 0.0
	check(p.pour(), "부음")
	near(p.boon_t, float(((f["boon"] as Dictionary)["berserker"] as Dictionary)["time"]) + 1.0, 0.001, "boon_t +1: 파수꾼 덤 4초")
	near(p.rune, 10.0, 0.001, "boon_rune 10: 부을 때 룬빛")
	World.release_made()


func test_relic_pour_hurt() -> void:
	var w := _world()
	var p := w.player
	var relic := float(w.data.section("flask")["lamp"]["affix"]["relic"]["pour_hurt"])
	_wick(p, {"pour_hurt": relic})
	p.hp = p.hp_max * 0.3
	var hp0 := p.hp
	check(p.pour(), "부음")
	near(_healed(p, hp0), p.hp_max * p.flask_heal * 1.2, 0.01, "붓는 동안 더 아픈 심지: 1.2배 나음(g1.3.364 0.3 → 0.2)")
	check(p.pour_hurt_t > 0.0, "붓는 동안 시간이 켜짐")
	p.boon_t = 0.0
	p.iframe_t = 0.0
	p._heal_left = 0.0
	p.hp = p.hp_max * 0.5
	var a := p.hp
	p.take_hit(50.0)
	var hurt_on := a - p.hp
	p.pour_hurt_t = 0.0
	p.iframe_t = 0.0
	p.hp = p.hp_max * 0.5
	a = p.hp
	p.take_hit(50.0)
	var hurt_off := a - p.hp
	check(hurt_off > 0.0, "맞으면 아픔(%.1f)" % hurt_off)
	near(hurt_on / maxf(hurt_off, 0.001), 1.0 + relic, 0.01, "붓는 동안 받는 피해 %.2f배(유물 값)" % (1.0 + relic))
	World.release_made()


## g1.3.364: 접사 값 폭(밸런스 스레드 셈) — 떨굼이 굴릴 폭이 모두 lo<hi, 덤 갈래 셋, 씻기 없음, 기다림은 줄이는 쪽(음수).
func test_affix_ranges() -> void:
	var af: Dictionary = default_data().section("flask")["lamp"]["affix"]
	for k: String in ["burst", "gain_k", "trickle", "boon_rune"]:
		check(af.has(k), "%s 폭 있음" % k)
		check(float(af[k][0]) < float(af[k][1]), "%s: 아래 < 위" % k)
	for k: String in ["sip", "wait", "boon_t", "boon_push", "boon_cleanse"]:
		check(not af.has(k), "%s 접사는 굴러 나오지 않음(장비 판 8)" % k)
	check(bool(af["boon_one"]), "덤 갈래는 한 심지에 하나")
	near(float(af["relic"]["pour_hurt"]), 0.35, 0.001, "유물 서두른 등지기: 붓는 동안 받는 피해 +35%")
	near(float(af["relic"]["pool"]), 0.08, 0.001, "유물 자리를 지키는: 웅덩이 안 적 받는 피해 +8%")
	eq((af["relic_ids"] as Dictionary).keys().size(), 3, "유물 셋만")
	eq(str(af["relic_ids"]["lamp.pool"]), "pool", "자리를 지키는 심지 = pool 줄")


## 자리를 지키는 심지(유물): 부은 자리 3m 웅덩이 5초 — 안 적은 받는 피해 +8%, 안에 선 나는 1초마다 룬빛 3.
func test_relic_pool() -> void:
	var w := _world()
	var p := w.player
	_wick(p, {"pool": 0.08})
	var near_e := w.add_enemy("dummy", p.pos + Vector2(2, 0))
	var far_e := w.add_enemy("dummy", p.pos + Vector2(7, 0))
	near_e.aggro = 0.0
	far_e.aggro = 0.0
	var k_in0 := w.out_k(near_e, "combo", &"")
	var k_out0 := w.out_k(far_e, "combo", &"")
	p.hp = p.hp_max * 0.3
	var c := PlayerCmd.new()
	c.cursor = p.pos + Vector2(1, 0)
	c.presses[&"flask"] = true
	w.step(c)
	eq(w.lamp_pools.size(), 1, "부으면 웅덩이 하나")
	near(w.out_k(near_e, "combo", &"") / k_in0, 1.08, 0.001, "안 적 +8%")
	near(w.out_k(far_e, "combo", &"") / k_out0, 1.0, 0.001, "밖 적은 그대로")
	p.rune = 0.0
	var c2 := PlayerCmd.new()
	c2.cursor = p.pos + Vector2(1, 0)
	var n := int(1.0 / w.dt)
	for i in n:
		w.step(c2)
	var with_pool := p.rune
	var w2 := _world()
	w2.player.rune = 0.0
	for i in n:
		w2.step(c2)
	near(with_pool - w2.player.rune, 3.0, 0.15, "웅덩이 안 1초 = 룬빛 +3")
	for i in int(4.2 / w.dt):
		w.step(c2)
	eq(w.lamp_pools.size(), 0, "5초 뒤 사라짐")
	World.release_made()


func test_relic_low_full() -> void:
	var w := _world()
	var p := w.player
	_wick(p, {"low_full": 1.0})
	p.hp = p.hp_max * 0.6
	var dry := p.dry_n
	check(not p.pour() and p.dry_n == dry + 1, "생명이 30%보다 많으면 못 부음(빈 소리)")
	p.hp = p.hp_max * 0.2
	var hp0 := p.hp
	check(p.pour(), "30% 아래면 부음")
	check(p._heal_left == 0.0, "한꺼번에 다 나음(퍼질 몫 없음)")
	near(p.hp - hp0, p.hp_max * p.flask_heal, 0.01, "나는 양은 바탕 그대로")
	World.release_made()


func test_boon_push_knocks_back() -> void:
	var w := _world()
	var p := w.player
	_wick(p, {"boon_push": 1.0})
	var e := w.add_enemy("dummy", p.pos + Vector2(2.0, 0.0))
	e.aggro = 0.0
	var far := w.add_enemy("dummy", p.pos + Vector2(6.0, 0.0))
	far.aggro = 0.0
	p.hp = p.hp_max * 0.3
	var x0 := e.pos.x
	var xf := far.pos.x
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos
	cmd.presses[&"flask"] = true
	var pushes := 0
	for i in int(0.5 / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		for ev in w.events.drain():
			if ev["kind"] == &"lamp_push":
				pushes += 1
	check(pushes == 1 and p.lamp_push_n == 1, "부은 순간 한 번 밀침")
	check(e.pos.x > x0 + 0.3, "3m 안 적이 밀려남(%.2f → %.2f)" % [x0, e.pos.x])
	near(far.pos.x, xf, 0.05, "3m 밖 적은 그대로")
	World.release_made()


## 무기 특성 글(같은 판): 무기마다 하나, 글의 숫자가 지금 규칙 값과 같음(값을 바꾸면 글도 고칠 것).
func test_weapon_traits() -> void:
	var d := default_data()
	var cl: Dictionary = d.balance["classes"]
	var em: Dictionary = (cl["berserker"] as Dictionary)["embers"]
	var hk: Dictionary = (cl["hunter"] as Dictionary)["kits"]
	var bk: Dictionary = (cl["berserker"] as Dictionary)["kits"]
	var mk: Dictionary = (cl["hunter"] as Dictionary)["mark"]
	var wd: Dictionary = (cl["mage"] as Dictionary)["ward"]
	var gl: Dictionary = (cl["mage"] as Dictionary)["glyph"]
	var want := {
		["berserker", "gs"]: ["받는 피해 %d%% 감소" % roundi(float(em["guard"]) * 100), "피해 %d%% 증가" % roundi(float(em["dmg"]) * 100), "%d초" % roundi(float(em["decay_wait"]))],
		["berserker", "sns"]: ["%d초" % roundi(float((bk["sns"] as Dictionary)["after_block"]["window"])), "%.1f배" % float((bk["sns"] as Dictionary)["after_block"]["k"])],
		["berserker", "ga"]: ["공격 범위 %d%% 증가" % roundi(float((bk["ga"] as Dictionary)["ember_area"]["k"]) * 100), "%.1f배" % float((bk["ga"] as Dictionary)["ember_area"]["max"])],
		["berserker", "da"]: ["최대 %d중첩" % int((bk["da"] as Dictionary)["wounds"]["max"]), "%d초" % roundi(float((bk["da"] as Dictionary)["wounds"]["time"])),
			"공격 속도 %d%% 증가" % roundi(float((bk["da"] as Dictionary)["ember_speed"]["k"]) * 100)],
		["hunter", "bow"]: ["%d초" % roundi(float(mk["time"])), "+%d%%" % roundi(float(mk["bonus"]) * 100), "%dm" % roundi(float(mk["hop"])), "+%d" % int(mk["rune"])],
		["hunter", "hx"]: ["%.2f초" % float((hk["hx"] as Dictionary)["mark_spread"]["run"]), "%dm" % roundi(float((hk["hx"] as Dictionary)["mark_spread"]["r"])),
			"%d초" % roundi(float((hk["hx"] as Dictionary)["mark_spread"]["t"]))],
		["hunter", "hvx"]: ["%dm" % roundi(float((hk["hvx"] as Dictionary)["mark_burst"]["r"])), "%d초" % roundi(float((hk["hvx"] as Dictionary)["mark_burst"]["t"]))],
		["mage", ""]: ["%d%%" % roundi(float(wd["frac"]) * 100), "%d초" % roundi(float(wd["delay"])), "%d%%" % roundi(float(wd["rate"]) * 100),
			"%d%% 피해" % roundi(float(gl["burst_mul"]) * 100)],
	}
	for key: Array in want:
		var t := d.weapon_trait(str(key[0]), str(key[1]))
		var desc := str(t.get("desc", ""))
		check(str(t.get("name", "")) != "" and desc != "", "%s %s: 무기 특성 이름·글" % [key[0], key[1]])
		for frag: String in want[key]:
			check(desc.contains(frag), "%s %s: 글에 지금 값 「%s」" % [key[0], key[1], frag])
