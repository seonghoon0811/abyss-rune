extends TestCase
## 데이터 파일과 검사기.


func test_default_files_are_clean() -> void:
	var d := default_data()
	check(d.ok(), "balance.json·input.json 오류 없음\n" + d.describe_problems())
	eq(d.warnings.size(), 0, "경고(모르는 칸) 없음 " + d.describe_problems())


func test_missing_field_is_error() -> void:
	var d := default_data()
	var bal := d.balance.duplicate(true)
	(bal["player"] as Dictionary).erase("speed")
	var bad := GameData.from_dicts(bal)
	check(not bad.ok(), "빠진 칸은 오류")
	check(bad.describe_problems().contains("player.speed"), "어느 칸인지 알려 줌")


func test_out_of_range_is_error() -> void:
	var bad := data_with({"sim.hz": 10})
	check(not bad.ok(), "범위 밖(hz 10)은 오류")
	var bad2 := data_with({"sim.hz": 60.5})
	check(not bad2.ok(), "정수 칸에 소수는 오류")
	var bad3 := data_with({"player.speed": "빠름"})
	check(not bad3.ok(), "숫자 칸에 글자는 오류")


func test_unknown_field_is_warning() -> void:
	var d := default_data()
	var bal := d.balance.duplicate(true)
	(bal["player"] as Dictionary)["spped"] = 3.0
	(bal["player"] as Dictionary)["_memo"] = "메모는 무시"
	var w := GameData.from_dicts(bal)
	check(w.ok(), "모르는 칸은 멈추지 않음")
	eq(w.warnings.size(), 1, "오타 칸 1개만 경고(메모 칸 제외)")


func test_input_bindings_parse() -> void:
	var d := default_data()
	var problems := InputRouter.build_input_map(d.input)
	eq(problems.size(), 0, "기본 키 표기 모두 해석됨 " + str(problems))
	check(InputMap.has_action(&"move") and InputMap.has_action(&"attack"), "이동·공격 동작 만들어짐")
	var ev := InputRouter.parse_binding("key:Q") as InputEventKey
	eq(ev.physical_keycode, KEY_Q, "물리 키 기준")
	check(InputRouter.parse_binding("key:없는키") == null, "잘못된 키는 null")
	var m := InputRouter.parse_binding("mouse:right") as InputEventMouseButton
	eq(m.button_index, MOUSE_BUTTON_RIGHT, "우클릭 = 이동(로아식 기본)")


## 던지는 물건의 방식(how)은 화면(toss_fx.gd)이 아는 말이어야 한다. 모르는 말이면 판정만 나고 물건이 안 보인다(키난의 떨어지는 등, g1.3.761).
func test_toss_kinds_are_drawn() -> void:
	var src := FileAccess.get_file_as_string("res://src/view/toss_fx.gd")
	var known: Array[String] = ["roll", "slide", "cart"]   # match의 나머지 칸(_:)이 그리는 셋
	for m: RegExMatch in RegEx.create_from_string("\\n\\t\\t\"([a-z]+)\":").search_all(src):
		known.append(m.get_string(1))
	check(known.has("drop") and known.has("arc"), "그리는 방식 목록을 읽음")
	_check_toss(default_data().balance, "", known)


func _check_toss(o: Variant, path: String, known: Array[String]) -> void:
	if o is Dictionary:
		var ts: Variant = (o as Dictionary).get("toss")
		if ts is Dictionary and not (ts as Dictionary).is_empty():
			var how := str((ts as Dictionary).get("how", "arc"))
			check(known.has(how), "%s: 화면이 모르는 던지기 「%s」" % [path, how])
		for k: Variant in o:
			_check_toss(o[k], path + "/" + str(k), known)
	elif o is Array:
		for i in (o as Array).size():
			_check_toss(o[i], "%s/%d" % [path, i], known)
