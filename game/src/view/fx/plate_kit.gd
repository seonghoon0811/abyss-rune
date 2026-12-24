class_name PlateKit
extends Node3D
## 룬 판: 두께와 깊은 홈이 있는 쇠돌 판(방패·성문·성벽·빛칼·거신의 도끼날)을 만들고, 나타나 움직이다 부서지게 한다.
## 판 하나 = 메시 하나 + 셰이더 하나(fx_relic). 움직임은 t(초)를 받아 자리를 돌려주는 함수로 넘긴다.

const PLATE: Shader = preload("res://src/view/shaders/fx_relic.gdshader")

static var _made: Dictionary = {}
var props: Array[Dictionary] = []
var _now := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 77


## 이름난 꼴(assets/fx/rune, 짓는 곳 = tools/fx/slab_shapes.py). 앞 = +z, 위 = +y. 성벽·성문은 발이 y 0, 높이 1로 맞춰 쓴다.
const KINDS := {"shield": ["shield", Vector3.ONE], "disc": ["riposte", Vector3(1, 1, 0.8)], "slab": ["wall", Vector3(1, 0.31, 1)], "gate": ["gate", Vector3(1, 0.3, 1)],
	"blade": ["lance", Vector3.ONE], "axe": ["axe", Vector3.ONE]}


static func mesh(kind: String) -> Mesh:
	if not _made.has(kind):
		_made[kind] = load("res://assets/fx/rune/%s.res" % KINDS[kind][0])
	return _made[kind]


## 앞을 보는 자리: face = 판의 앞(+z).
static func face(at: Vector3, d: Vector3, s := Vector3.ONE, up := Vector3.UP) -> Transform3D:
	var z := d.normalized()
	var x := up.cross(z).normalized()
	return Transform3D(Basis(x * s.x, z.cross(x) * s.y, z * s.z), at)


## 판 하나. move(t) = 그때 자리. up·out = 뭉쳐 드는 초·부서지는 초. delay 뒤에 나타난다. life < 0이면 끝낼 때까지(finish).
func add(kind: String, life: float, move: Callable, heat := 1.0, up := 0.08, out := 0.25, delay := 0.0, open := 0.0) -> Dictionary:
	var m := ShaderMaterial.new()
	m.shader = PLATE
	m.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	m.set_shader_parameter(&"rock", GroundImpact.ROCK_ALB)
	m.set_shader_parameter(&"seed", _rng.randf() * 5.0)
	m.set_shader_parameter(&"heat", heat)
	m.set_shader_parameter(&"melt", 1.0)
	var n := MeshInstance3D.new()
	n.mesh = mesh(kind)
	n.material_override = m
	n.visible = false
	add_child(n)
	var p := {"n": n, "m": m, "t": -delay, "life": life, "move": move, "up": up, "out": out, "heat": heat, "open": open, "fit": KINDS[kind][1]}
	props.append(p)
	return p


func finish(p: Dictionary, out := 0.3) -> void:
	if float(p["life"]) < 0.0:
		p["life"] = maxf(float(p["t"]), 0.0) + out
		p["out"] = out


func render(dt: float) -> void:
	_now += dt
	for i in range(props.size() - 1, -1, -1):
		var p := props[i]
		p["t"] = float(p["t"]) + dt
		var t := float(p["t"])
		var life := float(p["life"])
		var n := p["n"] as MeshInstance3D
		if life >= 0.0 and t >= life:
			n.queue_free()
			props.remove_at(i)
			continue
		n.visible = t >= 0.0
		if t < 0.0:
			continue
		n.global_transform = ((p["move"] as Callable).call(t) as Transform3D).scaled_local(p["fit"])
		var k := smoothstep(0.0, maxf(float(p["up"]), 0.001), t)
		if life >= 0.0:
			k *= 1.0 - smoothstep(life - float(p["out"]), life, t)
		var m := p["m"] as ShaderMaterial
		m.set_shader_parameter(&"melt", (1.0 - k) * 0.95)
		m.set_shader_parameter(&"lit", clampf(t / 0.14, 0.0, 1.0) * 1.05)
		if life >= 0.0 and float(p["open"]) > 0.0:   # 끝날 때 조각으로 벌어진다
			m.set_shader_parameter(&"open", float(p["open"]) * smoothstep(life - float(p["out"]) * 1.4, life, t))
		m.set_shader_parameter(&"heat", float(p["heat"]) * (1.0 + 1.2 * exp(-t * 9.0)))


func clear_all() -> void:
	for p in props:
		(p["n"] as Node3D).queue_free()
	props.clear()
