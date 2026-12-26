extends SceneTree
## 끼임 점검(g1.3.163, 성훈 님 12-21 「끼임이 여기저기 너무 많다 · 물리엔진이 이상하다」):
## 지도마다 무리 하나씩, 주인공을 그 무리에서 길 따라 dist m 떨어진 자리에 세우고 무리를 깨운 뒤 secs초 동안
## 몹이 주인공에게 닿는지 본다. 닿지 못한 몹 = '끼임'(길은 있는데 못 옴). 처음 자리가 걷는 곳이 아닌 몹도 센다.
##   godot --headless --path game -s res://tests/stuck_audit.gd -- [--maps=field_01,under_01] [--seeds=1] [--secs=10] [--dist=9]
## 줄마다: 지도 · 무리 자리 · 몹 이름 · 결과(닿음/끼임/못 감) · 처음 걷는 곳이었나 · 마지막 자리 · 움직인 거리 · 헛걸음 시간

var _maps: PackedStringArray = ["field_01", "under_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02", "monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03"]
var _seeds := 1
var _secs := 10.0
var _dist := 9.0
var _verbose := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--maps="):
			_maps = arg.substr(7).split(",")
		elif arg.begins_with("--seeds="):
			_seeds = int(arg.substr(8))
		elif arg.begins_with("--secs="):
			_secs = float(arg.substr(7))
		elif arg.begins_with("--dist="):
			_dist = float(arg.substr(7))
		elif arg == "--verbose":
			_verbose = true
	World.auto_default = false
	var d := GameData.load_default()
	var tot := {"mobs": 0, "stuck": 0, "bad_spawn": 0, "noway": 0, "idle_walk": 0.0}
	for id: String in _maps:
		for s in range(1, _seeds + 1):
			_audit_map(d, id, s, tot)
	print("합계 몹 %d · 끼임 %d · 길 없음 %d · 처음 자리가 막힌 칸 %d · 제자리 걷기 %.1f초" % [tot["mobs"], tot["stuck"], tot["noway"], tot["bad_spawn"], tot["idle_walk"]])
	quit(0)


func _audit_map(d: GameData, id: String, s: int, tot: Dictionary) -> void:
	var probe := World.new(d, s, id)
	var packs: Array = probe._packs.keys()
	var n_mob := 0
	var n_stuck := 0
	var n_bad := 0
	for pk: int in packs:
		var w := World.new(d, s, id)
		var members: Array = w._packs.get(pk, [])
		if members.is_empty():
			continue
		var first: Enemy = members[0]
		# 다른 무리는 잠재운다(이 무리만 본다)
		for e in w.enemies:
			if e.pack != pk:
				e.alive = false
		w.enemies = w.enemies.filter(func(e: Enemy) -> bool: return e.pack == pk)
		var stand := _stand_point(w, first.pos)
		if stand == Vector2.INF:
			continue
		w.player.place(stand)
		w.player.hp_max = 1e9
		w.player.hp = 1e9
		var start_ok := {}
		var moved := {}
		var last := {}
		var best_gap := {}
		var idle_walk := {}
		var hit := {}   # 멀리서 쏘거나 던진 적 — 거리를 지키는 것이 규칙이라 못 온 것이 아니다(g1.3.267)
		for e: Enemy in members:
			start_ok[e.id] = w.nav.walkable(e.pos)
			moved[e.id] = 0.0
			last[e.id] = e.pos
			best_gap[e.id] = INF
			idle_walk[e.id] = 0.0
			e.wake()
		var steps := int(_secs / w.dt)
		for _i in steps:
			w.player.iframe_t = 1.0
			w.step(PlayerCmd.new())
			for e: Enemy in members:
				if e.state == Enemy.State.WINDUP or e.state == Enemy.State.MOVE:
					hit[e.id] = true
				var mv: float = e.pos.distance_to(last[e.id])
				moved[e.id] = float(moved[e.id]) + mv
				if e.speed_now > 0.5 and mv < e.speed_now * w.dt * 0.25:
					idle_walk[e.id] = float(idle_walk[e.id]) + w.dt
				last[e.id] = e.pos
				var gap := e.pos.distance_to(w.player.pos) - e.radius - w.player.radius
				best_gap[e.id] = minf(float(best_gap[e.id]), gap)
		for e: Enemy in members:
			n_mob += 1
			var ok := float(best_gap[e.id]) <= maxf(e.reach, 1.0) + 0.8 or e.state == Enemy.State.MOVE or hit.has(e.id)
			var res := "닿음" if ok else "끼임"
			if not ok:
				var path := w.nav.find_path(e.pos, w.player.pos)
				if path.is_empty() or path[path.size() - 1].distance_to(w.player.pos) > 1.5:
					res = "길 없음"
					tot["noway"] = int(tot["noway"]) + 1
				else:
					n_stuck += 1
			if not bool(start_ok[e.id]):
				n_bad += 1
			tot["idle_walk"] = float(tot["idle_walk"]) + float(idle_walk[e.id])
			if not ok or not bool(start_ok[e.id]) or _verbose or float(idle_walk[e.id]) > 1.0:
				print("    상태 %s 길점 %d 곧은길 %s 다음점 %s 걷는곳 %s" % [Enemy.State.keys()[e.state], e._path.size(), w.nav.line_clear(e.pos, w.player.pos), str(e._path[0]) if e._path.size() > 0 else "-", w.nav.walkable(e.pos)]) if not ok else null
				print("  %s s%d 무리%d %s(%s) %s 처음걷는곳=%s 처음(%.1f,%.1f) 끝(%.1f,%.1f) 움직임 %.1fm 헛걸음 %.1f초 최소틈 %.1f" % [
					id, s, pk, e.name, e.rank, res, start_ok[e.id], first.home.x, first.home.y, e.pos.x, e.pos.y,
					float(moved[e.id]), float(idle_walk[e.id]), float(best_gap[e.id])])
	tot["mobs"] = int(tot["mobs"]) + n_mob
	tot["stuck"] = int(tot["stuck"]) + n_stuck
	tot["bad_spawn"] = int(tot["bad_spawn"]) + n_bad
	print("%s s%d %s: 몹 %d · 끼임 %d · 처음 자리 막힘 %d" % [id, s, probe.map.name, n_mob, n_stuck, n_bad])


## 무리에서 길 따라 _dist m 떨어진, 시작점 쪽 걷는 자리.
func _stand_point(w: World, at: Vector2) -> Vector2:
	var path := w.nav.find_path(at, w.map.spawn)
	if path.is_empty():
		return Vector2.INF
	var left := _dist
	var prev := at
	for p in path:
		var seg := prev.distance_to(p)
		if seg >= left:
			return prev.lerp(p, left / seg)
		left -= seg
		prev = p
	return prev
