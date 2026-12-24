extends "res://tests/unit/skill_evo_base.gd"
## 점등사 기술 변화 열두 갈래(12-24, GlyphForms): 갈래마다 「다른 기술」이 되는 규칙 하나씩.


func _mage() -> World:
	return _world("mage")


func _glyph(w: World, at: Vector2, gk := "bolt") -> void:
	w.combat.add_zone({"kind": "glyph", "glyph": gk, "r": 2.4, "time": 9.0}, at, "skill", &"skill_e")


func _glyphs(w: World) -> int:
	return w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["glyph"]) != "").size()


func _hits(evs: Array[Dictionary], e: Enemy) -> int:
	return _of(evs, &"hit").filter(func(h: Dictionary) -> bool: return h["id"] == e.id).size()


## 이어 누르기: 첫 번 쓰고 gap초 뒤 다시 누름.
func _again(w: World, cursor: Vector2, gap: float, rest: float) -> Array[Dictionary]:
	var evs := _run(w, _cmd(cursor), gap)
	evs.append_array(_run(w, _cmd(cursor, &"skill_w"), rest))
	return evs


## 오른쪽으로 걸음(오른쪽 단추를 누른 채).
func _walk(w: World, secs: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(secs / 0.25):
		var c := _cmd(w.player.pos + Vector2(6, 0))
		c.move_held = true
		c.move_pressed = i == 0
		evs.append_array(_run(w, c, 0.25))
	return evs


func test_thunder_steps_follow_my_feet() -> void:
	var w := _mage()
	_form(w, "byeorak", "a2")
	var p := w.player.pos
	var cmd := _cmd(p + Vector2(8, 0), &"skill_w")
	var evs := _run(w, cmd, 0.5)
	evs.append_array(_walk(w, 7.5))
	var st := _of(evs, &"form_step")
	check(st.size() >= 10, "걸으며 발자국이 이어짐(%d)" % st.size())
	check((st.back()["pos"] as Vector2).distance_to(st[0]["pos"]) > 4.0, "발자국은 걸어온 길 위에")
	check(_of(evs, &"form_chain").size() == 1, "끝날 때 발자국이 이어짐")
	check(_of(evs, &"zone_add").any(func(z: Dictionary) -> bool: return str(z["glyph"]) == "bolt"), "네 걸음마다 벼락 글자")


func test_thunder_spear_and_tether() -> void:
	for k: String in ["b", "b2"]:
		var w := _mage()
		_form(w, "byeorak", k)
		var p := w.player.pos
		var mid := _dummy(w, p + Vector2(4, 0))
		var evs := _run(w, _cmd(p + Vector2(9, 0), &"skill_w"), 5.0)
		check(_forms(evs) == ["thunder_rod"], k + ": 창이 꽂힘")
		var n := _hits(evs, mid)
		check(n == 1 if k == "b" else n > 8, "%s: 길 가운데 적이 맞은 수 %d(고삐면 줄이 계속 벰)" % [k, n])


func test_lantern_tide_rides_and_returns() -> void:
	var w := _mage()
	_form(w, "bandi", "a2")
	var p := w.player.pos
	var cmd := _cmd(p + Vector2(8, 0), &"skill_w")
	var evs := _run(w, cmd, 0.6)
	check(w.combat.haste_at(w.player.pos) > 0.4, "물결 위에서 빨라짐")
	evs.append_array(_walk(w, 1.0))
	var e := _dummy(w, w.player.pos + Vector2(-2.0, 3.4))   # 지나온 길 곁 — 물결(2.6m)엔 안 닿고 되밀려오는 물결엔 닿는 자리는 아님
	var on := _dummy(w, p + Vector2(1.0, 0.0))
	evs = _walk(w, 3.5)
	check(_of(evs, &"form_chain").size() == 1 and _hits(evs, on) >= 1, "지나온 길을 되짚어 휩씀")
	check(_hits(evs, e) <= 1, "길 밖은 거의 안 맞음")


func test_great_lantern_pops_on_second_press() -> void:
	var w := _mage()
	_form(w, "bandi", "b2")
	var p := w.player.pos
	_dummy(w, p + Vector2(4.5, 0))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 0.9)
	check(_of(evs, &"delayed_strike").is_empty(), "아직 안 터짐")
	evs = _again(w, p + Vector2(8, 0), 0.1, 0.5)
	check(_of(evs, &"delayed_strike").any(func(d: Dictionary) -> bool: return d["sub"] == "great_lantern_pop"), "다시 누르면 터짐")
	check(_of(evs, &"proj_fire").size() == 12, "작은 등 열둘이 흩어짐(%d)" % _of(evs, &"proj_fire").size())


func test_ice_walls_topple_toward_each_other() -> void:
	var w := _mage()
	_form(w, "sareoreum", "a2")
	var p := w.player.pos
	var e := _dummy(w, p + Vector2(5.2, 0))
	var out := _dummy(w, p + Vector2(5.2, 8.5))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 2.6)
	var tp := _of(evs, &"delayed_strike").filter(func(d: Dictionary) -> bool: return d["sub"] == "form_topple")
	check(tp.size() == 2 and (tp[0]["dir"] as Vector2).dot(tp[1]["dir"]) < -0.9, "두 벽이 마주 넘어짐")
	check(_hits(evs, e) >= 2, "사이의 적은 둘 다 맞음(%d)" % _hits(evs, e))
	eq(_hits(evs, out), 0, "벽 끝 밖은 안 맞음")


func test_snow_cloak_breaks() -> void:
	var w := _mage()
	_form(w, "sareoreum", "b2")
	var p := w.player.pos
	var e := _dummy(w, p + Vector2(3, 0))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 1.2)
	check(_hits(evs, e) >= 2, "두른 눈보라가 벰")
	evs = _again(w, p + Vector2(8, 0), 0.1, 0.4)
	check(_of(evs, &"freeze").size() >= 1 and _of(evs, &"proj_fire").size() == 12, "다시 누르면 얼려 깨지고 조각이 날아감")


func test_moving_shade_follows_cursor() -> void:
	var w := _mage()
	_form(w, "geuneul", "a2")
	var p := w.player.pos
	var evs := _run(w, _cmd(p + Vector2(5, 0), &"skill_w"), 0.8)
	evs.append_array(_run(w, _cmd(p + Vector2(5, 9)), 1.6))
	var z: Array = w.combat.zones.filter(func(o: Dictionary) -> bool: return o["form"] == "moving_shade")
	check(z.size() == 1 and (z[0]["pos"] as Vector2).distance_to(p + Vector2(5, 9)) < 1.0, "그늘이 커서를 따라감")
	check(_of(evs, &"form_step").size() >= 3, "지난 자리마다 기둥")
	_run(w, _cmd(p + Vector2(5, 9)), 3.2)
	eq(_glyphs(w), 1, "멈춘 자리에 그믐 글자")


func test_swallowed_light_grows_and_spits() -> void:
	var dmg := []
	for n: int in [0, 3]:
		var w := _mage()
		_form(w, "geuneul", "b2")
		var p := w.player.pos
		var e := _dummy(w, p + Vector2(6, 0))
		for j in n:
			_glyph(w, p + Vector2(-4, -3 + 3 * j))
		var evs := _run(w, _cmd(p + Vector2(6, 0), &"skill_w"), 1.4)
		check(int(_of(evs, &"form_swallow")[0]["n"]) == n, "글자 %d개를 삼킴" % n)
		var top := 0.0
		for h in _of(evs, &"hit"):
			if h["id"] == e.id and not bool(h["crit"]):
				top = maxf(top, float(h["dmg"]))
		dmg.append(top)
		_run(w, _cmd(p + Vector2(6, 0)), 0.8)
		eq(_glyphs(w), 3, "글자 셋을 다시 새김")
	check(float(dmg[1]) > float(dmg[0]) * 1.6, "삼킨 만큼 세짐(%s)" % str(dmg))


func test_bent_ray_reads_glyphs_first() -> void:
	var w := _mage()
	_form(w, "haetgwi", "a2")
	var p := w.player.pos
	_glyph(w, p + Vector2(7, 0))
	_glyph(w, p + Vector2(7, 7))
	var e := _dummy(w, p + Vector2(1, 9))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 1.2)
	var pts: Array = _of(evs, &"form_ray")[0]["pts"]
	check(pts.size() >= 4 and (pts[1] as Vector2).distance_to(p + Vector2(7, 0)) < 0.1 and (pts[2] as Vector2).distance_to(p + Vector2(7, 7)) < 0.1,
		"글자에서 글자로 꺾임")
	check(_of(evs, &"glyph_read").size() == 2, "지난 글자가 읽힘(%d)" % _of(evs, &"glyph_read").size())
	check(_hits(evs, e) >= 1, "그다음은 적으로")


func test_light_blade_hits_once_a_turn() -> void:
	var w := _mage()
	_form(w, "haetgwi", "b")
	var p := w.player.pos
	var near := _dummy(w, p + Vector2(-3, 0))
	var far := _dummy(w, p + Vector2(0, 8))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 2.6)
	check(_hits(evs, near) in [2, 3] and _hits(evs, far) in [2, 3], "두 바퀴면 두세 번(%d·%d)" % [_hits(evs, near), _hits(evs, far)])
	var w2 := _mage()
	_form(w2, "haetgwi", "b2")
	var by := _dummy(w2, p + Vector2(0, 14))
	_glyph(w2, p + Vector2(0, 11))
	evs = _run(w2, _cmd(p + Vector2(8, 0), &"skill_w"), 2.6)
	check(_hits(evs, by) >= 2, "글자의 빛칼도 벰(%d)" % _hits(evs, by))


func test_glyph_swap_three_times_and_triangle() -> void:
	var w := _mage()
	_form(w, "jinggeomdari", "a2")
	var p := w.player.pos
	_glyph(w, p + Vector2(8, 0))
	var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 0.5)
	check(w.player.pos.distance_to(p + Vector2(8, 0)) < 0.5, "글자 자리로 옮김")
	check(_glyphs(w) == 1, "떠난 자리에 글자")
	var mid := _dummy(w, p + Vector2(7, 3.5))
	evs = _again(w, p + Vector2(2, 5), 0.05, 0.45)
	check(w.player.pos.distance_to(p + Vector2(2, 5)) < 1.5, "글자가 커서 곁에 없으면 커서 자리로(%s)" % str(w.player.pos))
	evs.append_array(_again(w, p + Vector2(9, 7), 0.05, 1.0))
	check(_of(evs, &"glyph_hop").size() == 2, "세 번까지 이어 누름(%d)" % (1 + _of(evs, &"glyph_hop").size()))
	check(_of(evs, &"form_tri").size() == 1, "세 자리를 이음")
	check(_hits(evs, mid) >= 1, "안쪽의 적이 맞음(%s 안 %s)" % [str(_of(evs, &"form_tri")), str(mid.pos)])


func test_glyph_hurl_takes_all() -> void:
	for k: String in ["b", "b2"]:
		var w := _mage()
		_form(w, "jinggeomdari", k)
		var p := w.player.pos
		for j in 3:
			_glyph(w, p + Vector2(-3, -3 + 3 * j), "ember")
		var e := _dummy(w, p + Vector2(8, 0))
		var evs := _run(w, _cmd(p + Vector2(8, 0), &"skill_w"), 1.6)
		check((_of(evs, &"form_hurl")[0]["from"] as Array).size() == 3, "글자 셋을 떼어 냄")
		eq(_hits(evs, e), 3, "차례로 셋이 꽂힘")
		eq(_glyphs(w), 0 if k == "b" else 3, k + ": 남은 글자")
