class_name HearthStage
extends Node3D
## 캐릭터 고르는 자리(12-23 성훈 님 「캐릭터를 누르는 순간 프롤로그로 자연스럽게 넘어가지면서 게임이 시작」):
## 프롤로그가 시작되는 고갯길(Prologue.MAP)의 모닥불 둘레에 인물들이 실제로 앉고 서 있다. 지도·불·몸 모두 게임 것 그대로다.
##  - 새 캐릭터: 고른 인물이 일어서고, 나머지는 재로 흩어지고, 카메라가 그대로 쿼터뷰 자리까지 물러나면 놀기가 시작된다(depart).
##  - 있는 캐릭터: 일어선 뒤 어두워지고 저장한 곳으로(leave).
## 누구를 앉힐지는 부르는 쪽이 정한다. 몸은 _body 한 곳에서만 만든다 — 직업·성별 몸이 생기면 거기만 바꾸면 된다.

signal landed      ## 카메라가 쿼터뷰 자리에 닿음(depart)
signal darkened    ## 화면이 다 어두워짐(leave·swap)

const HEARTH := "hearth"                      ## 지도 표식(모닥불 가운데)
const LAYER := 1 << 7                         ## 사람만 비추는 빛의 층(CrewView와 같은 자리)
## 앉는 자리: 불에서 [화면 오른쪽 r, 화면 안쪽 b](m), 앉은 동작("" = 무기 든 서기), 동작을 시작할 때(초)
const LOG := [-2.3, 0.35, "sit_idle", 0.0]    ## 통나무(지도 log_bench)
const GROUND := [2.35, 0.3, "sit_ground", 1.3]
const STAND := [0.35, 2.3, "", 0.6]
const SEATS := {
	1: [STAND], 2: [LOG, GROUND], 3: [LOG, STAND, GROUND],
	4: [LOG, [-1.0, 2.5, "", 0.2], [1.45, 2.2, "", 1.9], GROUND],
}
const CAM := {"back": 6.9, "h": 1.95, "aim": 1.02, "fov": 34.0}
const RISE := 0.75           ## 일어서는 시간
const FLY_FROM := 0.55       ## 누른 뒤 카메라가 물러나기 시작하는 때
const FLY := 2.9
const STEP := 0.5
const LEAVE := 1.15
const RIM := 2.6              ## 등 뒤 달빛(사람만)

var view: WorldView
var rig: CameraRig
var active := false
var hover := -1
var veil := 1.0              ## 화면을 덮는 어둠(CharacterSlots가 그림)
var men: Array[Dictionary] = []   ## {cid, kind, cm, at, face, sit, prop, fill, lit}
var picked := -1
var focus := 0.0             ## 카메라가 치우친 몫(-1~1, 올린 인물 쪽)

var _fire := Vector2.ZERO
var _mode := "idle"          ## idle · depart · leave · swap
var _t := 0.0
var _age := 0.0
var _cam0 := Transform3D()
var _fov0 := 30.0
var _swap: Callable
var _swapped := false
var _rim: OmniLight3D
var _fire_light: OmniLight3D
var _fog0 := 0.0
var _spark_mat: StandardMaterial3D

static var _r := Vector2(0.70710678, -0.70710678)    ## 화면 오른쪽(카메라 yaw 45)
static var _b := Vector2(-0.70710678, -0.70710678)   ## 화면 안쪽


func setup(v: WorldView, r: CameraRig) -> void:
	view = v
	rig = r


## 자리를 연다. 지금 세계의 지도는 Prologue.MAP이어야 한다.
func open() -> void:
	_fire = Quests.place_of(view.world.map, HEARTH)
	if _fire == Vector2.INF:   # 불가가 없는 지도(시험 도구)
		_fire = view.world.map.spawn
	active = true
	view.hide_player = true
	view.world.player.place(_fire + _r * 1.4 - _b * 1.4)   # 불빛 예산·구역 공기의 기준점(보이지 않는다)
	_age = 0.0
	_mode = "idle"
	veil = 1.0
	if _rim == null:
		_rim = _people_light(Color(0.70, 0.78, 0.92), 9.0)
		var at := _fire + _b * 5.2 - _r * 2.6
		_rim.position = Vector3(at.x, 4.6, at.y)
		_rim.light_energy = RIM * Graphics.light_gain()
	_fire_light = null
	for l: Node in view.map_view.find_children("*", "OmniLight3D", true, false):
		var p := (l as OmniLight3D).global_position
		if Vector2(p.x, p.z).distance_to(_fire) < 0.6:
			_fire_light = l as OmniLight3D
			_fog0 = _fire_light.light_volumetric_fog_energy


## 불가에 앉힐 사람들. list = [{cid, kind}] — kind는 그림 무기 종류(WorldView.weapon_kind).
func seat(list: Array) -> void:
	_clear_men()
	hover = -1
	picked = -1
	var seats: Array = SEATS[clampi(list.size(), 1, 4)]
	for i in mini(list.size(), 4):
		var s: Array = seats[i]
		var at := _fire + _r * float(s[0]) + _b * float(s[1])
		men.append(_man(str(list[i]["cid"]), str(list[i]["kind"]), at, s))


func close() -> void:
	active = false
	view.hide_player = false
	view.extra_feet.clear()
	_clear_men()
	if _rim != null:
		_rim.queue_free()
		_rim = null
	if _fire_light != null and is_instance_valid(_fire_light):
		_fire_light.light_volumetric_fog_energy = _fog0
	_fire_light = null
	rig.camera.fov = rig.base_fov


func busy() -> bool:
	return _mode != "idle"


## 일어선 자리(규칙 좌표)와 보는 쪽: 주인공을 똑같이 세울 때 쓴다. 앉은 사람은 불 쪽으로 한 걸음 나와 선다.
func spot(i: int) -> Vector2:
	return (men[i]["at"] as Vector2) + Vector2.from_angle(face(i)) * (STEP if bool(men[i]["sit"]) else 0.0)


func face(i: int) -> float:
	return men[i]["face"]


## 새 캐릭터 i로 시작. 부르기 전에 규칙 쪽 주인공을 spot·face에 세워 둔다.
func depart(i: int) -> void:
	_pick(i)
	_mode = "depart"
	_cam0 = rig.camera.global_transform
	_fov0 = rig.camera.fov


## 있는 캐릭터 i로: 일어서고 어두워진다.
func leave(i: int) -> void:
	_pick(i)
	_mode = "leave"
	_cam0 = rig.camera.global_transform


## 불이 잦아든 사이 사람을 바꾼다(내 캐릭터들 ↔ 새 캐릭터).
func swap(change: Callable) -> void:
	_swap = change
	_swapped = false
	_t = 0.0
	_mode = "swap"


## 인물 i가 화면에서 차지하는 자리(누르기·이름표). 화면 밖이면 빈 칸.
func screen_rect(i: int) -> Rect2:
	var m: Dictionary = men[i]
	var at: Vector2 = m["at"]
	var tall := 1.35 if bool(m["sit"]) else 1.95
	var foot := Vector3(at.x, 0.0, at.y)
	if rig.camera.is_position_behind(foot):
		return Rect2()
	var a := rig.camera.unproject_position(foot)
	var b := rig.camera.unproject_position(foot + Vector3(0, tall, 0))
	var h := a.y - b.y
	var w := h * (0.85 if bool(m["sit"]) else 0.5)
	return Rect2(a.x - w * 0.5, b.y, w, h * 1.04)


func man_at(p: Vector2) -> int:
	var best := -1
	var near := INF
	for i in men.size():
		var r := screen_rect(i)
		if r.has_point(p) and absf(r.get_center().x - p.x) < near:
			near = absf(r.get_center().x - p.x)
			best = i
	return best


## 매 화면 프레임(WorldView.render 뒤).
func tick(dt: float) -> void:
	if not active:
		return
	dt = minf(dt, 0.1)   # 긴 프레임 하나에 카메라가 건너뛰지 않게
	_t += dt
	_age += dt
	var home := _home_cam()
	match _mode:
		"idle":
			veil = move_toward(veil, 0.0, dt / 0.9)
			_place(home, float(CAM["fov"]))
		"swap":
			veil = clampf(_t / 0.4, 0.0, 1.0) if not _swapped else 1.0
			_place(home, float(CAM["fov"]))
			if not _swapped and _t >= 0.45:
				_swapped = true
				_swap.call()
				_mode = "idle"
				darkened.emit()
		"depart":
			veil = move_toward(veil, 0.0, dt * 3.0)
			_tick_depart()
		"leave":
			var k := smoothstep(0.0, 1.0, _t / LEAVE)
			var m: Vector2 = men[picked]["at"]
			var near := _cam0.origin.lerp(Vector3(m.x, 1.3, m.y), 0.28 * k)
			_place(Transform3D(_cam0.basis, near), float(CAM["fov"]))
			veil = smoothstep(0.35, 1.0, _t / LEAVE)
			if _t >= LEAVE:
				_mode = "gone"
				darkened.emit()
	_tick_men(dt)
	_tick_light()


func _place(xf: Transform3D, fov: float) -> void:
	rig.camera.global_transform = xf
	rig.camera.fov = fov


## 고르는 동안의 카메라: 숨 쉬듯 아주 조금 움직이고, 올린 인물 쪽으로 살짝 돈다.
func _home_cam() -> Transform3D:
	var want := 0.0
	if hover >= 0 and hover < men.size():
		want = clampf(((men[hover]["at"] as Vector2) - _fire).dot(_r) / 2.3, -1.0, 1.0)
	focus = lerpf(focus, want, 0.04)
	var side := sin(_age * 0.21) * 0.16 + focus * 0.45
	var c := _fire - _b * (float(CAM["back"]) + sin(_age * 0.17) * 0.1) + _r * side
	var aim := _fire + _b * 0.9 + _r * focus * 0.22
	var from := Vector3(c.x, float(CAM["h"]) + sin(_age * 0.26) * 0.03, c.y)
	return Transform3D(Basis(), from).looking_at(Vector3(aim.x, float(CAM["aim"]), aim.y), Vector3.UP)


## 물러나는 카메라: 처음 자리에서 게임 카메라 자리까지 하나로 이어진 움직임. 닿는 자리는 매 프레임 게임 카메라에게 묻는다.
func _tick_depart() -> void:
	var u := clampf((_t - FLY_FROM) / FLY, 0.0, 1.0)
	var k := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	var to := rig.pose(view.focus_point())
	# 눈높이에서 바로 치솟지 않고 뒤로 먼저 빠졌다가 오른다
	var at := _cam0.origin.lerp(to.origin, k)
	at.y = lerpf(_cam0.origin.y, to.origin.y, pow(k, 1.35))
	var q := _cam0.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
	_place(Transform3D(Basis(q), at), lerpf(_fov0, rig.base_fov, k))
	if u >= 1.0:
		_mode = "gone"
		landed.emit()


# ------------------------------------------------------------------ 사람

## 인물의 몸(여기 한 곳): 지금은 주인공 몸 하나에 직업 무기. 직업·성별 몸이 생기면 이 줄만 바꾼다.
func _body(_cid: String, kind: String) -> CharacterModel:
	var cm := CharacterModel.new()
	add_child(cm)
	cm.setup(true, "hero", kind)
	return cm


func _man(cid: String, kind: String, at: Vector2, s: Array) -> Dictionary:
	var cm := _body(cid, kind)
	var ang := (_fire - at).angle()
	cm.position = Vector3(at.x, 0.0, at.y)
	cm.rotation.y = -ang
	cm.set_layers(CharacterModel.ACTOR_LAYER | LAYER)
	var sit := str(s[2])
	var prop: Node3D = null
	if sit != "":
		cm.play(sit, 0.0)
		if kind != "bow":   # 활은 쥔 채 앉고, 대검·지팡이는 곁에 꽂아 둔다
			prop = _planted(cm, kind, at, ang)
			cm.weapon.visible = false
	cm.anim.seek(float(s[3]), true)
	var fill := _people_light(Color(1.0, 0.72, 0.46), 3.8)
	view.extra_feet.append(cm)
	return {"cid": cid, "kind": kind, "cm": cm, "at": at, "face": ang, "sit": sit != "", "prop": prop, "fill": fill, "lit": 0.0}


func _planted(cm: CharacterModel, kind: String, at: Vector2, ang: float) -> Node3D:
	var w := cm.weapon.duplicate(0) as Node3D
	add_child(w)
	for c: Node in w.find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers = CharacterModel.ACTOR_LAYER | LAYER
	var side := at - _r * 0.62 - _b * 0.72
	if kind == "greatsword":   # 날 끝이 땅에 박히게 거꾸로(날 길이 1.62m)
		w.transform = Transform3D(Basis.from_euler(Vector3(PI - 0.13, -ang + 0.6, 0.07)), Vector3(side.x, 1.36, side.y))
	else:
		w.transform = Transform3D(Basis.from_euler(Vector3(0.1, -ang, -0.09)), Vector3(side.x, 0.62, side.y))
	return w


func _people_light(col: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_cull_mask = LAYER
	l.light_color = col
	l.light_energy = 0.0
	l.omni_range = reach
	l.omni_attenuation = 0.7
	l.light_specular = 0.35
	l.light_volumetric_fog_energy = 0.0
	l.shadow_enabled = false
	add_child(l)
	return l


func _pick(i: int) -> void:
	picked = i
	hover = i
	_t = 0.0
	var m: Dictionary = men[i]
	var cm: CharacterModel = m["cm"]
	cm.play(_stand(str(m["kind"])), RISE)
	if _mode == "idle":
		for j in men.size():
			if j != i:
				(men[j]["cm"] as CharacterModel).set_meta("gone_at", 0.35 + 0.18 * float(j))


static func _stand(kind: String) -> String:
	return str(CharacterModel.KIND_MOVES[kind]["idle"]) if CharacterModel.KIND_MOVES.has(kind) else "gs_idle"


func _tick_men(dt: float) -> void:
	for i in men.size():
		var m: Dictionary = men[i]
		var cm: CharacterModel = m["cm"]
		if not is_instance_valid(cm):
			continue
		var on := i == hover or i == picked
		m["lit"] = lerpf(float(m["lit"]), 1.0 if on else 0.0, 1.0 - exp(-dt * 7.0))
		cm.glow_req = float(m["lit"]) * (1.0 - smoothstep(0.6, 1.0, (_t - FLY_FROM) / FLY) if _mode == "depart" else 0.55)
		var at: Vector2 = m["at"]
		var from := (_r * (0.9 if (at - _fire).dot(_r) < 0.0 else -0.9) - _b * 1.5)
		var fill: OmniLight3D = m["fill"]
		fill.position = Vector3(at.x + from.x, 1.75, at.y + from.y)
		var e := lerpf(0.8, 2.4, float(m["lit"])) if picked < 0 or i == picked else 0.0
		if _mode == "depart":   # 놀기로 넘어갈 때 갑자기 꺼지지 않게 물러나는 동안 걷는다
			e *= 1.0 - smoothstep(0.2, 0.95, (_t - FLY_FROM) / FLY)
		fill.light_energy = lerpf(fill.light_energy, e * Graphics.light_gain(), 1.0 - exp(-dt * 6.0))
		if i == picked:
			var up := at.lerp(spot(i), smoothstep(0.0, RISE, _t))
			cm.position = Vector3(up.x, 0.0, up.y)
			_take_up(m)
		elif picked >= 0 and _mode in ["depart", "gone"]:
			_blow_away(m)


## 곁에 꽂아 둔 무기가 일어서는 손으로 온다.
func _take_up(m: Dictionary) -> void:
	var prop: Node3D = m["prop"]
	var cm: CharacterModel = m["cm"]
	if prop == null:
		return
	if not m.has("prop_from"):
		m["prop_from"] = prop.global_transform
	var k := smoothstep(0.12, RISE * 0.85, _t)
	prop.global_transform = (m["prop_from"] as Transform3D).interpolate_with(cm.weapon.global_transform, k)
	if k >= 1.0:
		prop.queue_free()
		m["prop"] = null
		cm.weapon.visible = true


## 고르지 않은 사람은 재로 흩어진다.
func _blow_away(m: Dictionary) -> void:
	var cm: CharacterModel = m["cm"]
	var t := _t - float(cm.get_meta("gone_at", 0.4))
	if t < 0.0 or not cm.visible:
		return
	if not cm.has_meta("ash"):
		cm.set_meta("ash", true)
		cm.petrify(-0.1, 1.5 if bool(m["sit"]) else 2.0)
		var at: Vector2 = m["at"]
		_sparks(Vector3(at.x, 0.0, at.y), 1.2 if bool(m["sit"]) else 1.8)
		cm.anim.pause()
	cm.crumble(clampf(t / 1.1, 0.0, 1.0), 1.0 - clampf(t / 0.8, 0.0, 1.0))
	if m["prop"] != null and t > 0.35:
		(m["prop"] as Node3D).queue_free()
		m["prop"] = null
	if t >= 1.15:
		cm.visible = false
		view.extra_feet.erase(cm)


## 흩어지며 날아오르는 불티(한 번).
func _sparks(at: Vector3, tall: float) -> void:
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_spark_mat.vertex_color_use_as_albedo = true
		_spark_mat.albedo_texture = Ash.GLOW_TEX
	var quad := QuadMesh.new()
	quad.size = Vector2(0.075, 0.075)
	quad.material = _spark_mat
	var p := CPUParticles3D.new()
	p.mesh = quad
	p.amount = 70
	p.lifetime = 1.9
	p.one_shot = true
	p.explosiveness = 0.35
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.25, tall * 0.45, 0.25)
	p.direction = Vector3(0.5, 1.0, -0.2)
	p.spread = 35.0
	p.gravity = Vector3(0.5, 0.9, -0.3)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.72, 0.34, 1.0), Color(1.0, 0.36, 0.1, 0.8), Color(0.4, 0.08, 0.02, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	p.color_ramp = g
	p.position = at + Vector3(0, tall * 0.5, 0)
	add_child(p)
	p.restart()


func _tick_light() -> void:
	if _fire_light != null and is_instance_valid(_fire_light):
		_fire_light.light_volumetric_fog_energy = _fog0 * 0.25
		_fire_light.shadow_normal_bias = 0.8   # 카메라가 가까워 그림자가 돌에서 떨어져 보인다
	if picked >= 0 and _mode == "depart":
		_rim.light_energy = lerpf(RIM, 0.0, clampf((_t - FLY_FROM) / FLY, 0.0, 1.0)) * Graphics.light_gain()


func _clear_men() -> void:
	for m in men:
		(m["cm"] as Node).queue_free()
		(m["fill"] as Node).queue_free()
		if m["prop"] != null:
			(m["prop"] as Node).queue_free()
	men.clear()
	if view != null:
		view.extra_feet.clear()
