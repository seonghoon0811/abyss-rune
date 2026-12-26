class_name SplatFx
extends Node3D
## 그 적이 지닌 것으로 된 땅(named.foes.*.ground·enemies.*.ground, TelegraphFx.MATTER)이 터질 때 튀는 것(g1.3.786).
## 그전에는 이름 있는 적 여든여섯 모두에게서 같은 흰 별이 번쩍였다. 판정은 정하지 않는다.
## 노드는 종류마다 다섯을 처음 쓸 때 만들어 돌려 쓴다.

const POOL_CLOD := 12   ## 흙은 여러 줄이 한꺼번에 달리는 돌진(다섯 줄에 둘씩)까지
const POOL := 5   ## 다섯 자리가 한꺼번에 터지는 기술(등가시·돌 조각)까지

## 종류 → 겹마다 [모양, 빛깔, 거칠기, 수, 크기(m) 작게·크게, 빠르기(m/s), 중력, 초]. 뒤의 dust = [수, 크기, 짙기, 빛](흙먼지 연기).
const KINDS := {
	"comb": [["hex", Color(0.52, 0.36, 0.15), 0.55, 12, 0.08, 0.22, 6.5, 17.0, 0.9], ["drop", Color(0.50, 0.21, 0.02), 0.08, 18, 0.05, 0.13, 5.5, 15.0, 0.8]],
	"wax": [["drop", Color(0.78, 0.69, 0.52), 0.32, 22, 0.06, 0.18, 5.0, 14.0, 0.85]],
	"ink": [["drop", Color(0.012, 0.012, 0.018), 0.12, 20, 0.05, 0.14, 6.0, 15.0, 0.8], ["sheet", Color(0.60, 0.54, 0.42), 0.9, 7, 0.22, 0.36, 4.2, 4.0, 1.3]],
	"mill": [["block", Color(0.34, 0.32, 0.29), 0.95, 9, 0.07, 0.17, 6.0, 18.0, 0.8]],
	"ash": [["flake", Color(0.24, 0.23, 0.22), 1.0, 20, 0.05, 0.13, 3.6, 2.4, 1.4]],
	"spore": [["flake", Color(0.62, 0.60, 0.34), 1.0, 30, 0.05, 0.14, 3.4, -0.6, 1.7], ["block", Color(0.40, 0.33, 0.20), 0.9, 8, 0.05, 0.10, 4.6, 12.0, 0.8]],
	"slab": [["slab", Color(0.27, 0.26, 0.245), 0.9, 12, 0.18, 0.42, 6.5, 19.0, 0.9]],
	"net": [["rope", Color(0.40, 0.31, 0.19), 0.9, 12, 0.18, 0.40, 5.5, 14.0, 0.9], ["drop", Color(0.16, 0.20, 0.21), 0.06, 16, 0.04, 0.09, 5.5, 14.0, 0.7]],
	"link": [["link", Color(0.15, 0.14, 0.14), 0.4, 12, 0.14, 0.26, 6.0, 18.0, 0.9]],
	"plate": [["sheet", Color(0.17, 0.16, 0.16), 0.4, 8, 0.24, 0.46, 6.0, 15.0, 1.0], ["block", Color(0.19, 0.085, 0.035), 0.9, 10, 0.05, 0.11, 6.5, 18.0, 0.8]],
	"oil": [["drop", Color(0.010, 0.008, 0.006), 0.05, 24, 0.06, 0.17, 5.5, 14.0, 0.85]],
	"glass": [["shard", Color(0.34, 0.42, 0.39), 0.05, 20, 0.08, 0.24, 6.5, 15.0, 0.95]],
	"plume": [["feather", Color(0.055, 0.060, 0.080), 0.5, 20, 0.20, 0.38, 4.2, 1.8, 1.8]],
	"shade": [["drop", Color(0.004, 0.003, 0.006), 1.0, 18, 0.08, 0.22, 4.0, -1.5, 0.9]],
	"plank": [["plank", Color(0.23, 0.15, 0.085), 0.8, 12, 0.20, 0.55, 6.0, 17.0, 0.95]],
	# 보스(g1.3.793): 자리가 커서 조각도 크고 많다
	"door": [["slab", Color(0.23, 0.22, 0.205), 0.9, 16, 0.22, 0.60, 7.0, 19.0, 1.0]],
	"gate": [["plank", Color(0.17, 0.11, 0.065), 0.8, 14, 0.30, 0.85, 6.8, 17.0, 1.05], ["block", Color(0.16, 0.155, 0.16), 0.4, 8, 0.07, 0.14, 7.5, 19.0, 0.9]],
	"cog": [["cog", Color(0.22, 0.185, 0.135), 0.4, 12, 0.16, 0.44, 7.0, 18.0, 1.0], ["block", Color(0.14, 0.13, 0.12), 0.4, 12, 0.05, 0.10, 7.5, 19.0, 0.8]],
	"web": [["drop", Color(0.40, 0.33, 0.27), 0.45, 18, 0.07, 0.20, 5.0, 13.0, 0.95], ["rope", Color(0.55, 0.53, 0.48), 0.8, 12, 0.14, 0.34, 4.4, 5.0, 1.2]],
	"dial": [["slab", Color(0.21, 0.205, 0.195), 0.6, 12, 0.16, 0.42, 6.8, 19.0, 0.95], ["block", Color(0.40, 0.29, 0.13), 0.3, 10, 0.05, 0.11, 7.5, 18.0, 0.9]],
	"gush": [["drop", Color(0.30, 0.38, 0.38), 0.05, 34, 0.06, 0.20, 7.5, 14.0, 1.0]],
	"tomb": [["slab", Color(0.24, 0.23, 0.22), 0.9, 12, 0.22, 0.55, 6.6, 19.0, 0.95], ["flake", Color(0.12, 0.10, 0.085), 1.0, 18, 0.05, 0.13, 5.0, 9.0, 1.0]],
	"root": [["plank", Color(0.15, 0.105, 0.065), 0.95, 14, 0.16, 0.50, 6.4, 17.0, 1.0], ["flake", Color(0.10, 0.12, 0.045), 1.0, 14, 0.06, 0.14, 4.4, 5.0, 1.3]],
	"tile": [["sheet", Color(0.24, 0.13, 0.085), 0.85, 22, 0.16, 0.36, 7.0, 16.0, 1.05]],
	"shutter": [["plank", Color(0.23, 0.165, 0.09), 0.4, 14, 0.24, 0.62, 7.0, 18.0, 1.0]],
	"rope": [["rope", Color(0.33, 0.25, 0.15), 0.9, 18, 0.22, 0.56, 6.0, 15.0, 1.0]],
	"ore": [["block", Color(0.17, 0.16, 0.152), 0.9, 18, 0.12, 0.38, 7.2, 19.0, 0.95], ["shard", Color(0.42, 0.37, 0.31), 0.2, 8, 0.06, 0.14, 7.5, 18.0, 0.9]],
	"boot": [["block", Color(0.13, 0.11, 0.09), 1.0, 16, 0.05, 0.15, 5.2, 16.0, 0.8]],
	# 던진 것이 땅에 닿을 때(g1.3.824, MESH)
	"clod": [["block", Color(0.115, 0.085, 0.058), 1.0, 14, 0.05, 0.16, 5.4, 16.0, 0.8], ["flake", Color(0.10, 0.082, 0.06), 1.0, 14, 0.04, 0.10, 4.4, 8.0, 0.9]],
	"spine": [["shard", Color(0.40, 0.36, 0.28), 0.7, 9, 0.07, 0.20, 5.6, 16.0, 0.85], ["block", Color(0.115, 0.085, 0.058), 1.0, 10, 0.04, 0.11, 4.8, 15.0, 0.7]],
	"salt": [["shard", Color(0.46, 0.45, 0.43), 0.6, 18, 0.08, 0.26, 6.4, 17.0, 0.9]],
	"crystal": [["shard", Color(0.30, 0.48, 0.58), 0.08, 22, 0.12, 0.38, 7.0, 17.0, 1.0]],
}
const DUST := {"mill": [9, 1.5, 0.62, 0.25], "ash": [10, 1.7, 0.60, 0.05], "spore": [8, 1.6, 0.42, 0.15], "slab": [5, 1.2, 0.42, 0.0], "wax": [2, 0.9, 0.22, 0.2], "comb": [2, 0.8, 0.2, 0.1], "ink": [2, 0.8, 0.22, 0.0], "net": [2, 0.8, 0.25, 0.1],
	"link": [4, 1.0, 0.35, 0.1], "plate": [4, 1.0, 0.35, 0.1], "oil": [2, 0.8, 0.2, 0.0], "glass": [2, 0.8, 0.2, 0.2], "plume": [3, 1.0, 0.25, 0.1], "shade": [5, 1.4, 0.5, 0.0], "plank": [4, 1.0, 0.35, 0.1],
	"door": [12, 1.8, 0.6, 0.1], "gate": [9, 1.6, 0.5, 0.1], "cog": [7, 1.5, 0.45, 0.2], "web": [5, 1.5, 0.4, 0.0], "dial": [8, 1.6, 0.45, 0.1], "gush": [8, 1.7, 0.35, 0.1], "tomb": [12, 1.8, 0.6, 0.0],
	"root": [10, 1.6, 0.55, 0.0], "tile": [9, 1.6, 0.5, 0.2], "shutter": [7, 1.5, 0.45, 0.1], "rope": [6, 1.4, 0.4, 0.1], "ore": [12, 1.8, 0.6, 0.1], "boot": [9, 1.4, 0.55, 0.0], "crystal": [6, 1.4, 0.4, 0.2],
	"clod": [6, 1.3, 0.45, 0.05], "spine": [4, 1.0, 0.35, 0.05], "salt": [5, 1.2, 0.4, 0.2]}

## 던진 물건 → 튀는 것. 없으면 흙덩이.
const MESH := {"nm_t_spine": "spine", "nm_t_saltpost": "salt", "nm_t_urn": "ash", "nm_t_bill": "ink", "vial": "glass", "net": "net", "nm_t_spore": "spore"}

var _sets := {}     ## 종류 → [[겹마다 CPUParticles3D]…]
var _next := {}


static func of_mesh(mesh: String) -> String:
	return str(MESH.get(mesh, "clod"))


## 자리(반지름 r)에서 위로 튄다. 줄 모양이면 줄을 따라 여러 번 부른다.
func burst(kind: String, at: Vector3, r: float, impact: GroundImpact, lean := Vector3.ZERO) -> void:
	if not KINDS.has(kind):
		return
	var pool := POOL_CLOD if kind == "clod" else POOL
	if not _sets.has(kind):
		_sets[kind] = range(pool).map(func(_i: int) -> Array: return (KINDS[kind] as Array).map(_make))
		_next[kind] = 0
	var row: Array = _sets[kind][_next[kind]]
	_next[kind] = (int(_next[kind]) + 1) % pool
	for p: CPUParticles3D in row:
		p.position = at + Vector3(0, 0.12, 0)
		p.emission_sphere_radius = maxf(r * 0.6, 0.15)
		p.direction = (Vector3.UP * 1.4 + lean).normalized()
		p.restart()
	if impact != null:
		var d: Array = DUST[kind]
		impact.dust(at, int(d[0]), r * 0.55, 2.4, float(d[1]), float(d[2]), lean * 0.4, float(d[3]))


func _make(d: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _mesh(str(d[0]))
	var m := StandardMaterial3D.new()
	m.albedo_color = d[1]
	m.roughness = float(d[2])
	if str(d[0]) in ["sheet", "flake", "feather"]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	p.material_override = m
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.97
	p.amount = int(d[3])
	p.scale_amount_min = float(d[4])
	p.scale_amount_max = float(d[5])
	p.spread = 52.0
	p.initial_velocity_min = float(d[6]) * 0.4
	p.initial_velocity_max = float(d[6])
	p.gravity = Vector3(0, -float(d[7]), 0)
	p.lifetime = float(d[8])
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(0.75, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	add_child(p)
	return p


## 한 변이 1m쯤인 작은 모양.
static func _mesh(kind: String) -> Mesh:
	match kind:
		"hex":
			var h := CylinderMesh.new()
			h.top_radius = 0.5
			h.bottom_radius = 0.5
			h.height = 0.28
			h.radial_segments = 6
			h.rings = 1
			return h
		"sheet", "flake":
			var q := QuadMesh.new()
			q.size = Vector2(0.7, 1.0)
			q.orientation = PlaneMesh.FACE_Y
			return q
		"slab", "block":
			var b := BoxMesh.new()
			b.size = Vector3(1.0, 0.34, 0.66) if kind == "slab" else Vector3(1.0, 0.7, 0.8)
			return b
		"feather":
			var fe := QuadMesh.new()
			fe.size = Vector2(0.24, 1.0)
			fe.orientation = PlaneMesh.FACE_Y
			return fe
		"shard":
			var sh := PrismMesh.new()
			sh.size = Vector3(0.6, 1.0, 0.05)
			sh.left_to_right = 0.25
			return sh
		"plank":
			var pl := BoxMesh.new()
			pl.size = Vector3(0.18, 0.09, 1.0)
			return pl
		"link":
			var t := TorusMesh.new()
			t.inner_radius = 0.28
			t.outer_radius = 0.5
			t.rings = 8
			t.ring_segments = 5
			return t
		"cog":
			var w := CylinderMesh.new()
			w.top_radius = 0.5
			w.bottom_radius = 0.5
			w.height = 0.16
			w.radial_segments = 9
			w.rings = 1
			return w
		"rope":
			var c := CapsuleMesh.new()
			c.radius = 0.09
			c.height = 1.0
			c.radial_segments = 6
			c.rings = 1
			return c
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 0.8
	s.radial_segments = 8
	s.rings = 4
	return s
