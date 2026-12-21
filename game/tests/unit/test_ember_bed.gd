extends TestCase
## 숯불 바닥 시험(g1.3.100, 성훈 님 12-21 직접 플레이 「작은 화덕·솥·화로 밑 납작한 주황 원판」):
## 숯·재·대장간 숯은 단색 발광이 아니라 숯불 셰이더(검은 숯 + 빛나는 금 + 재, 가운데가 뜨거움)이고,
## 불구덩이 숯불 바닥은 재 둔덕 + 숯 조각 무더기 + 통나무로 지어 구덩이 안에 들어가며, 화로 불 색을 따른다.


func test_ember_materials_are_shader() -> void:
	var kit := EnvKit.new()
	for name: String in ["ember_bed", "ember_ash", "ember_bed_rune", "ember_ash_rune", "ember_bed_twist", "ember_ash_twist", "forge_coal"]:
		var m := kit.named(name)
		check(m is ShaderMaterial, "%s = 숯불 셰이더(단색 발광 판 아님)" % name)
		if m is ShaderMaterial:
			var sh := (m as ShaderMaterial).shader
			check(sh != null and sh.resource_path.ends_with("ember_bed.gdshader"), "%s 셰이더 = ember_bed(%s)" % [name, sh.resource_path if sh else "없음"])
	var ash := kit.named("ember_ash") as ShaderMaterial
	check(bool(ash.get_shader_parameter("bed")), "재 바닥은 bed 방식(금 없이 재 밑에서 달아오름)")
	var coal := kit.named("ember_bed") as ShaderMaterial
	# 따로 넣지 않은 값은 셰이더 기본값(false) — 머리 없는 시험에선 기본값을 못 읽어 null이 온다
	check(coal.get_shader_parameter("bed") != true, "숯 조각은 금 방식")
	# 불 색: 작은 심연 = 뒤틀린 자주(파랑 > 초록), 룬 공방 = 룬 금빛(초록 > 파랑), 기본 = 잿불 주황 — 심연 적색 #d8344c 쪽이 아님
	var tw: Color = (kit.named("ember_bed_twist") as ShaderMaterial).get_shader_parameter("glow")
	check(tw.b > tw.g, "뒤틀린 숯 빛은 자주(%s)" % tw)
	var ru: Color = (kit.named("ember_bed_rune") as ShaderMaterial).get_shader_parameter("glow")
	check(ru.g > 0.6 and ru.g > ru.b * 2.0, "룬 숯 빛은 금빛(%s)" % ru)
	# 기본 숯은 glow를 따로 넣지 않아 셰이더 기본값을 쓴다 → 머리 없는 시험에선 셰이더 글에서 읽는다
	var em := _shader_default_color(coal.shader, "glow")
	check(em.g > 0.45, "잿불 숯 빛은 주황(초록 %.2f > 0.45 — 붉은 원판 아님)" % em.g)
	var fg := kit.named("forge_coal") as ShaderMaterial
	var hc: Vector2 = fg.get_shader_parameter("hot_c")
	check(hc.distance_to(Vector2(-1.15, -0.95)) < 0.01, "대장간 숯은 화덕 자리가 뜨거움(%s)" % hc)


func test_pit_bed_shape() -> void:
	var kit := EnvKit.new()
	for w: float in [1.4, 1.6, 7.0]:
		var bed := EmberBed.build(kit, w, "ember", 7)
		var k := w / EmberBed.UNIT
		check(is_equal_approx(bed.scale.x, k), "폭 %.1f → 크기 %.2f" % [w, k])
		var meshes := bed.find_children("*", "MeshInstance3D", true, false)
		check(meshes.size() == 3, "재 둔덕 · 숯(조각+타 들어간 끝) · 그을린 통나무 셋(%d)" % meshes.size())
		for n: Node in meshes:
			var mi := n as MeshInstance3D
			var bb := mi.mesh.get_aabb()
			check(maxf(absf(bb.position.x), absf(bb.end.x)) <= 0.56 and maxf(absf(bb.position.z), absf(bb.end.z)) <= 0.56,
				"%s는 구덩이 안(크기 1 기준 반지름 0.56 안, %s)" % [mi.material_override.resource_name, bb])
			check(bb.position.y > -0.03 and bb.end.y < 0.2, "높이 0~0.2(재 위, 불 밑 — %s)" % bb)
		var coal := meshes[1] as MeshInstance3D
		var nv: int = coal.mesh.surface_get_array_len(0)
		check(nv > 600, "숯은 조각 무더기(꼭짓점 %d > 600 — 납작한 공 하나 아님)" % nv)
		bed.free()
	var b1 := EmberBed.build(kit, 1.6, "ember", 1)
	var b2 := EmberBed.build(kit, 1.6, "ember", 2)
	var a1 := ((b1.get_child(1) as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var a2 := ((b2.get_child(1) as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	check(a1[0] != a2[0], "자리마다 숯 모양이 다름(씨앗)")
	var tw := EmberBed.build(kit, 1.6, "twist", 3)
	check((tw.get_child(1) as MeshInstance3D).material_override == kit.named("ember_bed_twist"), "작은 심연 화로 숯 = 뒤틀린 자주")
	for n: Node in [b1, b2, tw]:
		n.free()


## 셰이더 글에서 `uniform vec4 NAME : source_color = vec4(r, g, b, a)` 기본값을 읽는다(못 찾으면 검정).
func _shader_default_color(sh: Shader, uname: String) -> Color:
	var re := RegEx.new()
	re.compile("uniform vec4 " + uname + r" : source_color = vec4\(([0-9.]+), ([0-9.]+), ([0-9.]+)")
	var m := re.search(sh.code)
	if m == null:
		return Color.BLACK
	return Color(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3)))
