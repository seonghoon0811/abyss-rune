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
	# g1.3.403: 직업 달리기 셋도 — 383에서 다시 구운 뒤 값을 안 고쳐 발이 초속 0.6~1.3m 미끄러졌다(h_run 7.01 → 8.58 등).
	# 뒷걸음(lg_back, 걸으며 쏘기 다리)은 뒤로 가므로 잰 값의 부호를 뒤집어 견줌.
	for n: String in ["walk", "jog", "gs_run", "sprint", "h_run", "l_run", "b_run", "lg_back"]:  # 주인공 동작만(망자 동작은 망자 몸에서 잰다)
		var want: float = CharacterModel.STRIDE[n]
		var got := _contact_speed(h, n) * (-1.0 if n == "lg_back" else 1.0)
		between(got, want * 0.95, want * 1.05, "%s 보폭 값이 실제 발 속도와 5%% 안(잰 값 %.2f)" % [n, got])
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
		check(h.has_move(n), "대검 두손 동작 %s 있음" % n)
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


## g1.3.381(성훈 님 12-23 「굳은 자세 한 개로만 돌려」): 도는 기술(되풀이 구간이 있는 기술 동작)은 동작 안에서 몸이 돌고, 도는 동안
## 발·골반·손이 몸 기준으로 실제로 바뀌어야 한다. 옛 판은 뻗은 자세 한 장을 화면이 통째로 돌렸다(spin 키) → 몸 기준 자세 변화 0.
func test_spin_skills_move_feet_pelvis_arms() -> void:
	var h := _hero()
	var sk := h.skeleton
	var inv := h.global_transform.affine_inverse() * sk.global_transform
	var bones := {}
	for b: String in ["pelvis", "thigh_l", "thigh_r", "foot_l", "foot_r", "hand_l", "hand_r"]:
		bones[b] = sk.find_bone(b)
	var entries := {}
	for key: StringName in ActorView.SKILL_CLIPS:
		entries["berserker " + str(key)] = ActorView.SKILL_CLIPS[key]
	for cid: String in ["hunter", "mage"]:
		var sc: Dictionary = ActorView.CLASS_CLIPS[cid]["skills"]
		for key: StringName in sc:
			entries[cid + " " + str(key)] = sc[key]
	var n := 0
	for name: String in entries:
		var c: Dictionary = entries[name]
		check(not c.has("spin"), "%s: 화면이 몸을 통째로 돌리지 않음(spin 키 없음)" % name)
		if not c.has("loop"):
			continue
		for an: String in [str(c["anim"]), str(c.get("run_anim", ""))]:
			if an == "" or not h.has_move(an):
				continue
			n += 1
			h.play(an, 0.0)
			var turn := 0.0
			var last := NAN
			var rel := {"foot_l": [], "foot_r": [], "hand_l": [], "hand_r": []}
			var pel_y: Array[float] = []
			var t := float(c["loop"][0])
			while t <= float(c["loop"][1]):
				h.anim.seek(t, true)
				var p := {}
				for b: String in bones:
					p[b] = inv * sk.get_bone_global_pose(bones[b]).origin
				var hips: Vector3 = p["thigh_l"] - p["thigh_r"]
				var yaw := atan2(hips.z, hips.x)
				if not is_nan(last):
					turn += absf(angle_difference(last, yaw))
				last = yaw
				pel_y.append((p["pelvis"] as Vector3).y)
				for b: String in rel:   # 몸 기준(골반 자리를 빼고 엉덩이 방향만큼 되돌림)
					rel[b].append(((p[b] as Vector3) - (p["pelvis"] as Vector3)).rotated(Vector3.UP, yaw))
				t += 1.0 / 60.0
			check(rad_to_deg(turn) > 300.0, "%s %s: 동작 안에서 몸이 돎(한 고리 %.0f°)" % [name, an, rad_to_deg(turn)])
			check(pel_y.max() - pel_y.min() > 0.015, "%s %s: 도는 동안 골반이 오르내림(%.3fm)" % [name, an, pel_y.max() - pel_y.min()])
			for b: String in rel:
				var lo := Vector3(INF, INF, INF)
				var hi := -lo
				for v: Vector3 in rel[b]:
					lo = lo.min(v)
					hi = hi.max(v)
				var want := 0.10 if b.begins_with("foot") else 0.03
				check((hi - lo).length() > want, "%s %s: 도는 동안 %s가 몸 기준으로 움직임(%.2fm > %.2f)" % [name, an, b, (hi - lo).length(), want])
	check(n >= 2, "도는 기술 동작을 잼(제자리·달리며, %d)" % n)
	h.free()
