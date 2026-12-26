extends SceneTree
## 걷기 자동 점검(g1.3.195, 성훈 님 12-22 「이런 곳은 지나가지도 못하고」·「사물을 자연스럽게 옆으로 지나가게」):
## 지도마다 걷는 곳 여러 자리에서 8방향 6m 앞(갈 수 있고 돌아가는 길이 곧은 거리의 1.6배 안인 곳)을 우클릭으로 누르고 있게 해
## 도착 전에 0.5초 동안 0.15m도 못 간 때(멈춤·제자리걸음)를 센다. 사람이 보는 '막혀 섬'과 같은 뜻.
##   godot --headless --path game -s res://tests/walk_audit.gd -- [--maps=field_01,...] [--starts=60]

var _maps := ["field_01", "under_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]
var _starts := 60


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--maps="):
			_maps = Array(arg.substr(7).split(","))
		elif arg.begins_with("--starts="):
			_starts = int(arg.substr(9))
	World.spawn_default = false
	var d := GameData.load_default()
	var tot_try := 0
	var tot_stall := 0
	for id: String in _maps:
		var w := World.new(d, 7, id)
		w.auto_on = false
		w.thr.on = false   # 레벨 문턱이 1레벨 주인공을 밀어내는 것을 막힘으로 세지 않게
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var b := w.map.bounds
		var tries := 0
		var stalls := 0
		var where: Array[String] = []
		var got := 0
		var guard := 0
		while got < _starts and guard < _starts * 50:
			guard += 1
			var s := Vector2(rng.randf_range(b.position.x, b.end.x), rng.randf_range(b.position.y, b.end.y))
			if not w.nav.walkable(s):
				continue
			got += 1
			for k in 8:
				var goal := s + Vector2.from_angle(TAU * k / 8.0 + 0.2) * 6.0
				if not w.nav.walkable(goal):
					continue
				var p := w.nav.find_path(s, goal)
				if p.is_empty() or p[p.size() - 1].distance_to(goal) > 0.3:
					continue
				var length := 0.0
				var prev := s
				for q in p:
					length += prev.distance_to(q)
					prev = q
				if length > 6.0 * 1.6:
					continue
				tries += 1
				w.player.hp_max = 1e6; w.player.hp = 1e6   # 던전 규칙(규정판·잠식)에 쓰러져 되살아난 것을 막힘으로 세지 않게
				w.player.place(s)
				w.player.stop()
				var c := PlayerCmd.new()
				c.cursor = goal
				c.move_held = true
				c.move_pressed = true
				var last := s
				var win := 0.0
				var stalled := false
				for i in int(3.0 / w.dt):
					w.step(c)
					c.clear_presses()
					if w.player.pos.distance_to(goal) < 0.6:
						break
					win += w.dt
					if win >= 0.5:
						if w.player.pos.distance_to(last) < 0.15:
							stalled = true
							break
						last = w.player.pos
						win = 0.0
				if stalled:
					stalls += 1
					if where.size() < 8:
						where.append("(%.1f,%.1f)→%d" % [w.player.pos.x, w.player.pos.y, k])
		print("%s: 걸어 보기 %d · 멈춤 %d (%.1f%%) %s" % [id, tries, stalls, 100.0 * stalls / maxf(tries, 1), " ".join(where)])
		tot_try += tries
		tot_stall += stalls
	print("합계 걸어 보기 %d · 멈춤 %d (%.1f%%)" % [tot_try, tot_stall, 100.0 * tot_stall / maxf(tot_try, 1)])
	quit(0)
