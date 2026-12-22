class_name ShaderWarmup
extends Node3D
## 셰이더 미리 굽기. 웹·호환 그리기(OpenGL)는 셰이더 조합을 "처음 그리는 순간" 컴파일해서
## 그 프레임이 멈춘다(브라우저에선 한 번에 수백 ms~수 초). 그래서 불러오는 화면 뒤에서 게임에 나오는
## 셰이더 종류 × 정점 형식 × 그리는 방식(보통·여러 개 묶음) × 불빛 상태(등불 닿음·안 닿음)를 한 번씩 미리 그려 둔다.
## Godot 문서(셰이더 컴파일 끊김 줄이기): 호환 그리기에는 우버셰이더가 없어 미리 그리기가 권장 방법.
##
## g1.1.10: ① 같은 셰이더를 쓰는 재질은 하나만 그린다(재질 80개 → 셰이더 조합 약 30개. 컴파일은 셰이더마다라
##   색·질감만 다른 재질은 다시 그릴 필요가 없다). ② 미리 그리는 동안 카메라가 전용 층만 본다 → 지도 전체를
##   매 프레임 다시 그리지 않는다(그래픽 카드 없이 그리는 브라우저에서 22초 → 수 초).
##   ③ seen을 밖에서 넘기면 이미 그린 조합은 건너뛴다(던전에 처음 들어갈 때 새 조합만).

const PER_FRAME := 8          ## 한 프레임에 새로 그려 볼 조합 수(브라우저가 '응답 없음'이 되지 않게 나눠서)
const LAYER := 1 << 19        ## 미리 그리기 전용 층(20번). 이 동안 카메라는 이 층만 본다

var seen: Dictionary = {}     ## 이미 미리 그린 조합 키 → true
var _protos: Array[Node3D] = []
var _base_keys: Dictionary = {}   ## 재질 instance id → 기본 재질 기능 키(같은 재질을 여러 번 훑지 않게)


## roots 아래의 모든 메시·묶음 메시에서 (셰이더, 정점 형식, 그리는 방식) 조합을 모은다. 새 조합 수를 돌려준다.
func collect(roots: Array[Node]) -> int:
	for r in roots:
		for n in r.find_children("*", "GeometryInstance3D", true, false):
			if n is CPUParticles3D:
				_add_particles(n as CPUParticles3D)
			elif n is MultiMeshInstance3D:
				var mmi := n as MultiMeshInstance3D
				if mmi.multimesh != null and mmi.multimesh.mesh != null:
					_add_multi(mmi.multimesh.mesh, mmi.material_override, mmi.multimesh)
			elif n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if mi.mesh != null and mi.skin == null and String(mi.skeleton).is_empty():
					_add_single(mi)
	return _protos.size()


func _add_single(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.get_surface_override_material(i)
		if mat == null:
			mat = mi.mesh.surface_get_material(i)
		var key := "s|%s|%d|%d" % [shader_key(mat), _fmt(mi.mesh, i), int(mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)]
		if seen.has(key):
			continue
		seen[key] = true
		# 원래 메시를 그대로 그린다(정점 압축 형식까지 같아야 같은 셰이더 조합이 컴파일된다)
		var p := MeshInstance3D.new()
		p.mesh = mi.mesh
		p.material_override = mi.material_override
		for k in mi.mesh.get_surface_count():
			p.set_surface_override_material(k, mi.get_surface_override_material(k))
		p.cast_shadow = mi.cast_shadow
		_protos.append(p)


## 입자(불티·연기): 입자 판 재질은 여러 개 묶음 + 입자 빌보드 + 꼭짓점 색 조합이라 따로 그려 본다.
func _add_particles(cp: CPUParticles3D) -> void:
	if cp.mesh == null:
		return
	var key := "p|%s|%d" % [shader_key(cp.mesh.surface_get_material(0)), _fmt(cp.mesh, 0)]
	if seen.has(key):
		return
	seen[key] = true
	var p := cp.duplicate() as CPUParticles3D
	p.position = Vector3.ZERO
	_protos.append(p)


func _add_multi(mesh: Mesh, override: Material, src: MultiMesh) -> void:
	var mats := PackedStringArray()
	for i in mesh.get_surface_count():
		var m: Material = override if override != null else mesh.surface_get_material(i)
		mats.append("%s/%d" % [shader_key(m), _fmt(mesh, i)])
	var key := "m|%d%d|" % [int(src.use_colors), int(src.use_custom_data)] + ",".join(mats)
	if seen.has(key):
		return
	seen[key] = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = src.use_colors
	mm.use_custom_data = src.use_custom_data
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	var p := MultiMeshInstance3D.new()
	p.multimesh = mm
	p.material_override = override
	_protos.append(p)


## 셰이더를 가르는 것만 담은 키. ShaderMaterial = 셰이더 자원, 기본 재질 = 켜진 기능·질감 유무(색·수치는 빼고),
## 덧그리기(next_pass)도 함께 그려지므로 키에 붙인다.
func shader_key(mat: Material) -> String:
	if mat == null:
		return "-"
	var k := ""
	if mat is ShaderMaterial:
		var sh := (mat as ShaderMaterial).shader
		k = "S%d" % (sh.get_instance_id() if sh != null else 0)
	elif mat is BaseMaterial3D:
		var id := mat.get_instance_id()
		if not _base_keys.has(id):
			_base_keys[id] = _base_key(mat as BaseMaterial3D)
		k = "B" + str(_base_keys[id])
	else:
		k = "O%d" % mat.get_instance_id()
	if mat.next_pass != null:
		k += "+" + shader_key(mat.next_pass)
	return k


## 기본 재질(StandardMaterial3D 등)의 셰이더는 켜고 끄는 기능·방식(참/거짓·정수)과 질감 유무로 정해진다.
func _base_key(m: BaseMaterial3D) -> String:
	var parts := PackedStringArray()
	for p in m.get_property_list():
		if (int(p["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var name := str(p["name"])
		if name == "render_priority" or name == "next_pass":
			continue
		match int(p["type"]):
			TYPE_BOOL, TYPE_INT:
				parts.append(str(m.get(name)))
			TYPE_OBJECT:
				parts.append("T" if m.get(name) is Texture else "-")
	return ",".join(parts)


## 정점 형식(법선 지도용 접선 유무 등)도 셰이더 조합을 가른다.
func _fmt(mesh: Mesh, surface: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_format(surface)   # 압축 여부(윗자리 깃발)도 조합을 가른다 — 예전 0xFFFF로 잘라 빠졌다(g1.3.178)
	return 0


## 모은 조합을 카메라 앞 focus 둘레에 작게 늘어놓고 불빛 켬/끔 상태로 한 번씩 그린다.
## lights: 등불·지도 불빛(끔 상태를 만들 때 잠깐 끈다). progress(0~1)로 진행을 알린다.
func run(focus: Vector3, lights: Array[Light3D], progress: Callable) -> void:
	var total := _protos.size()
	var cam := get_viewport().get_camera_3d()
	var mask := cam.cull_mask if cam != null else 0
	if cam != null and total > 0:
		cam.cull_mask = LAYER
	var done := 0
	while done < total:
		var batch: Array[Node3D] = []
		for i in range(done, mini(done + PER_FRAME, total)):
			var p := _protos[i]
			var k := i - done
			p.position = focus + Vector3(float(k % 4) * 0.6 - 0.9, 0.2, float(k / 4) * 0.6 - 0.3)
			p.scale = Vector3.ONE * _fit(p)
			(p as VisualInstance3D).layers = LAYER
			add_child(p)
			batch.append(p)
		# 등불이 닿는 상태로 한 번, 모든 불빛을 끈 상태로 한 번
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var was: Array[bool] = []
		for l in lights:
			was.append(l.visible)
			l.visible = false
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for i in lights.size():
			lights[i].visible = was[i]
		for p in batch:
			remove_child(p)
			p.queue_free()
		done += batch.size()
		progress.call(float(done) / float(maxi(total, 1)))
	_protos.clear()
	if cam != null and total > 0:
		# 전체 장면을 한 번 그려 둔다(캐릭터처럼 미리 그리기에서 뺀 뼈대 메시도 여기서 컴파일)
		cam.cull_mask = mask
		await get_tree().process_frame
		await RenderingServer.frame_post_draw


func _fit(p: Node3D) -> float:
	var box := AABB()
	if p is MeshInstance3D:
		box = (p as MeshInstance3D).mesh.get_aabb()
	elif p is MultiMeshInstance3D:
		box = (p as MultiMeshInstance3D).multimesh.mesh.get_aabb()
	elif p is CPUParticles3D:
		return 0.3
	var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
	return 0.5 / maxf(big, 0.01)
