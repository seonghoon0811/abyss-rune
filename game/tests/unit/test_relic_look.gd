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


## 이름 있는 사람은 머리 윤곽이 저마다 다르다(g1.3.490). 등짐이 머리를 가리는 셋은 빼고 센다.
func test_everyone_has_own_headgear() -> void:
	var foes: Dictionary = default_data().balance["named"]["foes"]
	var seen := {}
	for id: String in foes:
		var foe: Dictionary = foes[id]
		if not foe.has("build") or id in ["abbey_hagen", "abbey_kaz", "abbey_26"]:
			continue
		var cap := str(foe.get("cap", ""))
		check(cap != "" and not seen.has(cap), "%s의 머리(%s)가 비었거나 %s와 같다" % [id, cap, seen.get(cap, "")])
		check(ResourceLoader.exists("res://assets/env/nm_c_%s.glb" % cap), id + ": 머리 모델이 있다")
		seen[cap] = id
		if foe.has("held"):
			check(ResourceLoader.exists("res://assets/env/nm_h_%s.glb" % str(foe["held"])), id + ": 든 물건 모델이 있다")


## 제 무기를 들면 몸에 붙어 구워진 창은 사라지고, 다른 병사의 몸은 그대로다.
func test_own_weapon_replaces_the_baked_one() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var plain := CharacterModel.new()
	root.add_child(plain)
	plain.setup(false, "foe_garrison_husk")
	var before := _faces(plain)
	var own := CharacterModel.new()
	root.add_child(own)
	own.setup(false, "foe_garrison_husk")
	own.add_held("axe")
	check(_faces(own) < before, "창이 잘려 나간다")
	check(_faces(own) > before * 0.8, "몸까지 잘려 나갔다: %d → %d" % [before, _faces(own)])
	check(_faces(plain) == before, "다른 병사의 몸은 그대로다")
	plain.free()
	own.free()


func _faces(m: CharacterModel) -> int:
	var n := 0
	for c: Node in m.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.skin != null:
			for s in mi.mesh.get_surface_count():
				n += (mi.mesh as ArrayMesh).surface_get_array_index_len(s)
	return n


## 도감이 부르는 그림(n_<이름>.png)이 이름 있는 적마다 있는가 — 톨(g1.3.555)이 빠진 채 들어갔다. 없으면 도감 칸이 빈다
func test_everyone_has_codex_portrait() -> void:
	for id: String in GameData.load_default().balance["named"]["foes"]:
		check(ResourceLoader.exists("res://assets/ui/foes/n_%s.png" % id), "도감 그림 없음: %s (tests/foe_portraits.gd --only=n_%s)" % [id, id])
