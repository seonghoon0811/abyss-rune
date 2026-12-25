extends TestCase
## 출구 시험(g1.3.163, 성훈 님 12-21 「광산 입구 갱도에서 지상으로 계단을 못 올라간다」):
## 모든 지도·던전 시드에서 모든 출구가 시작 자리에서 걸어서 닿고, 도착하자마자 다시 나가지 않는다.
## 예전엔 던전·균열의 '위로' 출구가 계단 막힘 안쪽이라 다섯 곳 모든 시드에서 닿을 수 없었다.

const MAPS := ["ash_05", "ash_06", "ash_07", "under_01", "dungeon_01", "dungeon_01_f2", "dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2", "rift_01", "rift_01_f3", "rift_01_f4", "rift_01_f2", "rift_02", "rift_02_f3", "rift_02_f4", "rift_02_f2", "monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03", "bulwark_top"]


func _reach(w: World, at: Vector2, r: float) -> bool:
	var path := w.nav.find_path(w.map.spawn, at)
	var end := path[path.size() - 1] if path.size() > 0 else w.map.spawn
	return end.distance_to(at) <= r


func test_every_exit_reachable() -> void:
	var d := default_data()
	for id: String in MAPS:
		var seeds := [1] if id in ["ash_05", "ash_06", "ash_07", "under_01", "monastery_01", "bulwark_01", "bulwark_02", "bulwark_03"] else range(1, 13)
		for s: int in seeds:
			World.release_made()
			var w := World.new(d, s, id)
			for dr in w.map.doors:   # 조건 문(묘소의 빗장)은 풀린 뒤로 본다 — 푸는 시험은 test_crypt·test_abbey
				if str(dr["kind"]) in ["seal", "watch"]:   # 교대 문은 나팔이 여닫음 — 시험은 test_watch
					w.open_door(str(dr["id"]))
			var exits := w.map.markers_of("exit")
			check(not exits.is_empty(), "%s 시드 %d: 출구가 있다" % [id, s])
			var has_back := id in ["ash_05", "ash_06", "ash_07", "under_01", "monastery_01", "bulwark_01"]
			for mk in exits:
				check(str(mk.get("to", "")) != "field_01", "%s: 출구 %s가 옛 들판(field_01)으로 가지 않는다" % [id, mk.get("id", "")])
				var at := MapDef.marker_pos(mk)
				var r := float(mk.get("r", 1.5))
				check(_reach(w, at, r), "%s 시드 %d: 출구 %s(%s)에 걸어서 닿는다" % [id, s, mk.get("id", ""), mk.get("name", "")])
				check(w.map.spawn.distance_to(at) > r + 0.5, "%s 시드 %d: 시작 자리가 출구 %s 밖(%.1fm)" % [id, s, mk.get("id", ""), w.map.spawn.distance_to(at)])
				if str(mk.get("id", "")) == "back":
					has_back = true
			check(has_back, "%s 시드 %d: 올라가는 출구(back)가 있다" % [id, s])


## 지하 입구끼리 붙어 있지 않다(6단계 v2 4-0: 지상 입구 → 지하 필드, 던전은 지하 필드 안 특정 장소).
func test_exits_not_crowded() -> void:
	var d := default_data()
	for id: String in ["ash_05", "ash_06", "ash_07", "under_01", "monastery_01", "bulwark_01"]:
		World.release_made()
		var w := World.new(d, 1, id)
		var exits := w.map.markers_of("exit")
		for i in exits.size():
			for j in range(i + 1, exits.size()):
				var g := MapDef.marker_pos(exits[i]).distance_to(MapDef.marker_pos(exits[j]))
				check(g >= 30.0, "%s: 출구 %s·%s 사이 %.1fm(30m 이상)" % [id, exits[i].get("id", ""), exits[j].get("id", ""), g])


## g1.3.193(성훈 님 12-22 「포탈을 다시 타고 가는 것도 상호작용을 해야 할 것 같은데? 그냥 비비면 원하지도 않게 다시 돌아가」):
## 출구는 닿기만 해서는 안 넘어가고, 도착하자마자 문 위에 서 있어도 되돌아가지 않으며, 문을 누르면 걸어가 넘어간다.
func test_exit_needs_use_and_no_bounce() -> void:
	var d := default_data()
	for id: String in MAPS:
		World.release_made()
		var w := World.new(d, 1, id)
		for mk in w.map.markers_of("exit"):
			if str(mk.get("to", "")) == "":
				continue
			var at := MapDef.marker_pos(mk)
			w.player.place(at)
			for i in int(3.0 / w.dt):
				w.step(PlayerCmd.new())
			eq(w.map.id, id, "%s 출구 %s: 위에 3초 서 있어도 안 넘어감" % [id, mk.get("id", "")])
	# 넘어간 뒤 도착 자리에 가만히 서 있어도 되돌아가지 않는다
	var w2 := World.new(d, 1, "ash_05")
	w2.player.growth.level = 13   # 묘소에 맞는 레벨(g1.3.240 문턱)
	var ex := w2.map.markers_of("exit")[0]
	w2.player.place(MapDef.marker_pos(ex))
	var g := PlayerCmd.new()
	g.presses[&"interact"] = true
	w2.step(g)
	for i in int(4.0 / w2.dt):
		w2.step(PlayerCmd.new())
	eq(w2.map.id, str(ex["to"]), "G로 넘어간 뒤 4초 가만히 — 되돌아가지 않음")
	# 문을 누르면(우클릭·좌클릭) 걸어가 닿는 순간 넘어감
	for btn: String in ["move", "attack"]:
		var w3 := World.new(d, 1, "ash_05")
		w3.player.growth.level = 13
		var ex3 := w3.map.markers_of("exit")[0]
		var at3 := MapDef.marker_pos(ex3)
		w3.player.place(w3.nav.nearest_walkable(at3 + Vector2(-6, 3), 3.0))
		var c := PlayerCmd.new()
		c.cursor = at3
		if btn == "move":
			c.move_pressed = true
		else:
			c.attack_pressed = true
		w3.step(c)
		var n := 0
		while w3.map.id == "ash_05" and n < 600:
			w3.step(PlayerCmd.new())
			n += 1
		eq(w3.map.id, str(ex3["to"]), "문을 %s 클릭하면 걸어가 넘어감" % ("우" if btn == "move" else "좌"))


## 야영지에서 출구만 따라가 모든 지도에 닿는다(12-25). 잠긴 문은 그 퀘스트를 마친 것으로 치되, 게임에 없는 퀘스트를 기다리는 문은 그냥 열려야 한다.
func test_every_map_walkable_from_camp() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	for id: String in w.quests.cfg["quests"]:
		w.flags[id] = true
	var all := {}
	for f in DirAccess.get_files_at("res://data/maps"):
		if f.ends_with(".json"):
			all[f.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + f))
	var seen := {"ash_01": true}
	var todo: Array[String] = ["ash_01"]
	var shut: Array[Dictionary] = []   # 조건이 남은 문: 닿은 지도에서 얻은 조건으로 다시 본다
	while not todo.is_empty():
		var marks: Array = all[todo.pop_back()]["markers"]
		for mk: Dictionary in marks:
			if str(mk.get("flag", "")) != "":
				w.flags[str(mk["flag"])] = true
		marks = marks + shut
		shut = []
		for mk: Dictionary in marks:
			var to := str(mk.get("to", ""))
			if all.has(to) and not seen.has(to) and w.exit_open(mk):
				seen[to] = true
				todo.append(to)
			elif all.has(to) and not seen.has(to):
				shut.append(mk)
	var lost: PackedStringArray = []
	for id: String in all:
		if not seen.has(id) and id not in ["field_01", "test_open"]:   # 옛 들판과 시험장
			lost.append(id)
	check(lost.is_empty(), "걸어서 못 가는 지도: " + ", ".join(lost))


## 문을 지나 서는 자리가 그 지도의 땅 안이고 막히지 않았다(12-25: 잔광 도시에서 룬 기관 홀·대성당으로 가는 두 문이 떠난 지도의 좌표로 보내 땅 밖에 섰다).
func test_every_arrival_stands_on_ground() -> void:
	var d := default_data()
	for f in DirAccess.get_files_at("res://data/maps"):
		if not f.ends_with(".json"):
			continue
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + f))
		for mk: Dictionary in m.get("markers", []):
			var arr: Array = mk.get("arrive", [])
			if arr.size() != 2 or str(mk.get("to", "")) == "":
				continue
			var to := d.map(str(mk["to"]))
			check(to != null and to.walkable_exact(Vector2(float(arr[0]), float(arr[1]))),
				"%s 출구 %s: 도착 자리 %s가 %s의 걸을 수 있는 땅이다" % [m["id"], mk.get("id", ""), arr, mk["to"]])
