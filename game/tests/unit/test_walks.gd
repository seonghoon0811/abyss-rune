extends TestCase
## 들판 여러 장을 걸어서 넘어가기(World._check_walks): 문도 누르기도 없이 같은 자리에 그대로 서고, 떠난 장의 적은 돌아오면 그대로다.


func _cmd(w: World, dir: Vector2) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.move_held = true
	c.cursor = w.player.pos + dir * 6.0
	return c


## 이웃한 두 장은 서로를 가리키고, 넘어선 자리가 건너편에서도 걷는 땅이고, 곧장 되돌아가지지 않게 선이 조금 어긋난다.
func test_walk_markers_pair_up() -> void:
	var d := default_data()
	for id: String in ["ash_01", "ash_02", "ash_03", "ash_04", "ash_05", "ash_06", "ash_07", "ash_08", "ash_09", "ash_10"]:
		var w := World.new(d, 1, id)
		for mk in w.map.markers_of("walk"):
			var to := str(mk["to"])
			var n := World.new(d, 1, to)
			var at := MapDef.marker_pos(mk)
			var dir := Vector2(float(mk["dir"][0]), float(mk["dir"][1]))
			var side := dir.orthogonal()
			for k: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
				var p := at + side * k * float(mk["half"])
				if w.nav.walkable(p):
					var q := n.nav.nearest_walkable(p + dir * 0.5, 3.0)   # 게임도 이렇게 선다(load_map)
					check(q != Vector2.INF and q.distance_to(p + dir * 0.5) < 2.0, "%s 넘어선 자리 %s가 %s에서도 걷는 땅(2m 안)" % [id, p, to])
			var back := false
			for m2 in n.map.markers_of("walk"):
				if str(m2["to"]) == id:
					back = true
					check((at - MapDef.marker_pos(m2)).dot(dir) > 2.0, "%s·%s: 두 선이 겹쳐 있어 문턱에서 왔다 갔다 하지 않는다" % [id, to])
			check(back, "%s에서 %s로 되돌아갈 수 있다" % [to, id])


func test_walk_over_and_back() -> void:
	var d := default_data()
	World.spawn_default = true
	var w := World.new(d, 1, "ash_01")
	World.spawn_default = false
	w.spawn_enabled = true
	var mk: Dictionary = w.map.markers_of("walk")[0]
	var dir := Vector2(float(mk["dir"][0]), float(mk["dir"][1]))
	var n := w.enemies.size()
	var gone: int = w.enemies[0].id
	w.enemies.remove_at(0)
	w.player.pos = MapDef.marker_pos(mk) - dir * 4.0
	var last := w.player.pos
	var jump := 0.0
	for i in int(1.5 / w.dt):
		w.step(_cmd(w, dir))
		jump = maxf(jump, last.distance_to(w.player.pos))
		last = w.player.pos
	eq(w.map.id, str(mk["to"]), "걷기만 해도 다음 장")
	check(jump < 0.6, "넘어갈 때 자리가 튀지 않는다(가장 큰 걸음 %.2fm)" % jump)
	for i in int(3.0 / w.dt):
		w.step(_cmd(w, -dir))
	eq(w.map.id, "ash_01", "되돌아 걸으면 앞 장")
	check(absi(w.enemies.size() - (n - 1)) <= 1, "떠날 때의 적이 그대로(%d → %d)" % [n - 1, w.enemies.size()])
	var back := false
	for e in w.enemies:
		back = back or e.id == gone
	check(not back, "쓰러뜨린 적은 다시 서지 않는다")
