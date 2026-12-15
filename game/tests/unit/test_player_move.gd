extends TestCase
## 플레이어 이동 규칙(Q2 1-7 가속·즉시 멈춤, Q3 1-5 몸 돌리기).


func _move_cmd(point: Vector2, held: bool) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = point
	c.move_held = held
	c.move_pressed = true
	return c


func test_reaches_click_point_and_stops() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var goal := Vector2(10.0, 0.0)
	w.step(_move_cmd(goal, false))
	var idle := PlayerCmd.new()
	var ticks := 1
	while w.player.has_target and ticks < 600:
		w.step(idle)
		ticks += 1
	near(w.player.pos.distance_to(goal), 0.0, 0.13, "클릭한 곳에 도착")
	var expected := 10.0 / w.player.speed
	between(float(ticks) * w.dt, expected, expected + 0.1, "직선 10m 걸리는 시간 ≈ 거리/속도(가속 손실 0.1초 이내)")
	eq(w.player.vel, Vector2.ZERO, "도착하면 즉시 멈춤")


func test_acceleration_is_quick() -> void:
	var w := World.new(default_data(), 1, "test_open")
	w.step(_move_cmd(Vector2(50.0, 0.0), true))
	w.step(_move_cmd(Vector2(50.0, 0.0), true))
	w.step(_move_cmd(Vector2(50.0, 0.0), true))
	check(w.player.vel.length() >= w.player.speed * 0.95, "3프레임(0.05초)에 최고 속도 95% (Q2 1-7)")


func test_turn_time() -> void:
	var w := World.new(default_data(), 1, "test_open")
	w.player.facing = 0.0
	w.step(_move_cmd(Vector2(-20.0, 0.0), true))  # 뒤로 반 바퀴
	var turn_ticks := 1
	while absf(angle_difference(w.player.facing, PI)) > 0.01 and turn_ticks < 60:
		w.step(_move_cmd(Vector2(-20.0, 0.0), true))
		turn_ticks += 1
	between(float(turn_ticks) * w.dt, 0.0, 0.07, "반 바퀴 도는 데 0.05초 안팎(홱 돌지 않되 굼뜨지 않게)")


func test_hold_follows_cursor() -> void:
	var w := World.new(default_data(), 1, "test_open")
	for i in 30:
		w.step(_move_cmd(Vector2(0.0, 30.0), true))
	check(w.player.pos.y > 2.5, "누르고 있으면 커서 쪽으로 계속 이동")
	for i in 30:
		w.step(_move_cmd(Vector2(30.0, w.player.pos.y), true))
	check(w.player.pos.x > 2.5, "커서가 바뀌면 바로 방향 전환")


func test_deterministic() -> void:
	var a := World.new(default_data(), 99, "test_open")
	var b := World.new(default_data(), 99, "test_open")
	for i in 240:
		var p := Vector2(sin(i * 0.05) * 12.0, cos(i * 0.03) * 9.0)
		a.step(_move_cmd(p, i % 3 != 0))
		b.step(_move_cmd(p, i % 3 != 0))
	eq(a.player.pos, b.player.pos, "같은 시드·같은 명령 = 같은 위치")
