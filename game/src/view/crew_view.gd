class_name CrewView
extends Node3D
## 프롤로그 길동무의 몸(g1.3.366, PrologueTale.crew를 그림). 자리·몸짓은 규칙 쪽이 정하고 여기서는 부드럽게 따라 그린다.
##  - 등은 그란이 든다: 켜져 있는 동안 그 둘레가 밝고, 꺼지면 내 둘레만 겨우 보인다. 받아 든 뒤부터 내 허리에 달린다(불은 야영지에서 붙는다).

const WICK := 0.42                    ## 꺼진 등 심지에 남은 불씨: 길동무 둘레와 발밑 길은 읽힌다(성훈 님 12-23 「어두움의 조절」)
const LAMP_RANGE := 13.0
const LAMP_ENERGY := 2.6
const SACK_COLOR := Color(0.55, 0.78, 1.0)   ## 뽑힌 룬의 빛
const CART_K := 0.78                  ## 수레 모델 배율
const CART_BACK := true               ## 채가 앞(+x)으로 오게 돌려 놓는다
const DIM := 0.5                      ## 불 켜진 내 등이 없는 동안 내 둘레 밝기(0이면 싸울 수 없다)
const LAYER := 1 << 7                  ## 길동무 층: 사람만 비추는 빛(FILL)이 땅과 풀은 건드리지 않게
const FILL := 4.5                      ## 등이 꺼진 뒤 길동무 몸에만 닿는 빛 — 들판은 어두운 채로 사람만 읽힌다(코디 12-23)
const FILL_COLOR := Color(0.78, 0.84, 0.95)
## 길동무마다 걸음새(LifeMoves.GAITS [갈래, 몇째])와 서 있는 자세
const WAY := {"gran": ["man", 2, "l_stand_calm"], "holen": ["big", 0, "l_wait_big"], "yura": ["woman", 1, "l_listen"],
	"pale": ["young", 1, "l_scared"], "hamel": ["hurt", 0, "l_wait_big"], "rie": ["woman", 1, "l_cold"], "toban": ["hurt", 0, "l_stand_calm"],
	"gatekeeper": ["woman", 2, "l_idle_b"]}

var view: WorldView
var _roll := 0.0
var _men: Dictionary = {}              ## 사람 → {cm, light, act}
var _ambush: AmbushView            ## 징발군이 지나간 자리들(서쪽 길에 있는 동안)
var _march_at := 0.0
var _march: MarchView              ## 지나가는 군대
var _cart: Node3D                  ## 되찾은 수레
var _tube: Node3D                  ## 팔에 꽂힌 유리 대롱


func has(who: String) -> bool:
	return _men.has(who)


func head(who: String) -> Vector3:
	var m: Dictionary = _men[who]
	return (m["cm"] as Node3D).position + Vector3(0, 1.3 if str(m["act"]) == "tied" else 2.0, 0)


## 내 등불의 밝기 배수: 프롤로그 동안은 불 켜진 등이 없다.
func lamp_k() -> float:
	return DIM if view.world.tale.running() and not view.world.tale.lit else (0.8 if Prologue.active(view.world) else 1.0)


func tick(dt: float) -> void:
	if view.map_view == null:   # 아직 지도를 짓는 중
		return
	if (view.world.map.id == Prologue.MAP) != (_ambush != null):
		if _ambush != null:
			_ambush.queue_free()
			_ambush = null
		else:
			_ambush = AmbushView.new()
			add_child(_ambush)
	if _ambush != null:
		_ambush.eye = view.player_view.position
		_ambush.cast = mini(1, view.graphics.fire_shadows())
	var tale := view.world.tale
	var on := tale.running()
	view.map_view.away = "gatekeeper" if on and tale.stands_in("gatekeeper") else ""
	view.player_view.model.belt_lantern(not on or tale.tossed, not on or tale.lit)
	for who: String in _men.keys():
		if not tale.crew.has(who):
			_free(who)
			_men.erase(who)
	_show_cart(tale.cart if on else {}, dt)
	_hold_tube()
	if is_instance_valid(_march):
		_march.tick(maxf(0.0, view.world.time - _march_at))
		_march_at = view.world.time
	if not on:
		return
	for who: String in tale.crew:
		var p: Dictionary = tale.crew[who]
		if not _men.has(who):
			_men[who] = _make(who, p)
		_pose(_men[who], p, dt)
		var fl: OmniLight3D = _men[who]["fill"]
		var body: Vector3 = (_men[who]["cm"] as Node3D).position
		var side := view.camera.global_basis.z   # 보는 쪽 위에서 비춰야 머리와 옷이 읽힌다
		fl.position = body + Vector3(side.x, 0.0, side.z).normalized() * 1.5 + Vector3(0, 2.6, 0)
		fl.light_energy = move_toward(fl.light_energy, FILL * gain() * (0.35 if tale.lit else 1.0), dt * 4.0)
	if _men.has("gran"):
		var gl: OmniLight3D = _men["gran"]["light"]
		var burning := tale.lit and not tale.tossed
		gl.light_energy = move_toward(gl.light_energy, LAMP_ENERGY * gain() * (0.0 if tale.tossed else (1.0 if burning else WICK)), dt * (LAMP_ENERGY * gain() / 3.5 if view.hide_player else 6.0))   # 캐릭터 고르는 불가에서 넘어올 때는 천천히 밝아진다
		(_men["gran"]["cm"] as CharacterModel).hand_lantern(not tale.tossed, burning)


## 길동무와 습격 자리의 바닥 그림자: 지도 사람(MapView.npcs)이 아니라서 빠져 있었다(성훈 님 12-23 「왜 다른 인물들은 그림자가 없냐」).
func shade(s: ContactShadows) -> void:
	for who: String in _men:
		var cm: CharacterModel = _men[who]["cm"]
		if not cm.is_visible_in_tree():
			continue
		s.add(-cm.get_instance_id(), cm.foot(), cm.global_position.y, 0.42)
	if _ambush != null:
		_ambush.shade(s)
	if is_instance_valid(_march):
		_march.shade(s)
	if _cart != null:
		var f := _cart.global_basis.x
		s.add(-90, _cart.position, 0.0, 1.0, 0.8, Vector2(f.x, f.z) * 0.7)


## 누운 몸: 골반과 머리 사이를 따라 길게 깐다.
static func shade_lying(s: ContactShadows, cm: CharacterModel) -> void:
	var sk := cm.skeleton
	var hips := maxi(sk.find_bone("pelvis"), sk.find_bone("hips"))
	var top := maxi(sk.find_bone("head"), sk.find_bone("Head"))
	if hips < 0 or top < 0:
		s.add(-cm.get_instance_id(), cm.foot(), cm.global_position.y, 0.5)
		return
	var a := sk.global_transform * sk.get_bone_global_pose(hips).origin
	var b := sk.global_transform * sk.get_bone_global_pose(top).origin
	var y := cm.global_position.y
	s.add(-cm.get_instance_id(), Vector3(a.x, y, a.z), y, 0.38, 0.9, Vector2(b.x - a.x, b.z - a.z) * 0.6)


## 내가 켠 불: 사람들 그림자가 이 불의 반대쪽으로 눕는다.
func fires() -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for who: String in _men:
		out.append(_men[who]["light"])
	if _ambush != null:
		out.append_array(_ambush.fires())
	if is_instance_valid(_march):
		out.append_array(_march.fires())
	return out


func on_event(e: Dictionary) -> void:
	if e["kind"] == &"map_loaded":
		for who: String in _men:
			_free(who)
		_men.clear()
		if is_instance_valid(_march):
			_march.queue_free()
	elif e["kind"] == &"pro_cue":
		match str(e["what"]):
			"march":
				_march = MarchView.new()
				_march.terrain = view.map_view.terrain
				_march.way = e["way"]
				_march.shadows = view.graphics.fire_shadows()
				_march_at = view.world.time
				add_child(_march)
			"prick":
				_stick_tube()
			"pluck":
				if _tube != null:
					_tube.queue_free()
					_tube = null


## 되찾은 수레: 자리와 방향은 규칙이 정하고, 구르는 동안 조금 흔들린다.
func _show_cart(c: Dictionary, dt: float) -> void:
	if c.is_empty():
		if _cart != null:
			_cart.queue_free()
			_cart = null
		return
	if _cart == null:
		_cart = Node3D.new()
		var m := (load("res://assets/env/merchant_wagon.glb") as PackedScene).instantiate() as Node3D
		m.scale = Vector3.ONE * CART_K
		m.position = Vector3(0.8 * CART_K, 0.0, 0.0)
		m.rotation.y = PI if CART_BACK else 0.0
		_cart.add_child(m)
		add_child(_cart)
		_cart.position = Vector3(c["pos"].x, 0.0, c["pos"].y)
		_cart.rotation.y = -float(c["face"])
	var to := Vector3(c["pos"].x, 0.0, c["pos"].y)
	_cart.position = to if _cart.position.distance_to(to) > 6.0 else _cart.position.lerp(to, 1.0 - exp(-dt * 14.0))
	_cart.rotation.y = lerp_angle(_cart.rotation.y, -float(c["face"]), 1.0 - exp(-dt * 8.0))
	_roll += float(c["v"]) * dt
	_cart.rotation.z = sin(_roll * 2.3) * 0.012
	_cart.rotation.x = sin(_roll * 1.7 + 1.0) * 0.014


## 유리 대롱: 왼 팔뚝에 꽂혀 옅은 빛이 차오른다.
func _stick_tube() -> void:
	_tube = Node3D.new()
	add_child(_tube)
	var glass := AmbushView.rod(0.028, 0.34, Vector3.ZERO, Color(0.62, 0.8, 1.0), true)
	var mat := glass.material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.74, 1.0)
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 0.15
	_tube.add_child(glass)
	_tube.add_child(AmbushView.rod(0.036, 0.06, Vector3(0, 0.18, 0), Color(0.16, 0.14, 0.12), true))
	_tube.add_child(AmbushView.rod(0.012, 0.16, Vector3(0, -0.22, 0), Color(0.3, 0.29, 0.28), true))
	var l := OmniLight3D.new()
	l.light_color = SACK_COLOR
	l.light_energy = 1.4 * gain()
	l.omni_range = 3.0
	l.shadow_enabled = false
	_tube.add_child(l)
	_hold_tube()


func _hold_tube() -> void:
	if _tube == null:
		return
	var sk := view.player_view.model.skeleton
	var a := sk.find_bone("lowerarm_l")
	var b := sk.find_bone("hand_l")
	if a < 0 or b < 0:
		return
	var pa := sk.global_transform * sk.get_bone_global_pose(a).origin
	var pb := sk.global_transform * sk.get_bone_global_pose(b).origin
	_tube.global_position = pa.lerp(pb, 0.45) + Vector3(0, 0.24, 0)
	_tube.rotation = Vector3(0.35, 0.0, 0.3)


func _free(who: String) -> void:
	(_men[who]["cm"] as Node3D).queue_free()
	(_men[who]["fill"] as Node3D).queue_free()


## 머리 위 이름 [{name, head, down}](말풍선 Speech가 그림): 넷 가운데 누가 남았는지 알아보게.
func names() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if Prologue.active(view.world):
		for who: String in _men:
			out.append({"who": who, "name": _men[who]["name"], "head": head(who), "down": false})
	return out


static func gain() -> float:
	return Graphics.light_gain() * WorldView.LANTERN_FP_GAIN


func _make(who: String, p: Dictionary) -> Dictionary:
	var pr: Dictionary = (view.world.tale.cfg["cast"][who] as Dictionary).duplicate()
	pr["at"] = [p["pos"].x, p["pos"].y]
	var cm := MapView.dress(pr, self)
	var l := OmniLight3D.new()
	l.light_color = WorldView.LANTERN_COLOR
	l.omni_range = LAMP_RANGE
	l.omni_attenuation = 0.9
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.position = Vector3(0.45, 1.0, 0.0)
	l.visible = who == "gran"
	cm.add_child(l)
	cm.set_layers(CharacterModel.ACTOR_LAYER | LAYER)
	var f := OmniLight3D.new()
	f.light_cull_mask = LAYER
	f.light_color = FILL_COLOR
	f.light_energy = 0.0
	f.omni_range = 4.2
	f.omni_attenuation = 0.6
	f.light_specular = 0.2
	f.light_volumetric_fog_energy = 0.0
	f.shadow_enabled = false
	add_child(f)
	var way: Array = WAY.get(who, ["man", 0, "idle"])
	return {"cm": cm, "light": l, "fill": f, "act": "", "name": str(pr["name"]),
		"v": 0.0, "kind": way[0], "pick": way[1], "stand": way[2]}


func _pose(m: Dictionary, p: Dictionary, dt: float) -> void:
	var cm: CharacterModel = m["cm"]
	var to := Vector3(p["pos"].x, 0.0, p["pos"].y)
	cm.position = to if cm.position.distance_to(to) > 6.0 else cm.position.lerp(to, 1.0 - exp(-dt * 18.0))
	var act := str(p["act"])
	# 규칙이 정한 속도는 뚝뚝 바뀐다(멈춤 0 ↔ 출발 1.6) → 눈에 보이는 걸음은 부드럽게 따라간다
	var v := lerpf(float(m["v"]), float(p["speed"]), 1.0 - exp(-dt * (5.0 if float(p["speed"]) > 0.0 else 9.0)))
	m["v"] = v
	if v <= 0.35 and act != "tied":
		if LifeMoves.turn(cm, m["kind"], int(m["pick"]), -float(p["face"]), dt):
			m["act"] = act
			return
	else:
		cm.rotation.y = lerp_angle(cm.rotation.y, -float(p["face"]), 1.0 - exp(-dt * 9.0))
	var clip := str(m["stand"])
	var speed := 1.0
	var blend := 0.3
	if act == "tied":
		clip = "sit_ground"
	elif act == "rest" and v <= 0.35:   # 불가에 서서 쉼
		clip = "l_cold" if m["kind"] == "young" else str(m["stand"])
	elif v > 0.35:
		var g := LifeMoves.gait(m["kind"], int(m["pick"]), v / cm.scale.x, cm.current)
		if CharacterModel.stride(cm.current) > 0.0:   # 걷다 뛰면 내딛던 발을 잇는다
			m["act"] = act
			cm.play_gait(g[0], 0.22, g[1], 0.0, true)
			cm.pace(g[1])
			return
		clip = g[0]
		speed = g[1]
		blend = 0.22
	m["act"] = act
	cm.play(clip, blend, speed)

