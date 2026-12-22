class_name CryptView
extends Node3D
## 묘소의 관과 종 그림(g1.3.331, 규칙 = CryptBells). 관 수백 개를 묶음 넷(어둠·뚜껑 조각·새김 빛)으로 그린다.
##  닫힌 관 = 뚜껑이 제자리. 큰 종 여섯 초 전에 이번에 열릴 관의 새김이 켜진다. 열리면 바닥 관은 뚜껑이 옆으로 밀리고 벽 관은 앞으로 넘어진다.

const LID := "ledger_stone"
const GLOW := Color(0.62, 0.78, 1.0)
const OPEN_T := 0.55

var _at: Array[Transform3D] = []      ## 관 자리(바닥 관: y 위가 뚜껑 / 벽 관: 세운 틀)
var _wall: Array[bool] = []
var _first: Dictionary = {}           ## 방 id → 첫 관 번호
var _lids: Array[MultiMesh] = []
var _glow: MultiMesh
var _glow_v: PackedFloat32Array = []
var _open: PackedFloat32Array = []    ## 0 닫힘 → 1 열림
var _moving: Dictionary = {}
var _fit := Transform3D.IDENTITY


func build(mv: MapView, map: MapDef) -> void:
	var rooms: Array = map.bells.get("rooms", [])
	for r: Dictionary in rooms:
		_first[str(r["id"])] = _at.size()
		for c: Array in r["coffins"]:
			var up := int(c[3]) == 1
			var b := Basis(Vector3.UP, deg_to_rad(float(c[2]) + (0.0 if up else 90.0)))
			if up:
				b = b * Basis(Vector3.RIGHT, deg_to_rad(82.0))   # 벽에 살짝 기대 선다
			var p := mv._v3(Vector2(float(c[0]), float(c[1])))
			_at.append(Transform3D(b.scaled_local(Vector3.ONE * float(c[4])), p + Vector3(0, 1.05 if up else 0.04, 0)))
			_wall.append(up)
	if _at.is_empty():
		return
	_open.resize(_at.size())
	_glow_v.resize(_at.size())
	var bb := mv.kit.aabb(LID)
	_fit = Transform3D(Basis().scaled(Vector3(1.0 / bb.size.x, 1.5, 2.05 / bb.size.z)), Vector3.ZERO) * Transform3D(Basis(), -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z))
	var pit := StandardMaterial3D.new()
	pit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pit.albedo_color = Color(0.012, 0.012, 0.016)
	var hole := PlaneMesh.new()
	hole.size = Vector2(0.86, 1.86)
	hole.material = pit
	var holes := _batch(hole, false)
	for i in _at.size():
		holes.set_instance_transform(i, _at[i])
	for m in mv.kit.meshes(LID):
		_lids.append(_batch(m, false))
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.vertex_color_use_as_albedo = true
	gm.albedo_texture = _seam()
	var gp := PlaneMesh.new()
	gp.size = Vector2(1.75, 2.75)
	gp.material = gm
	_glow = _batch(gp, true)
	for i in _at.size():
		_glow.set_instance_transform(i, _at[i].translated_local(Vector3(0, 0.17, 0)))
		_glow.set_instance_color(i, Color.BLACK)
		_put_lid(i)


## 뚜껑 둘레 틈으로 새는 빛(가운데는 비고 테두리만 밝다).
static func _seam() -> ImageTexture:
	var w := 70
	var h := 110
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var p := Vector2((x + 0.5) / w * 1.75, (y + 0.5) / h * 2.75) - Vector2(1.75, 2.75) * 0.5
			var q := p.abs() - Vector2(0.52, 1.04)   # 뚜껑 가장자리까지
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)
			var a := exp(-absf(d) * (30.0 if d < 0.0 else 13.0)) * clampf((0.34 - d) / 0.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _batch(mesh: Mesh, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = _at.size()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func _put_lid(i: int) -> void:
	var k := ease(_open[i], -1.8)
	var t := _at[i]
	if _wall[i]:   # 발치를 붙이고 앞으로 넘어진다
		var foot := t.translated_local(Vector3(0, 0, 1.0))
		var lean := Basis(t.basis.x.normalized(), deg_to_rad(82.0) * k)
		t = Transform3D(lean * t.basis, foot.origin - lean * t.basis.z)
		t.origin.y = maxf(t.origin.y, 0.1)
	else:
		t = t.translated_local(Vector3(0.72 * k, 0.07 * k, 0.14 * k)).rotated_local(Vector3.UP, 0.32 * k * (1.0 if i % 2 == 0 else -1.0))
	for mm in _lids:
		mm.set_instance_transform(i, t * _fit)


## 규칙 상태와 맞춘다(지도를 지었을 때).
func sync(bells: CryptBells) -> void:
	for r in bells.rooms:
		for c: int in r["open"]:
			var i := int(_first.get(str(r["def"]["id"]), 0)) + c
			_open[i] = 1.0
			_put_lid(i)


func on_open(room: String, c: int) -> void:
	_moving[int(_first.get(room, 0)) + c] = true


func tick(delta: float, bells: CryptBells) -> void:
	if _glow == null:
		return
	for i: int in _moving.keys():
		_open[i] = minf(_open[i] + delta / OPEN_T, 1.0)
		_put_lid(i)
		if _open[i] >= 1.0:
			_moving.erase(i)
	var lit := {}
	for r in bells.rooms:
		for c: int in r["lit"]:
			if not r["open"].has(c):
				lit[int(_first[str(r["def"]["id"])]) + c] = true
	for i in _glow_v.size():
		var goal := 0.42 if lit.has(i) else (0.25 if _moving.has(i) else 0.0)
		if is_equal_approx(_glow_v[i], goal):
			continue
		_glow_v[i] = move_toward(_glow_v[i], goal, delta * (0.5 if goal > 0.0 else 1.5))
		_glow.set_instance_color(i, GLOW * _glow_v[i])


## 종 하나(윗고리가 원점 위 h): 돌림 모양 + 추. 재질은 받은 것.
static func bell(r: float, h: float, mat: Material) -> Node3D:
	var prof: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.3, 0.98), Vector2(0.5, 0.88), Vector2(0.58, 0.7), Vector2(0.64, 0.42), Vector2(0.78, 0.18), Vector2(1.0, 0.0), Vector2(0.9, 0.0), Vector2(0.7, 0.2), Vector2(0.5, 0.75)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for k in prof.size() - 1:
		for i in n:
			var q: Array[Vector3] = []
			for c: Vector2i in [Vector2i(k, i), Vector2i(k, i + 1), Vector2i(k + 1, i + 1), Vector2i(k + 1, i)]:
				var a := TAU * c.y / n
				q.append(Vector3(cos(a) * prof[c.x].x * r, prof[c.x].y * h, sin(a) * prof[c.x].x * r))
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[v])
	st.generate_normals()
	st.set_material(mat)
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = st.commit()
	root.add_child(body)
	var ball := SphereMesh.new()
	ball.radius = r * 0.2
	ball.height = r * 0.4
	ball.material = mat
	var clap := MeshInstance3D.new()
	clap.mesh = ball
	clap.position.y = -h * 0.04
	root.add_child(clap)
	return root
