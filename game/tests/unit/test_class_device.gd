extends TestCase
## 직업 장치가 무리에게 하는 일(src/sim/class_device.gd, 기획서 02·03, 시트 01 직업_장치).


func _world(cls: String) -> World:
	var d := default_data()
	d.class_id = cls
	var w := World.new(d, 5, "test_open")
	w.enemies.clear()
	return w


func _foe(w: World, at: Vector2, hp := 1e6) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.hp_max = hp
	e.hp = hp
	return e


func _pass(w: World, t: float) -> Array:
	var out: Array = []
	var cmd := PlayerCmd.new()
	cmd.cursor = w.player.pos + Vector2(3, 0)
	for i in int(t / w.dt):
		w.step(cmd)
		out.append_array(w.events.drain())
	return out


func test_flare_grows_with_embers() -> void:
	var w := _world("berserker")
	var near := _foe(w, w.player.pos + Vector2(0, 3.0))
	var far := _foe(w, w.player.pos + Vector2(0, -5.6))
	w.device.on_burn(1, &"skill_w")
	_pass(w, 0.3)
	check(near.hp < near.hp_max and far.hp == far.hp_max, "불씨 하나면 가까운 적만")
	check(w.player.device_hurt < 1.0, "태운 뒤 잠깐 덜 다침")
	w.device.on_burn(5, &"skill_w")
	_pass(w, 0.3)
	check(far.hp < far.hp_max, "다섯을 태우면 먼 적까지")
	_pass(w, 3.2)
	check(is_equal_approx(w.player.device_hurt, 1.0), "덜 다치는 동안은 끝이 있음")


func test_ember_reach() -> void:
	var w := _world("berserker")
	check(is_equal_approx(w.player.ember_reach(), 1.0), "불씨가 없으면 그대로")
	w.player.add_ember(5)
	check(w.player.ember_reach() > 1.2, "불씨 다섯이면 칼끝이 길어짐")


func test_chase_line_cuts_between() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var prey := _foe(w, p + Vector2(4, 0), 1.0)
	var mid := _foe(w, p + Vector2(7, 0))
	mid.radius = 0.4
	var next := _foe(w, p + Vector2(5.5, 1.0))
	var off := _foe(w, p + Vector2(4, -4))
	w.step(PlayerCmd.new())   # 공간 해시에 넣음
	w.combat.set_mark(prey)
	w.hit_enemy(prey, 9.0, 0.0, Vector2.RIGHT, "combo", &"combo")
	_pass(w, 0.3)
	check(next.hp < next.hp_max, "표식이 옮아간 적까지 바람 줄이 벰")
	check(off.hp == off.hp_max, "줄 밖의 적은 그대로")
	check(w.player.device_speed > 0.0, "이어 쫓으면 걸음이 빨라짐")
	_pass(w, 3.2)
	check(is_equal_approx(w.player.device_speed, 0.0), "멈추면 다시 제 걸음")


func test_linked_glyphs_read_together() -> void:
	var w := _world("mage")
	var p := w.player.pos
	var spots := [p + Vector2(4, 0), p + Vector2(9, 3), p + Vector2(9, -3)]
	var inside := _foe(w, p + Vector2(7.2, 0))
	for s: Vector2 in spots:
		w.combat.add_zone({"kind": "glyph", "glyph": "ember", "r": 1.0, "time": 9.0}, s, "skill", &"skill_w")
	w.combat._burst_glyph(w.combat.zones[0])
	var evs := _pass(w, 0.8)
	check(w.combat.zones.is_empty(), "하나를 읽으면 셋이 함께 읽힘")
	check(inside.hp < inside.hp_max, "셋이 두른 안쪽도 맞음")
	check(evs.size() > 0, "")


func test_far_glyph_stays() -> void:
	var w := _world("mage")
	for x: float in [2.0, 14.0]:
		w.combat.add_zone({"kind": "glyph", "glyph": "ember", "r": 1.0, "time": 9.0}, w.player.pos + Vector2(x, 0), "skill", &"skill_w")
	w.combat._burst_glyph(w.combat.zones[0])
	check(w.combat.zones.size() == 1, "멀리 떨어진 문자는 이어지지 않음")


func test_fourth_glyph_reads_three() -> void:
	var w := _world("mage")
	for i in 4:
		w.combat.add_zone({"kind": "glyph", "glyph": "ember", "r": 1.0, "time": 9.0}, w.player.pos + Vector2(3 + 2 * i, 0), "skill", &"skill_w")
	check(w.combat.zones.size() == 1, "넷째를 새기면 앞의 셋이 읽히고 새 문자만 남음 (%d)" % w.combat.zones.size())


func test_run_and_shoot() -> void:
	var w := _world("hunter")
	var p := w.player.pos
	var e := _foe(w, p + Vector2(6, 0))
	var cmd := PlayerCmd.new()
	cmd.attack_held = true
	cmd.move_held = true
	cmd.cursor = p + Vector2(-20, 0)
	w.player._run_shoot = {"on": true, "k": 0.8, "range": 12.0}
	for i in int(1.0 / w.dt):
		w.step(cmd)
	check(w.player.pos.x < p.x - 2.5, "쏘는 동안에도 커서 쪽으로 달림")
	check(e.hp < e.hp_max, "달리는 쪽과 다른 쪽의 적을 맞힘")
