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
var _w: World
var _mats: Array[StandardMaterial3D] = []   ## 문턱(g1.3.240): 지나감 호박 · 경고 주황 붉음 · 닫힘 잿빛 보라
var _state_t := 0.0
const TINT: Array[Color] = [Color.WHITE, Color(1.0, 0.45, 0.2), Color(0.75, 0.45, 0.8)]


func build(w: World, terrain: FieldTerrain) -> void:
	for c in get_children():
		c.queue_free()
	_marks.clear()
	_w = w
	_state_t = 0.0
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
	_mats.clear()
	for c: Color in TINT:
		var m2 := mat.duplicate() as StandardMaterial3D
		m2.albedo_color = c
		_mats.append(m2)
	var bar := _bar_mesh()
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
			mi.material_override = _mats[0]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			chev.append(mi)
		var lab := Label3D.new()
		lab.text = ("▼ " if down else "▲ ") + str(mk.get("name", ""))
		lab.font = UiKit.serif()
		lab.font_size = 28
		lab.outline_size = 5
		lab.pixel_size = 0.0075 * CameraRig.text_k
		lab.modulate = Color(1.0, 0.86, 0.6, 0.0)
		lab.outline_modulate = Color(0.04, 0.03, 0.02, 0.0)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.render_priority = 5
		lab.position = Vector3(0, ARROW_Y - 0.55, 0)
		root.add_child(lab)
		# 닫힌 길: 갈매기 대신 가로지른 빗장 둘
		var shut := MeshInstance3D.new()
		shut.mesh = bar
		shut.material_override = _mats[2]
		shut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shut.position = Vector3(0, ARROW_Y, 0)
		shut.visible = false
		root.add_child(shut)
		_marks.append([root, chev, lab, down, float(_marks.size()) * 0.37, mk, shut, lab.text])


## 문턱 상태(내 레벨이 오르면 바뀜): 갈매기 색·빗장·이름 밑 레벨 줄.
func _refresh() -> void:
	for m: Array in _marks:
		var r := _w.thr.exit_lv(m[5])
		var st := _w.thr.state_of(r.x) if r.x > 0 else Threshold.PASS
		for c: MeshInstance3D in m[1]:
			c.material_override = _mats[st]
			c.visible = st != Threshold.CLOSED
		(m[6] as MeshInstance3D).visible = st == Threshold.CLOSED
		var lab: Label3D = m[2]
		var a := lab.modulate.a
		var tail: String = ["", " · 위험", " · 닫힘"][st]
		lab.text = str(m[7]) + ("\nLv %s%s" % [Terms.levels(r.x, r.y), tail] if r.x > 0 else "")
		var col: Color = [Color(1.0, 0.86, 0.6), Color(1.0, 0.68, 0.4), Color(0.88, 0.7, 0.95)][st]
		lab.modulate = Color(col, a)


## 빗장: 서로 엇갈린 두 막대(가운데가 밝고 끝이 흐림).
static func _bar_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hot := Color(1.0, 0.95, 1.0, 0.95)
	var cool := Color(0.6, 0.4, 0.7, 0.25)
	for s: float in [-1.0, 1.0]:
		var d := Vector3(0.24, 0.24 * s, 0)
		var n := Vector3(-d.y, d.x, 0).normalized() * 0.032
		for e: Vector3 in [d, -d]:
			for v: Array in [[-n, hot], [n, hot], [e + n, cool], [-n, hot], [e + n, cool], [e - n, cool]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	return st.commit()


func tick(focus: Vector3, delta: float) -> void:
	_t += delta
	_state_t -= delta
	if _state_t <= 0.0 and _w != null:
		_state_t = 0.5
		_refresh()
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
		if near > 0.0 and _under_bark(lab):   # 적의 대사가 덮는 동안은 비킴: 두 글이 겹쳐 둘 다 못 읽었다
			near = 0.0
		near = move_toward(lab.modulate.a, near, delta * 5.0)
		lab.modulate.a = near
		lab.outline_modulate.a = near * 0.85


## 길 이름이 지금 떠 있는 적의 대사와 화면에서 겹치나.
func _under_bark(lab: Label3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(lab.global_position):
		return false
	var at := cam.unproject_position(lab.global_position)
	for foe in get_tree().get_nodes_in_group(&"barking"):
		var box: Rect2 = (foe as EnemyView).bark_rect()
		if box.has_area() and box.grow_individual(90.0, 44.0, 90.0, 44.0).has_point(at):
			return true
	return false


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
