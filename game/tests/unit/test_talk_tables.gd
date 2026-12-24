extends TestCase
## 시트가 읽는 표(data/tables)가 게임의 말·읽을거리와 같은가(g1.3.515). 다르면 python3 game/tools/talk_tables.py.


func _col(file: String, i: int) -> Dictionary:
	var out := {}
	for line in FileAccess.get_file_as_string("res://data/tables/" + file).split("\n", false):
		out[line.split("\t")[i]] = true
	return out


func _json(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))


func _want(have: Dictionary, text: String, at: String) -> int:
	check(have.has(text.strip_edges()), at + " 말이 표에 없음(tools/talk_tables.py를 돌릴 것)")
	return 1


func test_lines_match_game() -> void:
	var have := _col("lines.tsv", 5)
	var n := 0
	var people: Dictionary = _json("npcs")["people"]
	for id: String in people:
		for key: String in ["greet", "topics"]:
			for t: Dictionary in people[id][key]:
				n += _want(have, str(t["text"]), id)
	var scenes: Dictionary = _json("quests")["scenes"]
	for id: String in scenes:
		for l: Array in scenes[id]["lines"]:
			n += _want(have, str(l[1]), id)
	var pro := _json("prologue")
	var steps: Array = (pro["gate"] as Array) + (pro["wake"] as Array)
	for b: Dictionary in pro["beats"]:
		steps.append_array(b["steps"])
	for s: Dictionary in steps:
		if s.has("say"):
			n += _want(have, str(s["say"][1]), "프롤로그")
	var bal := _json("balance")
	for id: String in bal["named"]["foes"]:
		var said: Dictionary = bal["named"]["foes"][id].get("lines", {})
		for k: String in said:
			n += _want(have, str(said[k]), id)
	check(n > 600, "말 %d줄을 견줌" % n)


func test_texts_match_records() -> void:
	var have := _col("texts.tsv", 4)
	var texts: Dictionary = _json("records")["texts"]
	for id: String in texts:
		_want(have, " ".join(str(texts[id][1]).split("\n", false)), id)
	check(texts.size() > 100, "글 %d개를 견줌" % texts.size())
