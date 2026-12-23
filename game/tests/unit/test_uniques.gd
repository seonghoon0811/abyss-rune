extends TestCase
## 바탕 계열(g1.3.221) · 고대 유물 고유 룬 28(g1.3.222) · 노리는 전리품(g1.3.223) — 시트 04 장비_부위·장비_이름·장비_고유·파밍_단계.


func _world(cls := "berserker") -> World:
	var w := World.new(default_data(), 5, "ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	if cls != "berserker":
		w.set_class(cls)
	return w


func _cfg(w: World) -> Dictionary:
	return w.data.balance["gear"]


func _wear(w: World, uid: String) -> Dictionary:
	var u := Gear.unique_def(_cfg(w), uid)
	var it := Gear.make_unique(_cfg(w), u, 40, w.rng, w.player.class_id, w.data.balance["classes"], 900)
	var g := w.player.growth
	g.equip[g.equip_key_for(it)] = it
	g._recount_gear()
	w.player.refresh_stats(false)
	w.player.apply_gear()
	return it


## 기술을 칸에 끼움(고유 룬은 기술 id를 따라가므로 어느 칸이든 됨).
func _slot(w: World, key: String, id: String) -> void:
	var g := w.player.growth
	for k: String in g.skill_slots:
		if str(g.skill_slots[k]) == id:
			g.skill_slots[k] = ""
	g.skill_slots[key] = id
	w.player.rebuild_skills()


func test_families_names_and_fixed_line() -> void:
	var w := _world()
	var cfg := _cfg(w)
	var seen := {}
	for i in 600:
		var it := Gear.roll_item(cfg, 1 + i % 80, "elite", w.rng, "berserker", w.data.balance["classes"], i, 2, "", 3)
		check(str(it.get("fam", "")) != "", "계열이 붙음(%s)" % str(it["slot"]))
		var fam := Gear.family(cfg, str(it["kind"]), str(it["fam"]))
		for s: String in (fam["stats"] as Dictionary):
			check((it["base"] as Dictionary).has(s), "계열 고정 줄 %s가 바탕에 있음" % s)
		seen[str(it["kind"]) + ":" + str(it["fam"])] = true
	check(seen.size() >= 18, "부위·계열이 고루 나옴(%d)" % seen.size())
	var it80 := Gear.roll_item(cfg, 75, "elite", w.rng, "berserker", w.data.balance["classes"], 1, 2, "armor", 2)
	var fam80 := Gear.family(cfg, "armor", str(it80["fam"]))
	check(str(it80["base_name"]) == str((fam80["names"] as Array)[3]), "레벨 70 띠 넷째 이름(%s)" % str(it80["base_name"]))


func test_every_unique_is_buildable() -> void:
	var w := _world()
	var cfg := _cfg(w)
	var n := 0
	for group: String in (cfg["uniques"] as Dictionary):
		if group.begins_with("_"):
			continue
		for u: Dictionary in cfg["uniques"][group]:
			n += 1
			var cls := group if group != "any" else "berserker"
			if not Gear.slot_ready(str(u["slot"])):   # 어깨·바지·허리띠: 장비 12칸 전엔 규칙만(안 떨어짐)
				check(not Gear.unique_pool(cfg, cls).has(u), "%s: 칸 없는 부위는 안 떨어짐" % str(u["id"]))
				continue
			var it := Gear.make_unique(cfg, u, 40, w.rng, cls, w.data.balance["classes"], n)
			check(int(it["grade"]) == 4 and (it["lines"] as Array).size() == 3, "%s: 고대 유물·줄 셋" % str(u["id"]))
			for rid: Variant in (u.get("fixed", []) as Array):
				check((it["lines"] as Array).any(func(l: Dictionary) -> bool: return str(l["rune"]) == str(rid)), "%s: 고정 줄 %s" % [u["id"], rid])
			check(str(u.get("lore", "")) != "" and str(u.get("text", "")) != "", "%s: 효과 글·내력" % str(u["id"]))
	check(n >= 28, "고유 룬 28종 이상(%d)" % n)


## 기술을 고치는 고유 룬은 낀 동안 정말 그 기술 정의가 바뀌고(바뀐 값이 하나 이상), 빼면 돌아온다.
func test_skill_mods_change_their_skill() -> void:
	for cls: String in ["berserker", "hunter", "mage"]:
		var w := _world(cls)
		var cfg := _cfg(w)
		for u: Dictionary in cfg["uniques"][cls]:
			if not u.has("mods"):
				continue
			_slot(w, "skill_q", str(u["skill"]))
			var key := StringName("")
			for k: StringName in w.player.skills:
				if Gear.skill_id(w.player.skills[k]) == str(u["skill"]):
					key = k
			check(key != &"", "%s: 기술 %s를 칸에서 찾음" % [u["id"], u["skill"]])
			if key == &"":
				continue
			var before := JSON.stringify(w.player.skills[key])
			var it := _wear(w, str(u["id"]))
			check(JSON.stringify(w.player.skills[key]) != before, "%s: %s 정의가 바뀜" % [u["id"], key])
			w.player.growth.equip.erase(_key_of(w, it))
			w.player.growth._recount_gear()
			w.player.apply_gear()
			check(JSON.stringify(w.player.skills[key]) == before, "%s: 빼면 돌아옴" % u["id"])


func _key_of(w: World, it: Dictionary) -> String:
	for k: String in w.player.growth.equip:
		if w.player.growth.equip[k] == it:
			return k
	return ""


func test_shape_changes() -> void:
	var w := _world()
	_slot(w, "skill_w", str(Gear.unique_def(_cfg(w), "full_verdict")["skill"]))
	_slot(w, "skill_e", str(Gear.unique_def(_cfg(w), "keep_stone")["skill"]))
	_wear(w, "full_verdict")
	var s: Dictionary = w.player.skills[&"skill_w"]["strikes"][0]
	check(is_equal_approx(float(s["angle"]), 360.0) and s.has("then"), "단죄: 한 바퀴 + 잿불 고리")
	_wear(w, "keep_stone")
	var e: Dictionary = w.player.skills[&"skill_e"]
	check((e["strikes"] as Array).size() == 2 and str(e["strikes"][1]["kind"]) == "fire", "잿빛 보루: 잿불 판정 하나 더")
	var w2 := _world("hunter")
	_slot(w2, "skill_q", "bitsal")
	_wear(w2, "wind_ring")
	var q: Dictionary = w2.player.skills[&"skill_q"]["strikes"][0]
	check(int(q["count"]) == 16 and float(q["spread"]) > 300.0, "갈래바람: 사방 열여섯 발")


func test_then_chain_and_side() -> void:
	var w := _world()
	_wear(w, "long_verdict")
	var d: Dictionary = default_data().skill_pool("berserker")["sareum"]
	var p := w.player
	p.rune = 999.0
	var e := w.add_enemy("dummy", p.pos + Vector2(11.6, 0))
	e.hp = 1e9
	p.facing = 0.0
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos + Vector2(10, 0)
	p._skill_buf_key = &"ult"
	p._skill_buf = 1.0
	p._try_skill(cmd)
	var hp0 := e.hp
	for i in 200:
		w.step(PlayerCmd.new() if i > 0 else cmd)
	check(e.hp < hp0, "빈 옥좌의 칙령: 앞으로 11m 넘게 이어진 폭발이 닿음(원래는 %.1fm까지)" % (float(d["strikes"][0]["then"]["at"]) + float(d["strikes"][0]["then"]["radius"])))


func test_procs_dash_drink_follow() -> void:
	var w := _world()
	var p := w.player
	_wear(w, "burning_step")
	var z0 := w.combat.zones.size()
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos + Vector2(4, 0)
	p._start_dash(cmd)
	w.step(PlayerCmd.new())
	check(w.combat.zones.size() == z0 + 1 and str(w.combat.zones[-1]["src"]) == "unique", "돌아보지 않는 발: 회피 자리에 불길")
	var w2 := _world()
	_wear(w2, "last_wick")
	w2.player.hp = 1.0
	w2.player.light = w2.player.light_cap
	w2.player.pour()
	w2.step(PlayerCmd.new())
	var z: Dictionary = w2.combat.zones[-1]
	check(bool(z["follow"]), "마지막 등심: 마시면 따라오는 불 고리")
	w2.player.place(w2.player.pos + Vector2(3, 0))
	w2.step(PlayerCmd.new())
	check((z["pos"] as Vector2).distance_to(w2.player.pos) < 0.01, "불 고리가 몸을 따라옴")


func test_drift_and_follow_skill_zones() -> void:
	var w := _world("mage")
	_slot(w, "skill_w", str(Gear.unique_def(_cfg(w), "walking_letter")["skill"]))
	_wear(w, "walking_letter")
	var p := w.player
	p.rune = 999.0
	p.facing = 0.0
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos + Vector2(6, 0)
	p._skill_buf_key = &"skill_w"
	p._skill_buf = 1.0
	p._try_skill(cmd)
	for i in 60:
		w.step(PlayerCmd.new())
	var z: Dictionary = {}
	for q: Dictionary in w.combat.zones:
		if str(q["glyph"]) == "ember":
			z = q
	check(not z.is_empty(), "잿불 각인이 놓임")
	if z.is_empty():
		return
	var a: Vector2 = z["pos"]
	for i in 120:
		w.step(PlayerCmd.new())
	check((z["pos"] as Vector2).distance_to(a) > 1.0, "글자를 비추는 등갓: 각인이 걸어감(%.2fm)" % (z["pos"] as Vector2).distance_to(a))


func test_every_fifth_hit_and_dark_kill() -> void:
	var w := _world()
	_wear(w, "surveyor_weight")
	var e := w.add_enemy("dummy", w.player.pos + Vector2(2, 0))
	e.hp = 1e9
	var other := w.add_enemy("dummy", w.player.pos + Vector2(3.5, 0))
	other.hp = 1e9
	w.step(PlayerCmd.new())
	var o0 := other.hp
	for i in 4:
		w.hit_enemy(e, 0.01, 0.0, Vector2.RIGHT, "combo", &"")
	check(other.hp == o0, "측량대의 추: 넷째까지는 안 터짐")
	w.hit_enemy(e, 0.01, 0.0, Vector2.RIGHT, "combo", &"")
	check(other.hp < o0, "다섯째 맞힘에 둘레가 터짐")
	var w2 := _world()
	_wear(w2, "sol_last")
	var k := w2.add_enemy("dummy", w2.player.pos + Vector2(30, 0))
	var dark := not w2.in_light(k.pos)
	var z0 := w2.combat.zones.size()
	w2.hit_enemy(k, 1e6, 0.0, Vector2.RIGHT, "combo", &"")
	if dark:
		check(w2.combat.zones.size() == z0 + 1 and str(w2.combat.zones[-1]["kind"]) == "flare", "솔렌의 마지막 빛줄기: 어둠 속 처치 자리에 빛")
	else:
		check(w2.combat.zones.size() == z0, "빛 안 처치엔 안 남음")


func test_undying() -> void:
	var w := _world()
	_wear(w, "named_breath")
	var p := w.player
	p.iframe_t = 0.0
	p.hp = 5.0
	p.take_hit(9999.0)
	check(p.act != Player.Act.DOWN and is_equal_approx(p.hp, 1.0), "이름을 건 자의 숨: 생명 1로 버팀")
	p.take_hit(9999.0)
	check(p.act != Player.Act.DOWN, "3초 동안은 계속 버팀")
	var e := w.add_enemy("dummy", p.pos + Vector2(2, 0))
	e.hp = 1e9
	w.step(PlayerCmd.new())
	w.hit_enemy(e, 5.0, 0.0, Vector2.RIGHT, "combo", &"")
	w.step(PlayerCmd.new())
	check(p.hp > 1.0, "버티는 동안 준 피해가 생명으로(%.1f)" % p.hp)
	p.undying_t = 0.0
	p.take_hit(9999.0)
	check(p.act == Player.Act.DOWN, "90초 안에 다시는 못 버팀")


func test_skill_end_fan_and_auto_echo() -> void:
	var w := _world()
	_wear(w, "ember_crown")
	var p := w.player
	p.rune = 999.0
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos
	p._skill_buf_key = &"skill_q"
	p._skill_buf = 1.0
	p._try_skill(cmd)
	var fired := false
	var stay := PlayerCmd.new()
	stay.cursor = p.pos
	for i in 400:
		w.step(stay)
		if w.combat.projectiles.any(func(pr: Dictionary) -> bool: return str(pr["src"]) == "unique"):
			fired = true
			break
	check(fired, "불씨 왕관: 잿불 폭풍이 끝나면 불덩이 여덟 갈래")
	check(w.combat.projectiles.filter(func(pr: Dictionary) -> bool: return str(pr["src"]) == "unique").size() == 8, "여덟 발")


## 유물 새 효과(g1.3.378, 밸런스 스레드 gear-v8 7번 — 게임에 있던 열): 숫자 늘리기 대신 새 장치.
func _cast_id(w: World, id: String, at: Vector2, seconds := 3.0) -> Array[Dictionary]:
	_slot(w, "skill_q", id)
	var p := w.player
	p.rune = 999.0
	p.skill_cd[&"skill_q"] = 0.0
	p.facing = (at - p.pos).angle()
	var cmd := PlayerCmd.new()
	cmd.cursor = at
	p._skill_buf_key = &"skill_q"
	p._skill_buf = 1.0
	p._try_skill(cmd)
	var evs: Array[Dictionary] = []
	var stay := PlayerCmd.new()
	stay.cursor = at
	for i in int(seconds / w.dt):
		w.step(stay)
		evs.append_array(w.events.drain())
	return evs


func _dummy(w: World, at: Vector2) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.hp = 1e9
	e.hp_max = 1e9
	e.aggro = 0.0
	return e


func _u_hits(evs: Array[Dictionary], id: int) -> int:
	var n := 0
	for ev: Dictionary in evs:
		if ev.get("kind") == &"hit" and int(ev["id"]) == id and str(ev.get("src", "")) == "unique":
			n += 1
	return n


func test_new_relics_berserker() -> void:
	var w := _world()
	_wear(w, "endless_spin")
	var far := _dummy(w, w.player.pos + Vector2(5.0, 0))
	w.step(PlayerCmd.new())
	var evs := _cast_id(w, "hoeri", w.player.pos)
	check(_u_hits(evs, far.id) >= 3, "꺼지지 않는 잿불 심장: 도는 동안 바퀴마다 6m 불고리(%d번)" % _u_hits(evs, far.id))
	var w2 := _world()
	_wear(w2, "long_leap")
	var p := w2.player
	var e := _dummy(w2, p.pos + Vector2(5.0 + 6.0, 0))
	w2.step(PlayerCmd.new())
	var hp0 := e.hp
	_cast_id(w2, "salbyeol", p.pos + Vector2(5.0, 0), 1.5)
	check(e.hp < hp0, "성채 망루의 다리뼈: 떨어진 자리 앞 6m까지 땅이 터짐")
	var w3 := _world()
	_wear(w3, "long_guard")
	var evs3 := _cast_id(w3, "jat", w3.player.pos + Vector2(3, 0), 2.0)
	var gate := w3.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["src"]) == "unique" and str(z["kind"]) == "fire")
	check(gate.size() == 1 and float(gate[0]["time"]) >= 3.9, "무너지지 않은 성문 빗장: 세운 자리에 불타는 성문 4초")
	check(not evs3.is_empty(), "")


func test_new_relics_hunter() -> void:
	var w := _world("hunter")
	_wear(w, "seven_arrows")
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(6, 0))
	w.step(PlayerCmd.new())
	var evs := _cast_id(w, "bitsal", e.pos, 2.0)
	var n := 0
	for ev: Dictionary in evs:
		if ev.get("kind") == &"hit" and int(ev["id"]) == e.id and str(ev.get("src", "")) == "skill":
			n += 1
	check(_of_kind(evs, &"proj_turn") >= 1, "일곱 갈래 바람길 깃: 화살이 돌아옴")
	check(n >= 2, "돌아오며 같은 적을 한 번 더 꿰뚫음(%d번)" % n)
	var w2 := _world("hunter")
	_wear(w2, "long_flare")
	var p2 := w2.player
	var ks: Array[Enemy] = []
	for i in 5:
		ks.append(_dummy(w2, p2.pos + Vector2(8, -2.0 + i)))
	w2.step(PlayerCmd.new())
	_cast_id(w2, "hwae", p2.pos + Vector2(8, 0), 1.0)
	for k: Enemy in ks:
		w2.hit_enemy(k, 1e10, 0.0, Vector2.RIGHT, "combo", &"")
		w2.step(PlayerCmd.new())
		w2.uniq._cd.clear()
	var small := w2.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["src"]) == "unique" and str(z["kind"]) == "flare")
	check(small.size() == 3, "꺼지지 않는 신호 등: 봉화 빛 안 처치 자리에 작은 봉화, 셋까지(%d)" % small.size())
	var out := _dummy(w2, p2.pos + Vector2(-20, 0))
	w2.step(PlayerCmd.new())
	w2.hit_enemy(out, 1e10, 0.0, Vector2.RIGHT, "combo", &"")
	w2.step(PlayerCmd.new())
	check(not w2.combat.zones.any(func(z: Dictionary) -> bool: return str(z["src"]) == "unique" and (z["pos"] as Vector2).distance_to(out.pos) < 0.5), "빛 밖 처치엔 안 켜짐")
	var w3 := _world("hunter")
	_wear(w3, "back_volley")
	_cast_id(w3, "matbaram", w3.player.pos + Vector2(6, 0), 1.0)
	var wz := w3.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["src"]) == "unique" and float(z["drift"]) > 0.0)
	check(wz.size() == 1, "뒤돌아 쏘는 자의 장화: 물러난 자리에 회오리")
	if wz.size() == 1:
		var a: Vector2 = wz[0]["pos"]
		for i in 60:
			w3.step(PlayerCmd.new())
		check((wz[0]["pos"] as Vector2).x > a.x + 1.0, "회오리가 쏜 쪽(앞)으로 나아감")


func _of_kind(evs: Array[Dictionary], k: StringName) -> int:
	return evs.filter(func(ev: Dictionary) -> bool: return ev.get("kind") == k).size()


func test_new_relics_mage() -> void:
	var w := _world("mage")
	_wear(w, "wide_frost")
	var e := _dummy(w, w.player.pos + Vector2(5, 0))
	w.step(PlayerCmd.new())
	e.freeze(2.0)
	w.hit_enemy(e, 1e10, 0.0, Vector2.RIGHT, "combo", &"")
	var shards := w.combat.projectiles.filter(func(pr: Dictionary) -> bool: return str(pr["src"]) == "unique")
	check(shards.size() == 6, "서리 학장의 문진: 언 적이 부서지면 조각 여섯(%d)" % shards.size())
	var e2 := _dummy(w, w.player.pos + Vector2(-5, 0))
	w.step(PlayerCmd.new())
	var n0 := w.combat.projectiles.size()
	w.hit_enemy(e2, 1e10, 0.0, Vector2.RIGHT, "combo", &"")
	check(w.combat.projectiles.size() == n0, "안 언 적은 그대로")
	var w2 := _world("mage")
	_wear(w2, "loud_read")
	var g1 := w2.combat.add_zone({"kind": "glyph", "glyph": "ember", "r": 2.0, "time": 8.0}, w2.player.pos + Vector2(6, 0), "skill", &"skill_w")
	var near := _dummy(w2, (g1["pos"] as Vector2) + Vector2(1.0, 0))
	w2.step(PlayerCmd.new())
	var evs := _cast_id(w2, "daenggim", w2.player.pos, 1.5)
	check(_u_hits(evs, near.id) >= 1, "낭독자의 울림 관: 불길이 옮겨붙은 문자 자리에서 작은 폭발")
	var w3 := _world("mage")
	_wear(w3, "long_ward")
	var p3 := w3.player
	var e3 := _dummy(w3, p3.pos + Vector2(3, 0))
	w3.step(PlayerCmd.new())
	var evs3 := _cast_id(w3, "chorong", p3.pos, 20.0)
	check(_u_hits(evs3, e3.id) == 1, "꺼지지 않는 결계 등심: 등이 꺼질 때 빛기둥 한 번")


func test_two_names() -> void:
	var w := _world()
	_wear(w, "two_names")
	var e := _dummy(w, w.player.pos + Vector2(2, 0))
	w.step(PlayerCmd.new())
	var hp0 := e.hp
	w._auto_hit(e, 1.0, 0.0, Vector2.RIGHT, &"blades")
	var first := hp0 - e.hp
	for i in 12:
		w.step(PlayerCmd.new())
	check(w.uniq.twins == 1, "두 이름의 반지: 자동 룬이 하나 더")
	check(absf((hp0 - e.hp) - first * 1.5) < first * 0.01, "둘째는 세기 절반(%.1f / %.1f)" % [hp0 - e.hp - first, first])


## 유물 새 효과 새 열둘(g1.3.379). 어깨·바지·허리띠는 칸이 없어 장비 칸 이름으로 바로 끼워 규칙만 봄.
func _wear_raw(w: World, uid: String) -> void:
	var u := Gear.unique_def(_cfg(w), uid)
	var g := w.player.growth
	g.equip["t_" + uid] = {"uid": 990 + g.equip.size(), "slot": str(u["slot"]), "kind": str(u["slot"]), "grade": 4, "ilvl": 40,
		"name": str(u["name"]), "base": {}, "lines": [], "unique": u}
	w.step(PlayerCmd.new())


func test_comma_and_ult_relics() -> void:
	var w := _world()
	_wear(w, "comma_ring")
	var p := w.player
	p.rune = 0.0
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos + Vector2(3, 0)
	p._skill_buf_key = &"ult"
	p._skill_buf = 1.0
	var cost := float(p.skills[&"ult"].get("cost", 0.0))
	p.rune = cost
	p._try_skill(cmd)
	w.step(PlayerCmd.new())
	check(absf(p.rune - p.rune_max * 0.5) < 1.0, "쉼표 하나: 맺음 기술을 쓰면 룬빛 절반(%.1f / %.1f)" % [p.rune, p.rune_max])
	var w2 := _world()
	_wear_raw(w2, "coal_pouch")
	var es: Array[Enemy] = []
	for i in 8:
		es.append(_dummy(w2, w2.player.pos + Vector2.from_angle(TAU * i / 8.0) * 4.0))
	w2.step(PlayerCmd.new())
	var p2 := w2.player
	p2.rune = 999.0
	var c2 := PlayerCmd.new()
	c2.cursor = p2.pos + Vector2(3, 0)
	p2._skill_buf_key = &"ult"
	p2._skill_buf = 1.0
	p2._try_skill(c2)
	var evs: Array[Dictionary] = []
	for i in 90:
		w2.step(PlayerCmd.new())
		evs.append_array(w2.events.drain())
	var bursts := evs.filter(func(ev: Dictionary) -> bool: return ev.get("kind") == &"delayed_strike" and str(ev.get("key", "")) == "u_coal_pouch")
	check(bursts.size() == 8, "불씨 주머니: 맺음 기술에 숯불 여덟이 차례로(%d)" % bursts.size())
	var w3 := _world("mage")
	_wear_raw(w3, "spare_ink")
	var p3 := w3.player
	p3.rune = 999.0
	var c3 := PlayerCmd.new()
	c3.cursor = p3.pos + Vector2(6, 0)
	p3._skill_buf_key = &"ult"
	p3._skill_buf = 1.0
	p3._try_skill(c3)
	var t_end := -1.0
	var t_ink := -1.0
	for i in 400:
		w3.step(PlayerCmd.new())
		for ev: Dictionary in w3.events.drain():
			if ev.get("kind") == &"unique_proc" and str(ev.get("id", "")) == "spare_ink" and ev.has("late"):
				t_end = w3.time
			if ev.get("kind") == &"delayed_strike" and str(ev.get("key", "")) == "u_spare_ink":
				t_ink = w3.time
		if t_ink > 0.0:
			break
	check(t_end > 0.0 and absf(t_ink - t_end - 1.0) < 0.05, "여벌 먹통: 맺음이 끝난 1초 뒤 터짐(%.2f → %.2f)" % [t_end, t_ink])


func test_shoulder_relics() -> void:
	var w := _world()
	_wear_raw(w, "gate_shoulder")
	var p := w.player
	p.embers = 5
	var gz0 := w.combat.zones.size()
	p.burn_n += 1
	p.burned = 5
	w.step(PlayerCmd.new())
	var wall := w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["key"]) == "u_gate_shoulder")
	check(wall.size() == 1 and float(wall[0]["drift"]) > 0.0 and float(wall[0]["drift_left"]) <= 8.0 + 0.01, "성문을 멘 어깨: 불씨를 태우면 앞으로 8m 밀려 나가는 불벽")
	p.burn_n += 1
	p.burned = 2
	w.step(PlayerCmd.new())
	check(w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["key"]) == "u_gate_shoulder").size() == 1, "불씨 둘은 안 셈(셋부터)")
	check(gz0 >= 0, "")
	var w2 := _world()
	_wear_raw(w2, "lamp_yoke")
	var hits := 0
	for i in 200:
		var k := _dummy(w2, w2.player.pos + Vector2(3, 0))
		w2.step(PlayerCmd.new())
		w2.events.drain()
		w2.hit_enemy(k, 1e12, 0.0, Vector2.RIGHT, "combo", &"")
		for ev: Dictionary in w2.events.drain():
			if ev.get("kind") == &"delayed_strike" and str(ev.get("key", "")) == "u_lamp_yoke":
				hits += 1
	check(hits >= 8 and hits <= 35, "등을 진 자의 멍에: 처치 열에 한 번쯤 빛 파도(200에 %d)" % hits)
	var w3 := _world()
	_wear_raw(w3, "cracked_plate")
	for i in 4:
		_dummy(w3, w3.player.pos + Vector2(4 + i, i - 1.5))
	w3.step(PlayerCmd.new())
	_cast_id(w3, "hoeri", w3.player.pos + Vector2(3, 0), 0.05)
	var shards := w3.combat.projectiles.filter(func(pr: Dictionary) -> bool: return str(pr["key"]) == "u_cracked_plate")
	check(shards.size() == 3, "금 간 룬 판: 기술을 쓰면 가까운 적 셋에게 조각(%d)" % shards.size())


func test_pants_relics() -> void:
	var w := _world("hunter")
	_wear_raw(w, "wet_knees")
	var p := w.player
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos + Vector2(6, 0)
	p._start_dash(cmd)
	var evs: Array[Dictionary] = []
	for i in 40:
		w.step(PlayerCmd.new())
		evs.append_array(w.events.drain())
	var arrows := evs.filter(func(ev: Dictionary) -> bool: return ev.get("kind") == &"delayed_strike" and str(ev.get("key", "")) == "u_wet_knees")
	check(arrows.size() == 5, "이슬에 젖은 무릎: 지나온 길에서 화살 다섯(%d)" % arrows.size())
	var w2 := _world()
	_wear_raw(w2, "unbent_stone")
	var p2 := w2.player
	var c2 := PlayerCmd.new()
	c2.cursor = p2.pos + Vector2(6, 0)
	p2._start_dash(c2)
	var e2: Enemy = null
	var hit := false
	for i in 40:
		w2.step(PlayerCmd.new())
		if e2 == null and p2.act == Player.Act.DASH:
			e2 = _dummy(w2, p2.dash_from + Vector2(6.5, 0.8))
		for ev: Dictionary in w2.events.drain():
			if ev.get("kind") == &"hit" and e2 != null and int(ev["id"]) == e2.id and str(ev.get("src", "")) == "unique":
				hit = true
	check(hit, "굽혀지지 않은 돌 무릎: 회피가 끝난 자리 둘레 3m")
	var w3 := _world("mage")
	_wear_raw(w3, "standing_reader")
	_cast_id(w3, "doenseori", w3.player.pos + Vector2(6, 0), 0.1)
	var rz := w3.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["key"]) == "u_standing_reader")
	check(rz.size() == 1 and (rz[0]["pos"] as Vector2).distance_to(w3.player.pos) < 1.0, "서서 읽은 밤: 룬 기술을 쓰면 발밑 룬 원")
	var w4 := _world()
	_wear_raw(w4, "crowd_walker")
	var p4 := w4.player
	var walk := PlayerCmd.new()
	walk.cursor = p4.pos + Vector2(12, 0)
	walk.move_held = true
	walk.move_pressed = true
	for i in 60:
		w4.step(walk)
	var marks := w4.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["key"]) == "u_crowd_walker")
	check(marks.size() >= 2, "떼를 헤친 바짓단: 걸은 길에 빛 자국(%d)" % marks.size())


func test_belt_relics() -> void:
	var w := _world()
	_wear_raw(w, "twisted_wick")
	var a := _dummy(w, w.player.pos + Vector2(4, 0))
	var b := _dummy(w, w.player.pos + Vector2(8, 0))
	w.step(PlayerCmd.new())
	w.player.hp = 1.0
	w.player.light = w.player.light_cap
	w.player.pour()
	w.step(PlayerCmd.new())
	check(a.burn_t > 0.0 and b.burn_t <= 0.0, "꼬아 둔 심지: 부으면 둘레 5m 적이 불붙음")
	var w2 := _world()
	_wear_raw(w2, "toll_chain")
	var p2 := w2.player
	var el := _dummy(w2, p2.pos + Vector2(4, 0))
	el.rank = "elite"
	var others: Array[Enemy] = []
	for i in 7:
		others.append(_dummy(w2, el.pos + Vector2.from_angle(TAU * i / 7.0) * 3.0))
	w2.step(PlayerCmd.new())
	w2.events.drain()
	w2.hit_enemy(el, 1e12, 0.0, Vector2.RIGHT, "combo", &"")
	var n := 0
	for ev: Dictionary in w2.events.drain():
		if ev.get("kind") == &"hit" and str(ev.get("src", "")) == "unique":
			n += 1
	check(n == 6, "통행세 사슬: 정예가 쓰러지면 가까운 여섯(%d)" % n)
	var plain := _dummy(w2, p2.pos + Vector2(-4, 0))
	w2.step(PlayerCmd.new())
	w2.events.drain()
	w2.hit_enemy(plain, 1e12, 0.0, Vector2.RIGHT, "combo", &"")
	check(not w2.events.drain().any(func(ev: Dictionary) -> bool: return ev.get("kind") == &"hit" and str(ev.get("src", "")) == "unique"), "보통 적은 안 켬")


func test_chase_first_boss_and_pity() -> void:
	var w := _world()
	var g := w.player.growth
	var boss := w.add_enemy("brute", w.player.pos + Vector2(3, 0))
	boss.rank = "boss"
	var key := Loot.chase_key(w, boss)
	w.map.id = "dungeon_01"
	key = Loot.chase_key(w, boss)
	var got := w.loot.chase_drop(w, boss)
	check(got != "", "보스 처음 쓰러뜨림: 표에서 하나 확정(%s)" % got)
	check(Gear.unique_def(_cfg(w), got).get("from", []).has(key), "그 보스 표에 있는 것")
	check(w.loot.drops.any(func(d: Dictionary) -> bool: return d["item"].has("unique")), "바닥에 고대 유물")
	var misses := 0
	var top := 0.0
	for i in 40:
		var r := w.loot.chase_drop(w, boss)
		if r == "":
			misses += 1
			top = maxf(top, float(g.chase.get(key, 0.0)))
	check(misses < 40, "두 번째부터는 확률 + 불운 막이(40번 중 %d번 놓침)" % misses)
	check(top <= 0.6 + 1e-6, "불운 막이 상한 0.6(%.2f)" % top)
	var named := w.add_enemy("brute", w.player.pos + Vector2(4, 0))
	named.rank = "named"
	named.name = "사슬 감독 브렌"
	var pool := Loot.chase_pool(_cfg(w), Loot.chase_key(w, named), "berserker")
	check(pool.size() >= 2, "네임드 브렌의 표: 불씨 왕관·돌아보지 않는 발(%d)" % pool.size())
	var d := g.to_dict() if g.has_method("to_dict") else {}
	check(d.is_empty() or (d.has("chase") and d.has("chase_got")), "불운 막이·첫 처치가 저장됨")


## 기술 넓이(장비 「넓힘」·지능 길)는 apply_gear를 몇 번 불러도 한 번만 곱함(g1.3.380 — 고유 룬이 없는 기술은 원본이 거듭 넓어지던 것).
func test_area_not_compounded() -> void:
	var w := _world()
	var p := w.player
	_slot(w, "skill_q", "salbyeol")
	var r0 := float(p._skills_src[&"skill_q"]["strikes"][0]["radius"])
	p.growth._gear_sum["area"] = 0.2
	for n in 3:
		p.apply_gear()
	var want := r0 * (1.0 + 0.2 + p.tree_area())
	near(float(p.skills[&"skill_q"]["strikes"][0]["radius"]), want, 0.001, "세 번 불러도 한 번만 넓힘")
	near(float(p._skills_src[&"skill_q"]["strikes"][0]["radius"]), r0, 0.0001, "원본은 그대로")
	_wear(w, "long_leap")   # 고유 룬이 있는 기술도 같은 넓이(끼우면 장비 합을 다시 세므로 넓힘을 다시 넣음)
	p.growth._gear_sum["area"] = 0.2
	p.apply_gear()
	p.apply_gear()
	near(float(p.skills[&"skill_q"]["strikes"][0]["radius"]), want, 0.001, "유물을 껴도 원래 판정 넓이 같음")
	World.release_made()


## 유물이 붙인 판정(append · then)은 「마지막 판정」을 가져가지 않음(g1.3.380 — 밸런스 스레드).
func test_relic_strikes_dont_take_last() -> void:
	var w := _world()
	var p := w.player
	_slot(w, "skill_q", "salbyeol")
	_wear(w, "long_leap")
	_wear(w, "twin_star")
	var d: Dictionary = p.skills[&"skill_q"]
	var ss: Array = d["strikes"]
	eq(int(d["last_i"]), 0, "마지막 판정 번호는 원래 판정")
	check(ss.size() == 3 and bool(ss[1].get("uniq", false)) and bool(ss[2].get("uniq", false)), "다리뼈가 붙인 판정 둘에 표시")
	check(bool((ss[0]["then"] as Dictionary).get("uniq", false)), "쌍둥이 별(then)에 표시")
	check(not World._then_own(ss[0]), "원래 판정은 마지막 몫을 그대로 가짐")
	check(not bool(ss[0].get("uniq", false)), "원래 판정엔 표시 없음")
	_slot(w, "ult", "sareum")   # 제 then이 있는 기술 + 유물 then.then(빈 옥좌의 칙령)
	check(World._then_own(p.skills[&"ult"]["strikes"][0]), "제 then은 그대로 마지막을 넘겨받음")
	_wear(w, "long_verdict")
	var s0: Dictionary = p.skills[&"ult"]["strikes"][0]
	check(World._then_own(s0) and not World._then_own(s0["then"]), "칙령이 붙인 then.then은 마지막을 안 가져감")
	check(bool(s0["then"]["then"].get("uniq", false)) and bool(s0["then"]["then"]["then"].get("uniq", false)), "이어지는 then까지 표시")
	check(not bool(s0["then"].get("uniq", false)), "원래 then엔 표시 없음")
	World.release_made()


## 보스는 던전 맨 아래층(_f2)에 있고 드랍 표는 던전 이름으로 적혀 있다: 층이 달라도 제 표를 찾아야 한다.
func test_boss_table_found_on_every_boss_floor() -> void:
	for mid: String in ["dungeon_01_f2", "dungeon_02_f2", "dungeon_03_f2", "rift_01_f2", "rift_02_f2", "monastery_01", "bulwark_top"]:
		for cls: String in ["berserker", "hunter", "mage"]:
			var d := default_data()
			d.class_id = cls
			var w := World.new(d, 5, mid)
			var e := w.add_enemy("gatekeeper", w.player.pos + Vector2(3, 0))
			e.rank = "boss"
			var key := Loot.chase_key(w, e)
			check(not key.contains("_f2"), "%s: 층 번호를 뗌(%s)" % [mid, key])
			check(not Loot.chase_pool(_cfg(w), key, cls).is_empty(), "%s: %s 보스 표가 비지 않음" % [cls, mid])
			var got := w.loot.chase_drop(w, e)
			check(got != "", "%s: %s 보스 첫 처치에 유물 확정" % [cls, mid])


## 처치·회피·숨등·자동 룬에서 터지는 새 유물: 때가 되면 정말 바닥·탄·판정이 생긴다.
func test_new_procs_fire() -> void:
	for row: Array in [["last_lamp_blade", "berserker", "kill"], ["root_bow", "hunter", "kill"], ["small_frost_ring", "mage", "auto_hit"],
			["sunken_bell", "berserker", "drink"], ["counted_lamps", "hunter", "dash"]]:
		var w := _world(str(row[1]))
		_wear(w, str(row[0]))
		var e := w.add_enemy("dummy", w.player.pos + Vector2(2, 0))
		w.step(PlayerCmd.new())   # 새로 선 적이 자리 표에 올라간 뒤
		var hp0 := e.hp
		var z0 := w.combat.zones.size()
		var p0 := w.combat.projectiles.size()
		w.uniq._fire(str(row[2]), w.player.pos, {"enemy": e})
		check(w.combat.zones.size() > z0 or w.combat.projectiles.size() > p0 or e.hp < hp0, "%s: 효과가 남" % str(row[0]))
