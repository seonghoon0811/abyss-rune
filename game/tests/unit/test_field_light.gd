extends TestCase
## 지상 빛 시험. g1.3.362(성훈 님 12-23 「태양이 없는데 왜 이렇게 밝아?」)에서 92의 잿빛 황혼을 접었다:
## 하늘빛은 야영지 안과 거의 같고, 환한 곳은 등불·불·숨등 둘레뿐이다. 문을 나설 때 밝기가 뛰지 않는다. 지하는 그대로.


func _field_view() -> MapView:
	var mv := MapView.new()
	mv.map = default_data().map("field_01")
	return mv


func test_light_levels() -> void:
	for air: String in WorldView.AIRS:
		var a: Array = WorldView.AIRS[air]
		check(WorldView.MOON_FIELD * float(a[0]) <= WorldView.MOON_CAMP * 1.3, "%s: 하늘빛이 야영지 안의 1.3배를 넘지 않는다" % air)
		check(WorldView.AMBIENT_FIELD * float(a[1]) <= WorldView.AMBIENT_CAMP * 2.0, "%s: 바탕빛이 야영지 안의 2배를 넘지 않는다" % air)
		check((a[3] as Color).get_luminance() < 0.1, "%s: 먼 곳 안개가 땅보다 밝지 않다" % air)
	check(WorldView.MOON_FIELD_GL <= WorldView.MOON_CAMP_GL * 1.3, "웹도 문밖이 갑자기 밝지 않다")
	# 지평선 빛은 서 있는 것의 옆면만 드러낸다: 바닥에 보태는 몫이 하늘빛이 바닥에 주는 몫을 넘지 않는다
	check(WorldView.EDGE_FIELD * sin(deg_to_rad(-WorldView.EDGE_ROT.x)) < WorldView.MOON_FIELD * sin(deg_to_rad(-WorldView.MOON_ROT.x)), "지평선 빛이 바닥을 하늘빛보다 밝히지 않는다")
	check(WorldView.EDGE_CAMP < WorldView.EDGE_FIELD * 0.5, "야영지 안은 담이 지평선 빛을 가린다")
	check(WorldView.EDGE_HALL <= 0.45 and WorldView.AMBIENT_DUNGEON <= 0.15, "지하는 불빛 밖이 어둡다: 앞면만 살리고 바탕빛은 올리지 않는다")
	check(WorldView.AMBIENT_FIELD >= 0.05, "들판이 새까맣지 않다(적과 길이 읽히는 바닥)")
	check(WorldView.VIGNETTE_CAMP < WorldView.VIGNETTE_DUNGEON, "야영지 가장자리 어둠이 지하보다 옅다")
	check(MapView.MIST_CAMP_COLOR.get_luminance() < 0.05, "야영지 둘레 안개는 어둡다(바이블 3-1)")


## 지도 구역이 부르는 공기 이름은 모두 표에 있다(솔숲 북쪽 「forest」가 빠져 다른 구역과 같은 잿빛이었다).
func test_air_names() -> void:
	var data := default_data()
	for id: String in ["ash_01", "ash_02", "ash_03", "ash_04", "ash_05", "ash_06", "ash_07", "ash_08", "ash_09", "ash_10"]:
		for z: Dictionary in data.map(id).zones:
			check(WorldView.AIRS.has(str(z.get("air", ""))), "%s %s 공기 「%s」" % [id, z.get("id", ""), z.get("air", "")])


## 해가 없다: 일구는 큰 배미(grain)마다 켜진 등불이 있다(작은 뙈기는 빛이 안 닿으면 죽은 밭으로 그려진다).
func test_grain_has_light() -> void:
	var data := default_data()
	var n := 0
	for id: String in ["ash_01", "ash_02", "ash_10"]:
		var mv := MapView.new()
		mv.map = data.map(id)
		for cr: Dictionary in mv.map.crops:
			if str(cr.get("kind", "")) != "grain":
				continue
			var c := Vector2.ZERO
			var pts: PackedVector2Array = cr["pts"]
			var box := Rect2(pts[0], Vector2.ZERO)
			for q in pts:
				box = box.expand(q)
			if box.get_area() < 450.0:
				continue
			n += 1
			for q in pts:
				c += q / pts.size()
			check(mv._to_light(c) < MapView.LIVE_R, "%s 곡식밭 %s 가운데에 등불빛이 닿는다" % [id, c.round()])
		mv.free()
	check(n >= 5, "곡식밭이 있다(%d)" % n)


func test_camp_light_zone() -> void:
	var mv := _field_view()
	var plaza := Vector2(-14.0, -12.0)
	near(mv.camp_light_weight(plaza), 1.0, 0.001, "야영지 광장 = 야영지 빛")
	near(mv.camp_light_weight(Vector2(94.0, -50.0)), 0.0, 0.001, "멀리 무너진 성벽 = 들판 빛")
	near(mv.camp_light_weight(Vector2(-6.0, -70.0)), 0.0, 0.001, "북쪽 밭둑 = 들판 빛")
	# 담 밖으로 나가며 서서히(뚝 끊기지 않게)
	var prev := 1.0
	for i in 26:
		var w := mv.camp_light_weight(Vector2(1.0 + i * 1.5, -12.0))
		check(w <= prev + 0.0001, "동쪽으로 멀어질수록 야영지 빛이 줄어든다(%d)" % i)
		check(prev - w < 0.08, "한 걸음(1.5m)에 8%% 넘게 바뀌지 않는다(%d)" % i)
		prev = w
	mv.free()


func test_no_camp_no_zone() -> void:
	var mv := MapView.new()
	mv.map = default_data().map("test_open")
	near(mv.camp_light_weight(Vector2.ZERO), 0.0, 0.001, "야영지 없는 지도는 들판 빛")
	mv.free()
