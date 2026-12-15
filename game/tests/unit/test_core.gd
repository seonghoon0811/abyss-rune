extends TestCase
## 고정 간격 시계·난수·소식함.


func test_clock_steps_exactly() -> void:
	var c := FixedClock.new(60, 6)
	var total := 0
	for i in 600:
		total += c.advance(1.0 / 60.0)
	eq(total, 600, "60Hz 화면 10초 = 규칙 600칸")

	var c144 := FixedClock.new(60, 6)
	total = 0
	for i in 1440:
		total += c144.advance(1.0 / 144.0)
	between(total, 599, 601, "144Hz 화면 10초도 규칙 600칸")

	var c30 := FixedClock.new(60, 6)
	eq(c30.advance(1.0 / 30.0), 2, "30Hz 화면은 한 프레임에 2칸")


func test_clock_alpha_and_cap() -> void:
	var c := FixedClock.new(60, 6)
	c.advance(1.5 / 60.0)
	near(c.alpha, 0.5, 0.001, "1.5칸 시간 → 1칸 돌고 alpha 0.5")
	var slow := FixedClock.new(60, 6)
	eq(slow.advance(0.5), 6, "0.5초 멈춤 → 상한 6칸만")
	check(slow.dropped_time > 0.3, "넘친 시간은 버리고 기록")
	between(slow.alpha, 0.0, 1.0, "alpha는 0~1")


func test_rng_same_seed_same_result() -> void:
	var a := Rng.new(42)
	var b := Rng.new(42)
	var same := true
	for i in 100:
		if a.roll() != b.roll():
			same = false
	check(same, "같은 시드 = 같은 수열")


func test_rng_fx_does_not_disturb_sim() -> void:
	var a := Rng.new(7)
	var b := Rng.new(7)
	for i in 50:
		b.fx.randf()  # 연출 난수를 많이 써도
	var same := true
	for i in 100:
		if a.roll() != b.roll():
			same = false
	check(same, "연출 난수는 규칙 난수 흐름을 바꾸지 않음")


func test_events_drain() -> void:
	var ev := SimEvents.new()
	ev.push(&"hit", {"dmg": 3})
	ev.push(&"die")
	var got := ev.drain()
	eq(got.size(), 2, "넣은 만큼 꺼냄")
	eq(got[0]["kind"], &"hit", "종류 표시")
	eq(ev.size(), 0, "꺼내면 비워짐")
