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
	check(int(q["count"]) == 12 and float(q["spread"]) > 300.0, "갈래바람: 사방 열두 발")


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


func test_two_names_fixed_top() -> void:
	var w := _world()
	var cfg := _cfg(w)
	var u: Dictionary = {}
	for us: Variant in (cfg["uniques"] as Dictionary).values():
		if us is Array:
			for x: Dictionary in us:
				if str(x["id"]) == "two_names":
					u = x
	var it := Gear.make_unique(cfg, u, 40, Rng.new(4), w.player.class_id, w.data.balance["classes"], 77)
	for i in 2:
		var l: Dictionary = it["lines"][i]
		var tiers: Array = cfg["lines"][str(l["rune"])]["tiers"]
		check(int(l["tier"]) == tiers.size() and is_equal_approx(float(l["val"]), float(tiers[tiers.size() - 1][1])), "두 이름의 반지: 고정 줄은 가장 높은 단계의 가장 큰 값 (%s)" % str(l))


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
