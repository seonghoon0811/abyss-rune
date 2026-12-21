extends TestCase
## 세계 지도 내용(data/world.json, g1.3.104·115)이 스스로 맞는가: 장·마디·길·딸림·실제 지도.


func _load() -> Dictionary:
	var f := FileAccess.open("res://data/world.json", FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func test_world_json_consistent() -> void:
	var d := _load()
	check(not d.is_empty(), "world.json 읽힘")
	var layers := {}
	for l: Dictionary in d["layers"]:
		layers[str(l["id"])] = l
	check(layers.has("surface") and layers.has("under") and layers.has("rift") and layers.has("abyss"), "장 넷")
	check(bool((layers["abyss"] as Dictionary).get("locked", false)) and str((layers["abyss"] as Dictionary)["name"]) == "???", "대심연 장은 잠김·이름 ???")
	var ids := {}
	var data := default_data()
	for n: Dictionary in d["nodes"]:
		var id := str(n["id"])
		check(not ids.has(id), "마디 id 겹침 없음: " + id)
		ids[id] = n
		check(layers.has(str(n["layer"])), "마디 장 있음: " + id)
		var at: Array = n["at"]
		check(float(at[0]) >= 0.0 and float(at[0]) <= 1000.0 and float(at[1]) >= 0.0 and float(at[1]) <= 600.0, "자리 0~1000×0~600: " + id)
		if n.has("map"):
			check(data.map(str(n["map"])) != null, "실제 지도 있음: " + id + " → " + str(n["map"]))
	for n: Dictionary in d["nodes"]:
		for key: String in ["parent", "to", "from"]:
			if n.has(key):
				check(ids.has(str(n[key])), "%s의 %s 마디 있음(%s)" % [n["id"], key, n[key]])
	for l: Dictionary in d["links"]:
		check(ids.has(str(l["a"])) and ids.has(str(l["b"])), "길 양끝 마디 있음: %s-%s" % [l["a"], l["b"]])
	# 지상엔 대심연이 없다(설계안 v2 3장)
	for n: Dictionary in d["nodes"]:
		if str(n["layer"]) == "surface":
			check(not str(n["name"]).contains("대심연"), "지상에 대심연 없음: " + str(n["name"]))
