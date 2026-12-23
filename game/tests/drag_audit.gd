extends SceneTree
## 누른 채 끌며 달리기·벽 누르기 재기(g1.3.503, 성훈 님 12-23 「이동도 불편하고」). 진짜 규칙(World.step)으로 주인공을 움직인다.
##  끌기: 커서를 늘 몸에서 6m 앞에 두고 2.5초 누름(화면이 따라오므로 실제 손과 같다) → 멈춰 선 시간·커서 반대로 달린 시간
##  한 번 누름: 6m 앞을 눌렀다 떼고 3초 → 커서 반대로 달린 거리, 끝난 자리가 커서에서 얼마나 먼가
##   godot --headless --path game -s res://tests/drag_audit.gd -- [--maps=ash_01,under_01] [--n=250]
var _maps := ["ash_01"]
var _n := 250


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--maps="):
			_maps = Array(v.split(","))
		elif a.begins_with("--n="):
			_n = int(v)
	World.spawn_default = false
	var d := GameData.load_default()
	for id: String in _maps:
		_audit(World.new(d, 7, id), id)
	quit(0)


func _audit(w: World, id: String) -> void:
	w.auto_on = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pts: Array[Vector2] = []
	for m: Dictionary in w.map.markers:
		pts.append(MapDef.marker_pos(m))
	var held := 0.0
	var stop := 0.0
	var dumb := 0.0   # 커서 쪽 75도 안에 갈 데가 있는데도 선 시간
	var where := {}
	var flips := 0    # 앞으로 가다 바로 뒤로 꺾은 횟수(떨림)
	var back := 0.0
	var tap_far := 0
	var wall_n := 0
	var worst := 0
	var done := 0
	var pl := w.player
	while done < _n:
		var p := pts[rng.randi() % pts.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 25.0)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		if not w.nav.walkable(p):
			continue
		done += 1
		var c := PlayerCmd.new()
		pl.place(p)
		c.move_pressed = true
		c.move_held = true
		var last := Vector2.ZERO
		for i in int(2.5 / w.dt):
			c.cursor = pl.pos + dir * 6.0
			var q := pl.pos
			w.step(c)
			c.clear_presses()
			var v := (pl.pos - q) / w.dt
			if v.dot(last) < -0.5 * v.length() * last.length() and v.length() > 1.0:
				flips += 1
			last = v
			held += w.dt
			if i > 12:
				if v.length() < 1.0:
					stop += w.dt
					for a: float in [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0]:
						if w.nav.line_clear(pl.pos, pl.pos + dir.rotated(deg_to_rad(a)) * 1.0):
							dumb += w.dt
							where[int(absf(a))] = int(where.get(int(absf(a)), 0)) + 1
							break
				elif v.normalized().dot(dir) < -0.35:
					back += w.dt
		# 한 번 누름
		w.step(PlayerCmd.new())
		pl.place(p)
		var at := p + dir * 6.0
		c = PlayerCmd.new()
		c.cursor = at
		c.move_pressed = true
		var wrong := 0.0
		for i in int(3.0 / w.dt):
			var q := pl.pos
			w.step(c)
			c.clear_presses()
			var st := pl.pos - q
			if st.dot(at - q) < -0.35 * st.length() * at.distance_to(q) and at.distance_to(q) > 1.5:
				wrong += st.length()
		if wrong > 1.5:
			worst += 1
		if not w.nav.walkable(at):
			wall_n += 1
			if pl.pos.distance_to(at) > 4.5:
				tap_far += 1
	print("%s: 끌기 %.0f초 중 멈춤 %.1f%%(갈 데가 있는데 선 것 %.1f%% %s) · 반대로 %.1f%% · 뒤집힘 %d | 한 번 누름 %d: 반대로 1.5m 넘게 간 것 %d(%.1f%%), 벽 누름 %d 중 4.5m 넘게 남은 것 %d" % [id, held, 100 * stop / held, 100 * dumb / held, where, 100 * back / held, flips, done, worst, 100.0 * worst / done, wall_n, tap_far])
