extends SceneTree
## 사람처럼 돌아다니기(g1.3.486, 성훈 님 12-23 「게임 내에서는 뭔 이동도 불편하고」):
## walk_audit는 「갈 수 있고 곧은 곳」만 골라 눌러서 답답한 자리를 못 봤다. 여기서는 길을 모르는 사람처럼 한다:
## 가려는 곳 쪽으로 화면 안(앞 5~8m)을 오른쪽 단추로 누르고, 누른 채 끌며, 막히면 옆으로 틀어 본다. 누른 곳이 막힌 자리여도 그대로 누른다.
##   godot --headless --path game -s res://tests/hand_tour.gd -- [--maps=ash_01,under_01,dungeon_01] [--max=24] [--seed=1]
## 세는 것
##   헛누름 = 0.5초 눌렀는데 0.3m도 못 감 / 딴길 = 누른 뒤 1초 동안 누른 쪽의 반대로(60°보다 더) 감 / 갇힘 = 6초 동안 목표에 2m도 못 다가감(그때는 지도를 펴 본 셈치고 진짜 길을 따라감)
##   시간 = 걸린 시간 / 가장 짧은 길을 곧장 달린 시간

var _maps := ["ash_01", "under_01", "dungeon_01"]
var _max := 24
var _seed := 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--maps="):
			_maps = Array(v.split(","))
		elif a.begins_with("--max="):
			_max = int(v)
		elif a.begins_with("--seed="):
			_seed = int(v)
	World.spawn_default = false
	var d := GameData.load_default()
	for id: String in _maps:
		_tour(World.new(d, 7, id), id)
	quit(0)


## 들를 곳: 표식(사람·문·제단…)과 구역 한가운데. 가까운 것부터 차례로.
func _stops(w: World) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m: Dictionary in w.map.markers:
		var p := w.nav.nearest_walkable(MapDef.marker_pos(m), 3.0)
		if p != Vector2.INF and out.all(func(q: Vector2) -> bool: return q.distance_to(p) > 8.0):
			out.append(p)
	return out


func _length(from: Vector2, p: PackedVector2Array) -> float:
	var s := 0.0
	for q in p:
		s += from.distance_to(q)
		from = q
	return s


func _tour(w: World, id: String) -> void:
	w.auto_on = false
	w.player.set_level(100, 0.0)   # 레벨 문턱에 막혀 못 가는 것은 정한 규칙이라 뺀다
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var pl := w.player
	var left := _stops(w)
	var bumps := {}
	var n := 0
	var tally := {"헛누름": 0, "딴길": 0, "갇힘": 0}
	var secs := 0.0
	var best := 0.0
	var clicks := 0
	while not left.is_empty() and n < _max:
		left.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(pl.pos) < b.distance_squared_to(pl.pos))
		var goal: Vector2 = left.pop_front()
		var way := w.nav.find_path(pl.pos, goal)
		if way.is_empty() or way[way.size() - 1].distance_to(goal) > 1.0 or _length(pl.pos, way) > 260.0:
			continue
		n += 1
		best += _length(pl.pos, way) / pl.speed
		var near := pl.pos.distance_to(goal)
		var near_t := 0.0
		var t := 0.0
		var side := 0.0        # 막혔을 때 옆으로 트는 각
		var follow := 0.0      # 이만큼(초)은 진짜 길을 따라감
		while pl.pos.distance_to(goal) > 1.6 and t < 120.0:
			var far := pl.pos.distance_to(goal)
			var at := goal
			if follow > 0.0:
				var p := w.nav.find_path(pl.pos, goal)
				var run := 7.0
				var prev := pl.pos
				for q in p:
					at = q
					run -= prev.distance_to(q)
					prev = q
					if run <= 0.0:
						break
			elif far > 7.0:
				at = pl.pos + (goal - pl.pos).normalized().rotated(side + rng.randf_range(-0.12, 0.12)) * rng.randf_range(5.0, 8.0)
			var from := pl.pos
			var c := PlayerCmd.new()
			c.cursor = at
			c.move_pressed = true
			c.move_held = true
			clicks += 1
			var held := rng.randf_range(0.5, 0.9)
			var k := 0.0
			var early := Vector2.INF
			while k < held:
				w.step(c)
				c.clear_presses()
				k += w.dt
				if early == Vector2.INF and k >= 0.5:
					early = pl.pos
			t += k
			if w.map.id != id:   # 드나드는 곳을 밟아 다른 지도로 감 = 다 온 것
				w.load_map(id, goal)
				break
			follow -= k
			var went := early - from
			if from.distance_to(at) > 1.5:
				if went.length() < 0.3:
					tally["헛누름"] += 1
					_mark(bumps, "헛누름", from, at)
				elif absf(went.angle_to(at - from)) > PI / 3.0:
					tally["딴길"] += 1
					_mark(bumps, "딴길" if w.nav.walkable(at) else "딴길(막힌 곳을 누름)", from, at)
			if went.length() < 0.6:
				side = rng.randf_range(0.6, 1.3) * (1.0 if rng.randf() < 0.5 else -1.0)
			else:
				side *= 0.5
			if pl.pos.distance_to(goal) < near - 2.0:
				near = pl.pos.distance_to(goal)
				near_t = t
			elif t - near_t > 6.0:
				if follow <= 0.0:
					tally["갇힘"] += 1
					_mark(bumps, "갇힘", pl.pos, goal)
				follow = 5.0
				near_t = t
		secs += t
		pl.stop()
	tally["딴길 가운데 막힌 곳을 누른 것"] = 0
	for key: String in bumps:
		if key.begins_with("딴길(막힌"):
			tally["딴길 가운데 막힌 곳을 누른 것"] += int((bumps[key] as Array)[0])
	print("  ", tally)
	print("%s: 들른 곳 %d · 누름 %d · 헛누름 %d · 딴길 %d · 갇힘 %d · 시간 %.0f초(곧장 %.0f초, %.2f배)" % [id, n, clicks, tally["헛누름"], tally["딴길"], tally["갇힘"], secs, best, secs / maxf(best, 0.1)])
	var ks := bumps.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return (bumps[a] as Array)[0] > (bumps[b] as Array)[0])
	for key: String in ks.slice(0, 14):
		print("    %d번  %s  %s" % [(bumps[key] as Array)[0], key, (bumps[key] as Array)[1]])


func _mark(b: Dictionary, what: String, from: Vector2, at: Vector2) -> void:
	var key := "%s (%d,%d)" % [what, int(round(from.x / 4.0)) * 4, int(round(from.y / 4.0)) * 4]
	if not b.has(key):
		b[key] = [0, "%.1f,%.1f → %.1f,%.1f" % [from.x, from.y, at.x, at.y]]
	b[key][0] += 1
