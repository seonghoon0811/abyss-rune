extends TestCase
## 장비 룬 줄 일곱 더함(g1.3.209, 시트 04 「장비_룬줄」 18~25행): 넓힘 · 겨눔 · 쓸기 · 머금음 · 버팀 · 가벼움 · 되받음.


func _world() -> World:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _wear(w: World, stat: String, v: float) -> void:
	w.player.growth.equip["ring1"] = {"slot": "ring", "grade": 2, "ilvl": 10, "name": "시험", "base": {}, "lines": [{"rune": "x", "stat": stat, "tier": 1, "val": v}]}
	w.player.growth._recount_gear()
	w.player.refresh_stats(false)


func test_pools_grow() -> void:
	var cfg: Dictionary = default_data().balance["gear"]
	for s: String in ["weapon", "gloves", "armor", "boots", "ring"]:
		check(Gear.line_pool(cfg, s, 99).size() >= 5, "%s 룬 줄 다섯 이상: %d" % [s, Gear.line_pool(cfg, s, 99).size()])


func test_area_scales_skill_shapes() -> void:
	var w := _world()
	var k: StringName = w.player.skills.keys()[0]
	var before := JSON.stringify(w.player.skills[k])
	_wear(w, "area", 0.5)
	var d := {"strikes": [{"radius": 2.0, "mul": 1.0}], "r": 1.0}
	Gear.scale_area(d, 1.5)
	check(is_equal_approx(float(d["strikes"][0]["radius"]), 3.0) and is_equal_approx(float(d["r"]), 1.5) and is_equal_approx(float(d["strikes"][0]["mul"]), 1.0), "반지름만 커짐")
	check(JSON.stringify(w.player.skills[k]) != before or not before.contains("radius"), "낀 동안 기술 넓이가 바뀜")


func test_flask_brace_lightfoot() -> void:
	var w := _world()
	var p := w.player
	_wear(w, "flask", 0.5)
	p.hp = 1.0
	p.pour()
	check(is_equal_approx(p.hp - 1.0 + p._heal_left, p.hp_max * p.flask_heal * 1.5), "머금음: 숨등 회복 1.5배")
	_wear(w, "after_hit_guard", 0.5)
	p.hp = p.hp_max
	p.iframe_t = 0.0
	p.take_hit(10.0)
	var h1 := p.hp_max - p.hp
	p.hp = p.hp_max
	p.take_hit(10.0)
	var h2 := p.hp_max - p.hp
	check(h2 < h1 * 0.6, "버팀: 맞은 뒤 2초 동안 덜 아픔(%.2f → %.2f)" % [h1, h2])
	_wear(w, "dash_cd", 0.2)
	var cmd := PlayerCmd.new()
	cmd.cursor = p.pos + Vector2(3, 0)
	p._start_dash(cmd)
	check(is_equal_approx(p.dash_cd_t, p.dash_cd * 0.8), "가벼움: 회피 재사용 대기 −20%")


func test_hunt_mow_riposte() -> void:
	var w := _world()
	var first := w.add_enemy("dummy", w.player.pos + Vector2(2, 0))
	var k0 := w.out_k(first, "combo", &"")
	_wear(w, "elite_dmg", 0.3)
	first.rank = "named"
	check(is_equal_approx(w.out_k(first, "combo", &""), k0 * 1.3), "겨눔: 이름 있는 적에게 +30%")
	first.rank = "normal"
	if not first.heavy():
		check(is_equal_approx(w.out_k(first, "combo", &""), k0), "겨눔: 일반 적엔 그대로")
	_wear(w, "crowd_dmg", 0.2)
	w.time += 1.0
	check(is_equal_approx(w.out_k(first, "combo", &""), k0), "쓸기: 적 하나면 그대로")
	for i in 7:
		w.add_enemy("dummy", w.player.pos + Vector2(1.0 + float(i) * 0.4, -1.0))
	w.time += 1.0
	check(w.crowd_n() > World.CROWD_N and is_equal_approx(w.out_k(first, "combo", &""), k0 * 1.2), "쓸기: 둘레 적 여덟 → +20%%(%d)" % w.crowd_n())
	_wear(w, "after_dash_dmg", 0.25)
	w.time += 1.0
	var cmd := PlayerCmd.new()
	cmd.cursor = w.player.pos + Vector2(3, 0)
	w.player._start_dash(cmd)
	check(is_equal_approx(w.out_k(first, "combo", &""), k0 * 1.25), "되받음: 회피 뒤 +25%")
