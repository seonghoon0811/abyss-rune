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
	# g1.3.16부터 주인공 조각(망토·방패·머리·어깨받이 …)은 한 덩어리로 합쳐져 이름 대신 재질로 확인한다
	# (두건은 조립 때 지운다 — hero_assemble.assemble)
	var h := _hero()
	var meshes := h.find_children("*", "MeshInstance3D", true, false).filter(
		func(n: Node) -> bool: return (n as MeshInstance3D).skin != null or not String((n as MeshInstance3D).skeleton).is_empty())
	var mats := {}
	for n: Node in meshes:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m != null:
				mats[m.resource_name] = m
	# g1.3.88부터 실사 몸(hero_mh.glb) 방랑자 차림(시안 full_warrior_m): 두건 목도리·누빈 웃옷·가죽·쇠 무릎·망토
	for want: String in ["hero_cloak", "hero_iron", "hero_mh_skin", "hero_mh_eyes", "hero_mh_hair", "hero_tunic",
			"hero_trousers", "hero_leather", "hero_cowl"]:
		check(mats.has(want), "광전사 방랑자 차림 재질 %s 있음" % want)
	check(not mats.has("hero_face"), "예전 만화풍 얼굴(Quaternius) 안 씀")
	check(not mats.has("hero_wood"), "등 방패(나무판) 없음 — g1.3.54 성훈 님 「대검 쓰는 캐릭터는 방패를 안 쓴다」")
	check(meshes.size() <= 2, "몸이 한 덩어리로 합쳐짐(그리기 호출 = 재질 수, %d덩어리)" % meshes.size())
	for two: String in ["hero_cloak", "hero_cowl", "hero_tunic"]:
		if mats.has(two):
			eq((mats[two] as BaseMaterial3D).cull_mode, BaseMaterial3D.CULL_DISABLED, "%s 양면(자락 안쪽이 비어 보이지 않게)" % two)
	h.free()


func test_greatsword_motions_exist() -> void:
	var h := _hero()
	for n: String in ["gs_idle", "gs_run", "gs_swing", "gs_slam", "gs_draw"]:
		check(h.anim.has_animation(n), "대검 두손 동작 %s 있음" % n)
	eq(h.current, "gs_idle", "대검을 든 사람의 첫 동작 = 두손 서기")
	h.free()


## 큰 보스 몸 뒤 실루엣(g1.3.311): 켜면 테두리 뒤에 한 겹이 붙고, 끄면 떨어진다(평소엔 비용 없음).
func test_see_through_toggles() -> void:
	var h := _hero()
	check(h._rim != null and h._rim.next_pass == null, "평소엔 꺼짐")
	h.see_through(0.5)
	check(h._rim.next_pass != null and h._rim.next_pass.render_priority > h._rim.render_priority, "켜면 테두리보다 나중에 그림")
	h.see_through(0.0)
	check(h._rim.next_pass == null, "끄면 떨어짐")
	h.free()


## 맞아서 붉게 번쩍인 뒤에도, 쓰러졌다 일어난 뒤에도 테두리(와 그 뒤 실루엣)가 돌아온다(g1.3.399, 사람 손 봇 영상에서 찾음).
func test_rim_comes_back() -> void:
	var h := _hero()
	var worn := func() -> int:
		return h.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return (n as MeshInstance3D).material_overlay == h._rim).size()
	var full: int = worn.call()
	check(full > 0, "처음엔 테두리가 있음(%d)" % full)
	h.set_overlay(0.5, 0.0)
	eq(worn.call(), 0, "번쩍이는 동안은 번쩍임이 대신함")
	h.set_overlay(0.0, 0.0)
	eq(worn.call(), full, "번쩍임이 끝나면 테두리가 돌아옴")
	h.petrify(0.0, 1.8)
	h.unpetrify()
	eq(worn.call(), full, "쓰러졌다 일어나도 돌아옴")
	h.free()
