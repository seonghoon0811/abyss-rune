class_name RootView
extends Node3D
## 뿌리의 어미 짐승 싸움의 물건들: 뿌리 기둥 넷(한 번 받으면 기울고, 두 번이면 부러짐) · 그 뒤에 숨은 새끼 셋 · 샘의 빛.
## 규칙은 정하지 않는다(BossRules cfg.brood).

const CUB_SCALE := 0.86
const DUST := Color(0.36, 0.3, 0.22)
const SPRING := Color(0.55, 0.86, 0.72)

var view: EnemyView
var _world: World
var _fx: Node3D
var _vfx: Node3D
var _kit: EnvKit
var _posts: Array[Node3D] = []       ## 온전한 기둥
var _stumps: Array[Node3D] = []      ## 부러진 밑동
var _lean: Array[Vector2] = []       ## 받힌 쪽으로 기운 정도
var _shake: Array[float] = []
var _cubs: Array[CharacterModel] = []
var _cub_at: Array[Vector2] = []
var _cub_t: Array[float] = []        ## 우는 동안 남은 시간
var _hide := 0.0                     ## 싸움이 끝난 뒤: 새끼들이 굴로 숨는 동안
var _over := false
var _lamp: OmniLight3D


func setup(v: EnemyView, w: World, fx: Node3D, vfx: Node3D, kit: EnvKit) -> void:
	view = v
	_world = w
	_fx = fx
	_vfx = vfx
	_kit = kit
	for i in w.rules.veins.size():
		var p := w.rules.veins[i]
		var a := kit.instance("ro_pillar", true)
		var b := kit.instance("ro_stump")
		for m: Node3D in [a, b]:
			m.position = Vector3(p.x, 0.0, p.y)
			m.rotation.y = p.x * 1.7 + p.y
			add_child(m)
		b.visible = not w.rules.vein_up[i]
		a.visible = w.rules.vein_up[i]
		_posts.append(a)
		_stumps.append(b)
		_lean.append(Vector2.ZERO)
		_shake.append(0.0)
	for i in w.rules.cubs.size():
		var p := w.rules.cubs[i]
		var m := CharacterModel.new()
		add_child(m)
		m.setup(false, "beast_cub")
		m.add_beast_eyes(Color(0.8, 0.88, 0.55), 0.8)
		m.plant_feet()
		m.scale = Vector3.ONE * CUB_SCALE * [1.0, 0.86, 0.94][i % 3]
		m.position = Vector3(p.x, 0.0, p.y)
		m.rotation.y = -(e_home() - p).angle()
		m.play_from("ro_wait", float(i) * 1.3, 1.0, 0.0)
		_cubs.append(m)
		_cub_at.append(p)
		_cub_t.append(0.0)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.86, 0.94, 0.84)
	_lamp.light_energy = 6.0
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.omni_range = 13.0
	_lamp.shadow_enabled = false
	add_child(_lamp)


func e_home() -> Vector2:
	return view.enemy.home if view.enemy != null else Vector2.ZERO


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"vein_hit":
			var i := int(e["i"])
			_lean[i] = (e["dir"] as Vector2) * 0.1
			_shake[i] = 0.5
			_burst(e["pos"], 16)
		&"vein_down":
			var i := int(e["i"])
			_posts[i].visible = false
			_stumps[i].visible = true
			_burst(e["pos"], 34)
		&"cub_cry":
			_cub_t[int(e["i"])] = 1.9
			_cubs[int(e["i"])].play_from("ro_glare", 0.0, 1.5, 0.15)
		&"arena_done":
			_over = true
			_hide = 0.0
		&"arena_reset":
			_over = false
			for i in _posts.size():
				_posts[i].visible = true
				_stumps[i].visible = false
				_lean[i] = Vector2.ZERO
			for i in _cubs.size():
				_cubs[i].visible = true
				_cubs[i].position = Vector3(_cub_at[i].x, 0.0, _cub_at[i].y)
				_cub_t[i] = 0.0
				_cubs[i].play_from("ro_wait", float(i) * 1.3, 1.0, 0.2)


func _burst(p: Vector2, n: int) -> void:
	_vfx.call("sparks", Vector3(p.x, 1.6, p.y), Vector3.UP, DUST, n, 5.5, 75.0, 0.8, 0.7, 12.0)
	_fx.call("shock", Vector3(p.x, 0.1, p.y), 2.6, 0.4, DUST)


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + f * 2.2 + Vector3(1.4, 5.0, 1.4)
	for i in _posts.size():
		_shake[i] = maxf(_shake[i] - delta, 0.0)
		var l := _lean[i] + Vector2(sin(_shake[i] * 60.0), cos(_shake[i] * 47.0)) * _shake[i] * 0.05
		_posts[i].basis = Basis(Vector3(l.y, 0.0, -l.x).normalized(), l.length()) * Basis(Vector3.UP, _world.rules.veins[i].x * 1.7 + _world.rules.veins[i].y) if l.length() > 1e-4 \
				else Basis(Vector3.UP, _world.rules.veins[i].x * 1.7 + _world.rules.veins[i].y)
	if _over:
		_hide += delta
	for i in _cubs.size():
		if _over:
			_run_off(i, delta)
			continue
		if _cub_t[i] > 0.0:
			_cub_t[i] -= delta
			var to := _world.player.pos - _cub_at[i]
			_cubs[i].rotation.y = lerp_angle(_cubs[i].rotation.y, -to.angle(), 1.0 - exp(-delta * 7.0))
			if _cub_t[i] <= 0.0:
				_cubs[i].play("ro_wait", 0.3)


## 어미가 쓰러지면 한 박자 바라보다가 벽 밑 굴로 달아난다.
func _run_off(i: int, delta: float) -> void:
	var t := _hide - 2.4 - 0.5 * i
	var out := (_cub_at[i] - e_home()).normalized()
	if t < 0.0:
		_cubs[i].rotation.y = lerp_angle(_cubs[i].rotation.y, -(-out).angle(), 1.0 - exp(-delta * 4.0))
		if _hide - delta < 0.2 and _hide >= 0.2:
			_cubs[i].play("ro_look", 0.3)
		return
	var far := t * 3.6
	_cubs[i].visible = far < 15.0
	_cubs[i].rotation.y = lerp_angle(_cubs[i].rotation.y, -out.angle(), 1.0 - exp(-delta * 9.0))
	_cubs[i].position = Vector3(_cub_at[i].x, 0.0, _cub_at[i].y) + Vector3(out.x, 0.0, out.y) * far
	_cubs[i].play("ro_run", 0.15, 1.25)
