class_name FoeRuleView
extends RefCounted
## 이름 있는 적의 규칙(FoeRules)이 화면에 남기는 표시. 규칙은 정하지 않는다.
##  가스의 개 = 이름마다 다른 빛깔의 목줄(부를 때의 글자 빛깔과 같다). 가르드 = 왕관에 선 값표 다섯이 빚 한 줄마다 하나씩 켜진다.
##  깃발 없는 기수 = 땅에 누운 깃대 그림자 셋(ShadePoles). 할베르 = 지키는 무덤과, 그가 쓰러진 뒤 거기 기대어 선 방패.

const NECK := Vector3(0.0, 1.17, 0.70)       ## 사냥개 뼈대의 목 가운데(쉬는 자세)
const NECK_TILT := 0.98                      ## 목이 앞으로 누운 각
const CROWN := [[-76.0, 0.23], [-38.0, 0.27], [0.0, 0.31], [38.0, 0.27], [76.0, 0.23]]   ## named_gear_d.py CROWN: 도는 각, 높이
const OWED := Color(1.0, 0.66, 0.26)

static var _glow := {}


## 불린 만큼 안에서 타오르는 쇠. 한 빛깔로 고르게 빛나면 네온 띠로 보였다(g1.3.957).
static func _lit(col: Color, hot: bool) -> ShaderMaterial:
	var key := "%s%s" % [col.to_html(false), hot]
	if not _glow.has(key):
		_glow[key] = CharacterModel.vein_mat(col, col.darkened(0.45), 2.6, 3.2) if hot else CharacterModel.vein_mat(col.darkened(0.2), col.darkened(0.6), 0.8, 3.2)
	return _glow[key]


## 개의 목에 이름 빛깔의 목줄을 채운다(이미 있으면 빛깔만 바꾼다). hot = 지금 불린 개.
static func collar(v: EnemyView, col: Color, hot := false) -> void:
	var sk := v.model.skeleton
	var b := sk.find_bone("spine_5")
	if b < 0:
		return
	var at := sk.get_node_or_null(^"Collar") as BoneAttachment3D
	if at == null:
		at = BoneAttachment3D.new()
		at.name = "Collar"
		at.bone_name = "spine_5"
		sk.add_child(at)
		var inv := sk.get_bone_global_rest(b).affine_inverse()
		var band := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.165
		t.outer_radius = 0.225
		t.rings = 24
		t.ring_segments = 6
		band.mesh = t
		band.transform = inv * Transform3D(Basis(Vector3.RIGHT, NECK_TILT).scaled(Vector3(0.95, 1.7, 1.15)), NECK)
		at.add_child(band)
		var plate := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.15, 0.22, 0.03)
		plate.mesh = bx
		plate.transform = inv * Transform3D(Basis.IDENTITY, NECK + Vector3(0.0, -0.32, 0.12))
		at.add_child(plate)
	for m: MeshInstance3D in at.get_children():
		m.material_override = _lit(col, hot)


## 왕관의 값표를 n개까지 켠다.
static func debt(v: EnemyView, n: int) -> void:
	var hg := v.model.headgear
	if hg == null:
		return
	var row := hg.get_node_or_null(^"Debt") as Node3D
	if row == null:
		row = Node3D.new()
		row.name = "Debt"
		var sk := v.model.skeleton
		row.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse() * Transform3D(Basis.IDENTITY, CharacterModel.HEAD_AT)
		hg.add_child(row)
		var mat := _lit(OWED, true)
		for c: Array in CROWN:
			var turn := Basis(Vector3.UP, deg_to_rad(float(c[0])))
			var tag := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = Vector3(0.074, 0.155, 0.044)
			tag.mesh = bx
			tag.material_override = mat
			tag.transform = Transform3D(turn, turn * Vector3(0.0, 0.0, 0.18) + Vector3(0.0, 0.10, 0.01)) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20.0)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0.0, float(c[1]) - 0.06, 0.0))
			row.add_child(tag)
	for i in row.get_child_count():
		(row.get_child(i) as Node3D).visible = i < n


## 무덤을 세운다. 방패는 할베르가 쓰러질 때 lay()가 보인다.
static func grave(kit: EnvKit, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3.ONE * 1.45), at)   # 비석 앞면이 화면을 본다
	_dress(kit, "nm_t_grave", n)
	var door := Node3D.new()
	door.name = "Door"
	door.visible = false
	door.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3(0.0, 0.76, -0.50))
	_dress(kit, "nm_o_oathdoor", door)
	n.add_child(door)
	return n


static func _dress(kit: EnvKit, mesh: String, to: Node3D) -> void:
	for m in RelicLook.dress(kit, mesh):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		to.add_child(mi)
