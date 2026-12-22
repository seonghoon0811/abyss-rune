extends TestCase
## 출구 시험(g1.3.163, 성훈 님 12-21 「광산 입구 갱도에서 지상으로 계단을 못 올라간다」):
## 모든 지도·던전 시드에서 모든 출구가 시작 자리에서 걸어서 닿고, 도착하자마자 다시 나가지 않는다.
## 예전엔 던전·균열의 '위로' 출구가 계단 막힘 안쪽이라 다섯 곳 모든 시드에서 닿을 수 없었다.

const MAPS := ["field_01", "under_01", "dungeon_01", "dungeon_01_f2", "dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2", "rift_01", "rift_01_f2", "rift_02", "rift_02_f2", "monastery_01", "monastery_02", "monastery_03", "bulwark_top"]


func _reach(w: World, at: Vector2, r: float) -> bool:
	var path := w.nav.find_path(w.map.spawn, at)
	var end := path[path.size() - 1] if path.size() > 0 else w.map.spawn
	return end.distance_to(at) <= r


func test_every_exit_reachable() -> void:
	var d := default_data()
	for id: String in MAPS:
		var seeds := [1] if id in ["field_01", "under_01", "monastery_01"] else range(1, 13)
		for s: int in seeds:
			var w := World.new(d, s, id)
			var exits := w.map.markers_of("exit")
			check(not exits.is_empty(), "%s 시드 %d: 출구가 있다" % [id, s])
			var has_back := id in ["field_01", "under_01", "monastery_01"]
			for mk in exits:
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
	for id: String in ["field_01", "under_01", "monastery_01"]:
		var w := World.new(d, 1, id)
		var exits := w.map.markers_of("exit")
		for i in exits.size():
			for j in range(i + 1, exits.size()):
				var g := MapDef.marker_pos(exits[i]).distance_to(MapDef.marker_pos(exits[j]))
				check(g >= 30.0, "%s: 출구 %s·%s 사이 %.1fm(30m 이상)" % [id, exits[i].get("id", ""), exits[j].get("id", ""), g])
