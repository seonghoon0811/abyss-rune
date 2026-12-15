extends TestCase
## 주인공 모델: 발 미끄럼(보폭 값), 꼭 있어야 하는 동작, 광전사 차림(망토·방패·양어깨 갑옷·머리).


func _hero() -> CharacterModel:
	var h := CharacterModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.setup(true)
	return h


## 땅에 닿은 발(두 발 중 가장 낮은 높이 + 1cm 안)이 뒤로 움직이는 속도의 중앙값 = 1배 재생 때 몸이 가야 할 속도.
func _contact_speed(h: CharacterModel, anim_name: String) -> float:
	var a := h.anim.get_animation(anim_name)
	h.play(anim_name, 0.0)
	var sk := h.skeleton
	var feet: Array[int] = [sk.find_bone("ball_l"), sk.find_bone("ball_r")]
	var inv := h.global_transform.affine_inverse() * sk.global_transform
	var frames: Array = []
	var t := 0.0
	while t < a.length:
		h.anim.seek(t, true)
		frames.append([inv * sk.get_bone_global_pose(feet[0]).origin, inv * sk.get_bone_global_pose(feet[1]).origin])
		t += 1.0 / 240.0
	var low := INF
	for f: Array in frames:
		low = minf(low, minf((f[0] as Vector3).y, (f[1] as Vector3).y))
	var speeds: Array[float] = []
	for i in range(1, frames.size()):
		for s: int in [0, 1]:
			var p0: Vector3 = frames[i - 1][s]
			var p1: Vector3 = frames[i][s]
			if p0.y < low + 0.01 and p1.y < low + 0.01:
				speeds.append(-(p1.x - p0.x) * 240.0)  # 모델 앞쪽 = +X (ActorView 규칙)
	if speeds.is_empty():
		return 0.0
	speeds.sort()
	return speeds[speeds.size() / 2]


func test_stride_matches_animation() -> void:
	var h := _hero()
	for n: String in ["walk", "jog", "gs_run", "sprint"]:  # 주인공 동작만(망자 동작은 망자 몸에서 잰다)
		var want: float = CharacterModel.STRIDE[n]
		between(_contact_speed(h, n), want * 0.95, want * 1.05, "%s 보폭 값이 실제 발 속도와 5%% 안" % n)
	h.free()


func test_berserker_outfit() -> void:
	var h := _hero()
	for n: String in ["Hero_Cloak", "Hero_Shield", "Hero_Head", "Male_Ranger_Acc_Pauldron", "Male_Ranger_Acc_Pauldron_Mirror"]:
		check(h.find_child(n, true, false) is MeshInstance3D, "광전사 차림 %s 있음" % n)
	check(h.find_child("Male_Ranger_Head_Hood", true, false) == null, "두건 없음(사냥꾼 실루엣)")
	var cloak := h.find_child("Hero_Cloak", true, false) as MeshInstance3D
	var mat := cloak.mesh.surface_get_material(0) as BaseMaterial3D
	eq(mat.cull_mode, BaseMaterial3D.CULL_DISABLED, "망토는 양면")
	h.free()


func test_greatsword_motions_exist() -> void:
	var h := _hero()
	for n: String in ["gs_idle", "gs_run", "gs_swing", "gs_slam", "gs_draw"]:
		check(h.anim.has_animation(n), "대검 두손 동작 %s 있음" % n)
	eq(h.current, "gs_idle", "대검을 든 사람의 첫 동작 = 두손 서기")
	h.free()
