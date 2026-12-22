extends SceneTree
## 지도 크기 한계 재기(g1.3.196, 성훈 님 12-22 「맵이 너무 작다」): 지금 들판을 k×k장 이어 붙인 큰 지도를 만들어
## 규칙(길 격자·적 놓기·한 칸 시간·먼 길 찾기)과 화면 짓기(MapView.build)가 얼마나 드는지 잰다. 화면 없이.
##   godot --headless --path game -s res://tests/map_scale.gd -- --k=1,2,3 [--view=1]

const STEP := Vector2(244.0, 172.0)


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return def


func _initialize() -> void:
	for ks: String in _arg("k", "1,2").split(","):
		_one(int(ks), _arg("view", "0") == "1")
	quit(0)


## 좌표 칸(at·c·pts…)을 모두 옮긴 사본. 이름이 겹치지 않게 id 뒤에 장 번호.
static func _shift(v: Variant, by: Vector2, tag: String, key := "") -> Variant:
	if v is Dictionary:
		var out := {}
		for k: String in v:
			out[k] = _shift(v[k], by, tag, k)
		return out
	if v is Array:
		if key in ["at", "c", "a", "b", "min", "max", "spawn", "to_at"] and v.size() == 2:
			return [float(v[0]) + by.x, float(v[1]) + by.y]
		var arr: Array = []
		for x: Variant in v:
			arr.append(_shift(x, by, tag, "at" if key == "pts" else ("id" if key == "areas" and x is String else "")))
		return arr
	if v is String and key == "id" and tag != "":
		return v + tag
	return v


static func big(raw: Dictionary, k: int) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	out["id"] = "%s_x%d" % [raw["id"], k]
	for j in k:
		for i in k:
			if i == 0 and j == 0:
				continue
			var by := Vector2(i, j) * STEP
			for part: String in ["areas", "blocks", "landmarks", "markers", "zones", "props"]:
				var tag := "_%d%d" % [i, j]
				for d: Dictionary in raw.get(part, []):
					if part == "markers" and str(d.get("type", "")) in ["exit", "npc"]:
						continue
					(out[part] as Array).append(_shift(d, by, tag))
	return out


func _one(k: int, view: bool) -> void:
	var data := GameData.load_default()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/field_01.json"))
	var t0 := Time.get_ticks_msec()
	var m := MapDef.parse(big(raw, k))
	var t_parse := Time.get_ticks_msec() - t0
	(data.get("_maps") as Dictionary)[m.id] = m
	var mem0 := OS.get_static_memory_usage()
	t0 = Time.get_ticks_msec()
	var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
	var t_nav := Time.get_ticks_msec() - t0
	var mem_nav := OS.get_static_memory_usage() - mem0
	t0 = Time.get_ticks_msec()
	var w := World.new(data, 1001, m.id)
	var t_world := Time.get_ticks_msec() - t0
	print("%d×%d장 · %.0f×%.0f m · 읽기 %d ms · 길 격자 %d×%d %d ms(%.0f MB, 섬 %d) · 세계 %d ms · 적 %d" % [k, k, m.bounds.size.x, m.bounds.size.y,
		t_parse, nav.w, nav.h, t_nav, mem_nav / 1048576.0, nav.islands, t_world, w.enemies.size()])
	var cmd := PlayerCmd.new()
	var ts: Array[float] = []
	for i in 400:
		var a := Time.get_ticks_usec()
		w.step(cmd)
		ts.append((Time.get_ticks_usec() - a) / 1000.0)
		w.events.drain()
	ts.sort()
	print("   서 있을 때 규칙 한 칸 가운데 %.2f · 99%% %.2f · 최대 %.2f ms" % [ts[200], ts[396], ts[399]])
	if view:
		mem0 = OS.get_static_memory_usage()
		var mv := MapView.new()
		mv.cam_dir = Vector2(0.7, 0.7)
		root.add_child(mv)
		t0 = Time.get_ticks_msec()
		mv.build(m, nav)
		var n := mv.find_children("*", "Node3D", true, false).size()
		print("   화면 짓기 %d ms · 물건 노드 %d · 메모리 %.0f MB" % [Time.get_ticks_msec() - t0, n, (OS.get_static_memory_usage() - mem0) / 1048576.0])
		mv.free()
