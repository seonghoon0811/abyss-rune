extends SceneTree
## 탐험 상호작용 자리 고르기 도우미(g1.3.126): 기준점(x,y) 둘레에서 걸을 수 있고 소품·표식과 떨어진 가장 가까운 자리를 찾는다.
##   godot --headless -s res://tests/interact_spots.gd -- --map=field_01 --at=8,-60;150,-40 [--clear=1.6]
## 결과 = 기준점마다 "x, y · 소품까지 m · 표식까지 m". build_maps.py에 손으로 옮긴다.

func _initialize() -> void:
	var map_id := "field_01"
	var ats: Array[Vector2] = []
	var clear := 1.6
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_id = arg.substr(6)
		elif arg.begins_with("--clear="):
			clear = float(arg.substr(8))
		elif arg.begins_with("--at="):
			for s in arg.substr(5).split(";", false):
				var xy := s.split(",")
				ats.append(Vector2(float(xy[0]), float(xy[1])))
	var data := GameData.load_default()
	var m := data.map(map_id)
	var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
	for a in ats:
		var best := Vector2.INF
		var bd := INF
		var r := 0.0
		while r <= 10.0 and best == Vector2.INF:
			for k in 24:
				var p := a + Vector2.from_angle(TAU * k / 24.0) * r if r > 0.0 else a
				if not _ok(m, nav, p, clear):
					continue
				var d := p.distance_to(a)
				if d < bd:
					bd = d
					best = p
			r += 0.5
		if best == Vector2.INF:
			print("%s → 없음" % a)
		else:
			print("%s → %.1f, %.1f · 소품 %.1fm · 표식 %.1fm · 구역 %s" % [a, best.x, best.y, _prop_d(m, best), _mark_d(m, best),
				str(m.zone_at(best).get("name", "-"))])
	quit()


func _ok(m: MapDef, nav: NavGrid, p: Vector2, clear: float) -> bool:
	for k in 8:
		if not nav.walkable(p + Vector2.from_angle(TAU * k / 8.0) * clear):
			return false
	if not nav.walkable(p):
		return false
	return _prop_d(m, p) >= 1.2 and _mark_d(m, p) >= 5.0


func _prop_d(m: MapDef, p: Vector2) -> float:
	var best := INF
	for pr in m.props:
		if str(pr.get("m", "")) in ["npc", "animal"]:
			continue
		var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
		best = minf(best, p.distance_to(at) - float(pr.get("r", 0.3)))
	return best


func _mark_d(m: MapDef, p: Vector2) -> float:
	var best := INF
	for mk in m.markers:
		best = minf(best, p.distance_to(MapDef.marker_pos(mk)))
	return best
