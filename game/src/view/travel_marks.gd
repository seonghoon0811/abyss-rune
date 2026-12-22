class_name TravelMarks
extends Node3D
## 다른 지도로 가는 곳 표시(g1.3.132, QA 12-21 「맵 이동되는 오브젝트에는 화살표 같은 표시가 있으면 좋겠다」).
## 출구(exit 표식)마다 머리 위에 호박빛 룬 갈매기 두 개가 가는 쪽으로 흐른다: 더 깊은 곳 = 아래로(▼), 얕은 곳 = 위로(▲).
## 가까이(14m 안) 가면 그 밑에 갈 곳 이름이 뜬다. 깊이 검사를 끄고 그려 입구 지붕·나무에 가려지지 않는다.

const ARROW_Y := 3.6
const NEAR := 14.0
const AMBER := Color(1.0, 0.72, 0.32)

var _marks: Array = []   ## [뿌리, 갈매기 둘, 이름표, 아래로?, 위상]
var _t := 0.0


func build(w: World, terrain: FieldTerrain) -> void:
	for c in get_children():
		c.queue_free()
	_marks.clear()
	var here := WorldMap._depth_rank(w.map)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.no_depth_test = true
	mat.vertex_color_use_as_albedo = true
	mat.render_priority = 4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var meshes := [_chevron_mesh(-1.0), _chevron_mesh(1.0)]   # 아래로 · 위로(빌보드라 노드를 돌려도 안 뒤집힌다 → 메시를 따로)
	for mk in w.map.markers_of("exit"):
		var at := MapDef.marker_pos(mk)
		var to := str(mk.get("to", ""))
		var down := to != "" and WorldMap._depth_rank(w.data.map(to)) > here
		var gy := terrain.height_at(at) if terrain != null else 0.0
		var root := Node3D.new()
		root.position = Vector3(at.x, gy, at.y)
		add_child(root)
		var chev: Array[MeshInstance3D] = []
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[0] if down else meshes[1]
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			chev.append(mi)
		var lab := Label3D.new()
		lab.text = ("▼ " if down else "▲ ") + str(mk.get("name", ""))
		lab.font = UiKit.serif()
		lab.font_size = 28
		lab.outline_size = 5
		lab.pixel_size = 0.0075
		lab.modulate = Color(1.0, 0.86, 0.6, 0.0)
		lab.outline_modulate = Color(0.04, 0.03, 0.02, 0.0)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.render_priority = 5
		lab.position = Vector3(0, ARROW_Y - 0.55, 0)
		root.add_child(lab)
		_marks.append([root, chev, lab, down, float(_marks.size()) * 0.37])


func tick(focus: Vector3, delta: float) -> void:
	_t += delta
	for m: Array in _marks:
		var root: Node3D = m[0]
		var chev: Array[MeshInstance3D] = m[1]
		var lab: Label3D = m[2]
		var down: bool = m[3]
		var d := Vector2(root.position.x - focus.x, root.position.z - focus.z).length()
		# 두 갈매기가 1.2초마다 가는 쪽으로 흘러내리며(오르며) 나타났다 사라진다
		for k in 2:
			var ph := fmod(_t / 1.2 + float(k) * 0.5 + float(m[4]), 1.0)
			var y := ARROW_Y + (0.16 - ph * 0.32) * (1.0 if down else -1.0)
			chev[k].position = Vector3(0, y, 0)
			var a := sin(ph * PI)
			chev[k].transparency = 1.0 - a * 0.9
		var near := clampf((NEAR - d) / 4.0, 0.0, 1.0)
		lab.modulate.a = near
		lab.outline_modulate.a = near * 0.85


## 갈매기 하나(dir -1 = ∨ 아래로 · 1 = ∧ 위로): 굵은 두 팔, 가운데가 밝고 끝이 흐린 꼭짓점 색
static func _chevron_mesh(sgn: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.26
	var h := 0.15
	var t := 0.028
	var tip := Vector3(0, h * 0.5 * sgn, 0)
	var arms := [Vector3(-w, -h * 0.5 * sgn, 0), Vector3(w, -h * 0.5 * sgn, 0)]
	var hot := Color(1.0, 0.82, 0.5, 0.9)
	var cool := Color(AMBER.r, AMBER.g * 0.7, AMBER.b * 0.4, 0.15)
	for e: Vector3 in arms:
		var dir := (e - tip).normalized()
		var n := Vector3(-dir.y, dir.x, 0) * t
		for v: Array in [[tip - n, hot], [tip + n, hot], [e + n, cool], [tip - n, hot], [e + n, cool], [e - n, cool]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	return st.commit()
