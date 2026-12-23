extends TestCase
## 이동 다듬기(g1.3.113): 꺾임점 둥글게 돌기 · 가장자리에서 바깥 누르기 · 몸 위 커서 떨림.


func _world() -> World:
	World.spawn_default = false
	var w := World.new(default_data(), 3, "dungeon_01")
	World.spawn_default = true
	return w


func _rand_walk(w: World, rng: RandomNumberGenerator) -> Vector2:
	for i in 400:
		var c := Vector2i(rng.randi_range(0, w.nav.w - 1), rng.randi_range(0, w.nav.h - 1))
		if w.nav.walkable_cell(c):
			return w.nav.center_of(c)
	return w.map.spawn


func test_corner_rounding_stays_on_walkable() -> void:
	var w := _world()
	var p := w.player
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var arrived := 0
	var off := 0
	var tries := 0
	for i in 160:
		var a := _rand_walk(w, rng)
		var b := _rand_walk(w, rng)
		if a.distance_to(b) < 5.0 or a.distance_to(b) > 30.0:
			continue
		tries += 1
		p.place(a)
		var cmd := PlayerCmd.new()
		cmd.cursor = b
		cmd.move_pressed = true
		for k in 2700:   # 곧장은 30m라도 벽을 돌면 멀다(묘소가 커짐)
			p.tick(cmd, w.dt, w)
			cmd.move_pressed = false
			if not w.nav.walkable(p.pos):
				off += 1
			if not p.has_target:
				break
		if p.pos.distance_to(b) < 0.3:
			arrived += 1
	check(tries > 5, "시험할 길이 있음(%d)" % tries)
	check(arrived == tries, "둥글게 돌아도 모두 도착(%d/%d)" % [arrived, tries])
	check(off == 0, "둥글게 돌 때 막힌 칸을 밟지 않음(%d)" % off)


func test_press_outward_at_edge_slides() -> void:
	var w := _world()
	var p := w.player
	# 가장자리 칸 찾기: 걸을 수 있고 한쪽 2m 너머가 모양 밖인 곳
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var moved_any := 0
	var cases := 0
	for i in 3000:
		if cases >= 12:
			break
		var a := _rand_walk(w, rng)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var out := a + dir * 1.0
		if w.nav.walkable(out) or w.nav.walkable(a + dir * 0.5):
			continue
		cases += 1
		p.place(a)
		var cmd := PlayerCmd.new()
		cmd.move_held = true
		cmd.move_pressed = true
		# 벽 쪽으로 비스듬히(45°) 멀리 누르고 있기
		cmd.cursor = a + dir.rotated(deg_to_rad(40.0)) * 6.0
		var d0 := a.distance_to(cmd.cursor)
		for k in 60:
			p.tick(cmd, w.dt, w)
			cmd.move_pressed = false
		if p.pos.distance_to(cmd.cursor) < d0 - 0.5:
			moved_any += 1
	check(cases >= 6, "가장자리 자리(%d)" % cases)
	check(moved_any * 2 >= cases, "비스듬히 바깥을 누르면 벽을 따라 커서 쪽으로 감(%d/%d)" % [moved_any, cases])


func test_hold_on_body_no_jitter() -> void:
	var w := _world()
	var p := w.player
	p.place(w.map.spawn)
	var cmd := PlayerCmd.new()
	cmd.move_held = true
	cmd.cursor = p.pos + Vector2(0.2, 0.1)
	var f0 := p.facing
	for k in 30:
		p.tick(cmd, w.dt, w)
	check(p.pos.distance_to(w.map.spawn) < 0.05, "몸 위 커서로 누르고 있으면 제자리")
	check(absf(angle_difference(f0, p.facing)) < 0.01, "몸 위 커서로 빙글 돌지 않음")
