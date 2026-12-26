extends TestCase
## 겨눈 채 굳는 몸(g1.3.979): 동작이 멈춘 동안만 힘을 모으고, 동작이 움직이거나 공격이 끝나면 풀린다.


func test_body_strains_only_while_the_clip_holds() -> void:
	for body: String in ["foe_ice_lord", "colossus_41", "night_beast"]:
		var m := CharacterModel.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(m)
		m.setup(false, body, "")
		m.set_process(false)
		m.brace(1.0, 1.0)
		check(m.heave != null, body + ": 버티는 몸짓이 있다")
		var sk := m.heave.get_skeleton()
		sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		var arm := m.heave._arms[0] if not m.heave._arms.is_empty() else m.heave._trunk[0]
		m.anim.pause()
		m.heave.strain = 1.0
		_run(m, sk, 30, -1)
		check(m.heave._w > 0.9, "%s: 멈춘 자세에서 힘을 모은다(%.2f)" % [body, m.heave._w])
		for i in 12:   # 팔이 크게 도는 동안
			_run(m, sk, 1, arm)
		check(m.heave._w < 0.2, "%s: 동작이 움직이면 풀린다(%.2f)" % [body, m.heave._w])
		_run(m, sk, 30, -1)
		m.heave.strain = 0.0
		_run(m, sk, 12, -1)
		check(m.heave._w < 0.01, body + ": 공격이 끝나면 풀린다")
		m.free()


func _run(m: CharacterModel, sk: Skeleton3D, frames: int, spin: int) -> void:
	for i in frames:
		if spin >= 0:
			sk.set_bone_pose_rotation(spin, sk.get_bone_pose_rotation(spin) * Quaternion(Vector3(0.6, 0.5, 0.62).normalized(), 0.35))
		m.heave.tick(1.0 / 30.0)
		sk.advance(1.0 / 30.0)
		sk.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
