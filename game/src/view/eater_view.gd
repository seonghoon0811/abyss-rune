class_name EaterView
extends Node3D
## 수로의 포식자 싸움의 물건들(g1.3.670): 빛이 흐르는 도관 다섯 · 물린 도관에서 입으로 빨려 드는 빛 · 삼킨 만큼 밝아지는 배 · 물에 잠길 때의 물결.
##  도관이 하나 꺼지면 그쪽이 어두워지고 그의 배가 그만큼 밝아진다 → 방의 빛이 어디로 갔는지가 몸에서 보인다.
##  게워 내면 거꾸로 한 덩이가 날아가 도관이 다시 켜지고, 쓰러지면 다섯이 모두 흐른다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.aque_eater).

const PIPE := preload("res://assets/env/ae_pipe.glb")
const GLOB := preload("res://assets/env/ae_glob.glb")
const GLOW := "foe_glow_eater"
const SLIT := 1.62                          ## 도관의 찢긴 자리 높이(m)
const BEADS := 9                            ## 도관에서 입까지 이어지는 빛 방울 수
const DIVE := "ae_dive"
const SINK := 0.55                          ## 물 밑으로 꺼지는 때 · 솟는 때(기술 안의 초)
const RISE := 2.25
const WATER := Color(0.55, 0.78, 0.80)
const REST := 0.45                          ## 아무것도 삼키지 않은 배의 밝기

var view: EnemyView
var world: World
var _vfx: VfxKit
var _pipes: Array[Node3D] = []
var _mat: Array[ShaderMaterial] = []
var _lamp_of: Array[OmniLight3D] = []
var _on: Array[bool] = []
var _k: Array[float] = []
var _beads: Array[Node3D] = []
var _drop := CharacterModel.pent_light()
var _bite := -1                             ## 지금 빨리고 있는 도관
var _suck := 0.0
var _n := 0
var _gut := REST
var _flash := 0.0
var _belly: OmniLight3D
var _lamp: OmniLight3D
var _head := -1
var _dived := -1
var _rose := -1
var _rings: Array[Dictionary] = []
static var _ripple: ShaderMaterial


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_head = v.model.skeleton.find_bone("jaw")
	for i in BEADS:
		var b := GLOB.instantiate() as Node3D
		_dress(b, _drop)
		b.visible = false
		add_child(b)
		_beads.append(b)
	_belly = _light(CharacterModel.GULP, 6.5)
	_lamp = _light(Color(0.90, 0.95, 0.96), 12.0)
	_lamp.light_energy = 4.6
	_lamp.light_cull_mask = CharacterModel.ACTOR_LAYER
	_place()


func _light(c: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.0
	add_child(l)
	return l


func _dress(n: Node3D, glow: ShaderMaterial) -> void:
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var nm := mi.mesh.surface_get_material(k).resource_name
			mi.set_surface_override_material(k, glow if nm == GLOW else CharacterModel.fixture_mat())
			if nm == GLOW:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _place() -> void:
	for n in _pipes:
		n.queue_free()
	for l in _lamp_of:
		l.queue_free()
	_pipes.clear()
	_mat.clear()
	_lamp_of.clear()
	_on.clear()
	_k.clear()
	_bite = -1
	_n = world.rules.gulped
	var r := world.rules
	for i in r.pipes.size():
		var n := PIPE.instantiate() as Node3D
		var m := CharacterModel.pent_light()
		_dress(n, m)
		add_child(n)
		var out := r.pipes[i] - r.hub
		n.position = Vector3(r.pipes[i].x, view.position.y, r.pipes[i].y)
		n.rotation.y = -out.angle() - PI * 0.5   # 찢긴 앞쪽이 싸움 자리를 본다
		_pipes.append(n)
		_mat.append(m)
		var l := _light(CharacterModel.GULP, 11.0)
		var to_hub := -out.normalized()
		l.position = n.position + Vector3(to_hub.x * 1.5, 2.3, to_hub.y * 1.5)
		_lamp_of.append(l)
		_on.append(r.pipe_on[i])
		_k.append(1.0 if r.pipe_on[i] else 0.0)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"pipes_set", &"arena_reset":
			_place()
		&"pipe_bite":
			_bite = int(e["i"])
			_suck = 0.0
		&"pipe_set":
			var i := int(e["i"])
			if i >= _on.size():
				return
			_on[i] = bool(e["on"])
			_n = int(e["n"])
			_bite = -1
			if _on[i] and str(e["why"]) != "free":   # 게워 낸 한 덩이가 도관으로 돌아간다
				_send_back(i)
			elif not _on[i]:
				_flash = 1.0
		&"pipe_choke":
			_n = int(e["n"])
			_bite = -1


func _mouth() -> Vector3:
	var sk := view.model.skeleton
	return sk.global_transform * (sk.get_bone_global_pose(_head) * Vector3(0.0, 0.45, 0.0))


func _send_back(i: int) -> void:
	var b := GLOB.instantiate() as Node3D
	_dress(b, _drop)
	add_child(b)
	var from := _mouth()
	var to := _pipes[i].position + Vector3.UP * SLIT
	_k[i] = 0.0
	_on[i] = false
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		b.position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 3.2
		b.scale = Vector3.ONE * lerpf(1.3, 0.8, k)
		b.rotation = Vector3(k * 5.0, k * 7.0, 0.0), 0.0, 1.0, 0.75)
	tw.tween_callback(func() -> void:
		b.queue_free()
		if i < _on.size():
			_on[i] = world.rules.pipe_on[i]
		if _vfx != null:
			_vfx.sparks(to, Vector3.UP, CharacterModel.GULP, 14, 4.0))


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	var e := view.enemy
	var dead := e.state == Enemy.State.DEAD
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	var at := view.global_position
	_lamp.position = at + fwd * 2.4 + Vector3(1.0, 5.0, 1.0)
	_tick_pipes(e, delta)
	_tick_gut(e, delta, dead)
	_belly.position = at + fwd * 0.6 + Vector3.UP * 0.7
	_tick_water(e, delta)


func _tick_pipes(e: Enemy, delta: float) -> void:
	var t := e.state_t / e.tempo
	var drinking := _bite >= 0 and e.state == Enemy.State.MOVE and e.move.has("drink")
	_suck = clampf(t / float(e.move["drink"]), 0.0, 1.0) if drinking else 0.0
	for i in _pipes.size():
		var want := 0.0 if not _on[i] else 1.0
		if drinking and i == _bite:   # 빨리는 동안 잦아들며 떨린다
			want = lerpf(1.0, 0.25, _suck) * (1.0 + 0.25 * sin(t * 23.0))
		_k[i] = lerpf(_k[i], want, 1.0 - exp(-delta * 7.0))
		_mat[i].set_shader_parameter(&"power", _k[i] * 1.25)
		_lamp_of[i].light_energy = _k[i] * 2.6
	var from := _pipes[_bite].position + Vector3.UP * SLIT if drinking else Vector3.ZERO
	var to := _mouth()
	for i in _beads.size():
		var b := _beads[i]
		b.visible = drinking and t > 0.65
		if not b.visible:
			continue
		var u := fposmod(float(i) / BEADS + t * 1.4, 1.0)
		b.position = from.lerp(to, u) + Vector3(sin(u * 9.0 + t * 5.0), cos(u * 7.0 + i), sin(u * 6.0 + i * 2.0)) * 0.10 * sin(u * PI)
		b.scale = Vector3.ONE * (0.42 + 0.42 * sin(u * PI))
		b.rotation = Vector3(t * 3.0 + i, t * 2.0, 0.0)


## 배의 밝기 = 삼킨 도관 수. 쓰러지면 한 번 크게 밝았다가 빛이 다 빠져나가 꺼진다.
func _tick_gut(e: Enemy, delta: float, dead: bool) -> void:
	_flash = maxf(_flash - delta * 1.4, 0.0)
	var want := REST + 0.23 * _n + 0.20 * _suck + _flash * 0.7
	if dead:
		want = 1.6 * smoothstep(0.0, 0.3, e.dead_t) * (1.0 - smoothstep(0.8, 2.4, e.dead_t))
	_gut = lerpf(_gut, want, 1.0 - exp(-delta * 6.0))
	CharacterModel.gut_mat().set_shader_parameter(&"power", _gut)
	_belly.light_energy = _gut * 1.9


## 물 밑으로 꺼질 때와 솟을 때: 물이 고였다가 물결로 번지고, 솟는 자리에서 물기둥이 튄다.
func _tick_water(e: Enemy, delta: float) -> void:
	if e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == DIVE:
		var t := e.state_t / e.tempo
		if t >= SINK and _dived != e.move_n:
			_dived = e.move_n
			_wave(e.pos, 3.4, 1.5)
			_spray(e.pos, 16, 4.5)
		if t >= RISE - 0.9 and _rose != e.move_n:
			_rose = e.move_n
			_wave(e.pos, 3.6, 2.2)
		if t >= RISE and t - delta / e.tempo < RISE:
			_spray(e.pos, 34, 8.5)
	for i in range(_rings.size() - 1, -1, -1):
		var w := _rings[i]
		w["t"] = float(w["t"]) + delta
		var u := float(w["t"]) / float(w["life"])
		var mi := w["node"] as MeshInstance3D
		if u >= 1.0:
			mi.queue_free()
			_rings.remove_at(i)
			continue
		mi.set_instance_shader_parameter(&"u", u)


func _spray(p: Vector2, n: int, speed: float) -> void:
	if _vfx != null:
		_vfx.sparks(Vector3(p.x, view.position.y + 0.15, p.y), Vector3.UP, WATER, n, speed, 38.0, 0.35, 0.6, 14.0)


func _wave(p: Vector2, r: float, life: float) -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * r * 2.0
	mi.mesh = q
	mi.material_override = _ripple_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(p.x, view.position.y + 0.05, p.y)
	add_child(mi)
	_rings.append({"node": mi, "t": 0.0, "life": life})


## 고인 물: 검푸른 물이 번졌다 스며들고, 그 위로 물결이 이어 퍼진다.
static func _ripple_mat() -> ShaderMaterial:
	if _ripple == null:
		var s := Shader.new()
		s.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
instance uniform float u = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float n = texture(noise_tex, UV * 0.8).r;
	float open = smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.62, 1.0, u));
	float edge = open * (0.72 + 0.34 * n);
	float pool = smoothstep(edge, edge - 0.12, d);
	float wave = sin(d * 34.0 - u * 46.0) * smoothstep(1.0, 0.2, d) * pool;
	ALBEDO = mix(vec3(0.010, 0.028, 0.032), vec3(0.16, 0.24, 0.24), max(wave, 0.0) * 0.6);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(p.x * wave, 0.0, p.y * wave, 0.0)).xyz * 0.5);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = pool * 0.86;
}
"""
		_ripple = ShaderMaterial.new()
		_ripple.shader = s
		_ripple.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	return _ripple


func _exit_tree() -> void:
	CharacterModel.gut_mat().set_shader_parameter(&"power", REST)
