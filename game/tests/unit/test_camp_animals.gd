extends TestCase
## 야영지 짐승 시험(g1.3.91, 성훈 님 12-20 「주민·동물 추가」): 지도 데이터의 짐승 자리, 몸·동작·다시 칠한 질감,
## 까마귀가 다가가면 날아올라 사라졌다가 멀어지면 제자리로 내려앉는 것, 노새는 제자리에 있는 것.

const DT := 1.0 / 60.0


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _animal(kind: String, home: Vector3) -> CampAnimal:
	var an := CampAnimal.new()
	_root().add_child(an)
	an.setup(kind, 7)
	an.place(home, 0.0)
	return an


func _run(an: CampAnimal, hero: Vector3, sec: float) -> void:
	var t := 0.0
	while t < sec:
		an.tick(DT, hero)
		t += DT


func test_field_animals() -> void:
	var f := default_data().map("ash_01")
	var kinds := {}
	for pr: Dictionary in f.props + default_data().map("ash_02").props:
		if str(pr["m"]) != "animal":
			continue
		var k := str(pr.get("kind", ""))
		check(CampAnimal.KINDS.has(k), "짐승 종류 %s가 CampAnimal.KINDS에 있다" % k)
		if not pr.has("after"):   # 이야기 뒤에만 와 있는 짐승(q_m05d 상단의 노새 여섯)은 따로
			kinds[k] = int(kinds.get(k, 0)) + 1
		if k == "mule":
			check(float(pr.get("r", 0.0)) > 0.3, "노새는 길을 막는다(r)")
		else:
			check(not pr.has("r"), "까마귀는 길을 막지 않는다")
	eq(int(kinds.get("mule", 0)), 2, "행상 수레 곁 노새 1 · 바람길 상단 노새 1")
	check(int(kinds.get("crow", 0)) >= 2, "까마귀 2마리 이상")


func test_kinds_load() -> void:
	for k: String in CampAnimal.KINDS:
		var an := _animal(k, Vector3.ZERO)
		var d: Dictionary = CampAnimal.KINDS[k]
		for n: String in d["anims"]:
			check(an.anim.has_animation(n), "%s 동작 %s를 읽었다" % [k, n])
		check(an.anim.current_animation == str(d["base"]), "%s 바탕 동작으로 시작" % k)
		var meshes := an.find_children("*", "MeshInstance3D", true, false)
		check(not meshes.is_empty(), "%s 몸이 있다" % k)
		for c: Node in meshes:
			var mi := c as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(i) as StandardMaterial3D
				check(m != null and m.resource_name.trim_prefix("animal_") in CampAnimal.SKINS, "%s 겉감 %d을 게임 재질로 입혔다" % [k, i])
		an.free()


func test_crow_flees_and_returns() -> void:
	var home := Vector3(0.0, 0.8, 0.0)
	var an := _animal("crow", home)
	var model: Node3D = an.get("_model")
	_run(an, Vector3(1.5, 0.0, 0.0), 0.1)
	eq(int(an.get("_state")), 1, "주인공이 %.1fm 안에 오면 날아오른다" % CampAnimal.FLEE_R)
	_run(an, Vector3(1.5, 0.0, 0.0), 1.5)
	check(an.position.x < -1.0, "주인공 반대쪽으로 난다(x %.2f)" % an.position.x)
	check(an.position.y > home.y + 1.0, "위로 오른다(y %.2f)" % an.position.y)
	check(an.position.y <= CampAnimal.FLY_H + 0.01, "카메라 가까이 솟지 않는다(y %.2f)" % an.position.y)
	eq(an.anim.current_animation, "flap", "날갯짓")
	_run(an, Vector3(1.5, 0.0, 0.0), CampAnimal.FLY_SEC)
	check(not model.visible, "멀리 날아가 사라진다")
	check(an.visible, "짐승 노드 자체(먼 거리 숨김은 MapView 몫)는 그대로")
	_run(an, Vector3(1.5, 0.0, 0.0), 8.0)
	eq(int(an.get("_state")), 2, "주인공이 가까이 있으면 돌아오지 않는다")
	_run(an, Vector3(40.0, 0.0, 0.0), 0.2)
	eq(int(an.get("_state")), 3, "주인공이 %.0fm 밖으로 가면 날아온다" % CampAnimal.BACK_R)
	check(model.visible, "돌아올 때 다시 보인다")
	_run(an, Vector3(40.0, 0.0, 0.0), CampAnimal.IN_SEC + 2.0)
	eq(int(an.get("_state")), 0, "내려앉아 다시 쉰다")
	check(an.position.distance_to(home) < 0.01, "제자리(통 위)에 앉는다")
	an.free()


func test_mule_stays() -> void:
	var home := Vector3(3.0, 0.0, -2.0)
	var an := _animal("mule", home)
	_run(an, Vector3(3.5, 0.0, -2.0), 3.0)
	eq(int(an.get("_state")), 0, "노새는 주인공이 곁에 와도 날뛰지 않는다")
	check(an.position.distance_to(home) < 0.001, "노새는 제자리")
	an.free()


## 성훈 님 12-22 「이건 뭐냐 대체」: 풀 뜯는 앞다리가 옆으로 0.65m씩 벌어져 쓰러지는 짐승으로 보였다 → 어느 동작에서도 네 발이 몸 아래 땅을 딛는다.
func test_mule_stands_on_its_feet() -> void:
	var an := _animal("mule", Vector3.ZERO)
	var sk := an.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for n: String in ["idle", "eat", "look"]:
		an.anim.play(n, 0.0)
		for t: float in [0.0, 1.3, 2.9]:
			an.anim.seek(t, true)
			sk.force_update_all_bone_transforms()
			for leg: String in ["front_leg_leaf_l", "front_leg_leaf_r", "back_leg_leaf_l", "back_leg_leaf_r"]:
				var p := sk.get_bone_global_pose(sk.find_bone(leg)).origin
				check(absf(p.y) < 0.06, "%s %.1f초 %s 발이 땅에(%.3f)" % [n, t, leg, p.y])
				check(absf(p.x) < 0.3, "%s %.1f초 %s 발이 몸 아래에(%.2f)" % [n, t, leg, p.x])
	an.free()
