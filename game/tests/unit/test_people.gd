extends TestCase
## 마을 사람 새 몸(12-24): 고르는 표의 사람마다 살과 그림이 있는지, 이름 있는 사람은 늘 같은 얼굴인지, 둘레 사람과 겹치지 않게 고르는지.


func test_everyone_has_a_body() -> void:
	var all := {}
	for n: String in VillagerLook.NAMED:
		all[VillagerLook.NAMED[n]["who"]] = true
	for l: Array in [VillagerLook.MEN, VillagerLook.WOMEN] + VillagerLook.WHO.values():
		for w: String in l:
			all[w] = true
	for w: String in all:
		var at := PeopleLook.DIR + w + ".glb"
		check(ResourceLoader.exists(at), "%s 살" % w)
		var s := (load(at) as PackedScene).instantiate()
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			check(m.mesh.get_surface_count() <= 11, "%s 재질 %d" % [w, m.mesh.get_surface_count()])
			for i in m.mesh.get_surface_count():
				var n := m.mesh.surface_get_material(i).resource_name
				check(PeopleLook._mat(n).albedo_texture != null, "%s 그림 %s" % [w, n])
		s.free()


func test_named_people_keep_their_face() -> void:
	for n: String in VillagerLook.NAMED:
		var want: Dictionary = VillagerLook.NAMED[n]
		check(VillagerLook.pick("npc_m", 3, want)["who"] == want["who"] and VillagerLook.pick("npc_f", 977, want)["who"] == want["who"], n)


func test_neighbours_differ() -> void:
	var host := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	var used := {}
	for i in 8:
		var cm := MapView.dress({"body": "npc_m", "at": [float(i), 0.0]}, host)
		cm.look_apart(used)
		check(not used.has(cm.look["face"]), "겹침 %s" % cm.look["face"])
		used[cm.look["face"]] = true
		cm.free()
	host.free()
