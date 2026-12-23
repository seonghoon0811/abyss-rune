extends SceneTree
## 들판 한 장을 숫자로 훑는다(큰 들판 장마다): 구역별 무리·마리·다 잡았을 때 경험치, 다른 편 무리 사이 거리, 입구 둘레, 귀환 자리에서 먼 곳.
##   godot --headless --path game -s res://tests/sheet_audit.gd -- --map=ash_01 [--lv=1,8]

func _initialize() -> void:
	var id := "field_01"
	var lvs: PackedStringArray = ["1", "8"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			id = a.substr(6)
		elif a.begins_with("--lv="):
			lvs = a.substr(5).split(",")
	var w := World.new(GameData.load_default(), 1, id)
	for lv in lvs:
		_packs(w, lv.to_int())
	_far(w)
	quit(0)


func _packs(w: World, lv: int) -> void:
	var packs := Spawner.packs_for(w.map, w.nav, w.data, Rng.new(1), lv)
	var by := {}
	var total := 0
	var xp := 0.0
	for p in packs:
		var z := w.map.zone_at(p["at"] as Vector2)
		var key := str(z.get("name", "?"))
		if not by.has(key):
			by[key] = [0, 0, 0.0]
		var row: Array = by[key]
		row[0] += 1
		for m: Dictionary in p["mobs"]:
			var k := str(m.get("kind", ""))
			var v := w.player.growth.kill_xp(float(((w.data.balance["enemies"] as Dictionary).get(k, {}) as Dictionary).get("exp", 0.0)), str(m.get("rank", "normal")), lv)
			row[1] += 1
			row[2] += v
			total += 1
			xp += v
	print("레벨 %d · 무리 %d · 적 %d · 다 잡으면 경험치 %.0f(다음 레벨까지 %.0f)" % [lv, packs.size(), total, xp, w.player.growth.xp_need(lv)])
	for k: String in by:
		var row: Array = by[k]
		print("   %s: 무리 %d · %d마리 · 경험치 %.0f" % [k, row[0], row[1], row[2]])
	var near := 1e9
	var where := Vector2.ZERO
	for i in packs.size():
		for j in i:
			var a: Dictionary = packs[i]
			var b: Dictionary = packs[j]
			if Spawner.group_of(str(a.get("faction", ""))) != Spawner.group_of(str(b.get("faction", ""))):
				var d := (a["at"] as Vector2).distance_to(b["at"] as Vector2)
				if d < near:
					near = d
					where = a["at"] as Vector2
	print("   다른 편 무리 사이 가장 가까운 거리 %.1fm (%.0f, %.0f)" % [near, where.x, where.y])
	var gate := 1e9
	for s in Spawner.entrance_spots(w.map, w.nav):
		for p in packs:
			var d := s.distance_to(p["at"] as Vector2)
			if d < gate:
				gate = d
				where = s
	print("   입구·등불에서 가장 가까운 무리 %.1fm (%.0f, %.0f)" % [gate, where.x, where.y])


## 귀환 자리에서 곧은 거리로 먼 곳을 큰 칸(30m)으로 묶어 먼 차례로.
func _far(w: World) -> void:
	var rest: Array[Vector2] = [w.map.spawn]
	for m in w.map.markers:
		if str(m.get("type", "")) in ["lamp", "rest"]:
			rest.append(Vector2(float(m["at"][0]), float(m["at"][1])))
	var rows := []
	var b := w.map.bounds
	var y := b.position.y
	while y < b.end.y:
		var x := b.position.x
		while x < b.end.x:
			var p := Vector2(x, y)
			if w.nav.walkable(p):
				var d := 1e9
				for r in rest:
					d = minf(d, r.distance_to(p))
				rows.append([d, p])
			x += 10.0
		y += 10.0
	rows.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
	var got: Array[Vector2] = []
	for r: Array in rows:
		var ok := true
		for g in got:
			ok = ok and g.distance_to(r[1] as Vector2) > 60.0
		if ok:
			got.append(r[1] as Vector2)
			print("   귀환 자리에서 %.0fm: (%.0f, %.0f)" % [r[0], (r[1] as Vector2).x, (r[1] as Vector2).y])
		if got.size() >= 14:
			break
