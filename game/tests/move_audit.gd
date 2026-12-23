extends SceneTree
## 이동 점검(g1.3.113): 지도마다 걸을 수 있는 두 점을 골라 '한 번 누르기' · '누르고 끌기'로 실제로 걸려 보고 숫자로 뽑는다.
##   godot --headless --path game -s res://tests/move_audit.gd -- [--n=200] [--seed=3]
## 보는 것
##   도착   : 한 번 누른 곳(또는 가장 가까운 걸을 곳)까지 갔나
##   걸린 시간 / 곧은 줄 시간 : 길이 얼마나 돌아가나(1.0 = 곧게)
##   꺾임   : 한 걸음 사이 몸 방향이 35° 넘게 확 꺾인 횟수(길 꺾임점에서 '딱딱' 도는 것)
##   멈칫   : 누르고 있는데 0.25초 동안 0.1m도 못 간 횟수(벽에 비비기·제자리 맴돌기)
##   벽 너머 누르기 : 걸을 수 없는 곳(건물·바위 안)을 눌렀을 때 고른 곳이 누른 자리에서 얼마나 먼가

var _n := 200
var _seed := 3


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			_n = int(arg.substr(4))
		elif arg.begins_with("--seed="):
			_seed = int(arg.substr(7))
	World.spawn_default = false
	var d := GameData.load_default()
	var tot := {}
	for id: String in ["field_01", "under_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02", "monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03"]:
		var w := World.new(d, _seed, id)
		var r := _audit(w)
		print("%-10s 도착 %3d/%3d  돌아감 %.2f  꺾임 %.2f/m(%d)  멈칫 %d  벽 너머 %.2fm(최대 %.1f)  끌기 멈칫 %d  끌기 꺾임 %.2f/m" % [
			id, r["arrive"], r["n"], r["detour"], r["kinks_per_m"], r["kinks"], r["stalls"],
			r["far_mean"], r["far_max"], r["drag_stalls"], r["drag_kinks_per_m"]])
		for k: String in r:
			tot[k] = float(tot.get(k, 0.0)) + float(r[k])
	quit(0)


func _rand_walk(w: World, rng: RandomNumberGenerator) -> Vector2:
	var n := w.nav
	for i in 400:
		var c := Vector2i(rng.randi_range(0, n.w - 1), rng.randi_range(0, n.h - 1))
		if n.walkable_cell(c):
			return n.center_of(c)
	return w.map.spawn


func _audit(w: World) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var p := w.player
	var arrive := 0
	var detour := 0.0
	var dn := 0
	var kinks := 0
	var stalls := 0
	var walked := 0.0
	var tried := 0
	for i in _n:
		var a := _rand_walk(w, rng)
		var b := _rand_walk(w, rng)
		if a.distance_to(b) < 4.0 or a.distance_to(b) > 40.0:
			continue
		tried += 1
		p.place(a)
		var cmd := PlayerCmd.new()
		cmd.cursor = b
		cmd.move_pressed = true
		cmd.move_held = false
		var t := 0.0
		var last_face := p.facing
		var last_pos := p.pos
		var still := 0.0
		var w0 := p.walked
		var limit := a.distance_to(b) / p.speed * 4.0 + 2.0
		while t < limit:
			p.tick(cmd, w.dt, w)
			cmd.move_pressed = false
			t += w.dt
			if t > 0.12 and absf(angle_difference(last_face, p.facing)) > deg_to_rad(35.0):
				kinks += 1
			last_face = p.facing
			if not p.has_target:
				break
			if p.pos.distance_to(last_pos) < 0.1:
				still += w.dt
				if still >= 0.25:
					stalls += 1
					still = -100.0
			else:
				last_pos = p.pos
				still = 0.0
		walked += p.walked - w0
		if p.pos.distance_to(b) < 0.3:
			arrive += 1
			detour += t / (a.distance_to(b) / p.speed)
			dn += 1
	# 벽 너머 누르기: 걸을 수 없는 곳을 누르면 어디로 가나(누른 자리에서 고른 곳까지 거리)
	var far_sum := 0.0
	var far_max := 0.0
	var far_n := 0
	var n := w.nav
	for i in _n * 3:
		var c := Vector2i(rng.randi_range(0, n.w - 1), rng.randi_range(0, n.h - 1))
		var q := n.center_of(c)
		if n.walkable_cell(c) or not n.inside_raw(q):
			continue
		var from := _rand_walk(w, rng)
		if from.distance_to(q) > 25.0:
			continue
		var g := n.resolve_target(q, from, w.data.num("world.snap"))
		if g == Vector2.INF:
			continue
		var dd := g.distance_to(q)
		far_sum += dd
		far_max = maxf(far_max, dd)
		far_n += 1
	# 누르고 끌기: 커서를 원을 그리며 움직일 때(누르고 이동)
	var drag_stalls := 0
	var drag_kinks := 0
	var drag_walk := 0.0
	for i in 20:
		var a := _rand_walk(w, rng)
		p.place(a)
		var cmd := PlayerCmd.new()
		cmd.move_held = true
		cmd.move_pressed = true
		var t := 0.0
		var last_face := p.facing
		var last_pos := p.pos
		var still := 0.0
		var w0 := p.walked
		var ang0 := rng.randf() * TAU
		while t < 6.0:
			cmd.cursor = p.pos + Vector2.from_angle(ang0 + t * 0.8) * 6.0
			p.tick(cmd, w.dt, w)
			cmd.move_pressed = false
			t += w.dt
			if absf(angle_difference(last_face, p.facing)) > deg_to_rad(35.0):
				drag_kinks += 1
			last_face = p.facing
			if p.pos.distance_to(last_pos) < 0.1:
				still += w.dt
				if still >= 0.25:
					drag_stalls += 1
					still = -100.0
					if OS.get_environment("MOVE_DEBUG") != "":
						var g := w.nav.resolve_target(cmd.cursor, p.pos, w.data.num("world.snap"))
						print("  멈칫 pos=%s cur=%s 커서걷기=%s 안=%s goal=%s path=%d" % [p.pos, cmd.cursor, w.nav.walkable(cmd.cursor), w.nav.inside_raw(cmd.cursor), g, p.path.size()])
			else:
				last_pos = p.pos
				still = 0.0
		drag_walk += p.walked - w0
	return {
		"n": tried,
		"arrive": arrive,
		"detour": detour / maxf(dn, 1),
		"kinks": kinks,
		"kinks_per_m": float(kinks) / maxf(walked, 1.0),
		"stalls": stalls,
		"far_mean": far_sum / maxf(far_n, 1),
		"far_max": far_max,
		"drag_stalls": drag_stalls,
		"drag_kinks_per_m": float(drag_kinks) / maxf(drag_walk, 1.0),
	}

