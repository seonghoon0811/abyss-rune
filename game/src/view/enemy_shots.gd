class_name EnemyShots
extends Node3D
## 적 투사체 그림(g1.3.129 원거리 역할 — 석궁 볼트·룬 사제의 빛 덩이·룬 핵 드론의 빛살).
## 규칙 세계 world.shots를 읽기만 한다. 아트 규칙 2장 「적 공격 = 심연 적색 #d8344c + 흰 테두리, 꼬리」 — 내 스킬 색(금·주황·청록)과
## 섞이지 않게 붉은 빛 + 하얀 심 + 뒤로 늘어진 꼬리. 날아가는 높이는 쏜 몸의 손·가슴 높이(나는 적은 그 높이에서).
## 모양: bolt = 가는 볼트(검은 자루 + 붉은 촉빛), orb = 둥근 빛 덩이(감도는 고리), ray = 가늘고 긴 빛살.

const RED := Color(0.847, 0.204, 0.298)   ## #d8344c
var _nodes: Dictionary = {}    ## 투사체 id → Node3D
static var _core_mat: StandardMaterial3D
static var _trail_mat: StandardMaterial3D
static var _shaft_mat: StandardMaterial3D


func render(world: World, alpha: float, looks: Dictionary) -> void:
	var seen := {}
	for s: Dictionary in world.shots:
		var id := int(s["id"])
		seen[id] = true
		var n: Node3D = _nodes.get(id)
		if n == null:
			n = _make(str(looks.get(str(s["kind"]), "bolt")))
			add_child(n)
			_nodes[id] = n
		var p: Vector2 = (s["prev"] as Vector2).lerp(s["pos"], alpha)
		var v: Vector2 = s["vel"]
		var h := 1.15 + float(s.get("fly", 0.0))
		n.position = Vector3(p.x, h, p.y)
		n.rotation.y = -v.angle()
	for id: int in _nodes.keys():
		if not seen.has(id):
			(_nodes[id] as Node3D).queue_free()
			_nodes.erase(id)


func clear_all() -> void:
	for n: Node3D in _nodes.values():
		n.queue_free()
	_nodes.clear()


## 투사체 하나: 앞(+X)으로 날아감. 심(흰빛) · 붉은 빛 · 꼬리(뒤로 옅어지는 판 두 장, 십자).
func _make(look: String) -> Node3D:
	_ensure_mats()
	var root := Node3D.new()
	var core := MeshInstance3D.new()
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var trail_len := 1.4
	match look:
		"orb":
			var sm := SphereMesh.new()
			sm.radius = 0.2
			sm.height = 0.4
			sm.radial_segments = 10
			sm.rings = 5
			core.mesh = sm
			trail_len = 1.1
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.24
			tm.outer_radius = 0.29
			tm.rings = 12
			tm.ring_segments = 4
			ring.mesh = tm
			ring.material_override = _trail_mat
			ring.rotation = Vector3(0.4, 0.0, PI * 0.5)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(ring)
		"ray":
			var cm := CapsuleMesh.new()
			cm.radius = 0.07
			cm.height = 0.9
			cm.radial_segments = 6
			cm.rings = 1
			core.mesh = cm
			core.rotation.z = PI * 0.5
			trail_len = 2.2
		_:
			# 석궁 볼트: 검은 자루 + 붉은 촉
			var shaft := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.018
			cy.bottom_radius = 0.018
			cy.height = 0.62
			cy.radial_segments = 5
			cy.rings = 1
			shaft.mesh = cy
			shaft.material_override = _shaft_mat
			shaft.rotation.z = PI * 0.5
			shaft.position.x = -0.2
			shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(shaft)
			var tip := CylinderMesh.new()
			tip.top_radius = 0.0
			tip.bottom_radius = 0.06
			tip.height = 0.18
			tip.radial_segments = 5
			tip.rings = 1
			core.mesh = tip
			core.rotation.z = -PI * 0.5
			core.position.x = 0.12
			trail_len = 1.6
	core.material_override = _core_mat
	root.add_child(core)
	for k in 2:
		var tr := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(trail_len, 0.16 if look != "orb" else 0.3)
		tr.mesh = q
		tr.material_override = _trail_mat
		tr.position.x = -trail_len * 0.5
		tr.rotation.x = PI * 0.5 * float(k)
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tr)
	var light := OmniLight3D.new()
	light.light_color = RED
	light.light_energy = 1.2
	light.omni_range = 2.6
	light.shadow_enabled = false
	root.add_child(light)
	return root


static func _ensure_mats() -> void:
	if _core_mat != null:
		return
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(1.0, 0.86, 0.86)
	_core_mat.emission_enabled = true
	_core_mat.emission = RED
	_core_mat.emission_energy_multiplier = 3.0
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Gradient.new()
	g.set_color(0, Color(RED.r, RED.g, RED.b, 0.0))
	g.set_color(1, Color(1.0, 0.6, 0.62, 0.9))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 8
	_trail_mat.albedo_texture = gt
	_shaft_mat = StandardMaterial3D.new()
	_shaft_mat.albedo_color = Color(0.08, 0.07, 0.065)
	_shaft_mat.roughness = 0.8
