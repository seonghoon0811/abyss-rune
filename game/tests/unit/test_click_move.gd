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


## 바쁠 때 톡 누른 이동도 몸이 풀리면 그대로 간다(g1.3.544). 예전엔 평타·기술·회피·비틀거림 중의 누름이 사라졌다.
func test_move_tap_while_busy_is_kept() -> void:
	for cls: String in ["berserker", "hunter", "mage"]:
		for what: String in ["평타", "dash", "ult", "비틀"]:
			var w := _world(cls)
			var pl := w.player
			pl.rune = pl.rune_max
			var c := _cmd(pl.pos + Vector2(5, 0), false, what == "평타")
			if what == "비틀":
				pl._hold("stagger", 0.4, pl.pos + Vector2(2, 0))
			elif what != "평타":
				c.presses[StringName(what)] = true
			_run(w, c, 0.07)
			check(pl.act != Player.Act.FREE or pl.held_kind != "", "%s %s: 바쁨" % [cls, what])
			var goal := pl.pos + Vector2(-2, 4)
			var tap := PlayerCmd.new()
			tap.cursor = goal
			tap.move_pressed = true
			_run(w, tap, 0.05)
			_run(w, PlayerCmd.new(), 3.0)
			check(pl.pos.distance_to(goal) < 0.6, "%s %s 도중 톡 누른 곳으로 감(남은 거리 %.1fm)" % [cls, what, pl.pos.distance_to(goal)])


## 나중에 내린 명령이 이긴다: 땅을 누른 뒤 적을 치라고 누르면 옛 이동은 버린다.
func test_later_attack_drops_kept_move() -> void:
	var w := _world("berserker")
	var pl := w.player
	_run(w, _cmd(pl.pos + Vector2(3, 0), false, true), 0.1)
	var tap := PlayerCmd.new()
	tap.cursor = pl.pos + Vector2(-6, 0)
	tap.move_pressed = true
	_run(w, tap, 0.05)
	var at := pl.pos
	_run(w, _cmd(pl.pos + Vector2(3, 0), false, true), 2.0)
	check(pl.pos.distance_to(at) < 1.0, "평타를 새로 누르면 앞서 누른 이동은 버림(%.1fm)" % pl.pos.distance_to(at))


## 왼쪽을 쥔 채 오른쪽을 누르면 움직이고, 오른쪽을 떼면 다시 친다.
func test_move_pressed_last_beats_held_attack() -> void:
	var w := _world("berserker")
	var pl := w.player
	_run(w, _cmd(pl.pos + Vector2(3, 0), true, true), 0.3)
	var at := pl.pos
	var c := _cmd(pl.pos + Vector2(-20, 0), true, false)
	c.move_held = true
	c.move_pressed = true
	_run(w, c, 1.5)
	check(pl.pos.distance_to(at) > 4.0, "나중에 누른 이동이 이김(%.1fm)" % pl.pos.distance_to(at))
	_run(w, _cmd(pl.pos + Vector2(3, 0), true, false), 0.1)
	check(pl.act == Player.Act.ATTACK, "이동을 떼면 쥐고 있던 평타를 다시 침")


## 회피와 기술은 평타를 막 휘두르기 시작했을 때 눌러도 먹는다.
func test_dash_and_skill_during_swing() -> void:
	var w := _world("berserker")
	var pl := w.player
	_run(w, _cmd(pl.pos + Vector2(3, 0), false, true), 0.05)
	var c := _cmd(pl.pos + Vector2(-5, 0), false, false)
	c.presses[&"dash"] = true
	w.step(c)
	check(pl.act == Player.Act.DASH, "휘두르는 도중 회피가 바로 나감")
	w = _world("berserker")
	pl = w.player
	pl.rune = pl.rune_max
	_run(w, _cmd(pl.pos + Vector2(3, 0), false, true), 0.05)
	c = _cmd(pl.pos + Vector2(3, 0), false, false)
	c.presses[&"ult"] = true
	w.step(c)
	_run(w, PlayerCmd.new(), 0.6)
	check(pl.act == Player.Act.SKILL, "휘두르는 도중 누른 기술이 이어서 나감")


## 마우스 단추를 쥔 채 창 끝을 스쳐도 달리던 것이 끊기지 않는다. 쥐지 않았으면 그대로 비운다.
func test_mouse_exit_keeps_held_move() -> void:
	var r := InputRouter.new()
	r._held[&"move"] = true
	r._notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	check(r._held.has(&"move") and not r.lost_focus, "쥔 이동은 창 끝을 스쳐도 그대로")
	r._held.clear()
	r._pending[&"dash"] = true
	r._notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	check(r._pending.is_empty(), "쥐지 않았으면 모아 둔 누름을 비움")
	r.free()
