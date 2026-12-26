class_name RingKeeperView
extends Node3D
## 기단의 수호자 싸움의 물건들(g1.3.661): 두 손의 멍에가 떠받친 고리 셋 · 바닥 여섯 칸 · 몸을 비추는 등.
##  고리는 손을 따라다닌다: 팔을 내리면 내려오고, 바닥에 가까우면 납작하게 눕는다. 굴리기 기술에서는 손을 떠나 줄을 따라 굴러간다.
##  고리와 바닥 살깃은 첫 단계에 새김이 가리키는 쪽으로 돌고, 둘째 단계를 여는 「고리 뒤집기」에서 거꾸로 꺾인다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.cathedral_guardian).

const RINGS := ["res://assets/env/rk_ring_0.glb", "res://assets/env/rk_ring_1.glb", "res://assets/env/rk_ring_2.glb"]
const SIZE: Array[float] = [1.55, 2.15, 2.80]        ## 고리 반지름(m, tools/assets/ring_keeper.py RINGS)
const TILT: Array[float] = [0.0, 0.42, 0.95]         ## 받치고 있을 때 기운 각
const RATE: Array[float] = [0.55, 0.80, 0.42]        ## 도는 빠르기(라디안/초)
const LIE := 0.16                                    ## 바닥에 누운 고리의 높이
const YOKE := 0.42                                   ## 손목에서 멍에까지(몸 배율 1, m)
const FLOOR: Shader = preload("res://src/view/shaders/plinth_floor.gdshader")
## 굴리기 기술: [고리, 손을 떠나는 때, 끝에 닿는 때, 돌아오기 시작, 손에 닿는 때, 줄의 각(도), 거리]. 돌아오기 0 = 멀리서 스러져 손으로 되돌아온다.
const THROWS := {
	"plinth_wheel": [[0, 0.98, 1.42, 2.18, 2.58, 0.0, 13.0]],
	"plinth_wheels": [[0, 0.84, 1.30, 0.0, 2.75, -20.0, 14.0], [1, 1.34, 1.80, 0.0, 2.95, 20.0, 14.0], [2, 1.94, 2.40, 0.0, 3.15, 0.0, 14.0]],
}

var view: EnemyView
var world: World
var _rings: Array[Node3D] = []
var _mid: Array[Vector3] = []         ## 지금 고리마다의 가운데
var _up: Array[Vector3] = []          ## 지금 고리마다의 축
var _turn: Array[float] = []          ## 고리마다 돈 각
var _drop: Array[float] = []          ## 내려앉아 있을 시간(0 = 떠받침)
var _way := 1.0                       ## 도는 쪽(1 = 새김대로 · -1 = 거꾸로)
var _spin := 1.0                      ## 지금 도는 빠르기 배율(꺾일 때 0을 지난다)
var _hand: Array[int] = []
var _wrist: Array[int] = []
var _throw_from := Vector3.ZERO
var _throw_dir := 0.0
var _thrown := -1                     ## 이번에 던진 기술의 번호(Enemy.move_n)
var _lamp: OmniLight3D
var _mat: ShaderMaterial
var _lit: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _fire: Array[Vector3] = []        ## 터질 칸들 [칸, 터지는 때, 앞선 시간]
var _clock := 0.0
var _flow := 0.0
var _wake := 0.0
var _new := true


static func ring(i: int) -> Node3D:
	var r := (load(RINGS[i]) as PackedScene).instantiate() as Node3D
	for c: Node in r.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		mi.layers |= CharacterModel.ACTOR_LAYER
		for k in mi.mesh.get_surface_count():
			var nm := mi.mesh.surface_get_material(k).resource_name
			mi.set_surface_override_material(k, CharacterModel.groove_mat(nm) if nm.begins_with("foe_glow_") else CharacterModel.hide_mat(nm))
	return r


## 멈춘 그림(도감)에 쓸 고리 셋을 몸에 붙인다.
static func still(v: EnemyView) -> void:
	var sk := v.model.skeleton
	var mid := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_l")).origin + sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_r")).origin) * 0.5
	for i in 3:
		var r := ring(i)
		v.get_parent().add_child(r)
		r.global_transform = Transform3D(Basis(Vector3(1.0, 0.0, 0.6).normalized(), TILT[i]) * Basis(Vector3.UP, float(i) * 1.3), mid + Vector3.UP * 0.1)
		v.tree_exited.connect(r.queue_free)


func setup(v: EnemyView, w: World) -> void:
	view = v
	world = w
	for i in RINGS.size():
		var r := ring(i)
		add_child(r)
		_rings.append(r)
		_mid.append(Vector3.ZERO)
		_up.append(Vector3.UP)
		_turn.append(float(i) * 1.3)
		_drop.append(0.0)
	for side: String in ["l", "r"]:
		_hand.append(v.model.skeleton.find_bone("hand_" + side))
		_wrist.append(v.model.skeleton.find_bone("lowerarm_" + side))
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_mat = ShaderMaterial.new()
	_mat.shader = FLOOR
	_mat.render_priority = -1
	_mat.set_shader_parameter(&"six", PackedColorArray(CharacterModel.SIX))
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = quad
	floor_mi.material_override = _mat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cfg: Dictionary = (w.data.section("boss")["rules"] as Dictionary)[v.enemy.kind]["plinth"]
	var reach := float(cfg["r"])
	_mat.set_shader_parameter(&"reach", reach)
	floor_mi.custom_aabb = AABB(Vector3(-reach, -0.5, -reach), Vector3(reach * 2.0, 1.0, reach * 2.0))
	var hub := w.rules.hub if w.rules.hub != Vector2.INF else v.enemy.home
	floor_mi.position = Vector3(hub.x, v.position.y + 0.03, hub.y)
	add_child(floor_mi)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.90, 0.78)
	_lamp.light_energy = 2.8   # 7.0은 흰 돌이 회반죽처럼 날아가고 새김이 안 보였다(g1.3.967)
	_lamp.light_cull_mask = CharacterModel.ACTOR_LAYER
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.omni_range = 14.0
	_lamp.omni_attenuation = 1.0
	_lamp.shadow_enabled = false
	add_child(_lamp)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"panel_start":
			_fire.clear()
			for i in 6:
				_fire.append(Vector3(posmod(int(e["first"]) + int(e["way"]) * i, 6), _clock + float(e["t0"]) + float(e["each"]) * i, float(e["each"])))
		&"ring_down":
			_fire.clear()
			_drop[(int(e["n"]) - 1) % 3] = float(e["time"])
		&"arena_reset":
			_fire.clear()
			for i in 3:
				_drop[i] = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	var e := view.enemy
	_clock += delta
	var dead := e.state == Enemy.State.DEAD
	var fight := not dead and e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + f * 3.4 + Vector3(1.2, 5.6, 1.2)
	_tick_way(e, delta, dead, fight)
	_tick_rings(e, delta, dead)
	_tick_floor(delta, dead, fight)
	_new = false


## 도는 쪽: 둘째 단계를 여는 기술에서 붙들려 멎었다가(0.8~2.4초) 거꾸로 꺾인다(2.6초).
func _tick_way(e: Enemy, delta: float, dead: bool, fight: bool) -> void:
	var want := _way * (1.0 if fight else 0.3)
	if dead:
		want = 0.0
	elif str(e.move.get("id", "")) == "plinth_turn" and e.state == Enemy.State.MOVE:
		var t := e.state_t / e.tempo
		if t < 2.45:
			want = 0.0
		else:
			_way = -1.0
			want = -4.5 if t < 3.0 else -1.4
	elif e.phase == 1:
		_way = 1.0
	else:
		_way = -1.0
		want *= 1.35
	if e.state == Enemy.State.MOVE and (e.move.has("panels")):
		want *= 2.0
	_spin = want if _new else lerpf(_spin, want, 1.0 - exp(-delta * 5.0))


func _yoke(i: int) -> Vector3:
	var sk := view.model.skeleton
	var h := sk.global_transform * sk.get_bone_global_pose(_hand[i]).origin
	var w := sk.global_transform * sk.get_bone_global_pose(_wrist[i]).origin
	return h + (h - w).normalized() * YOKE * view.scale_k * 0.5


func _tick_rings(e: Enemy, delta: float, dead: bool) -> void:
	var a := _yoke(0)
	var b := _yoke(1)
	var floor_y := view.position.y
	var mid := (a + b) * 0.5
	var bar := (a - b)
	var span := bar.length()
	bar = bar / span if span > 0.4 else Vector3.FORWARD.rotated(Vector3.UP, view.rotation.y)
	var up := (Vector3.UP - bar * bar.y).normalized()          # 두 손을 잇는 막대에 서는 축
	var t := e.state_t / e.tempo if e.state == Enemy.State.MOVE else -1.0
	var rows: Array = THROWS.get(str(e.move.get("id", "")), []) if t >= 0.0 else []
	if not rows.is_empty() and _thrown != e.move_n and t >= float(rows[0][1]) - 0.04:
		_thrown = e.move_n
		_throw_from = view.global_position
		_throw_dir = e.attack_dir.angle()
	for i in 3:
		_turn[i] += _spin * RATE[i] * delta * (1.0 if i != 1 else -1.0)
		_drop[i] = maxf(_drop[i] - delta, 0.0)
		var c := mid + Vector3.UP * 0.05 * float(i)
		var n := up
		var tilt := TILT[i] * (1.0 if e.phase < 3 else 1.0 + 0.15 * sin(_clock * 3.1 + float(i)))
		tilt = minf(tilt, asin(clampf((c.y - floor_y - LIE) / SIZE[i], 0.0, 1.0)))   # 낮게 내려오면 눕는다: 바닥을 뚫지 않는다
		var lean_dir := view.rotation.y + _turn[i] * 0.35 + float(i) * 2.1
		n = n.rotated(Vector3.UP.rotated(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, lean_dir), tilt)
		var rate := 16.0
		if _drop[i] > 0.0 or (dead and e.dead_t > [0.9, 1.9, 2.8][2 - i]):
			c = Vector3(view.global_position.x, floor_y + LIE, view.global_position.z)
			n = Vector3.UP
			rate = 11.0
		c.y = maxf(c.y, floor_y + LIE)
		var roll := false
		for r: Array in rows:
			if int(r[0]) == i:
				roll = _roll(i, r, t, floor_y)
		if roll:
			continue
		var k := 1.0 if _new else 1.0 - exp(-delta * rate)
		_mid[i] = _mid[i].lerp(c, k)
		_up[i] = _up[i].lerp(n, k).normalized()
		_place(i, _up[i], _turn[i])


func _place(i: int, n: Vector3, turn: float) -> void:
	var x := n.cross(Vector3.FORWARD if absf(n.z) < 0.9 else Vector3.RIGHT).normalized()
	_rings[i].global_transform = Transform3D(Basis(x, n, x.cross(n)) * Basis(Vector3.UP, turn), _mid[i])
	_rings[i].visible = true


## 손을 떠난 고리: 세워져 줄을 따라 구른다. 돌려줌 = 지금 굴러가는 중인가.
func _roll(i: int, r: Array, t: float, floor_y: float) -> bool:
	var out := float(r[1])
	var far := float(r[2])
	var back := float(r[3])
	var home := float(r[4])
	if t < out or t > home:
		return false
	var d := float(r[6])
	if t < far:
		d *= (t - out) / (far - out)
	elif back > 0.0 and t > back:
		d *= 1.0 - (t - back) / (home - back)
	elif back <= 0.0:   # 멀리서 기울어 쓰러지며 스러졌다가 손으로 되돌아온다
		if t > far + 0.45:
			_rings[i].visible = false
			_mid[i] = _throw_from + Vector3.UP * 7.0
			return true
	var ang := _throw_dir + deg_to_rad(float(r[5]))
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var side := dir.cross(Vector3.UP)
	var over := clampf((t - far) / 0.45, 0.0, 1.0) if back <= 0.0 else 0.0
	var n := side.rotated(dir, -PI * 0.5 * over * over).normalized()
	var h := lerpf(SIZE[i], LIE, over * over)
	_mid[i] = Vector3(_throw_from.x, floor_y + h, _throw_from.z) + dir * (d + 1.2) + side * (SIZE[i] * over * over)
	_up[i] = n
	_place(i, n, -d / SIZE[i])
	return true


func _tick_floor(delta: float, dead: bool, fight: bool) -> void:
	_wake = move_toward(_wake, 1.0 if fight else 0.0 if dead else 0.35, delta * (0.35 if dead else 0.8))
	_flow += delta * absf(_spin) * 0.35
	var rest := 0.28
	for k in 6:
		var want := rest
		for q in _fire:
			if int(q.x) != k:
				continue
			var left := q.y - _clock
			if left > 0.0:
				want = maxf(want, smoothstep(1.5, 0.0, left) * 1.15)
			elif left > -0.18:
				want = 2.4
			else:
				want = 0.04   # 막 터진 칸은 식는다 = 따라 들어갈 자리
		_lit[k] = lerpf(_lit[k], want, 1.0 - exp(-delta * (22.0 if want > _lit[k] else 9.0)))
	if not _fire.is_empty() and _clock > _fire[-1].y + 1.0:
		_fire.clear()
	_mat.set_shader_parameter(&"lit", PackedFloat32Array(_lit))
	_mat.set_shader_parameter(&"wake", _wake)
	_mat.set_shader_parameter(&"flow", _flow)
	_mat.set_shader_parameter(&"turn", 1.0 if _spin >= 0.0 else -1.0)
