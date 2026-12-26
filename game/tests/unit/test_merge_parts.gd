extends TestCase
## 몸 조각 묶기(g1.3.294): 조각이 많은 몸은 재질 수만큼만 그리고, 같은 종류를 여러 번 세워도 합친 메시는 한 벌만 만든다.


func _count(m: CharacterModel) -> Vector2i:
	var parts := 0
	var tris := 0
	for c: Node in m.skeleton.get_children():
		var mi := c as MeshInstance3D
		if mi == null or not mi.visible or mi.mesh == null:
			continue
		parts += mi.mesh.get_surface_count()
		for i in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return Vector2i(parts, tris)


func test_parts_merge_once_and_keep_triangles() -> void:
	for body: String in ["crystal_predator", "beast_root", "beast_bridle", "foe_colossus", "drone", "resonator", "rift_mother"]:
		var made := []
		for k in 3:
			var m := CharacterModel.new()
			(Engine.get_main_loop() as SceneTree).root.add_child(m)
			m.setup(false, body)
			var a := _count(m)
			m.merge_parts()
			var b := _count(m)
			made.append(CharacterModel._merged.size())
			# 거상(g1.3.500)은 처음부터 세 조각으로 지음 → 많던 몸은 줄고, 적은 몸은 그대로
			check(b.x <= 4 and (b.x < a.x or a.x <= 4), "%s 그리는 조각 %d → %d" % [body, a.x, b.x])
			eq(b.y, a.y, "%s 삼각형 수 그대로" % body)
			m.free()
		eq(made[2], made[0], "%s 합친 메시는 한 벌" % body)


func test_gate_stays_apart() -> void:
	var m := CharacterModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.setup(false, "foe_gatebearer")
	m.merge_parts(["Drall_Gate"])
	check(m.find_child("Drall_Gate", true, false) != null, "문은 따로 남는다")
	m.free()


## 펼친 자리(UV)가 없는 몸은 거죽 무늬가 한 점만 찍혀 결 없는 찰흙으로 보인다(g1.3.930, 고치는 법 = tools/assets/glb_uv.py).
func test_bodies_have_uv() -> void:
	for body: String in CharacterModel.RIG_BODIES:
		var scene := (load("res://assets/characters/creatures/%s.glb" % body) as PackedScene).instantiate()
		for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
			var mesh := (n as MeshInstance3D).mesh as ArrayMesh
			for i in mesh.get_surface_count():
				check(mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV != 0, "%s의 %s에 무늬를 펼칠 자리가 있다" % [body, n.name])
		scene.free()
