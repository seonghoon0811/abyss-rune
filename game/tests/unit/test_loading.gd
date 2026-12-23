extends TestCase
## 불러오는 화면(g1.3.356): 도움말에 키 이름이 채워지고, 속에서 하는 일의 이름·개수가 보이지 않는다.


func test_tips_fill_keys() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LoadingScreen.TIPS_PATH))
	for kind: String in ["how", "world"]:
		check((raw[kind] as Array).size() >= 3, "%s 줄이 셋 넘게" % kind)
		for line: Variant in raw[kind]:
			var got := LoadingScreen.with_keys(str(line))
			check(not got.contains("{") and not got.contains("()") and not got.contains("( "), "키 이름이 채워짐: %s" % got)
	check(LoadingScreen.with_keys("({recall})") == "(T)", "귀환 = T")
	check(LoadingScreen.with_keys("({attack})") == "(왼쪽 클릭)", "공격 = 왼쪽 클릭")


func test_bar_only_forward() -> void:
	var ls := LoadingScreen.new()
	Engine.get_main_loop().root.add_child(ls)
	ls.show_now("잿빛 들판")
	ls.set_progress(0.5)
	ls.set_progress(0.3)
	check(absf(ls._bar.size.x - LoadingScreen.BAR_W * 0.5) < 0.1, "막대는 뒤로 가지 않는다")
	check(ls._place.text == "잿빛 들판" and ls._tip.text != "", "곳 이름과 도움말 한 줄")
	ls.show_now()
	check(ls._bar.size.x == 0.0, "새로 띄우면 처음부터")
	ls.free()


## 내장 그래픽으로 켜졌을 때 별도 카드를 이름으로 알아본다(g1.3.359).
func test_better_card() -> void:
	var names := Graphics.parse_adapters("Intel(R) UHD Graphics 630\r\nNVIDIA GeForce GTX 1050\r\n")
	check(names.size() == 2 and Graphics.better_card(names) == "NVIDIA GeForce GTX 1050", "지포스를 찾음")
	check(Graphics.better_card(Graphics.parse_adapters("Intel(R) UHD Graphics 630\r\n")) == "", "내장뿐이면 없음")
	check(Graphics.better_card(Graphics.parse_adapters("AMD Radeon(TM) Graphics\r\n")) == "", "내장 라데온은 별도 카드가 아님")
