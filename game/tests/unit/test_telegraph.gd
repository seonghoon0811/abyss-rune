extends TestCase
## 적 공격 예고·남는 장판(g1.3.215): 기술마다 재질이 정해져 있고, 남는 장판이 깜박이며 다시 뜨지 않는다.


func _fx() -> TelegraphFx:
	var f := TelegraphFx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(f)
	return f


func _order(fx: String, linger := 0.0) -> Dictionary:
	return {"shape": "circle", "center": Vector2(3, 4), "dir": Vector2.RIGHT, "r": 2.0, "fx": fx, "linger": linger, "delay": 0.8}


func test_every_boss_strike_has_a_matter() -> void:
	var moves: Dictionary = default_data().section("boss")["moves"]
	for id: String in moves:
		for st: Dictionary in moves[id].get("strikes", []):
			var name := str(st.get("fx", "slam"))
			check(TelegraphFx.BY_FX.has(name), "%s 기술의 연출 '%s'에 재질이 없음" % [id, name])
			check(TelegraphFx.MATTER.has(str(TelegraphFx.BY_FX.get(name, ""))), "재질 표에 없음: %s" % name)


func test_lingering_ticks_do_not_open_new_areas() -> void:
	var f := _fx()
	f.order(1, _order("void", 2.0), 0.8)
	eq(f.active(), 1, "예고 하나")
	var tick := _order("void", 1.5)
	tick["lingering"] = true
	for i in 3:
		f.order(1, tick, 0.5)
	eq(f.active(), 1, "남는 장판의 다음 판정은 새 도형을 띄우지 않음")
	for i in 60:
		f._process(1.0 / 30.0)   # 2.0초: 예고 0.8 + 남음 2.0 안
	eq(f.active(), 1, "남는 동안 떠 있음")
	for i in 60:
		f._process(1.0 / 30.0)
	eq(f.active(), 0, "다 끝나면 사라짐")
	f.free()


func test_cancel_clears_only_that_owner() -> void:
	var f := _fx()
	f.order(1, _order("slam"), 0.8)
	f.order(2, _order("crystal"), 0.8)
	f._process(0.1)
	f.cancel(1)
	for i in 20:
		f._process(1.0 / 30.0)
	eq(f.active(), 1, "끊긴 적의 예고만 사라지고 다른 적의 것은 남음")
	f.free()


func test_drawn_shape_follows_the_rule_shape() -> void:
	var f := _fx()
	f.order(1, {"shape": "ring", "center": Vector2.ZERO, "dir": Vector2.RIGHT, "r": 5.0, "r0": 2.6, "fx": "ring"}, 0.8)
	var m: ShaderMaterial = f._slots[0]["mat"]
	eq(m.get_shader_parameter(&"shape"), 1, "고리")
	near(float(m.get_shader_parameter(&"inner")), 2.6, 1e-4, "안쪽 안전 반지름 = 규칙 r0")
	near(float(m.get_shader_parameter(&"reach")), 5.0, 1e-4, "바깥 반지름 = 규칙 r")
	f.order(1, {"shape": "line", "center": Vector2.ZERO, "dir": Vector2.RIGHT, "length": 10.0, "width": 2.2, "fx": "rush"}, 0.8)
	m = f._slots[1]["mat"]
	near(float(m.get_shader_parameter(&"half_w")), 1.1, 1e-4, "띠 반너비 = 규칙 width의 절반")
	f.free()


## 싸움터에 까는 넓은 바닥 모델은 예고보다 낮아야 한다: 벌집 바닥(27cm)이 붉은 예고를 가렸다(g1.3.820).
func test_arena_floors_stay_under_the_warning() -> void:
	var src := FileAccess.get_file_as_string("res://src/view/shaders/telegraph_top.gdshaderinc")
	var pull := src.get_slice("(1.0 - ", 1).get_slice(" /", 0).to_float()   # 셰이더가 카메라 쪽으로 당기는 거리(m)
	var room := TelegraphFx.LIFT + pull * sin(deg_to_rad(45.0))
	for m: String in ["bh_floor_a", "bh_floor_b", "bh_floor_c", "ms_plinth", "camp_ring"]:
		var root: Node3D = (load("res://assets/env/%s.glb" % m) as PackedScene).instantiate()
		var top := 0.0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			top = maxf(top, mi.mesh.get_aabb().end.y + mi.position.y)
		check(top < room, "%s: 높이 %.2f < 예고가 그려지는 높이 %.2f" % [m, top, room])
		root.free()


## 날아가는 것의 길은 땅이 갈라지지 않는다(g1.3.864: 화살이 지나갈 길이 용암 띠로 보였다). 굴러가는 것은 그대로 땅을 긁는다.
func test_flying_things_do_not_crack_the_ground() -> void:
	var moves: Dictionary = default_data().balance["named"]["moves"]
	for id: String in ["bw_count", "ned_step", "hunt_arrow", "cr_plume"]:
		check(TelegraphFx._mark_of(moves[id]["strikes"][0]) == "flight", "%s: 바람 줄" % id)
	check(TelegraphFx._mark_of(moves["berka_cart"]["strikes"][0]) != "flight", "광차는 땅을 구른다")
