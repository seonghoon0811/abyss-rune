extends TestCase
## 이름 있는 적이 지닌 물건의 재질(g1.3.489): 건물 재질이 새어 들면 회색 얼룩으로 돌아가고 무늬가 미끄러진다.


func test_relics_wear_their_own_materials() -> void:
	var kit := EnvKit.new()
	var seen := 0
	for f in ResourceLoader.list_directory("res://assets/env"):
		if not f.begins_with("nm_") or not f.ends_with(".glb"):
			continue
		var model := f.get_basename()
		for m: Mesh in RelicLook.dress(kit, model):
			for i in m.get_surface_count():
				var mat := m.surface_get_material(i) as ShaderMaterial
				if mat == null or not mat.shader.resource_path.contains("env_"):
					continue
				check(false, "%s의 %d번째 겉면이 건물 재질을 쓴다: %s" % [model, i, (m as ArrayMesh).surface_get_name(i)])
			seen += 1
	check(seen >= 39, "물건이 %d개뿐이다" % seen)
