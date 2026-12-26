extends TestCase
## 피해 숫자(CombatFx.number): 여럿을 한꺼번에 때려도 서로 겹치지 않고, 같은 적이 잇달아 맞은 값은 하나로 합쳐진다.


func _fx() -> CombatFx:
	var fx := CombatFx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(fx)
	fx.set_process(false)
	return fx


## 떠 있는 숫자끼리 겹친 쌍(지금 자리로).
func _overlaps(fx: CombatFx) -> int:
	var r: Array[Rect2] = []
	for i in CombatFx.POOL_NUM:
		if fx._num_t[i] >= 0.0:
			var s := fx._num_size(i)
			r.append(Rect2(CombatFx._on_screen(fx._nums[i].position) - s * 0.5, s))
	var n := 0
	for a in r.size():
		for b in range(a + 1, r.size()):
			n += int(r[a].grow(-0.005).intersects(r[b].grow(-0.005)))
	return n


func test_crowd_numbers_do_not_overlap() -> void:
	var fx := _fx()
	var worst := 0
	for k in 40:
		if k % 6 == 0:   # 0.2초마다 다섯이 한꺼번에 맞음(1~4자리 숫자, 가끔 치명타)
			for f in 5:
				fx.number(Vector3(f * 0.8, 1.6, (f % 2) * 0.6), [55.0, 221.0, 1797.0][(f + k) % 3], f == 2, false, k % 12 == 0, 100 * k + f)
		fx._process(1.0 / 30.0)
		worst = maxi(worst, _overlaps(fx))
	check(worst == 0, "떠 있는 동안 겹친 쌍이 없다(가장 많을 때 %d)" % worst)
	fx.free()


func test_quick_hits_add_up() -> void:
	var fx := _fx()
	for k in 3:
		fx.number(Vector3(0, 1.6, 0), 100.0, k == 1, false, false, 7)
		fx._process(0.1)
	var on: Array = range(CombatFx.POOL_NUM).filter(func(i: int) -> bool: return fx._num_t[i] >= 0.0)
	check(on.size() == 1 and fx._nums[on[0]].text == "300", "잇달아 맞은 셋이 300 하나로(%d개)" % on.size())
	check(fx._num_crit[on[0]], "치명타가 섞였으면 금빛")
	fx.number(Vector3(0, 1.6, 0), 40.0, false, false, false, 8)
	for k in 9:
		fx._process(1.0 / 30.0)
	fx.number(Vector3(0, 1.6, 0), 50.0, false, false, false, 7)
	var texts: Array = range(CombatFx.POOL_NUM).filter(func(i: int) -> bool: return fx._num_t[i] >= 0.0).map(func(i: int) -> String: return fx._nums[i].text)
	check("40" in texts and "50" in texts and "300" in texts, "다른 적과 늦은 타격은 따로(%s)" % [texts])
	fx.free()


## 이름 있는 적을 때린 숫자는 떠오르는 동안에도 머리 위 이름을 덮지 않는다.
func test_numbers_leave_names_readable() -> void:
	var fx := _fx()
	var plate := Label3D.new()
	plate.font = UiKit.serif()
	plate.font_size = 40
	plate.pixel_size = 0.006 * CameraRig.text_k
	plate.text = "문서 지키는 파수장"
	plate.add_to_group(&"name_plate")
	fx.add_child(plate)
	plate.position = Vector3(0, 1.9 + 0.68 * CameraRig.text_k, 0)
	var worst := 0.0
	for k in 60:
		if k % 10 == 0:
			fx.number(Vector3(0, 1.15, 0), [55.0, 149.0, 1797.0][(k / 10) % 3], k % 20 == 0, false, false, k)
		fx._process(1.0 / 30.0)
		for i in CombatFx.POOL_NUM:
			if fx._num_t[i] >= 0.0:
				var s := fx._num_size(i)
				var r := Rect2(CombatFx._on_screen(fx._nums[i].position) - s * 0.5, s).grow(-0.01)
				for p in fx._plates():
					worst = maxf(worst, r.intersection(p).get_area())
	check(worst <= 0.0, "숫자가 이름을 덮지 않는다(가장 많이 겹친 넓이 %.3f)" % worst)
	fx.free()


## 「무력화!」 같은 알림 글은 떠오르는 내내 이름과 겹치지 않는다.
func test_notes_stay_under_the_name() -> void:
	var fx := _fx()
	var cfg := default_data().section("enemies")
	for kind: String in ["raider", "hound"]:
		var c: Dictionary = cfg[kind]
		var e := Enemy.new()
		e.setup(kind, c, Vector2.ZERO)
		e.rank = "elite"
		e.state = Enemy.State.CHASE
		var v := EnemyView.new()
		fx.add_child(v)
		v.setup(e, c, fx)
		v.note("발소리를 놓침", Color.WHITE)
		var up := Basis(Vector3.RIGHT, deg_to_rad(-50.0))
		var worst := INF
		for i in 60:
			v._update_bar(up, 1.0 / 30.0)
			if v._note.visible:
				worst = minf(worst, v._name.position.y - v._note.position.y)
		check(worst > 0.4 * CameraRig.text_k, "%s: 알림 글이 이름 밑에 머문다(가장 가까울 때 %.2fm)" % [kind, worst])
		v.free()
	fx.free()
