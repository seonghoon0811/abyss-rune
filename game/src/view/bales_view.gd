class_name BalesView
extends Node3D
## 깨다 만 거상 둘레에 흩어진 등짐 셋(FoeRules bales). 짐마다 작은 등이 켜져 있고, 등이 켜진 짐 곁은 그의 손이 비켜 간다.
## 한 번 지켜 준 짐은 넘어져 등이 꺼지고, 나머지 짐의 등은 그가 다시 비켜 줄 때까지 어두워진다. 규칙은 정하지 않는다.

const WARM := Color(1.0, 0.66, 0.30)
const LIT := 1.7

var _id := -1
var _vfx: VfxKit
var _fx: CombatFx
var _rows: Array[Dictionary] = []


func setup(e: Enemy, rule: Dictionary, vfx: VfxKit, fx: CombatFx) -> void:
	_id = e.id
	_vfx = vfx
	_fx = fx
	var kit := EnvKit.new()
	var i := 0
	for p in FoeRules.bales_of(e, rule):
		var spot := Node3D.new()
		spot.position = Vector3(p.x, 0.0, p.y)
		spot.rotation.y = 0.9 + 2.1 * i
		add_child(spot)
		var pack := Node3D.new()
		pack.position.y = 0.42
		pack.scale = Vector3.ONE * 1.35
		spot.add_child(pack)
		for m in RelicLook.dress(kit, "nm_t_bale"):
			var mi := MeshInstance3D.new()
			mi.mesh = m
			pack.add_child(mi)
		var lamp := CharacterModel.gk_model("res://assets/env/lk_lantern.glb", "sooty")
		lamp.position = Vector3(0.62, 0.51, 0.35)   # 등의 원점은 고리다
		spot.add_child(lamp)
		var glow := OmniLight3D.new()
		glow.light_color = WARM
		glow.omni_range = 3.4
		glow.light_energy = LIT
		glow.position = Vector3(0.5, 0.9, 0.35)
		spot.add_child(glow)
		_rows.append({"spot": spot, "pack": pack, "glow": glow, "gone": false})
		i += 1


func owns(id: int) -> bool:
	return id == _id


## 싸움이 새로 시작됐다: 짐 셋이 다시 서 있고 등이 켜진다.
func reset() -> void:
	for r in _rows:
		r["gone"] = false
		var pack := r["pack"] as Node3D
		pack.rotation = Vector3.ZERO
		pack.position.y = 0.42
	light(true)


## 남은 짐의 등을 켜거나 낮춘다(켜짐 = 지금 그 곁이 안전하다).
func light(on: bool) -> void:
	for r in _rows:
		var to := 0.0 if bool(r["gone"]) else (LIT if on else 0.25)
		create_tween().tween_property(r["glow"], ^"light_energy", to, 0.35)


## i번째 짐이 그를 멈춰 세웠다: 짐이 넘어지고 등이 꺼진다.
func spend(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	var r := _rows[i]
	r["gone"] = true
	light(false)
	var pack := r["pack"] as Node3D
	var tw := create_tween().set_parallel()
	tw.tween_property(pack, ^"rotation:x", 1.35, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(pack, ^"position:y", 0.30, 0.42)
	var at := (r["spot"] as Node3D).global_position
	_fx.shock(at + Vector3(0.0, 0.08, 0.0), 2.0, 0.5, WARM)
	_vfx.sparks(at + Vector3(0.0, 0.7, 0.0), Vector3.UP, WARM, 14, 3.0, 70.0, 0.5, 0.5, 9.0)
