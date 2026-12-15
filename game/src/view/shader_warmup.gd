class_name ShaderWarmup
extends Node3D
## 셰이더 미리 굽기. 웹·호환 그리기(OpenGL)는 셰이더 조합을 "처음 그리는 순간" 컴파일해서
## 그 프레임이 멈춘다(브라우저에선 한 번에 수백 ms~수 초). 그래서 불러오는 화면 뒤에서 게임에 나오는
## 재질 × 그리는 방식(보통·여러 개 묶음) × 불빛 상태(등불 닿음·안 닿음)를 한 번씩 미리 그려 둔다.
## Godot 문서(셰이더 컴파일 끊김 줄이기): 호환 그리기에는 우버셰이더가 없어 미리 그리기가 권장 방법.

const PER_FRAME := 4    ## 한 프레임에 새로 그려 볼 조합 수(브라우저가 '응답 없음'이 되지 않게 나눠서)

var _protos: Array[Node3D] = []
var _seen: Dictionary = {}


## roots 아래의 모든 메시·묶음 메시에서 (재질, 그리는 방식) 조합을 모은다.
func collect(roots: Array[Node]) -> int:
	for r in roots:
		for n in r.find_children("*", "GeometryInstance3D", true, false):
			if n is MultiMeshInstance3D:
				var mmi := n as MultiMeshInstance3D
				if mmi.multimesh != null and mmi.multimesh.mesh != null:
					_add_multi(mmi.multimesh.mesh, mmi.material_override)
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
		var key := "s|%d|%d" % [mat.get_instance_id() if mat != null else 0, _fmt(mi.mesh, i)]
		if _seen.has(key):
			continue
		_seen[key] = true
		var p := MeshInstance3D.new()
		p.mesh = mi.mesh
		p.material_override = mi.material_override
		for k in mi.mesh.get_surface_count():
			p.set_surface_override_material(k, mi.get_surface_override_material(k))
		_protos.append(p)


func _add_multi(mesh: Mesh, override: Material) -> void:
	var key := "m|%d|%d" % [mesh.get_instance_id(), override.get_instance_id() if override != null else 0]
	if _seen.has(key):
		return
	_seen[key] = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	var p := MultiMeshInstance3D.new()
	p.multimesh = mm
	p.material_override = override
	_protos.append(p)


## 정점 형식(법선 지도용 접선 유무 등)도 셰이더 조합을 가른다.
func _fmt(mesh: Mesh, surface: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_format(surface) & 0xFFFF
	return 0


## 모은 조합을 카메라 앞 focus 둘레에 작게 늘어놓고 불빛 켬/끔 상태로 한 번씩 그린다.
## lights: 등불·지도 불빛(끔 상태를 만들 때 잠깐 끈다). progress(0~1)로 진행을 알린다.
func run(focus: Vector3, lights: Array[Light3D], progress: Callable) -> void:
	var total := _protos.size()
	var done := 0
	while done < total:
		var batch: Array[Node3D] = []
		for i in range(done, mini(done + PER_FRAME, total)):
			var p := _protos[i]
			var k := i - done
			p.position = focus + Vector3(float(k % 5) * 0.6 - 1.2, 0.2, float(k / 5) * 0.6 - 0.3)
			p.scale = Vector3.ONE * _fit(p)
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


func _fit(p: Node3D) -> float:
	var box := AABB()
	if p is MeshInstance3D:
		box = (p as MeshInstance3D).mesh.get_aabb()
	elif p is MultiMeshInstance3D:
		box = (p as MultiMeshInstance3D).multimesh.mesh.get_aabb()
	var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
	return 0.5 / maxf(big, 0.01)
