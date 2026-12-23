extends TestCase
## 무기 전용 옵션(12-23 장비 판 9): 무기 종류마다 다른 줄·무게·바탕 계열, 줄이 실제 계산을 바꾸는가.


func _cfg() -> Dictionary:
	return (JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json")) as Dictionary)["gear"]


func _world(cls: String) -> World:
	var d := default_data()
	d.class_id = cls
	var w := World.new(d, 1, "test_open")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _wear(w: World, stat: String, v: float) -> void:
	w.player.growth.equip["ring1"] = {"slot": "ring", "grade": 2, "ilvl": 10, "name": "시험", "base": {},
		"lines": [{"rune": "x", "stat": stat, "tier": 1, "val": v}]}
	w.player.growth._recount_gear()
	w.player.refresh_stats(false)


func test_each_weapon_has_its_own_line() -> void:
	var g := _cfg()
	var own := {}
	for kind: String in ["greatsword", "sns", "greataxe", "dual_axe", "bow", "dual_crossbow", "heavy_crossbow", "javelin",
			"staff", "orb", "tome", "chain_lamp"]:
		var pool := Gear.line_pool(g, "weapon", 100, kind)
		eq(pool.size(), 7, "%s: 공용 다섯 + 무기 하나 + 직업 하나" % kind)
		for rid: String in pool:
			var ks: Array = (g["lines"][rid] as Dictionary).get("kinds", [])
			if ks.size() == 1:
				own[rid] = kind
		check((g["families"] as Dictionary).has(kind) and (g["families"][kind] as Array).size() >= 3, "%s: 바탕 계열 셋 이상" % kind)
	eq(own.size(), 12, "무기마다 저만의 줄 하나")
	check(Gear.line_w(g, "hunt", "sns") > Gear.line_w(g, "hunt", "chain_lamp"), "검과 방패는 겨눔이 잦고 사슬등은 드묾")
	for s: String in ["helm", "boots", "ring"]:
		for rid: String in Gear.line_pool(g, s, 100, s):
			check(not (g["lines"][rid] as Dictionary).has("kinds"), "무기 밖 부위엔 무기 전용 줄이 안 붙음: %s" % rid)


func test_mark_line_only_on_marked() -> void:
	var w := _world("hunter")
	var a := w.add_enemy("dummy", w.player.pos + Vector2(4, 0))
	var b := w.add_enemy("dummy", w.player.pos + Vector2(6, 0))
	w.combat.set_mark(a)
	var ka := w.combat.dmg_k(a)
	var kb := w.combat.dmg_k(b)
	_wear(w, "mark_dmg", 0.2)
	check(is_equal_approx(w.combat.dmg_k(a), ka + 0.2), "표식: 표식 적에게만 더 셈")
	check(is_equal_approx(w.combat.dmg_k(b), kb), "표식: 다른 적은 그대로")


func test_ember_guard_line() -> void:
	var w := _world("berserker")
	var p := w.player
	var hurt: Array[float] = []
	for v: float in [0.0, 0.02]:
		_wear(w, "ember_guard", v)
		p.hp = p.hp_max
		p.iframe_t = 0.0
		p.embers = 5
		p.take_hit(10.0)
		hurt.append(p.hp_max - p.hp)
	check(is_equal_approx(hurt[1] / hurt[0], (1.0 - 0.05 * 5.0) / (1.0 - 0.03 * 5.0)), "잉걸: 불씨 다섯이면 덜 아픔(%s)" % str(hurt))
