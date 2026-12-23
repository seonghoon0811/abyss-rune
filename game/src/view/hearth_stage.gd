class_name HearthStage
extends Node3D
## 캐릭터 고르는 자리(12-23 성훈 님 「캐릭터를 누르는 순간 프롤로그로 자연스럽게 넘어가지면서 게임이 시작」):
## 프롤로그가 시작되는 고갯길(Prologue.MAP)의 모닥불 둘레에 인물들이 실제로 앉고 서 있다. 지도·불·몸 모두 게임 것 그대로다.
##  - 새 캐릭터: 카메라가 고른 인물에게 다가가고, 그 인물이 무기를 짚고 일어나 쥔다. 다 일어서면 카메라가 끊기지 않고
##    쿼터뷰 자리까지 물러나 놀기가 시작된다(depart). 나머지 둘은 화면 밖으로 나간 사이에 조용히 빠지고, 그때 길동무 넷이 불가에 와 있다.
##  - 있는 캐릭터: 똑같이 일어서다 어두워지고 저장한 곳으로(leave).
## 일어서는 동작 = hs_<자리>_<무기>_up(tools/assets/forge/hearth.py).
## 누구를 앉힐지는 부르는 쪽이 정한다. 몸은 _body 한 곳에서만 만든다 — 직업·성별 몸이 생기면 거기만 바꾸면 된다.

signal landed      ## 카메라가 쿼터뷰 자리에 닿음(depart)
signal alone       ## 고른 인물만 화면에 남음(depart) — 이때 길동무를 불가에 세운다
signal cue(id: String, at: Vector3)   ## 소리 낼 때
signal darkened    ## 화면이 다 어두워짐(leave·swap)

const HEARTH := "hearth"                      ## 지도 표식(모닥불 가운데)
const LAYER := 1 << 7                         ## 사람만 비추는 빛의 층(CrewView와 같은 자리)
## 앉는 자리: 불에서 [화면 오른쪽 r, 화면 안쪽 b](m), 자리 이름(log 통나무 · gnd 땅바닥 · knl 한 무릎), 동작을 시작할 때(초)
const LOG := [-1.86, 0.28, "log", 0.0]   ## 통나무(지도 log_bench) — 자리는 다 일어선 뒤의 발 자리
const GROUND := [2.35, 0.3, "gnd", 0.7]
const KNEEL := [0.62, 2.05, "knl", 0.6]   ## 불 너머 — 불꽃에 가리지 않게 조금 옆
const SEATS := {
	1: [KNEEL], 2: [LOG, GROUND], 3: [LOG, KNEEL, GROUND],
	4: [LOG, [-0.75, 2.45, "knl", 0.2], [1.05, 2.2, "knl", 1.9], GROUND],
}
## 직업 소개를 여는 동안: 인물 앞에서 [물러난 거리, 오른쪽으로 비킨 거리](m) — 오른쪽 창에 가리지 않게 인물이 화면 왼쪽에 온다
## 앉은 사람은 팔다리와 무기가 옆으로 뻗어 설명 풍선에 얼굴·손이 가렸다 → sit만큼 더 왼쪽에
const SEL := {"sit": {"log": 0.3, "gnd": 0.72}, "back": 4.7, "side": 0.92, "h": 1.5, "aim": 0.98}
const CAM := {"back": 6.9, "h": 1.95, "aim": 1.02, "fov": 34.0}
const FORGE := {"greatsword": "gs", "lamp_staff": "staff", "bow": "bow"}   ## 그림 무기 → 동작 이름
## 다가간 카메라: 인물에서 [옆으로, 앞으로](m), 높이, 보는 높이(앉은 때 → 선 때), 화각
const NEAR := {"side": 1.15, "front": 2.75, "h": 1.35, "aim0": 0.82, "aim1": 1.08, "fov": 36.0}
const TALL := {"front": 1.35, "aim": 0.3}   ## 등불 지팡이는 키보다 높아 더 물러서 조금 위를 본다
const COME := 1.15           ## 다가가는 시간
const WATCH := 0.75          ## 동작이 이만큼 남았을 때부터 물러난다
const FLY := 2.9
const LEAVE := 0.9           ## 다 일어선 뒤 어두워지는 시간
## 가까이서 보는 모닥불은 붉은 가장자리를 줄이고 노란 속불을 키운다(성훈 님이 좋아하신 시안의 불빛 색감, 12-23 18:27)
const FLAME := {&"c_lo": Color(1.0, 0.36, 0.05), &"c_mid": Color(1.0, 0.6, 0.16), &"c_hi": Color(1.0, 0.8, 0.42), &"c_core": Color(1.0, 0.93, 0.76)}
const WARM := Color(1.0, 0.56, 0.25)   ## 불 쪽에서 얼굴과 옷에 닿는 빛
const RIM := 2.6              ## 등 뒤 달빛(사람만)

var view: WorldView
var rig: CameraRig
var active := false
var hover := -1
var sel := -1                ## 직업 소개를 연 인물(카메라가 다가가 있다)
var veil := 1.0              ## 화면을 덮는 어둠(CharacterSlots가 그림)
var men: Array[Dictionary] = []   ## {cid, kind, cm, at, face, seat, up, fill, lit}
var picked := -1
var focus := 0.0             ## 카메라가 치우친 몫(-1~1, 올린 인물 쪽)

var _fire := Vector2.ZERO
var _mode := "idle"          ## idle · depart · leave · swap
var _t := 0.0
var _age := 0.0
var _cam0 := Transform3D()
var _eye := Vector3.ZERO     ## 고르는 동안의 카메라 자리와 보는 곳(다른 인물로 옮길 때 부드럽게)
var _look := Vector3.ZERO
var _fov0 := 30.0
var _swap: Callable
var _swapped := false
var _rim: OmniLight3D
var _fire_light: OmniLight3D
var _fog0 := 0.0
var _alone := false
var _pulled := false
var _lamp: OmniLight3D       ## 고른 점등사의 등불(들어 올리면 밝아지고 내려찍을 때 번쩍)
var _flare := 0.0
var _far := 0.0             ## 카메라가 물러나기 시작하는 때(고른 동작 길이에 맞춤)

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
	_warm_flame()


## 이 불가의 불꽃만 색을 바꾸고 불티를 잘게 한다(놀이로 넘어가도 그대로 — 갑자기 바뀌지 않게).
func _warm_flame() -> void:
	for n: Node in view.map_view.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_inside_tree() or Vector2(g.global_position.x, g.global_position.z).distance_to(_fire) > 0.9:
			continue
		if g is CPUParticles3D:
			(g as CPUParticles3D).scale_amount_min *= 0.22
			(g as CPUParticles3D).scale_amount_max *= 0.28
			(g as CPUParticles3D).color = Color(1.0, 0.55, 0.2)   # 가까이서는 허연 공으로 보였다
		elif g.material_override is ShaderMaterial and g.material_override.resource_name.begins_with("fire_ember"):
			var m := g.material_override.duplicate() as ShaderMaterial
			m.resource_name = "hearth_flame"
			for k: StringName in FLAME:
				m.set_shader_parameter(k, FLAME[k])
			g.material_override = m


## 불가에 앉힐 사람들. list = [{cid, kind}] — kind는 그림 무기 종류(WorldView.weapon_kind).
func seat(list: Array) -> void:
	_clear_men()
	hover = -1
	sel = -1
	picked = -1
	_eye = Vector3.ZERO
	var seats: Array = SEATS[clampi(list.size(), 1, 4)]
	for i in mini(list.size(), 4):
		var s: Array = seats[i]
		var at := _fire + _r * float(s[0]) + _b * float(s[1])
		men.append(_man(str(list[i]["cid"]), str(list[i]["kind"]), at, s))


func close() -> void:
	active = false
	view.hide_player = false
	if picked >= 0 and _mode == "gone":
		view.player_view.visible = true   # 불가의 몸이 빠지는 그 프레임부터 보이게
		view.player_view.model.keep_time(men[picked]["cm"])
	view.extra_feet.clear()
	_clear_men()
	if _lamp != null:
		_lamp.queue_free()
		_lamp = null
	if _rim != null:
		_rim.queue_free()
		_rim = null
	if _fire_light != null and is_instance_valid(_fire_light):
		_fire_light.light_volumetric_fog_energy = _fog0
	_fire_light = null
	rig.camera.fov = rig.base_fov


func busy() -> bool:
	return _mode != "idle"


## 일어선 자리(규칙 좌표)와 보는 쪽: 주인공을 똑같이 세울 때 쓴다(일어서는 동작은 발이 제자리다).
func spot(i: int) -> Vector2:
	return men[i]["at"]


## 머리 높이(앉음·무릎 꿇음).
func tall(i: int) -> float:
	return 1.2 if str(men[i]["seat"]) == "knl" else 1.35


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
	_fov0 = rig.camera.fov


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
	var foot := Vector3(at.x, 0.0, at.y)
	if rig.camera.is_position_behind(foot):
		return Rect2()
	var a := rig.camera.unproject_position(foot)
	var b := rig.camera.unproject_position(foot + Vector3(0, tall(i), 0))
	var h := a.y - b.y
	var w := h * 0.85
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
	var home := _home_cam(dt)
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
			_come_near()
			veil = smoothstep(0.0, 0.85, (_t - _far) / LEAVE)
			if _t >= _far + LEAVE:
				_mode = "gone"
				darkened.emit()
	if not active:   # 방금 닿아서 놀기로 넘어갔다(landed를 받은 쪽이 닫음)
		return
	_tick_men(dt)
	_tick_light()


func _place(xf: Transform3D, fov: float) -> void:
	rig.camera.global_transform = xf
	rig.camera.fov = fov


## 고르는 동안의 카메라: 숨 쉬듯 아주 조금 움직이고, 올린 인물 쪽으로 살짝 돈다. 직업 소개를 열면 그 인물 앞으로 간다.
func _home_cam(dt: float) -> Transform3D:
	var want := 0.0
	if hover >= 0 and hover < men.size():
		want = clampf(((men[hover]["at"] as Vector2) - _fire).dot(_r) / 2.3, -1.0, 1.0)
	focus = lerpf(focus, want, 0.04)
	var side := sin(_age * 0.21) * 0.16 + focus * 0.45
	var c := _fire - _b * (float(CAM["back"]) + sin(_age * 0.17) * 0.1) + _r * side
	var aim := _fire + _b * 0.9 + _r * focus * 0.22
	var from := Vector3(c.x, float(CAM["h"]) + sin(_age * 0.26) * 0.03, c.y)
	var to := Vector3(aim.x, float(CAM["aim"]), aim.y)
	if sel >= 0 and sel < men.size():
		var off := float(SEL["side"]) + float((SEL["sit"] as Dictionary).get(str(men[sel]["seat"]), 0.0))
		var at: Vector2 = men[sel]["at"] + _r * off
		var eye := at - _b * float(SEL["back"]) + _r * sin(_age * 0.21) * 0.05
		from = Vector3(eye.x, float(SEL["h"]) + sin(_age * 0.26) * 0.02, eye.y)
		to = Vector3(at.x, float(SEL["aim"]), at.y)
	var k := 1.0 if _eye == Vector3.ZERO else 1.0 - exp(-dt * 4.2)
	_eye = _eye.lerp(from, k)
	_look = _look.lerp(to, k)
	return Transform3D(Basis(), _eye).looking_at(_look, Vector3.UP)


## 고른 인물에게 다가간다. 화면 안쪽 불빛을 등지지 않게 가운데(불) 쪽 옆에서 보고, 일어서는 만큼 눈길이 따라 오른다.
func _come_near() -> Transform3D:
	var at: Vector2 = men[picked]["at"]
	var r := (at - _fire).dot(_r)
	var side := 1.0 if r < 1.0 else -1.0
	var pole := 1.0 if str(men[picked]["kind"]) == "lamp_staff" else 0.0
	var c := at + _r * side * float(NEAR["side"]) - _b * (float(NEAR["front"]) + float(TALL["front"]) * pole)
	var up := smoothstep(0.55, 1.7, _t)
	var drift := smoothstep(0.0, 1.0, _t / (_far + 1.0)) * 0.22    # 멈춰 서지 않고 아주 천천히 더 다가간다
	var p := Vector3(c.x, float(NEAR["h"]) - (1.0 - up) * 0.12, c.y) + Vector3(_b.x, 0.0, _b.y) * drift
	var aim := Vector3(at.x, lerpf(float(NEAR["aim0"]), float(NEAR["aim1"]) + float(TALL["aim"]) * pole, up), at.y)
	var near := Transform3D(Basis(), p).looking_at(aim, Vector3.UP)
	var k := smoothstep(0.0, 1.0, _t / COME)
	var xf := Transform3D(Basis(_cam0.basis.get_rotation_quaternion().slerp(near.basis.get_rotation_quaternion(), k)), _cam0.origin.lerp(near.origin, k))
	_place(xf, lerpf(_fov0, float(NEAR["fov"]), k))
	return xf


## 물러난 몫(0~1).
func _back() -> float:
	return clampf((_t - _far) / FLY, 0.0, 1.0)


## 물러나는 카메라: 처음 자리에서 게임 카메라 자리까지 하나로 이어진 움직임. 닿는 자리는 매 프레임 게임 카메라에게 묻는다.
func _tick_depart() -> void:
	var from := _come_near()
	var u := _back()
	if u <= 0.0:
		return
	var k := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	var to := rig.pose(view.focus_point())
	# 눈높이에서 바로 치솟지 않고 뒤로 먼저 빠졌다가 오른다
	var at := from.origin.lerp(to.origin, k)
	at.y = lerpf(from.origin.y, to.origin.y, pow(k, 1.35))
	var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
	_place(Transform3D(Basis(q), at), lerpf(float(NEAR["fov"]), rig.base_fov, k))
	if u >= 1.0:
		_mode = "gone"
		landed.emit()


## 점등사: 등불을 들어 올리는 동안 밝아지고(lamp), 내려찍는 순간 번쩍한 뒤 놀이로 넘어가며 가라앉는다.
func _tick_lamp(cm: CharacterModel, a: Animation, dt: float) -> void:
	if not a.has_meta("lamp"):
		return
	if _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.78, 0.48)
		_lamp.omni_range = 7.0
		_lamp.omni_attenuation = 1.1
		_lamp.light_volumetric_fog_energy = 0.4
		add_child(_lamp)
	_lamp.global_position = cm.weapon.global_transform * Vector3(0.0, 0.42, 0.0)
	_flare = maxf(_flare - dt * 1.6, 0.0)
	var top := float(a.get_meta("lamp"))
	var e := smoothstep(top - 0.55, top, _t) * 1.1 + _flare * _flare * 2.6
	_lamp.light_energy = e * (1.0 - smoothstep(0.3, 1.0, _back())) * Graphics.light_gain()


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
	var forge := str(FORGE.get(kind, "gs"))
	var place := "knl" if str(s[2]) == "gnd" and forge != "bow" else str(s[2])   # 긴 무기를 짚으려면 땅에 퍼질러 앉지 않고 한 무릎을 세운다
	var clip := "hs_%s_%s" % [place, forge]
	cm.play(clip, 0.0)
	cm.anim.seek(float(s[3]), true)
	var fill := _people_light(WARM, 3.8)
	view.extra_feet.append(cm)
	return {"cid": cid, "kind": kind, "cm": cm, "at": at, "face": ang, "seat": place, "clip": clip,
		"up": cm.anim.get_animation(clip + "_up").length, "fill": fill, "lit": 0.0}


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
	_alone = false
	_pulled = false
	var m: Dictionary = men[i]
	_far = maxf(float(m["up"]) - WATCH, COME + 0.25)
	(m["cm"] as CharacterModel).play(str(m["clip"]) + "_up", 0.22)
	cue.emit("hero/cloth", _over(m))
	cue.emit("hero/gear_rattle", _over(m))


func _over(m: Dictionary) -> Vector3:
	return Vector3(m["at"].x, 1.0, m["at"].y)


func _tick_men(dt: float) -> void:
	for i in men.size():
		var m: Dictionary = men[i]
		var cm: CharacterModel = m["cm"]
		if not is_instance_valid(cm):
			continue
		var on := i == hover or i == picked
		m["lit"] = lerpf(float(m["lit"]), 1.0 if on else 0.0, 1.0 - exp(-dt * 7.0))
		cm.glow_req = float(m["lit"]) * (1.0 - smoothstep(0.6, 1.0, _back()) if _mode == "depart" else 0.55)
		var at: Vector2 = m["at"]
		var from := (_r * (0.9 if (at - _fire).dot(_r) < 0.0 else -0.9) - _b * 1.5)
		var fill: OmniLight3D = m["fill"]
		fill.position = Vector3(at.x + from.x, 1.75, at.y + from.y)
		var e := lerpf(1.5, 2.8, float(m["lit"])) if picked < 0 or i == picked else 0.0
		if _mode == "depart":   # 놀기로 넘어갈 때 갑자기 꺼지지 않게 물러나는 동안 걷는다
			e *= 1.0 - smoothstep(0.2, 0.95, _back())
		fill.light_energy = lerpf(fill.light_energy, e * Graphics.light_gain(), 1.0 - exp(-dt * 6.0))
	if picked >= 0:
		_tick_picked(dt)


## 고른 인물: 대검이 뽑히는 순간 흙이 튀고, 다 일어서면 놀 때와 같은 서기로 잇는다. 나머지는 화면 밖에 나간 뒤에 뺀다.
func _tick_picked(dt: float) -> void:
	var m: Dictionary = men[picked]
	var cm: CharacterModel = m["cm"]
	var a := cm.anim.get_animation(str(m["clip"]) + "_up")
	_tick_lamp(cm, a, dt)
	if not _pulled and a.has_meta("pull") and _t >= float(a.get_meta("pull")):
		_pulled = true
		var tip := cm.weapon.global_transform * Vector3(0.0, 1.62, 0.0)
		tip.y = 0.0
		view.skill_fx._impact.dust(tip, 5, 0.12, 1.1, 0.5, 0.35, Vector3.ZERO, 0.2)
		cue.emit("hero/land_gravel", tip)
		cue.emit("hero/berserker/swing1", _over(m))
	elif not _pulled and a.has_meta("slam") and _t >= float(a.get_meta("slam")):
		_pulled = true
		_flare = 1.0
		var foot := cm.weapon.global_transform * Vector3(0.0, -1.27, 0.0)
		foot.y = 0.0
		view.skill_fx._impact.dust(foot, 7, 0.1, 2.0, 0.7, 0.4, Vector3.ZERO, 0.15)
		cue.emit("hero/land_stone", foot)
		cue.emit("emit/rune_lamp", _over(m))
	if _t >= float(m["up"]):
		cm.locomote(0.0, true)
	if _alone or _mode != "depart":
		return
	var left := 0
	for i in men.size():
		var o: CharacterModel = men[i]["cm"]
		if i != picked and o.visible:
			if _t > 0.3 and not _on_screen(men[i]["at"]) or _t >= COME + 0.1:
				o.visible = false
				(men[i]["fill"] as Node3D).visible = false
				view.extra_feet.erase(o)
			else:
				left += 1
	if left == 0 and _t >= COME:
		_alone = true
		alone.emit()


## 사람 하나가 화면에 조금이라도 걸리나(옆으로 0.9m 여유 — 무기까지).
func _on_screen(at: Vector2) -> bool:
	for r: float in [-0.9, 0.0, 0.9]:
		for h: float in [0.1, 1.0, 2.0]:
			var p := at + _r * r
			if rig.camera.is_position_in_frustum(Vector3(p.x, h, p.y)):
				return true
	return false


func _tick_light() -> void:
	if _fire_light != null and is_instance_valid(_fire_light):
		_fire_light.light_volumetric_fog_energy = _fog0 * 0.25
		_fire_light.shadow_normal_bias = 0.8   # 카메라가 가까워 그림자가 돌에서 떨어져 보인다
	if picked >= 0 and _mode == "depart":
		_rim.light_energy = lerpf(RIM, 0.0, _back()) * Graphics.light_gain()


func _clear_men() -> void:
	for m in men:
		(m["cm"] as Node).queue_free()
		(m["fill"] as Node).queue_free()
	men.clear()
	if view != null:
		view.extra_feet.clear()
