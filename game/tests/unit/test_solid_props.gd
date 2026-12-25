extends TestCase
## 꾸밈 막힘(soft)이 지도 전체에서 통째로 사라지지 않는지(g1.3.301): 들판의 묘소 문·내려앉은 집이 실제로 막고, 방은 끊기지 않는다.


func test_field_props_stay_solid() -> void:
	var floor_of := {"ash_01": 0.98, "under_01": 0.98, "monastery_01": 0.98}
	for id: String in floor_of:
		var w := World.new(default_data(), 1, id)
		var fresh := MapDef.parse(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id)) as Dictionary)
		var soft := func(m: MapDef) -> int:
			return m.blocks.filter(func(b: MapShape) -> bool: return b.soft).size()
		var all: int = soft.call(fresh)
		var kept: int = soft.call(w.map)
		check(kept >= all * float(floor_of[id]), "%s 꾸밈 막힘 %d 가운데 %d 남음" % [id, all, kept])


## 지도에 적힌 물건의 모델이 모두 있는지: 하나라도 없으면 그 뒤에 적힌 물건이 통째로 안 그려진다(g1.3.753: 잠긴 수로의 768개).
func test_every_prop_has_its_model() -> void:
	const BARE := ["npc", "animal", "blocker", "light_pool", "ab_none"]   # 모델 없이 다루는 것(MapView._build_props_all)
	for f in DirAccess.get_files_at("res://data/maps"):
		if not f.ends_with(".json"):
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + f))
		var gone := {}
		for p: Dictionary in d["props"]:
			var m := str(p["m"])
			if m not in BARE and not ResourceLoader.exists("res://assets/env/%s.glb" % m):
				gone[m] = true
		check(gone.is_empty(), "%s 없는 모델 %s" % [f, gone.keys()])


## 정수로 적힌 꼭짓점 색에는 「normalized」가 있어야 한다: 빠지면 게임에서 모두 흰색이 되어 모델에 구운 구석 그늘이 사라진다(g1.3.768: 배경 모델 189개).
func test_baked_shade_survives() -> void:
	const FLOAT := 5126
	var lost: Array[String] = []
	for f in DirAccess.get_files_at("res://assets/env"):
		if not f.ends_with(".glb"):
			continue
		var file := FileAccess.open("res://assets/env/" + f, FileAccess.READ)
		if file == null:
			continue
		file.seek(12)
		var head: Dictionary = JSON.parse_string(file.get_buffer(file.get_32() + 4).slice(4).get_string_from_utf8())
		for mesh: Dictionary in head.get("meshes", []):
			for p: Dictionary in mesh["primitives"]:
				var at: Dictionary = p["attributes"]
				if at.has("COLOR_0"):
					var a: Dictionary = head["accessors"][int(at["COLOR_0"])]
					if int(a["componentType"]) != FLOAT and not a.get("normalized", false) and f not in lost:
						lost.append(f)
	check(lost.is_empty(), "구석 그늘을 잃은 모델 %s" % [lost])
