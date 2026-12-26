extends TestCase
## 화면 가운데 구역 이름 띠(g1.3.749): 경계를 넘었다 바로 돌아오면 옆 구역 이름이 뒤늦게 뜨면 안 된다.


func test_going_back_drops_the_other_name() -> void:
	var h := Hud.new()
	h.show_banner("왕의 다리")
	h.show_banner("잿불 야영지")
	h.show_banner("왕의 다리")
	check(h._banner_queue.is_empty(), "돌아온 뒤에도 옆 구역 이름이 기다린다: %s" % [h._banner_queue])
	h.free()


func test_big_news_still_waits() -> void:
	var h := Hud.new()
	h.show_banner("왕의 다리")
	h.show_banner("레벨 5", 2)
	h._banner_t = 1.0
	h.show_banner("왕의 다리")
	eq(h._banner_queue.size(), 1, "높은 소식은 버리지 않는다")
	h.free()


## 보스 싸움 중에 하는 말의 풍선이 보스 이름과 체력 띠를 가리지 않는다(g1.3.780).
func test_speech_keeps_off_target_bar() -> void:
	var bar := Rect2(540, 10, 520, 74)
	check(Speech.below(Rect2(480, 18, 300, 90), bar) >= bar.end.y, "띠에 걸린 풍선은 띠 아래로")
	eq(Speech.below(Rect2(480, 300, 300, 90), bar), 300.0, "걸리지 않으면 제자리")
	eq(Speech.below(Rect2(20, 18, 300, 90), bar), 18.0, "띠 옆이면 제자리")


## 지도에 들어서자마자 다음 구역을 밟아도 「지상 · Lv」 줄이 화면에 남지 않는다(g1.3.960).
func test_dropped_line_goes_dark() -> void:
	var h := Hud.new()
	h._about_t = 1.4
	h._about.modulate.a = 1.0
	h._drop_about()
	eq(h._about.modulate.a, 0.0, "거둔 줄이 켜진 채 남는다")
	h.free()
