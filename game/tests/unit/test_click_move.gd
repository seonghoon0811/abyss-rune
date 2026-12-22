extends TestCase
## 좌클릭이 맘대로 걸어가지 않게(g1.3.193, 성훈 님 12-22 「왜 자꾸 좌클릭이 맘대로 이동하는 현상이 있고」).
## 규칙: 빈 땅을 누르면 제자리에서 그 쪽으로 공격만 · 적을 눌렀을 때만 사거리까지 다가감 · 손을 떼면 바로 멈춤 ·
## 누른 채 끄는 동안 커서가 지나간 먼 적에게는 안 걸어감 · 활·지팡이는 사거리 안이면 한 걸음도 안 움직임. 세 직업 모두.


func _world(cls: String) -> World:
	var d := default_data()
	var w := World.new(d, 1, "test_open")
	w.auto_on = false
	if cls != "berserker":
		w.set_class(cls)
	return w


func _dummy(w: World, at: Vector2) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	e.hp_max = 99999.0
	e.hp = 99999.0
	return e


func _cmd(cursor: Vector2, held: bool, pressed: bool, target := -1) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	c.attack_held = held
	c.attack_pressed = pressed
	c.target_id = target
	return c


func _run(w: World, c: PlayerCmd, seconds: float) -> void:
	for i in int(seconds / w.dt):
		w.step(c)
		c.clear_presses()


func test_empty_ground_swings_in_place() -> void:
	for cls: String in ["berserker", "hunter", "mage"]:
		var w := _world(cls)
		var p := w.player.pos
		_run(w, _cmd(p + Vector2(4, 0), true, true), 2.5)
		check(w.player.pos.distance_to(p) < 0.2, "%s: 빈 땅을 누르고 있으면 제자리 (%.2fm 움직임)" % [cls, w.player.pos.distance_to(p)])


func test_drag_over_far_enemy_does_not_walk() -> void:
	for cls: String in ["berserker", "hunter", "mage"]:
		var w := _world(cls)
		var p := w.player.pos
		var far := _dummy(w, p + Vector2(22, 0))
		_run(w, _cmd(p + Vector2(3, 0), true, true), 0.3)   # 빈 땅을 눌러 휘두르기 시작
		_run(w, _cmd(far.pos, true, false, far.id), 1.5)    # 누른 채 커서가 먼 적 위로
		check(w.player.pos.distance_to(p) < 0.3, "%s: 끄는 동안 지나간 먼 적에게 안 걸어감 (%.2fm)" % [cls, w.player.pos.distance_to(p)])


func test_press_on_enemy_approaches_and_release_stops() -> void:
	for cls: String in ["berserker", "hunter", "mage"]:
		var w := _world(cls)
		var p := w.player.pos
		var far := _dummy(w, p + Vector2(26, 0))
		_run(w, _cmd(far.pos, true, true, far.id), 0.6)
		var moved := w.player.pos.distance_to(p)
		check(moved > 1.5, "%s: 먼 적을 누르고 있으면 다가감 (%.2fm)" % [cls, moved])
		var q := w.player.pos
		_run(w, _cmd(far.pos, false, false, far.id), 0.6)   # 손을 뗌(커서는 그대로 적 위)
		check(w.player.pos.distance_to(q) < 0.6, "%s: 손을 떼면 바로 멈춤 (%.2fm 더 감)" % [cls, w.player.pos.distance_to(q)])


func test_ranged_in_range_never_steps() -> void:
	for cls: String in ["hunter", "mage"]:
		var w := _world(cls)
		var p := w.player.pos
		var d := _dummy(w, p + Vector2(9, 0))
		_run(w, _cmd(d.pos, true, true, d.id), 2.5)
		check(w.player.pos.distance_to(p) < 0.05, "%s: 사거리 안 적은 제자리에서 쏨 (%.2fm)" % [cls, w.player.pos.distance_to(p)])


func test_no_input_never_moves() -> void:
	# 아무것도 안 누르면(자동 기술 켬, 둘레에 적) 몸이 혼자 움직이지 않는다 — 옛 쫓던 적이 남아 있어도
	for cls: String in ["berserker", "hunter", "mage"]:
		var w := _world(cls)
		w.auto_on = true
		var p := w.player.pos
		var far := _dummy(w, p + Vector2(20, 4))
		_dummy(w, p + Vector2(2.5, 0))
		_run(w, _cmd(far.pos, true, true, far.id), 0.2)   # 먼 적을 눌렀다가
		var q := w.player.pos
		_run(w, PlayerCmd.new(), 6.0)                       # 손을 떼고 6초 가만히
		check(w.player.pos.distance_to(q) < 0.6, "%s: 손 뗀 뒤 혼자 안 움직임 (%.2fm)" % [cls, w.player.pos.distance_to(q)])


func test_focus_loss_releases_held_input() -> void:
	var r := InputRouter.new()
	r._held[&"attack"] = true
	r._pending_attack = true
	r.release_all()
	check(r._held.is_empty() and not r._pending_attack and r.lost_focus, "창 초점을 잃으면 쥔 입력·모아 둔 누름을 지움")
	r.free()
