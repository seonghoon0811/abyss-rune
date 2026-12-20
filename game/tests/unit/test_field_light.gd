extends TestCase
## 지상 잿빛 황혼 시험(g1.3.92, 성훈 님 12-20 「배경 컨셉과 아직 너무 부족」, 아트 규칙 0-6·4-2):
## 들판은 흐린 잿빛 황혼(야영지보다 밝음), 야영지 담 안은 「어둠 속 빛의 원」(바이블 3-1), 지하는 그대로,
## 야영지 빛 구역이 담 밖으로 나가며 서서히 바뀌는지.


func _field_view() -> MapView:
	var mv := MapView.new()
	mv.map = default_data().map("field_01")
	return mv


func test_light_levels() -> void:
	check(WorldView.MOON_FIELD > WorldView.MOON_CAMP, "들판 하늘빛이 야영지보다 밝다(잿빛 황혼 vs 빛의 원)")
	check(WorldView.MOON_FIELD_GL > WorldView.MOON_CAMP_GL, "웹도 들판 하늘빛이 야영지보다 밝다")
	check(WorldView.AMBIENT_FIELD >= WorldView.AMBIENT_CAMP, "들판 바탕빛 ≥ 야영지")
	check(WorldView.AMBIENT_FIELD_GL >= WorldView.AMBIENT_CAMP_GL, "웹 들판 바탕빛 ≥ 야영지")
	check(WorldView.MOON_FIELD >= 0.45, "들판 하늘빛이 83의 밤 값(0.24)으로 돌아가지 않았다")
	check(WorldView.VIGNETTE_FIELD < WorldView.VIGNETTE_CAMP, "들판 가장자리 어둠이 야영지보다 옅다")
	check(WorldView.VIGNETTE_CAMP < WorldView.VIGNETTE_DUNGEON, "야영지 가장자리 어둠이 지하보다 옅다")
	check(WorldView.VIGNETTE_FIELD <= 0.4, "들판 화면 옆 가장자리가 하한 45% 아래로 어두워지지 않게(세기 0.4 이하)")
	check(WorldView.FOG_FIELD.get_luminance() > 0.1, "들판 거리 안개는 검정이 아니라 잿빛")
	check(MapView.MIST_COLOR.get_luminance() > 0.2, "들판 땅안개는 잿빛")
	check(MapView.MIST_CAMP_COLOR.get_luminance() < 0.05, "야영지 둘레 안개는 어둡다(바이블 3-1)")


func test_camp_light_zone() -> void:
	var mv := _field_view()
	var plaza := Vector2(-14.0, -12.0)
	near(mv.camp_light_weight(plaza), 1.0, 0.001, "야영지 광장 = 야영지 빛")
	near(mv.camp_light_weight(Vector2(84.0, -50.0)), 0.0, 0.001, "멀리 무너진 성벽 = 들판 빛")
	near(mv.camp_light_weight(Vector2(-6.0, -48.0)), 0.0, 0.001, "빛 결정 숲 = 들판 빛")
	# 담 밖으로 나가며 서서히(뚝 끊기지 않게)
	var prev := 1.0
	for i in 12:
		var w := mv.camp_light_weight(Vector2(1.0 + i * 1.5, -12.0))
		check(w <= prev + 0.0001, "동쪽으로 멀어질수록 야영지 빛이 줄어든다(%d)" % i)
		check(prev - w < 0.25, "한 걸음(1.5m)에 25%% 넘게 바뀌지 않는다(%d)" % i)
		prev = w
	mv.free()


func test_no_camp_no_zone() -> void:
	var mv := MapView.new()
	mv.map = default_data().map("test_open")
	near(mv.camp_light_weight(Vector2.ZERO), 0.0, 0.001, "야영지 없는 지도는 들판 빛")
	mv.free()
