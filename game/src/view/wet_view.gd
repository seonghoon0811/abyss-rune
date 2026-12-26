class_name WetView
extends Node3D
## 불 끄는 마딘의 물이 땅에 남기는 것(FoeRules wet, g1.3.783): 물자루가 터진 자리의 젖은 땅과, 거기 굴러든 장작이 꺼지며 솟는 김.

const PATCH := preload("res://src/view/shaders/wet_patch.gdshader")
const PUFF := preload("res://assets/fx/smoke_puff.png")
const SMOKE := preload("res://src/view/shaders/fx_smoke.gdshader")
const PUFFS := 16
const STEAM := Color(0.80, 0.86, 0.92)
const OVER := 1.35                 ## 판정보다 넉넉한 판(가장자리는 셰이더가 끊는다)

var _vfx: VfxKit
var _fx: CombatFx
var _patches := {}                 ## 번호 → 판
static var _puff: ShaderMaterial


func setup(vfx: VfxKit, fx: CombatFx) -> void:
	_vfx = vfx
	_fx = fx


func soak(n: int, at: Vector2, r: float, life: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = PATCH
	mat.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	mat.set_shader_parameter(&"wet", 0.0)
	mat.set_shader_parameter(&"seed", n * 3.7)
	mat.set_shader_parameter(&"reach", r * OVER)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * r * OVER * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(at.x, 0.03, at.y)
	add_child(mi)
	_patches[n] = mi
	var tw := mi.create_tween()
	tw.tween_property(mat, ^"shader_parameter/wet", 1.0, 0.18)
	tw.tween_property(mat, ^"shader_parameter/wet", 0.35, maxf(life - 0.18, 0.1))
	_vfx.sparks(Vector3(at.x, 0.15, at.y), Vector3.UP, Color(0.62, 0.72, 0.84), 22, 4.6, 78.0, 0.30, 0.45, 13.0)


func dry(n: int) -> void:
	if not is_instance_valid(_patches.get(n)):
		return
	var mi: MeshInstance3D = _patches[n]
	_patches.erase(n)
	var tw := mi.create_tween()
	tw.tween_property(mi.material_override, ^"shader_parameter/wet", 0.0, 0.8)
	tw.tween_callback(mi.queue_free)


## 구르던 장작이 꺼졌다: 불티가 튀고 흰 김이 한꺼번에 솟는다.
func hiss(at: Vector2) -> void:
	var p := Vector3(at.x, 0.3, at.y)
	_vfx.sparks(p, Vector3.UP, Color(1.0, 0.62, 0.28), 24, 5.0, 70.0, 0.4, 0.45, 9.0)
	_fx.shock(Vector3(at.x, 0.08, at.y), 1.9, 0.4, STEAM)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _puff_mesh()
	mm.instance_count = PUFFS
	var cloud := MultiMeshInstance3D.new()
	cloud.multimesh = mm
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.position = p
	cloud.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 8, 8))
	add_child(cloud)
	var puffs: Array[Dictionary] = []
	for i in PUFFS:   # 먼저 옆으로 퍼지는 낮은 김, 뒤이어 솟는 기둥
		var a := TAU * i / float(PUFFS) * 3.0 + randf_range(-0.3, 0.3)
		var rise := i >= PUFFS / 2
		var out := Vector3(cos(a), 0.0, sin(a)) * (randf_range(0.3, 0.7) if rise else randf_range(0.9, 1.7))
		puffs.append({"v": out + Vector3.UP * (randf_range(1.6, 3.2) if rise else 0.35), "wait": randf_range(0.0, 0.5) if rise else 0.0,
			"life": randf_range(1.1, 1.8), "size": randf_range(1.8, 2.7), "rot": randf_range(-PI, PI), "flip": 1.0 if i % 2 == 0 else -1.0})
	var step := func(t: float) -> void:
		for i in PUFFS:
			var u: Dictionary = puffs[i]
			var f := clampf((t - float(u["wait"])) / float(u["life"]), 0.0, 1.0)
			var gone := f <= 0.0 or f >= 1.0
			var size := 0.0 if gone else lerpf(1.1, float(u["size"]), 1.0 - pow(1.0 - f, 2.2))
			var go := (1.0 - exp(-2.0 * f * float(u["life"]))) / 2.0   # 공기에 막혀 느려진다
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), (u["v"] as Vector3) * go * 1.4))
			mm.set_instance_color(i, Color(1.0, 1.0, 1.0, 0.0 if gone else 0.24 * smoothstep(0.0, 0.08, f) * (1.0 - smoothstep(0.45, 1.0, f))))
			mm.set_instance_custom_data(i, Color(0.30 + 0.70 * f, float(u["rot"]) + f * 0.4, 0.9 * pow(maxf(1.0 - f * 3.0, 0.0), 2.0), float(u["flip"])))
	step.call(0.0)
	var tw := cloud.create_tween()
	tw.tween_method(step, 0.0, 2.4, 2.4)
	tw.tween_callback(cloud.queue_free)


static func _puff_mesh() -> QuadMesh:
	if _puff == null:
		_puff = ShaderMaterial.new()
		_puff.shader = SMOKE
		_puff.set_shader_parameter(&"atlas", PUFF)
		_puff.set_shader_parameter(&"wisp_tex", RelicLook.NOISE)
		_puff.set_shader_parameter(&"local", 0.35)
		_puff.set_shader_parameter(&"lit_col", Color(0.70, 0.76, 0.82))
		_puff.set_shader_parameter(&"shade_col", Color(0.24, 0.27, 0.31))
	var quad := QuadMesh.new()
	quad.material = _puff
	return quad
