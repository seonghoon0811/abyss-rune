extends TestCase
## 설정(g1.3.131, 7단계 UI·UX 기준서 10장): 바꾼 키가 input.json 위에 덮이는지, 피해 숫자 설정, 키 표기 이름.


func test_merged_input_overrides_first_key() -> void:
	var base := {"actions": {"skill_q": ["key:Q"], "dash": ["key:Space"], "zoom_in": ["mouse:wheel_up"]}}
	var keep := Settings.keys.duplicate()
	Settings.keys = {"skill_q": "key:A", "nope": "key:Z"}
	var m := Settings.merged_input(base)
	check(str(m["actions"]["skill_q"][0]) == "key:A", "바꾼 키가 첫 키를 덮는다")
	check(str(m["actions"]["dash"][0]) == "key:Space", "안 바꾼 동작은 그대로")
	check(not (m["actions"] as Dictionary).has("nope"), "없는 동작은 더하지 않는다")
	check(str(base["actions"]["skill_q"][0]) == "key:Q", "원본(input.json)은 건드리지 않는다")
	var problems := InputRouter.build_input_map(m)
	check(problems.is_empty(), "덮은 키 배치로 InputMap을 지을 수 있다")
	Settings.keys = keep
	InputRouter.build_input_map(default_data().input)


func test_damage_number_setting() -> void:
	var keep := Settings.damage_numbers
	Settings.damage_numbers = 0
	check(Settings.show_number(false, false), "켬 = 다 보임")
	Settings.damage_numbers = 1
	check(not Settings.show_number(false, false) and Settings.show_number(true, false) and Settings.show_number(false, true),
		"큰 숫자만 = 치명·내가 받은 피해만")
	Settings.damage_numbers = 2
	check(not Settings.show_number(true, true), "끔 = 하나도 안 보임")
	Settings.damage_numbers = keep


func test_key_labels() -> void:
	check(GameMenu.key_label("mouse:left") == "LMB" and GameMenu.key_label("mouse:right") == "RMB", "쥐 단추는 쥐 모양 표기")
	check(GameMenu.key_label("key:Space") == "Space", "키 표기")
	var src: Dictionary = default_data().input.get("actions", {})
	for a: Variant in src:
		for b: Variant in src[a]:
			check(InputRouter.parse_binding(str(b)) != null, "기본 키 %s 표기를 읽는다" % str(b))
