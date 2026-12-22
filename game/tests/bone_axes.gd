extends SceneTree
## 뼈 축 탐침(g1.3.178): 동작 한 순간에 세계 위·앞·왼쪽이 그 뼈의 쉬는 자세(T자)에서 어느 방향이었는지 — 블렌더 좌표(앞 −y, 위 +z, 왼 +x)로.
## 손에 드는 것(방패·성문 짝·활)을 쉬는 자세에서 어느 방향으로 지어야 그 동작에서 바로 서는지 정할 때 쓴다(mh_foes.py SHIELD_N·_bow).
##   godot --headless --path game -s res://tests/bone_axes.gd -- --anim=sword_idle --t=0.45 [--body=res://assets/characters/foe_faceless_shield.glb]
##   (--t는 초)


func _initialize() -> void:
	var anim_name := "sword_idle"
	var t := 0.45
	var body := "res://assets/characters/foe_faceless_shield.glb"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--anim="):
			anim_name = a.substr(7)
		elif a.begins_with("--t="):
			t = float(a.substr(4))
		elif a.begins_with("--body="):
			body = a.substr(7)
	var model: Node3D = (load(body) as PackedScene).instantiate()
	root.add_child(model)
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	var ap := AnimationPlayer.new()
	model.add_child(ap)
	ap.root_node = ap.get_path_to(sk.get_parent().get_parent())
	ap.add_animation_library("", CharacterModel._hero_library())
	ap.play(anim_name)
	ap.seek(t, true)
	var g2b := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.z, v.y)
	for bn: String in ["Head", "hand_l", "hand_r", "lowerarm_l", "lowerarm_r"]:
		var i := sk.find_bone(bn)
		if i < 0:
			continue
		var rest := sk.get_bone_global_rest(i)
		var pose := sk.get_bone_global_pose(i)
		var inv := (pose.basis * rest.basis.inverse()).inverse()
		print("%s  자리(쉬는→지금) %s → %s" % [bn, g2b.call(rest.origin), g2b.call(pose.origin)])
		print("   세계 위 ← %s   세계 앞 ← %s   세계 왼 ← %s" % [g2b.call(inv * Vector3.UP), g2b.call(inv * Vector3(0, 0, 1)), g2b.call(inv * Vector3(1, 0, 0))])
	quit()
