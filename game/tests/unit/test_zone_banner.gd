extends TestCase
## 화면 가운데 구역 이름 띠(g1.3.742): 경계를 넘었다 바로 돌아오면 옆 구역 이름이 뒤늦게 뜨면 안 된다.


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
	check_eq(h._banner_queue.size(), 1, "높은 소식은 버리지 않는다")
	h.free()
