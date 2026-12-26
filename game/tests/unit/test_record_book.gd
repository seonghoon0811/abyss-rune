extends TestCase
## 기록 창에 담을 것(g1.3.464): 읽은 글이 하나도 사라지지 않나 · 저장 · 일지가 이야기를 따라 자라나 · 곳마다 셈 · 지도의 글과 맞나.


func _world(map_id := "ash_01") -> World:
	var w := World.new(default_data(), 1, map_id)
	w.spawn_enabled = false
	w.enemies.clear()
	w.active.clear()
	return w


## 지도의 글과 records.json의 글이 같다(다르면 python3 game/tools/records_build.py).
func test_texts_match_maps() -> void:
	var data := default_data()
	var texts: Dictionary = data.records["texts"]
	var seen := 0
	for g: Dictionary in data.records["places"]:
		for mid: String in g["maps"]:
			var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % mid))
			for mk: Dictionary in js.get("markers", []):
				var kind := "record" if str(mk["type"]) == "record" else str(mk.get("what", ""))
				if not kind in RecordBook.KINDS or str(mk.get("text", "")) == "":
					continue
				var key := mid + "/" + str(mk["id"])
				seen += 1
				check(texts.has(key) and str(texts[key][1]) == str(mk["text"]) and str(texts[key][0]) == str(mk.get("title", mk.get("name", ""))), key + " 글이 지도와 같음")
	check(seen > 100, "글 %d개를 견줌" % seen)
	check(RecordBook.check(data.records, data.quests).is_empty(), "일지 글 검사")


## 탁본·잔해의 글도 읽으면 남고, 껐다 켜도 남는다. 조건이 세는 「기록」 수는 늘지 않는다.
## 표에 없는 생김새를 적으면 화면에서는 말없이 여행자 짐더미가 된다(g1.3.513: 이정표·장부·군기 13개가 그랬다).
func test_every_look_has_a_shape() -> void:
	for file in DirAccess.get_files_at("res://data/maps"):
		if not file.ends_with(".json"):
			continue
		var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + file))
		for mk: Dictionary in js.get("markers", []):
			var look := str(mk.get("look", ""))
			if str(mk["type"]) == "interact" and look != "" and look != "mine":
				check(InteractLooks.LOOKS.has(look), "%s %s: 생김새 「%s」가 표에 있음" % [file, str(mk["id"]), look])


func test_rubbing_and_remains_are_kept() -> void:
	var w := _world()
	var n := 0
	for i: int in w.inter.items.size():
		var it: Dictionary = w.inter.items[i]
		if str(it["what"]) in ["stele", "remains"] and str(it["text"]) != "":
			w.inter._finish(w, i)
			n += 1
	check(n >= 10, "첫 들판의 글 %d개" % n)
	eq(w.texts_read.size(), n, "읽은 글이 모두 남음")
	eq(w.records_read.size(), 0, "조건이 세는 기록 수는 그대로")
	var pl := RecordBook.places(w)
	eq(pl.size(), 1, "찾은 곳만 보임")
	eq(int(pl[0]["got"]), n, "곳의 셈")
	check(int(pl[0]["total"]) >= n and (pl[0]["texts"] as Array).size() == n, "몇 개 가운데 몇 개")
	var last := str(w.texts_read.keys()[-1])
	eq(str(RecordBook.newest(w)[0]["key"]), last, "새로 읽은 것이 맨 위")
	var w2 := _world()
	w2.load_state(JSON.parse_string(JSON.stringify(w.save_state())))
	eq(w2.texts_read.keys(), w.texts_read.keys(), "저장해도 차례까지 그대로")


## 옛 저장(texts 칸 없음)의 읽은 기록은 옮겨 온다.
func test_old_save_keeps_records() -> void:
	var w := _world()
	var d := w.save_state()
	d.erase("texts")
	d["records"] = ["dungeon_01/rec_0"]
	var w2 := _world()
	w2.load_state(d)
	eq(RecordBook.newest(w2).size(), 1, "옛 기록 하나")
	eq(str(RecordBook.newest(w2)[0]["place"]), "잊힌 지하 묘소", "읽은 곳")


## 일지: 맡기 전엔 없고, 맡으면 한 토막, 끝나면 두 토막. 지금 하는 일이 맨 위.
func test_journal_grows() -> void:
	var w := _world()
	eq(RecordBook.journal(w).size(), 0, "시작 전엔 빈 일지")
	w.set_flag("pro_done")
	w.set_flag("q_m01")
	w.set_flag("q_m02")
	w.quests.done["q_m01"] = true
	w.quests.done["q_m02"] = true
	w.quests._next()
	w.quests.said[str(w.quests.offer().get("scene", ""))] = true
	var j := RecordBook.journal(w)
	eq(str(j[0]["id"]), w.quests.cur, "지금 하는 일이 맨 위")
	check(bool(j[0]["now"]) and not str(j[0]["text"]).contains("\n\n"), "맡았을 때 글만")
	eq(j.slice(1).map(func(e: Dictionary) -> String: return e["id"]), ["q_m02", "q_m01", "q_m00"], "지나온 일은 새것부터")
	check(str(j[1]["text"]).contains("\n\n"), "끝난 일은 두 토막")
	w.set_flag("s08_ask")
	var fav := RecordBook.journal(w).filter(func(e: Dictionary) -> bool: return e["id"] == "q_s08")
	eq(fav.size(), 0, "아직 열리지 않은 부탁은 안 적힘")


## 조각: 메인에서 찾은 뒤에, 곁글을 읽었을 때만 한 줄이 붙는다.
func test_piece_side_line() -> void:
	var w := _world()
	w.texts_read["dungeon_01/x4"] = true
	eq(RecordBook.pieces(w).size(), 0, "열리기 전")
	w.set_flag("q_m04")
	var p := RecordBook.pieces(w)
	eq(p.size(), 8, "여덟 칸")
	check(str(p[0]["side"]) != "", "첫 조각의 곁증거")
	check(p.slice(1).all(func(x: Dictionary) -> bool: return str(x["side"]) == ""), "빈칸은 알리지 않음")
	w.texts_read.clear()
	eq(str(RecordBook.pieces(w)[0]["side"]), "", "안 읽었으면 없음")


func test_people_met() -> void:
	var w := _world()
	w.talk_met["sera"] = true
	var p := RecordBook.people(w)
	eq(p.size(), 1, "만난 사람만")
	check(str(p[0]["name"]).contains("세라") and str(p[0]["title"]) != "", "이름과 한 줄")


## 찾은 글이 창보다 많아도 휠로 끝까지 넘겨 볼 수 있다.
func test_window_scrolls_to_the_oldest() -> void:
	var w := _world()
	for key: String in w.data.records["texts"]:
		w.texts_read[key] = true
	var win := InfoWindow.new()
	win.setup(w, null)
	win.mode = "bag"
	win.bag_tab = "record"
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed = true
	for i: int in 3:
		win._gui_input(ev)
	eq(int((win.get("_scroll") as Dictionary)["record"]), 3, "휠 세 번에 세 줄")
	win.free()
