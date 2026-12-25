extends SceneTree
## 지도 크기 재기(g1.3.181, 성훈 님 12-22 「맵도 너무 좁고 던전도 작다」): 지도마다 경계·걷는 곳 넓이·시작점에서 가장 먼 표식까지 걷는 길·적 수.
##   godot --headless --path game -s res://tests/map_size_audit.gd
func _init() -> void:
	var d := GameData.load_default()
	for id: String in ["field_01", "under_01", "dungeon_01", "dungeon_01_f2", "dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2", "rift_01", "rift_01_f3", "rift_01_f4", "rift_01_f2", "rift_02", "rift_02_f3", "rift_02_f4", "rift_02_f2"]:
		var w := World.new(d, 1, id)
		var area := 0
		var b := w.map.bounds
		var y := b.position.y
		while y < b.end.y:
			var x := b.position.x
			while x < b.end.x:
				if w.nav.walkable(Vector2(x, y)):
					area += 1
				x += 1.0
			y += 1.0
		var far := 0.0
		for mk in w.map.markers:
			var p := MapDef.marker_pos(mk)
			var path := w.nav.find_path(w.map.spawn, p)
			var L := 0.0
			for i in range(1, path.size()):
				L += path[i].distance_to(path[i - 1])
			far = maxf(far, L)
		print("%s 경계 %dx%d 걷는 곳 %d㎡ 가장 먼 표식 길 %.0fm 적 %d" % [id, b.size.x, b.size.y, area, far, w.enemies.size()])
	quit()
