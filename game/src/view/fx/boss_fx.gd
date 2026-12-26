class_name BossFx
extends Node3D
## 보스 기술마다 다른 이펙트(g1.3.144, 성훈 님 12-21 21:10 「보스가 쓰는 패턴에 따른 이펙트가 없어 — 영상으로 보면 붕쯔붕쯔」).
## g1.3.141까지는 기술 22종이 모두 같은 연출 다섯(slam·ring·erupt·rush·swipe — 땅 충격 고리·먼지)을 나눠 썼다.
## 이제 balance boss.moves.<기술>.strikes[].fx 이름마다 그 기술만의 모습이 있다:
##   묘역  bone(뼈 창이 줄지어 솟음) · soul(망자의 넋 기둥 + 남는 넋불) · bell(종소리 넋 물결 두 겹) · grave(부르기 — 무덤 넋 기둥)
##   광산  chain(사슬 갈고리가 날아갔다 감김) · cart(광차 — 쇳불꽃·먼지 줄) · rock(낙석 — 예고 동안 돌이 떨어짐) · blast(폭약 — 던진 심지 → 불 폭발 → 남는 불길)
##   공방  rune_beam(룬 빛줄기) · rune_burst(룬 문양 원 + 빛기둥) · rune_ring(호박빛 고리 물결) · rune_cross(땅에 새긴 빛줄)
##   속삭이는 균열  void(공허 웅덩이 — 검은 자줏빛 불) · tendril(촉수 가시) · gaze(심연의 눈길 — 자줏빛 기둥·고리) · brood(새끼 부르기) · void_slash
##   결정 균열  crystal(결정 가시) · shard(결정 파편 줄) · burrow(파고든 자리 결정 고리) · prison(결정 감옥 벽) · shatter(감옥 깨짐)
## 예고(enemy_tele) 때 미리 보이는 것: 낙석(떨어지는 돌), 폭약(던진 심지). 바닥이 변하는 모습은 TelegraphFx(g1.3.215).
## 모양은 모두 이 노드가 그 자리에서 짓는다(메시 = 원뿔·원기둥·판, 재질은 종류마다 하나를 같이 씀). 불은 FireFx 묶음.

const CHUNKS: PackedScene = preload("res://assets/fx/slab_chunks.glb")   ## 깨진 돌 덩어리(tools/fx/build_slabs.py)
const ROCK_ALB: Texture2D = preload("res://assets/textures/cliff_rock_diff.jpg")   # 돌에 흙길 그림을 입혀 고깃덩이처럼 붉게 보였다(g1.3.810)
const ROCK_NOR: Texture2D = preload("res://assets/textures/cliff_rock_nor.jpg")

const COL_SOUL := Color(0.62, 1.0, 0.8)
const COL_RUNE := Color(1.0, 0.66, 0.24)
const COL_VOID := Color(0.62, 0.3, 0.95)
const COL_CRYSTAL := Color(0.45, 0.85, 1.0)
const COL_SHADE := Color(0.20, 0.17, 0.22)
const COL_BLAZE := Color(1.0, 0.40, 0.10)   ## 기름과 재 밑에서 붙는 불
const COL_STEAM := Color(0.55, 0.545, 0.53)
const COL_FIRE := Color(1.0, 0.5, 0.15)

const BREATH: Shader = preload("res://src/view/shaders/boss_breath.gdshader")
const BREATH_NOISE: Texture2D = preload("res://assets/textures/noise_rg.png")
const WATER: Shader = preload("res://src/view/shaders/water_burst.gdshader")
const COL_WATER := Color(0.42, 0.48, 0.50)
const MURKY := {"rust_mother": Color(0.40, 0.23, 0.13), "oil": Color(0.13, 0.105, 0.085)}   ## 물이 아닌 것이 섞인 몸과 땅
var body := ""   ## 지금 치는 몸의 종류(녹의 어미의 물은 녹물이다)
var tone := COL_RUNE   ## 지금 치는 몸이 쏟는 힘의 빛깔(그늘 사제의 줄기가 호박빛 자국을 남기지 않게, g1.3.867)
var impact: GroundImpact        ## 먼지·패인 땅(CombatFx.impact)
var combat: CombatFx            ## 충격 고리·불꽃·땅 갈라짐

var _spike_mesh: Dictionary = {}     ## 종류 → 가시 메시(SpikeMesh)
var _mats: Dictionary = {}           ## 종류 → 재질
var _rock_meshes: Array[Mesh] = []
var _quad: QuadMesh
var _plane: PlaneMesh
var _tube: CylinderMesh
var _beam_tex: GradientTexture2D
var _disc_tex: GradientTexture2D
var _pillar_tex: Texture2D
var _link_mesh: TorusMesh
var _items: Array[Dictionary] = []   ## 살아 있는 조각: {node, kind, t, life, ...}
var _rng := RandomNumberGenerator.new()
const N_CHAR := 16
const CHAR_TIME := 3.6
var _chars: Array[Dictionary] = []   ## 불이 지나간 땅: {d: Decal, t: 0부터 흐른 시간(−1 = 쉼)}
var _char_i := 0


func _ready() -> void:
	_rng.seed = 7
	_quad = QuadMesh.new()
	_quad.size = Vector2(1, 1)
	_plane = PlaneMesh.new()
	_plane.size = Vector2(1, 1)
	_tube = CylinderMesh.new()
	_tube.top_radius = 1.0
	_tube.bottom_radius = 1.0
	_tube.height = 1.0
	_tube.cap_top = false
	_tube.cap_bottom = false
	_tube.radial_segments = 20
	_tube.rings = 1
	_link_mesh = TorusMesh.new()
	_link_mesh.inner_radius = 0.045
	_link_mesh.outer_radius = 0.12
	_link_mesh.rings = 8
	_link_mesh.ring_segments = 6
	_beam_tex = _grad_tex(false, [0.0, 0.42, 0.5, 0.58, 1.0], [0.0, 0.55, 1.0, 0.55, 0.0])
	_disc_tex = _grad_tex(true, [0.0, 0.16, 0.45, 1.0], [1.0, 0.5, 0.12, 0.0])   # 불씨 한 알: 고르게 밝은 원은 노란 공으로 보였다(g1.3.900)
	_pillar_tex = _pillar_image()
	for k: String in SpikeMesh.PROFILE.keys() + ["shade", "leg"]:   # 뼈 창·결정 기둥·촉수(g1.3.215: 원뿔 → 제 모양)
		_spike_mesh[k] = SpikeMesh.mesh(k)
		_mats[k] = SpikeMesh.material(k)
	var chunks := CHUNKS.instantiate()
	for c: Node in chunks.find_children("*", "MeshInstance3D", true, false):
		var cm := (c as MeshInstance3D).mesh
		_rock_meshes.append(cm)
	chunks.free()
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = ROCK_ALB
	rock.normal_enabled = true
	rock.normal_texture = ROCK_NOR
	rock.uv1_triplanar = true
	rock.albedo_color = Color(0.60, 0.58, 0.56)
	rock.roughness = 0.95
	rock.uv1_scale = Vector3(0.6, 0.6, 0.6)
	_mats["rock"] = rock
	var chip := SpikeMesh.material("crystal").duplicate() as ShaderMaterial   # 튀는 조각은 구른다(g1.3.976)
	chip.set_shader_parameter(&"tumble", 1.3)
	_mats["chip"] = chip
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.19, 0.18)
	iron.metallic = 0.85
	iron.roughness = 0.4
	_mats["iron"] = iron
	var stick := StandardMaterial3D.new()
	stick.albedo_color = Color(0.55, 0.13, 0.08)
	stick.roughness = 0.7
	_mats["stick"] = stick
	for i in N_CHAR:   # 싸움 도중에 만들면 데칼 그림판이 다시 짜인다: 미리 만들어 둔다
		var d := Decal.new()
		d.visible = false
		d.texture_albedo = RuneFx.MARKS["scorch"][0]
		d.texture_emission = RuneFx.MARKS["scorch"][1]
		d.cull_mask = 0xFFFFF & ~(CharacterModel.ACTOR_LAYER | CharacterModel.HERO_LAYER)
		d.normal_fade = 0.35
		d.upper_fade = 0.25
		d.lower_fade = 0.25
		add_child(d)
		_chars.append({"d": d, "t": -1.0})


## 셰이더 미리 그리기용 견본(조각 재질마다 하나 — 첫 기술 때 멈칫하지 않게). 보이게 만들어 돌려준다.
func warm_nodes() -> Array[Node]:
	var out: Array[Node] = []
	for k: String in ["bone", "crystal", "tendril", "shade", "leg"]:
		var mi := MeshInstance3D.new()
		mi.mesh = _spike_mesh[k]
		mi.material_override = _mats[k]
		add_child(mi)
		out.append(mi)
	for k: String in ["rock", "iron", "stick"]:
		var mi := MeshInstance3D.new()
		mi.mesh = _quad
		mi.material_override = _mats[k]
		add_child(mi)
		out.append(mi)
	var w := MeshInstance3D.new()
	w.mesh = _quad
	w.material_override = _water_mat(COL_WATER)
	add_child(w)
	out.append(w)
	var g := _glow_node(_plane, _disc_tex, COL_RUNE)
	add_child(g)
	out.append(g)
	var b := _breath(1, _plane, COL_RUNE)
	add_child(b)
	out.append(b)
	return out


# ───────────────────────────── 들머리: 예고 때 · 판정 때 ─────────────────────────────

## 예고가 뜰 때(enemy_tele): 판정까지 delay초. 미리 보여야 읽히는 기술만.
func pre(o: Dictionary, delay: float) -> void:
	if bool(o.get("lingering", false)) or o.has("sky") or o.has("under") or o.has("toss"):   # 날아가는 물건은 TossFx가, 닿는 길이 따로 있으면 ReachFx가 그린다
		return
	var c: Vector2 = o["center"]
	var from: Vector2 = o.get("from", c)
	match str(o.get("fx", "")):
		"rock":
			if str(o.get("shape", "")) == "ring":
				_falling_ring(Vector3(c.x, 0, c.y), float(o.get("r0", 0.0)), float(o["r"]), delay)
			else:
				_falling_rock(Vector3(c.x, 0, c.y), float(o.get("r", 1.6)), delay)
		"blast":
			if not o.has("stick"):   # 폭약을 던지는 기술만(빛·불·벌레가 터지는 기술에도 붉은 막대가 날아갔다, g1.3.748)
				return
			_thrown_stick(Vector3(from.x, 1.6, from.y), Vector3(c.x, 0.05, c.y), delay, float(o.get("land", delay * 0.55)))
		# 룬 빛줄기 겨냥선·넋·공허·결정 바닥 빛은 TelegraphFx의 재질 바닥이 대신함(g1.3.215)


## 판정 순간(boss_strike). 모르는 이름이면 false(옛 연출이 맡음).
func strike(o: Dictionary) -> bool:
	var c: Vector2 = o["center"]
	var at := Vector3(c.x, 0.0, c.y)
	var d: Vector2 = o["dir"]
	var fwd := Vector3(d.x, 0, d.y).normalized()
	var length := float(o.get("length", 8.0))
	var r := float(o.get("r", 2.0))
	var again := bool(o.get("lingering", false))   # 남는 장판의 다음 틱
	var from: Vector2 = o.get("from", c)
	match str(o.get("fx", "")):
		# ── 묘역 ──
		"bone":
			_spike_line("bone", at, fwd, length, 0.9, 1.3, 0.05)
			_dust_line(at, fwd, length, 6)
		"soul":
			if again:
				return true   # 바닥은 TelegraphFx의 남는 장판이 뛴다(g1.3.215)
			_souls(at, 5, 0.0, r * 0.6, 0.0, 0.9)
			_disc(at + Vector3(0, 0.04, 0), r, COL_SOUL, 0.0, 0.45, false, 0.5)
			_spike_ring("bone", at, r * 0.75, 7, 0.5, 0.8)
			if impact != null:
				impact.dust(at, 6, r * 0.5, 2.2, 1.2, 0.4, Vector3.UP, 0.2)
		"bell":
			combat.shock(at + Vector3(0, 0.12, 0), r, 0.55, COL_SOUL)
			combat.shock(at + Vector3(0, 0.12, 0), r * 0.75, 0.45, Color(0.85, 1.0, 0.9), 0.1)
			combat.shock(at + Vector3(0, 0.12, 0), r * 1.15, 0.7, Color(0.4, 0.75, 0.6), 0.22)
			_souls(at, 12, r * 0.3, r * 0.5, r * 0.45, 1.1)   # 종소리에 떠밀려 나간다
			_ring_dust(at, r * 0.8, 16)
		"grave":
			_souls(at, 14, r * 0.35, r * 1.0, 0.0, 1.2)
			_disc(at + Vector3(0, 0.04, 0), r * 1.2, COL_SOUL, 0.0, 0.9, false, 0.7)
			_spike_ring("bone", at, r * 0.9, 9, 0.6, 1.0)
		"chainlash":   # 문지기의 사슬이 바닥을 친다(사슬 자체는 GatekeeperView)
			_sparks_line(at, fwd, length, COL_FIRE)
			_dust_line(at + fwd * 1.5, fwd, length - 1.5, 9)
			if impact != null:
				impact.scuff(at + fwd * length * 0.55, d, length * 0.4)
		"chainsweep":
			for i in 5:
				var a := deg_to_rad(lerpf(-0.45, 0.45, i / 4.0) * float(o.get("angle", 90.0)))
				if impact != null:
					impact.dust(at + fwd.rotated(Vector3.UP, a) * length * 0.82, 2, 0.5, 2.0, 1.2, 0.4, fwd.rotated(Vector3.UP, a + 1.4))
		"crack":   # 석판이 찍은 자리에서 돌바닥이 갈라져 나간다
			if str(o["shape"]) == "circle":   # 둥근 자리는 그 안에서만 갈라진다(전에는 앞으로 8m까지 금이 갔다, g1.3.843)
				combat.fissure(at - fwd * r * 0.85 + Vector3(0, 0.05, 0), at + fwd * r * 0.85 + Vector3(0, 0.05, 0), 0.4, false)
				for i in 4:
					var out := fwd.rotated(Vector3.UP, TAU * (float(i) + _rng.randf_range(0.2, 0.8)) / 4.0)
					_heave(at + out * r * _rng.randf_range(0.35, 0.6), out, 0.02 * float(i))
				_dust_line(at - fwd * r * 0.5, fwd, r, 4)
				return true
			var wide := float(o.get("width", 1.6))
			var rows := clampi(roundi(wide / 2.3), 1, 3)   # 넓은 자리(시엔의 반쪽)는 나란히 여러 줄로 갈라진다
			for i in rows:
				var off := fwd.rotated(Vector3.UP, PI * 0.5) * wide * ((float(i) + 0.5) / float(rows) - 0.5)
				combat.fissure(at + off + Vector3(0, 0.05, 0), at + off + fwd * length + Vector3(0, 0.05, 0), 0.5, false)
				var many := clampi(roundi((length - 1.5) / 0.85), 3, 14)
				for k in many:   # 금을 따라 바닥 조각이 번갈아 들린다(전에는 흰 뼈 가시가 솟았다, g1.3.843)
					var out := fwd.rotated(Vector3.UP, PI * (0.5 if k % 2 == 0 else -0.5))
					_heave(at + off + fwd * (1.5 + (length - 1.5) * (float(k) + 0.5) / float(many)) + out * _rng.randf_range(0.2, 0.5), out, 0.025 * float(k))
				_dust_line(at + off + fwd * 2.0, fwd, length - 2.0, 8)
		# ── 광산 ──
		"chain":
			_chain(Vector3(from.x, 1.1, from.y), fwd, length)
		"cart":
			_sparks_line(at, fwd, length, COL_FIRE)
			_dust_line(at, fwd, length, 9)
			if impact != null:
				impact.scuff(at + fwd * length * 0.5, d, length * 0.4)
		"rock":
			combat.spark(at + Vector3(0, 0.4, 0), Vector2.ZERO, false)
			if impact != null and str(o["shape"]) == "ring":     # 먼지도 돌이 떨어진 띠에서만
				var band := (float(o.get("r0", 0.0)) + r) * 0.5
				for i in 6:
					var a := TAU * (float(i) + 0.3) / 6.0
					impact.dust(at + Vector3(cos(a), 0, sin(a)) * band, 3, (r - float(o.get("r0", 0.0))) * 0.35, 2.4, 1.5, 0.6, Vector3.UP, 0.0)
			elif impact != null:
				impact.dust(at, 7, r * 0.6, 2.4, 1.5, 0.6, Vector3.UP, 0.0)
		"blast":
			if again or str(o["shape"]) == "line":   # 줄지어 터지는 것은 BodyFx
				return true
			if str(o["shape"]) in ["ring", "cone"]:   # 가운데가 아니라 맞는 띠에서 터진다(g1.3.912)
				_flames(o, at, fwd, COL_BLAZE, 0.6)
				for spot: Vector3 in _spots(o, fwd, 0.12, 4, 8):
					combat.spark(at + spot + Vector3(0, 0.4, 0), Vector2.ZERO, false)
					if impact != null:
						impact.dust(at + spot, 1, 0.5, 3.0, 1.5, 0.5, Vector3.UP, 0.4)
				return true
			combat.spark(at + Vector3(0, 0.5, 0), Vector2.ZERO, true)
			combat.shock(at + Vector3(0, 0.1, 0), r * 1.1, 0.35, COL_FIRE)
			_flash_light(at + Vector3(0, 1.0, 0), COL_FIRE, 6.0, 0.35)
			if impact != null:
				impact.dust(at, 8, r * 0.5, 3.4, 1.6, 0.6, Vector3.UP, 0.5)
			var lg := float(o.get("linger", 0.0))
			if lg > 0.0:
				_fire(at, r * 0.55, 1.3, "ember", lg)
		"steam":   # 내뿜는 김: 땅은 갈라지지 않고 뿌연 김이 자리를 훑고 피어오른다(g1.3.845)
			if impact != null:
				var pale := 0.3
				if str(o["shape"]) == "cone":
					var half := deg_to_rad(float(o["angle"])) * 0.5
					for i in 9:
						var way := fwd.rotated(Vector3.UP, half * (float(i % 3) - 1.0) * 0.62)
						impact.dust(at + way * length * (0.18 + 0.3 * floorf(float(i) / 3.0)) + Vector3(0, 0.5, 0), 2, 0.4, 5.5, 1.9, 0.5, way + Vector3(0, 0.18, 0), pale)
				else:
					var mid := (float(o.get("r0", 0.0)) + r) * 0.5
					for i in 14:
						var way := fwd.rotated(Vector3.UP, TAU * float(i) / 14.0)
						impact.dust(at + way * mid + Vector3(0, 0.3, 0), 2, 0.6, 3.6, 2.0, 0.5, way * 0.5 + Vector3(0, 0.5, 0), pale)
		# ── 공방 ──
		"rune_beam":
			if str(o["shape"]) == "line":   # 줄기는 몸에서 나온다(BodyFx) — 여기는 바닥에 녹아 남은 자국
				_beam(at + fwd + Vector3(0, 0.08, 0), at + fwd * length + Vector3(0, 0.08, 0), 0.6, tone, 0.0, 0.6, true)
				if combat != null:
					combat.fissure(at, at + fwd * length, 0.3)
			else:
				var half := deg_to_rad(float(o.get("angle", 60.0))) * 0.5
				# 홈에서 빛이 솟는다(g1.3.639). 굵은 빛 띠 다섯을 부채꼴에 깔던 것은 넷이 겹치면 바닥이 통째로 누렇게 덮였다
				for i in 5:
					var way := fwd.rotated(Vector3.UP, half * [-0.55, 0.5, -0.1, -0.7, 0.68][i])
					_pillar(at + way * length * (0.3 + 0.14 * float(i)), 0.34, 2.6, tone, 0.3 + 0.04 * float(i))
		"rune_cross":
			_beam(at + Vector3(0, 0.08, 0), at + fwd * length + Vector3(0, 0.08, 0), 0.6, tone, 0.0, 0.6, true)
			for lean: float in [-0.55, 0.45]:   # 새긴 금을 따라 빛이 벽으로 솟는다(g1.3.896). 기둥 다섯을 띄엄띄엄 세우면 흰 엄니로 보였다
				_curtain(at + fwd * 0.4, fwd, length - 0.4, 2.3, lean, tone)
			if combat != null:
				combat.fissure(at, at + fwd * length, 0.45)
			_dust_line(at, fwd, length, 5)
		"vent":   # 홈을 따라 뜨거운 김이 내뿜긴다(거상의 「식히는 일」, g1.3.898)
			for lean: float in [-0.5, 0.0, 0.5]:
				var aside := fwd.cross(Vector3.UP) * lean * 0.5   # 세 장의 밑동이 한 줄에 겹치면 곧은 금으로 보였다(g1.3.905)
				_curtain(at + aside + fwd * 0.4 - Vector3(0, 0.25, 0), fwd, length - 0.4, 3.0, lean, COL_STEAM, 7, 0.95)
			_beam(at + Vector3(0, 0.08, 0), at + fwd * length + Vector3(0, 0.08, 0), 0.5, tone, 0.0, 0.5, true)
			_dust_line(at, fwd, length, 5)
		"flare":   # 자리에 옮겨붙는 불(g1.3.910). 불을 붙인다는 기술들이 예고만 뜨고 아무것도 타지 않았다
			_flames(o, at, fwd, COL_BLAZE, 0.95)
			if not again:
				var mid := at + (fwd * length * 0.4 if str(o["shape"]) in ["line", "cone"] else Vector3.ZERO)
				_flash_light(mid + Vector3(0, 0.8, 0), COL_BLAZE, 7.0 if str(o["shape"]) != "circle" else clampf(r * 2.4, 3.0, 8.0), 0.7)
				if str(o["shape"]) == "line":
					_dust_line(at, fwd, length, 4)
		"rune_burst":
			# 새긴 바닥이 안에서 터진다(g1.3.866). 전에는 주인공의 귀환문 문양을 땅에 깔아 네온 간판이 켜진 것 같았다
			for i in 6:
				var out := fwd.rotated(Vector3.UP, TAU * (float(i) + _rng.randf_range(0.2, 0.8)) / 6.0)
				_heave(at + out * r * _rng.randf_range(0.3, 0.7), out, 0.015 * float(i))
			if impact != null:
				impact.dust(at, 6, r * 0.6, 2.6, 1.3, 0.5, Vector3.UP, 0.1)
			_pillar(at, r * 0.32, 3.2, tone, 0.35)
			combat.shock(at + Vector3(0, 0.1, 0), r, 0.35, tone)
			_flash_light(at + Vector3(0, 1.2, 0), tone, 7.0, 0.4)
		"rune_ring":
			combat.shock(at + Vector3(0, 0.1, 0), r, 0.45, tone)
			combat.shock(at + Vector3(0, 0.1, 0), r * 0.94, 0.4, Color(1.0, 0.9, 0.7), 0.05)
			_ring_dust(at, r * 0.95, 18)
		# ── 속삭이는 균열 ──
		"void":
			if again:
				return true
			var lgv := float(o.get("linger", 0.0))
			_spike_ring("tendril", at, r * 0.55, 6, 0.6, 1.4)
			if lgv > 0.0:
				_fire(at, r * 0.5, 1.0, "abyss", lgv)
		"tendril":
			var legs := clampi(int(length / 0.62), 5, 20)   # 갈라진 금을 따라 다리가 차례로 뚫고 나온다. 전에는 손가락만 한 가시가 띄엄띄엄 섰다(g1.3.926)
			for i in legs:
				var off := (1.0 if i % 2 == 0 else -1.0) * float(o.get("width", 1.6)) * _rng.randf_range(0.10, 0.32)
				var way := (fwd + fwd.cross(Vector3.UP) * signf(off) * 0.9).normalized()
				var thick := _rng.randf_range(0.11, 0.17)
				_spike("leg", at + fwd * (0.6 + (length - 1.2) * float(i) / float(legs)) + fwd.cross(Vector3.UP) * off, thick, thick * SpikeMesh.LEG_TALL, 0.02 * float(i), 0.45, way * 0.2)
		"splash":   # 솟거나 끼얹은 물(g1.3.941)
			_gush(o, at, fwd, again)
		"flood":   # 삼킨 빛이 섞인 물이 갈래를 따라 쏟아져 나간다(수로의 포식자, g1.3.892). 전에는 갈래마다 흰 불꽃 다섯이 따로 서 있었다
			_beam(at + Vector3(0, 0.09, 0), at + fwd * length + Vector3(0, 0.09, 0), float(o.get("width", 2.4)) * 1.35, tone, 0.0, 1.3, true, 4)
		"creep":   # 그늘이 땅을 타고 기어가 손끝으로 솟는다(교단 사제장, g1.3.890). 빛이 아니라 빛이 빠진 자리다
			if str(o["shape"]) != "line":   # 자리에서 솟는 큰 손 하나, 둘레의 작은 손 넷이 그 뒤를 잇는다(「그늘의 손」, g1.3.894)
				var pool := _breath(5, _plane, COL_SHADE)
				pool.position = at + Vector3(0, 0.07, 0)
				pool.scale = Vector3(r * 2.3, 1.0, r * 2.3)
				add_child(pool)
				_items.append({"node": pool, "kind": "disc", "t": 0.0, "life": 0.95, "grow": false, "delay": 0.0, "power": 1.6, "size": r * 2.3})
				_spike("shade", at - fwd * r * 0.45, r * 0.27, r * 0.27 * SpikeMesh.SHADE_TALL, 0.0, 0.55, fwd * 0.10)
				for i in 4:
					var out := fwd.rotated(Vector3.UP, TAU * (float(i) + 0.5) / 4.0)
					var small := _rng.randf_range(0.15, 0.20)
					_spike("shade", at + out * r * 0.78, small, small * SpikeMesh.SHADE_TALL, 0.04 + 0.03 * float(i), 0.42, -out * 0.14)   # 가운데로 오므린다
				return true
			var creep_w := float(o.get("width", 2.0))
			_beam(at + Vector3(0, 0.07, 0), at + fwd * length + Vector3(0, 0.07, 0), creep_w * 1.5, COL_SHADE, 0.0, 0.95, true, 3)
			var creep_n := clampi(int(length / 1.5), 3, 12)
			var creep_side := Vector3(-fwd.z, 0, fwd.x)
			for i in creep_n:   # 손이 가운데 줄의 양옆에서 번갈아, 몸 쪽부터 차례로 뻗는다
				var hand := _rng.randf_range(0.24, 0.31)
				var off := creep_w * 0.27 * (1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(0.6, 1.2)
				_spike("shade", at + fwd * (1.0 + (length - 2.0) * float(i) / float(creep_n)) + creep_side * off, hand, hand * SpikeMesh.SHADE_TALL, 0.028 * float(i), 0.5, fwd * 0.12)
		"gaze":
			combat.shock(at + Vector3(0, 0.12, 0), r, 0.6, COL_VOID)
			combat.shock(at + Vector3(0, 0.12, 0), r * 0.8, 0.5, Color(0.3, 0.1, 0.5), 0.12)
			_pillar(at, 1.5, 8.0, COL_VOID, 0.8)
			_spike_ring("tendril", at, 2.2, 11, 0.7, 1.5)   # 내려다본 자리에 손이 돋는다(전에는 귀환문 문양, g1.3.866)
		"void_burst":
			# 땅거죽이 바깥으로 젖혀지고 그 속에서 다리 같은 것이 자리를 채우며 뻗는다. 전에는 테두리에 가는 막대 열 개뿐이었다(g1.3.926)
			var lip := _rng.randf() * TAU
			for i in 9:
				var out := Vector3.RIGHT.rotated(Vector3.UP, lip + TAU * float(i) / 9.0)
				_heave(at + out * r * _rng.randf_range(0.5, 0.72), out, 0.02 * float(i % 3))
			for p: Vector3 in _spots(o, fwd, 0.7, 7, 24):
				var far := p.length() / maxf(r, 0.1)
				var thick := lerpf(0.21, 0.13, far) * _rng.randf_range(0.8, 1.2)
				_spike("leg", at + p * 0.8, thick, thick * SpikeMesh.LEG_TALL, 0.10 * far, 0.5, p.normalized() * lerpf(0.05, 0.45, far))
			if impact != null:
				impact.dust(at, 12, r * 0.55, 3.4, 1.7, 0.55, Vector3.UP, 0.05)
		"brood":
			_disc(at + Vector3(0, 0.04, 0), r * 1.1, Color(0.35, 0.12, 0.55), 0.0, 1.0, false, 0.8)
			for i in 7:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 7.0 + _rng.randf_range(-0.3, 0.3))
				_spike("leg", at + way * r * 0.45, 0.10, 0.10 * SpikeMesh.LEG_TALL, 0.02 * float(i), 0.5, way * 0.35)
			if impact != null:
				impact.dust(at, 6, r * 0.5, 2.0, 1.2, 0.5, Vector3.UP, 0.0)
		"void_slash":
			combat.slash(at - fwd * 0.2, d, 2, length, float(o.get("angle", 120.0)), COL_VOID, 1.4, 0.5)
			_spike_line("tendril", at, fwd, length * 0.8, 0.6, 1.0, 0.0)
		# ── 결정 균열 ──
		"crystal":
			# 맞는 자리를 채운다(g1.3.912). 전에는 고리 모양 공격도 가운데에만 다섯 개가 돋았다
			var grown := _spots(o, fwd, 0.55, 5, 26)
			for i in grown.size():
				var out := grown[i].normalized()
				var k := _rng.randf_range(0.55, 1.3)
				_spike("crystal", at + grown[i], 0.66 * k, 3.1 * k, 0.012 * float(i), 0.55, out * 0.35)
			_shards(at + Vector3(0, 0.6, 0), Vector3.UP, 0.8)
		"shard":
			_spike_line("crystal", at, fwd, length, 0.5, 0.9, 0.012)
			_shards(at + fwd * 1.5 + Vector3(0, 0.8, 0), fwd, 0.6)
		"burrow":
			_spike_ring("crystal", at, r * 0.8, 10, 1.0, 1.9)
			_spike_cluster("crystal", at, r * 0.4, 1.6, 2.6)
			if impact != null:
				impact.slam(at, d, r, false)
				impact.dust(at, 10, r * 0.6, 3.0, 1.6, 0.6, Vector3.UP, 0.0)
		"prison":
			_spike_ring("crystal", at, r, 18, 1.6, 2.6, float(o.get("linger", 2.0)) + 1.0)
		"shatter":
			_shards(at + Vector3(0, 0.8, 0), Vector3.ZERO, 1.6)
			_shards(at + Vector3(0, 0.4, 0), Vector3.ZERO, 1.0)
			combat.shock(at + Vector3(0, 0.1, 0), r * 1.3, 0.4, COL_CRYSTAL)
			_flash_light(at + Vector3(0, 1.0, 0), COL_CRYSTAL, 6.0, 0.35)
			_fade_ring(at, 6.0)   # 감옥 벽이 깨지며 일찍 가라앉음
		"lamp_beam", "cold_beam", "flash":   # 비추는 빛뿐이다(BodyFx) — 땅이 터지지 않는다
			pass
		_:
			return false
	return true


## 부르기로 졸개가 솟는 자리(enemy_summoned): 묘역의 망자는 넋, 균열은 자줏빛 웅덩이, 나머지는 흙과 재만 밀려 올라온다.
func summon_at(p: Vector3, kind: String) -> void:
	if kind in ["husk", "lamp_husk"]:
		_souls(p, 2, 0.0, 0.4, 0.0, 0.9)
		_disc(p + Vector3(0, 0.04, 0), 1.3, COL_SOUL, 0.0, 0.8, false, 0.7)
	elif kind.begins_with("rift"):
		_pillar(p, 0.7, 3.5, COL_VOID, 0.6)
		_disc(p + Vector3(0, 0.04, 0), 1.3, COL_VOID, 0.0, 0.8, false, 0.7)
	if impact != null:
		impact.dust(p, 5, 0.5, 2.0, 1.1, 0.45, Vector3.UP, 0.0)


func _col(fx: String) -> Color:
	match fx:
		"soul", "bell", "grave":
			return COL_SOUL
		"void", "tendril", "gaze", "brood":
			return COL_VOID
		"crystal", "shard", "burrow", "prison":
			return COL_CRYSTAL
	return COL_RUNE


# ───────────────────────────── 조각 만들기 ─────────────────────────────

## 가시 하나: 땅 밑에서 솟았다(0.07초) 머물고(hold) 가라앉음. 기울기 tilt(라디안)·바깥 방향 lean.
func _spike(kind: String, at: Vector3, r: float, h: float, delay: float, hold := 0.55, lean := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _spike_mesh[kind]
	mi.material_override = _mats[kind]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind in ["tendril", "shade"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var tilt := Vector3(_rng.randf_range(-0.22, 0.22), 0, _rng.randf_range(-0.22, 0.22)) + lean
	var yaw := _rng.randf_range(0.0, TAU)
	var limb := kind in ["shade", "leg"]
	if limb:   # 손가락과 다리는 뻗는 쪽으로 굽는다
		yaw = atan2(-lean.z, lean.x) + _rng.randf_range(-0.4, 0.4)
	var b := Basis.from_euler(Vector3(tilt.z, yaw, -tilt.x))
	mi.basis = b.scaled_local(Vector3(r, h, r)) if limb else b.scaled(Vector3(r, h, r))   # 손은 기울어도 비율이 그대로
	mi.position = at + Vector3(0, -h * 0.6, 0)
	mi.visible = false
	add_child(mi)
	_items.append({"node": mi, "kind": "spike", "t": -delay, "life": 0.07 + hold + 0.32, "hold": hold,
		"base": at + Vector3(0, h * 0.16 if kind == "crystal" else 0.0, 0), "h": h, "grab": Vector3(-lean.z, 0, lean.x).normalized() * -1.0 if kind == "leg" and lean.length() > 0.01 else Vector3.ZERO, "pose": mi.basis})


func _spike_line(kind: String, at: Vector3, fwd: Vector3, length: float, r: float, h: float, step_t: float) -> void:
	var thin := 0.42 if kind == "crystal" else 0.2
	var n := clampi(int(length / (r * (1.25 if kind == "crystal" else 0.62))), 3, 22)
	var side := Vector3(-fwd.z, 0, fwd.x)
	for i in n:
		var u := (float(i) + 0.5) / float(n)
		var p := at + fwd * length * u + side * _rng.randf_range(-0.45, 0.45) * r
		var k := lerpf(0.8, 1.15, _rng.randf())
		_spike(kind, p, r * thin * k, h * k * lerpf(0.8, 1.15, u), step_t * float(i) * (1.0 if kind == "crystal" else 0.5), 0.45, fwd * 0.35)


## 바닥 조각 하나가 갈라진 금 쪽 모서리를 들고 솟았다가 도로 앉는다. out = 금에서 바깥쪽.
func _heave(at: Vector3, out: Vector3, delay: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _rock_meshes[_rng.randi() % _rock_meshes.size()]
	mi.material_override = _mats["rock"]
	var side := out.cross(Vector3.UP).normalized()
	mi.basis = (Basis(side, -_rng.randf_range(0.35, 0.8)) * Basis(Vector3.UP, -atan2(side.z, side.x) + _rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * _rng.randf_range(0.65, 1.15))
	mi.visible = false
	add_child(mi)
	_items.append({"node": mi, "kind": "spike", "t": -delay, "life": 0.99, "hold": 0.6, "base": at + Vector3.UP * 0.12, "h": 0.7})


func _spike_ring(kind: String, at: Vector3, radius: float, n: int, r: float, h: float, hold := 0.5) -> void:
	var off := _rng.randf() * TAU
	for i in n:
		var a := off + TAU * float(i) / float(n)
		var d := Vector3(cos(a), 0, sin(a))
		var k := lerpf(0.75, 1.2, _rng.randf())
		_spike(kind, at + d * radius, r * (0.4 if kind == "crystal" else 0.2) * k, h * k, _rng.randf_range(0.0, 0.05), hold, d * 0.3)


func _spike_cluster(kind: String, at: Vector3, radius: float, r: float, h: float) -> void:
	_spike(kind, at, r * 0.3, h, 0.0, 0.6)
	for i in 4:
		var a := TAU * float(i) / 4.0 + _rng.randf_range(-0.4, 0.4)
		var d := Vector3(cos(a), 0, sin(a))
		_spike(kind, at + d * radius * _rng.randf_range(0.3, 0.6), r * 0.2, h * _rng.randf_range(0.45, 0.75), 0.04, 0.55, d * 0.5)


## 덧그리기 빛 판·기둥 재질(색마다 새로 — 조각이 적어 괜찮다).
func _glow_mat(tex: Texture2D, col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.albedo_texture = tex
	m.albedo_color = col
	m.render_priority = 2
	return m


func _glow_node(mesh: Mesh, tex: Texture2D, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _glow_mat(tex, col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 피어오르는 것 하나(kind 0 기둥 · 1 안개 · 2 땅 줄).
func _breath(kind: int, mesh: Mesh, col: Color, long := 1.0) -> MeshInstance3D:
	return breath(kind, mesh, col, _rng.randf(), long)


static func breath(kind: int, mesh: Mesh, col: Color, seed: float, long := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = BREATH
	m.set_shader_parameter(&"kind", kind)
	m.set_shader_parameter(&"tint", Color(col, 1.0))
	m.set_shader_parameter(&"long", long)
	m.set_shader_parameter(&"seed", seed)
	m.set_shader_parameter(&"power", 0.0)
	m.set_shader_parameter(&"noise_tex", BREATH_NOISE)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 땅에 깔린 안개: 나타나기(fade_in)·머묾·사라짐. grow면 delay 동안 커지며 밝아짐(예고 보탬).
func _disc(at: Vector3, radius: float, col: Color, delay: float, life: float, grow: bool, power := 0.5) -> void:
	var mi := _breath(1, _plane, col)
	mi.position = at
	mi.scale = Vector3(radius * 2.0, 1, radius * 2.0)
	add_child(mi)
	_items.append({"node": mi, "kind": "disc", "t": 0.0, "life": delay + life, "grow": grow, "delay": delay,
		"power": power, "size": radius * 2.0})


## 빛기둥: 땅에서 솟아 위로 옅어짐.
func _pillar(at: Vector3, radius: float, height: float, col: Color, life: float) -> void:
	var mi := _breath(0, _quad, col)
	radius *= 2.6
	mi.position = at + Vector3(0, height * 0.5, 0)
	mi.scale = Vector3(radius, height, radius)
	add_child(mi)
	_items.append({"node": mi, "kind": "pillar", "t": 0.0, "life": life, "r": radius, "h": height, "base": at})


## 빛줄기: 눕힌 판 + 세운 판(위에서 보는 카메라에서 둘 다 읽히게). thin이면 겨냥선(예고)처럼 가늘게 깜박임.
func _beam(a: Vector3, b: Vector3, width: float, col: Color, delay: float, life: float, flat_only: bool, kind := 2) -> void:
	var mid := (a + b) * 0.5
	var v := b - a
	var len := v.length()
	if len < 0.01:
		return
	var yaw := atan2(v.x, v.z)
	for k in (1 if flat_only else 2):
		var mi := _breath(kind, _quad, col, len)
		mi.position = mid
		# 두 판 모두 x가 길이, y가 너비다: 그림이 y로 옅어진다(g1.3.640). 눕힌 판만 거꾸로 놓여 옆이 칼로 자른 듯한 누런 널빤지로 보였다
		mi.basis = Basis(Vector3.UP, yaw + PI * 0.5)
		if k == 0:
			mi.basis = mi.basis * Basis(Vector3.RIGHT, -PI * 0.5)   # 눕힘(판 앞 = 위)
		mi.scale = Vector3(len, width if k == 0 else width * 1.4, 1.0)
		add_child(mi)
		_items.append({"node": mi, "kind": "beam", "t": 0.0, "life": delay + life, "delay": delay,
			"thin": delay > 0.0, "w": width, "flat": k == 0, "len": len})


## 공격 자리 모양 안에 고르게 흩은 점들(중심에서 잰 자리, 몸에 가까운 것부터). dense = 1㎡에 몇 개.
func _spots(o: Dictionary, fwd: Vector3, dense: float, least: int, most: int) -> PackedVector3Array:
	var shape := str(o["shape"])
	var length := float(o.get("length", 8.0))
	var width := float(o.get("width", 1.6))
	var r := float(o.get("r", 2.0))
	var r0 := float(o.get("r0", 0.0)) if shape == "ring" else 0.0
	var half := deg_to_rad(float(o.get("angle", 90.0))) * 0.5
	var area := PI * (r * r - r0 * r0)
	match shape:
		"line": area = length * width
		"cone": area = length * length * half
	var n := clampi(int(area * dense), least, most)
	var side := fwd.cross(Vector3.UP)
	var out := PackedVector3Array()
	for i in n:
		var u := (float(i) + _rng.randf_range(0.2, 0.8)) / float(n)
		match shape:
			"line":
				out.append(fwd * (0.5 + (length - 0.8) * u) + side * width * 0.36 * (-1.0 if i % 2 == 0 else 1.0) * _rng.randf_range(0.2, 1.0))
			"cone":
				out.append(fwd.rotated(Vector3.UP, half * 0.9 * (fposmod(float(i) * 0.618, 1.0) * 2.0 - 1.0)) * length * lerpf(0.12, 0.94, sqrt(u)))
			_:
				out.append(fwd.rotated(Vector3.UP, float(i) * 2.4) * lerpf(r0 + 0.2, maxf(r - 0.25, r0 + 0.2), sqrt(u) if r0 <= 0.0 else u))
	return out


## 공격 자리에 옮겨붙는 불. 한 자리가 그리기 한 번(MultiMesh)이라 열두 줄이 한꺼번에 타도 싸다.
func _flames(o: Dictionary, at: Vector3, fwd: Vector3, col: Color, life: float) -> void:
	var round_spot := str(o["shape"]) == "circle"
	var spots := _spots(o, fwd, 0.75, 6, 28)
	var big := clampf(float(o.get("r", 2.0)) / 2.0, 0.65, 1.0) if round_spot else 1.0   # 좁은 자리에 큰 불을 세우면 자리 밖까지 타 보인다
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = spots.size() * 2
	for i in spots.size():
		var tall := _rng.randf_range(1.5, 3.2) * big
		var late := float(i) / float(spots.size()) * (0.45 if round_spot else 1.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(tall * 0.72, tall, 1.0)), spots[i] + Vector3(0, tall * 0.5 - 0.1, 0)))
		mm.set_instance_custom_data(i, Color(_rng.randf(), late, 0.0, 0.0))
		# 사이를 메우는 낮고 넓은 불: 없으면 촛불을 줄지어 세운 것처럼 한 송이씩 떨어져 보인다(g1.3.914)
		var low := _rng.randf_range(0.9, 1.5) * big
		var aside := Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)) * big
		mm.set_instance_transform(spots.size() + i, Transform3D(Basis.from_scale(Vector3(low * 1.15, low, 1.0)), spots[i] + aside + Vector3(0, low * 0.5 - 0.1, 0)))
		mm.set_instance_custom_data(spots.size() + i, Color(_rng.randf(), late * 0.9, 0.0, 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var one := _breath(8, null, col)   # 재질만 얻는다
	mi.material_override = one.material_override
	one.free()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 3.0
	mi.position = at
	add_child(mi)
	_items.append({"node": mi, "kind": "curtain", "t": 0.0, "life": life})
	match str(o["shape"]):
		"line":   # 둥근 자국을 줄지어 찍으면 성게를 늘어놓은 것처럼 보인다: 길게 늘여 서로 겹친다
			var length := float(o.get("length", 8.0))
			var n := clampi(roundi(length / 4.0), 2, 4)
			for i in n:
				_char(at + fwd * length * (float(i) + 0.5) / float(n), Vector2(float(o.get("width", 1.6)) * 1.7, length / float(n) * 2.1), fwd)
		"circle":
			_char(at, Vector2.ONE * float(o.get("r", 2.0)) * 2.5, fwd.rotated(Vector3.UP, _rng.randf() * TAU))
		"cone":
			var far := float(o.get("length", 8.0))
			var open := minf(deg_to_rad(float(o.get("angle", 90.0))) * 0.5, 1.3)
			_char(at + fwd * far * 0.6, Vector2(far * sin(open) * 1.9, far * 1.25), fwd)
		"ring":
			var r1 := float(o.get("r", 2.0))
			var mid := (r1 + float(o.get("r0", 0.0))) * 0.5
			for i in 8:
				var out := fwd.rotated(Vector3.UP, TAU * float(i) / 8.0)
				_char(at + out * mid, Vector2((r1 - mid) * 3.0, TAU * mid / 8.0 * 2.0), out.cross(Vector3.UP))


## 물이 터져 오른다: 자락과 방울이 저마다 던져진 대로 날았다가 떨어진다(셰이더가 셈하므로 한 자리가 그리기 한 번).
func _gush(o: Dictionary, at: Vector3, fwd: Vector3, again: bool) -> void:
	var shape := str(o["shape"])
	var spot := shape == "circle"
	var r := float(o.get("r", 1.5))
	var sheets := PackedVector3Array()
	if not again:
		sheets = _spots(o, fwd, 6.0, 40, 110)
	var drops := 14 if again else clampi(sheets.size() * 3, 140, 260)
	var mist := 0 if again else clampi(sheets.size() / 4, 10, 22)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = sheets.size() + drops + mist
	for i in mm.instance_count:
		var fog := i >= sheets.size() + drops
		var drop := i >= sheets.size() and not fog
		var from := Vector3.ZERO
		var v := Vector3.ZERO
		var late := _rng.randf_range(0.0, 0.10)
		if shape == "cone":   # 몸 앞에서 끼얹는다: 그 자리에 떨어지도록 던진다
			var to: Vector3 = sheets[_rng.randi() % sheets.size()] if not sheets.is_empty() else fwd * float(o.get("length", 4.0)) * 0.6
			var fly := _rng.randf_range(0.34, 0.52)
			from = fwd * 0.6 + Vector3(0, _rng.randf_range(0.8, 1.2), 0)
			v = (to - from) / fly + Vector3(0, 6.5 * fly, 0)
		elif spot:
			var out := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
			var up := i % 3 == 0 and not again   # 셋에 하나는 가운데서 높이 솟고, 나머지는 둘레로 벌어진다
			from = out * r * (_rng.randf_range(0.0, 0.25) if up else _rng.randf_range(0.25, 0.75))
			v = Vector3(0, _rng.randf_range(4.6, 7.8), 0) + out * 0.7 if up else Vector3(0, _rng.randf_range(2.6, 4.8), 0) + out * _rng.randf_range(0.8, 2.1)
			v *= clampf(r / 1.6, 0.8, 1.25) * (0.6 if again else 1.0)
			late += 0.05 if not up else 0.0
		else:   # 줄·띠·고리: 부은 자리를 따라 차례로 튄다
			from = sheets[i % sheets.size()] if not sheets.is_empty() else fwd * float(o.get("length", 4.0)) * _rng.randf()
			var skew := Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-1.0, 1.0))
			v = Vector3(0, _rng.randf_range(2.6, 5.4), 0) + skew + (fwd * 1.6 if shape == "line" else Vector3.ZERO)
			late += 0.16 * float(i % maxi(sheets.size(), 1)) / float(maxi(sheets.size(), 1))
		if drop:
			v *= _rng.randf_range(0.8, 1.35)
		elif fog:
			if shape == "cone" and not sheets.is_empty():   # 끼얹은 물의 안개는 떨어지는 자리에 낀다
				from = sheets[_rng.randi() % sheets.size()]
				late += 0.30
			v *= 0.22
		var size := _rng.randf_range(0.03, 0.085) if drop else _rng.randf_range(0.7, 1.2) if fog else _rng.randf_range(0.50, 0.95) * clampf(r / 1.6, 0.8, 1.2)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, Vector3.UP, v), from + Vector3(0, 0.03, 0)))
		mm.set_instance_custom_data(i, Color(_rng.randf(), late, size, 2.0 if fog else 1.0 if drop else 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _water_mat(MURKY.get("oil" if str(o.get("ground", "")) == "oil" else body, COL_WATER))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	mi.position = at
	add_child(mi)
	_items.append({"node": mi, "kind": "gush", "t": 0.0, "life": 1.7})


func _water_mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.render_priority = 8   # 공격 자리(6·7)보다 위: 솟은 물이 땅바닥 표시 밑에 깔려 보였다. 한 숨에 떨어지므로 다음 자리를 가리지 않는다
	m.set_shader_parameter(&"tint", col)
	m.set_shader_parameter(&"noise_tex", BREATH_NOISE)
	return m


## 불이 지나간 땅: 검게 그을리고 잉걸이 식는다. 이것이 없으면 불이 꺼진 풀밭이 멀쩡했다(g1.3.923).
func _char(p: Vector3, wide: Vector2, along: Vector3) -> void:
	var c := _chars[_char_i]
	_char_i = (_char_i + 1) % N_CHAR
	var d: Decal = c["d"]
	d.position = Vector3(p.x, 0.0, p.z)
	d.rotation.y = atan2(along.x, along.z) + (PI if _rng.randf() < 0.5 else 0.0)
	d.size = Vector3(wide.x, 1.6, wide.y)
	d.visible = true
	c["t"] = 0.0
	_tick_char(c, 0.0)


func _tick_char(c: Dictionary, dt: float) -> void:
	var d: Decal = c["d"]
	var t := float(c["t"]) + dt
	c["t"] = t if t < CHAR_TIME else -1.0
	d.visible = t < CHAR_TIME
	var seen := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(CHAR_TIME - 1.4, CHAR_TIME, t))
	d.modulate = Color(1.0, 0.34, 0.07, seen * 0.8)
	d.emission_energy = 1.1 * exp(-t * 1.5) * seen


## 땅에서 풀려 나는 넋 n명: 가운데서 r0~r 사이에 고르게. away = 솟으며 바깥으로 밀려 가는 거리(m).
func _souls(at: Vector3, n: int, r0: float, r: float, away: float, life: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = n
	for i in n:
		var a := (float(i) + _rng.randf_range(-0.3, 0.3)) * 2.39996
		var out := sqrt(lerpf(r0 * r0, r * r, (float(i) + 0.5) / float(n)))
		var tall := _rng.randf_range(2.4, 3.6)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(tall * 0.6, tall, 1.0)), Vector3(cos(a) * out, tall * 0.5 - 0.3, sin(a) * out)))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), away, 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var one := _breath(9, null, COL_SOUL)
	mi.material_override = one.material_override
	one.free()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0 + away
	mi.position = at
	add_child(mi)
	_items.append({"node": mi, "kind": "curtain", "t": 0.0, "life": life})


## 줄을 따라 솟는 빛의 벽. lean = 옆으로 누운 라디안(두 장을 벌려 세우면 어느 쪽에서 봐도 얇아지지 않는다).
func _curtain(at: Vector3, fwd: Vector3, length: float, high: float, lean: float, col: Color, kind := 6, life := 0.55) -> void:
	var mi := _breath(kind, _quad, col, length)
	var b := Basis(fwd, Vector3.UP, fwd.cross(Vector3.UP)).rotated(fwd, lean)
	mi.basis = b * Basis.from_scale(Vector3(length, high, 1.0))
	mi.position = at + fwd * length * 0.5 + b.y * high * 0.5
	add_child(mi)
	_items.append({"node": mi, "kind": "curtain", "t": 0.0, "life": life})


## 룬 문양 원(땅에 눕힘): 획이 빠르게 그려지고 번쩍 → 사라짐.
## 낙석: 판정 0.45초 전부터 하늘에서 떨어져 판정 순간 땅에 닿음. 돌 2~3개.
func _falling_rock(at: Vector3, r: float, delay: float) -> void:
	for i in 3:
		var s := r * (0.42 if i == 0 else 0.24) * _rng.randf_range(0.8, 1.2)
		var off := Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)) * r * (0.0 if i == 0 else 1.0)
		_drop_rock(at + off, s, delay, 0.05 * float(i))


## 고리 모양 낙석(천장이 무너짐): 맞는 띠에만 고르게 흩어 떨어뜨린다. 가운데는 살 자리라 하나도 떨어지지 않는다(g1.3.810).
func _falling_ring(at: Vector3, r0: float, r: float, delay: float) -> void:
	var n := clampi(int((r * r - r0 * r0) * 0.16), 6, 14)
	for i in n:
		var a := (float(i) + _rng.randf_range(-0.35, 0.35)) * TAU * 0.382
		var s := _rng.randf_range(1.0, 2.2)
		var out := sqrt(lerpf((r0 + s) * (r0 + s), (r - 0.4) * (r - 0.4), (float(i) + 0.5) / float(n)))
		_drop_rock(at + Vector3(cos(a), 0, sin(a)) * out, s, delay, _rng.randf_range(0.0, 0.14))


## 돌 하나: size = 긴 쪽(m)의 반쯤, late = 늦게 닿는 틈.
func _drop_rock(at: Vector3, size: float, delay: float, late: float) -> void:
	var fall := minf(0.45, delay)
	var mi := MeshInstance3D.new()
	mi.mesh = _rock_meshes[_rng.randi() % _rock_meshes.size()]   # g1.3.215: 네모 상자 → 깨진 돌 덩어리
	mi.material_override = _mats["rock"]
	var fit := size / maxf(mi.mesh.get_aabb().get_longest_axis_size(), 0.01) * 1.25
	mi.basis = Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)).scaled(Vector3.ONE * fit)
	mi.visible = false
	add_child(mi)
	_items.append({"node": mi, "kind": "rock", "t": -(delay - fall) - late, "life": fall + 1.6, "fall": fall,
		"land": at + Vector3(0, size * 0.3, 0), "spin": Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6), 0)})


## 던진 폭약 심지: 보스 손에서 판정 자리로 포물선(land초에 닿음), 닿은 뒤 불티를 튀기며 기다림.
func _thrown_stick(from: Vector3, to: Vector3, delay: float, land: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.13
	cm.bottom_radius = 0.13
	cm.height = 0.75
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = _mats["stick"]
	mi.position = from
	add_child(mi)
	var fuse := CPUParticles3D.new()
	fuse.amount = 18
	fuse.lifetime = 0.35
	fuse.direction = Vector3.UP
	fuse.spread = 60.0
	fuse.initial_velocity_min = 1.0
	fuse.initial_velocity_max = 2.4
	fuse.gravity = Vector3(0, -6, 0)
	fuse.scale_amount_min = 0.03
	fuse.scale_amount_max = 0.06
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	var pm := _glow_mat(_disc_tex, Color(1.0, 0.8, 0.4))
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.billboard_keep_scale = true   # g1.3.215: 없으면 불티가 1m 노란 덩어리로 그려짐
	qm.material = pm
	fuse.mesh = qm
	fuse.position = Vector3(0, 0.42, 0)
	mi.add_child(fuse)
	_items.append({"node": mi, "kind": "stick", "t": 0.0, "life": delay, "fly": maxf(land, 0.15),
		"from": from, "to": to, "spin": _rng.randf_range(8.0, 14.0)})


## 사슬 갈고리: 판정 순간 앞으로 0.12초 날아갔다 0.35초에 감김(고리 여러 개 + 끝 갈고리).
func _chain(from: Vector3, fwd: Vector3, length: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _link_mesh
	var n := clampi(int(length / 0.2), 4, 64)
	mm.instance_count = n
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mats["iron"]
	add_child(mmi)
	var hook := MeshInstance3D.new()
	hook.mesh = _spike_mesh["bone"]
	hook.material_override = _mats["iron"]
	add_child(hook)
	_items.append({"node": mmi, "kind": "chain", "t": 0.0, "life": 0.5, "from": from, "fwd": fwd, "len": length,
		"n": n, "hook": hook})


## 남는 불(FireFx 묶음): life초 뒤 사라짐.
## 던진 불씨가 떨어져 남은 자리: 장판이 남는 동안 낮은 불이 탄다(g1.3.827).
func burn(at: Vector3, r: float, time: float) -> void:
	_fire(at, r * 0.7, 0.95, "forge", time)


func _fire(at: Vector3, r: float, h: float, pal: String, life: float) -> void:
	var f := FireFx.flame(at, r, h, pal, "bonfire")
	add_child(f)
	var l := OmniLight3D.new()
	l.light_color = FireFx.LIGHT.get(pal, COL_FIRE)
	l.light_energy = 1.6
	l.omni_range = r * 4.0 + 2.0
	l.position = Vector3(0, h * 0.6, 0)
	l.shadow_enabled = false
	f.add_child(l)
	_items.append({"node": f, "kind": "fire", "t": 0.0, "life": life, "light": l})


## 잠깐 번쩍이는 빛(폭발·룬 폭발).
func _flash_light(at: Vector3, col: Color, rng: float, life: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 4.0
	l.omni_range = rng
	l.shadow_enabled = false
	l.position = at
	add_child(l)
	_items.append({"node": l, "kind": "light", "t": 0.0, "life": life, "e": 4.0})


## 결정 파편: 빛나는 조각이 튐(dir = 0이면 사방).
func _shards(at: Vector3, dir: Vector3, k: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(24 * k)
	p.lifetime = 0.7
	p.position = at
	p.direction = dir if dir.length_squared() > 0.0 else Vector3.UP
	p.spread = 180.0 if dir.length_squared() == 0.0 else 35.0
	p.initial_velocity_min = 4.0 * k
	p.initial_velocity_max = 9.0 * k
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.16
	p.mesh = SpikeMesh.mesh("splinter")
	p.material_override = _mats["chip"]
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	add_child(p)
	p.emitting = true
	_items.append({"node": p, "kind": "particles", "t": 0.0, "life": 1.0})


func _sparks_line(at: Vector3, fwd: Vector3, length: float, col: Color) -> void:
	var n := clampi(int(length / 2.0), 2, 6)
	for i in n:
		combat.spark(at + fwd * length * (float(i) + 0.5) / float(n) + Vector3(0, 0.3, 0), Vector2(-fwd.x, -fwd.z), i == n - 1)


func _dust_line(at: Vector3, fwd: Vector3, length: float, n: int) -> void:
	if impact == null:
		return
	for i in n:
		impact.dust(at + fwd * length * (float(i) + 0.5) / float(n), 1, 0.3, 1.6, 1.1, 0.45, fwd)


func _ring_dust(at: Vector3, radius: float, n: int) -> void:
	if impact == null:
		return
	for i in n:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / float(n))
		impact.dust(at + d * radius, 1, 0.3, 2.2, 1.2, 0.45, d)


## 감옥 벽처럼 오래 서 있는 가시를 일찍 가라앉힌다(at 둘레 radius 안).
func _fade_ring(at: Vector3, radius: float) -> void:
	for it in _items:
		if str(it["kind"]) == "spike" and (it["base"] as Vector3).distance_to(at) <= radius:
			var hold := float(it["hold"])
			var t := float(it["t"])
			if t < 0.07 + hold:
				it["hold"] = maxf(t - 0.07, 0.0)
				it["life"] = 0.07 + float(it["hold"]) + 0.2


## 빛기둥 그림: 가로로 부드럽게 옅어지고(가운데 심), 위로 갈수록 가늘고 흐려짐. 결은 세로로 흐르는 줄.
func _pillar_image() -> Texture2D:
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		var up := 1.0 - float(y) / 127.0
		for x in 64:
			var u := absf(float(x) - 31.5) / 31.5
			var w := lerpf(0.95, 0.45, up)
			var body := pow(maxf(1.0 - u / w, 0.0), 1.8)
			var streak := 0.72 + 0.28 * sin(float(x) * 0.9 + sin(float(y) * 0.05) * 2.0) * sin(float(x) * 0.37 + 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, body * streak * pow(1.0 - up, 0.8) * smoothstep(0.0, 0.04, up)))
	return ImageTexture.create_from_image(img)


func _grad_tex(radial: bool, offs: Array, alphas: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	var cols := PackedColorArray()
	for a: float in alphas:
		cols.append(Color(1, 1, 1, a))
	g.colors = cols
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	if radial:
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
	else:
		t.fill_from = Vector2(0.5, 0.0)
		t.fill_to = Vector2(0.5, 1.0)
	return t


# ───────────────────────────── 움직이기 ─────────────────────────────

func _process(delta: float) -> void:
	for c in _chars:
		if float(c["t"]) >= 0.0:
			_tick_char(c, delta)
	var i := _items.size() - 1
	while i >= 0:
		var it: Dictionary = _items[i]
		it["t"] = float(it["t"]) + delta
		var t := float(it["t"])
		var node: Node3D = it["node"]
		if t >= float(it["life"]):
			if it.has("hook"):
				(it["hook"] as Node).queue_free()
			node.queue_free()
			_items.remove_at(i)
			i -= 1
			continue
		if t >= 0.0:
			_tick(it, node, t)
		i -= 1


func _tick(it: Dictionary, node: Node3D, t: float) -> void:
	match str(it["kind"]):
		"spike":
			node.visible = true
			var h := float(it["h"])
			var hold := float(it["hold"])
			var base: Vector3 = it["base"]
			var y := 0.0
			if t < 0.07:
				var u := t / 0.07
				y = lerpf(-h * 0.6, h * 0.05, 1.0 - (1.0 - u) * (1.0 - u))
			elif t < 0.07 + hold:
				y = h * 0.05 * (1.0 - clampf((t - 0.07) / 0.1, 0.0, 1.0))
			else:
				y = -h * 0.9 * clampf((t - 0.07 - hold) / 0.32, 0.0, 1.0)
			node.position = base + Vector3(0, y, 0)
			var grab: Vector3 = it.get("grab", Vector3.ZERO)
			if grab != Vector3.ZERO:   # 다리는 솟은 채 굳지 않고 한 번 젖혔다가 앞을 찍어 내린다
				var c := clampf((t - 0.05) / maxf(hold, 0.1), 0.0, 1.0)
				node.basis = Basis(grab, lerpf(-0.22, 0.40, c * c)) * (it["pose"] as Basis)
		"disc":
			var mat := (node as MeshInstance3D).material_override as ShaderMaterial
			var delay := float(it["delay"])
			var life := float(it["life"])
			var a := 0.0
			if bool(it["grow"]):
				var u := clampf(t / maxf(delay, 0.01), 0.0, 1.0)
				a = float(it["power"]) * u * (0.8 + 0.2 * sin(t * 18.0))
				var s := float(it["size"]) * lerpf(0.4, 1.0, u)
				node.scale = Vector3(s, 1, s)
			else:
				var fin := clampf(t / 0.08, 0.0, 1.0)
				var fout := clampf((life - t) / 0.35, 0.0, 1.0)
				a = float(it["power"]) * fin * fout * (0.85 + 0.15 * sin(t * 6.0))
			mat.set_shader_parameter(&"power", a * 1.5)
			mat.set_shader_parameter(&"age", clampf((t - delay) / maxf(life - delay, 0.01), 0.0, 1.0))
		"pillar":
			var mat2 := (node as MeshInstance3D).material_override as ShaderMaterial
			var u2 := t / float(it["life"])
			var rise := clampf(t / 0.08, 0.0, 1.0)
			var h2 := float(it["h"]) * (0.3 + 0.7 * rise)
			var r2 := float(it["r"]) * (1.0 + 0.35 * u2)
			node.scale = Vector3(r2, h2, r2)
			node.position = (it["base"] as Vector3) + Vector3(0, h2 * 0.5, 0)
			mat2.set_shader_parameter(&"power", 1.1 * (1.0 - u2 * u2))
			mat2.set_shader_parameter(&"age", u2)
		"gush":
			((node as GeometryInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"time", t)
		"curtain":
			var worn := t / float(it["life"])
			var veil := (node as GeometryInstance3D).material_override as ShaderMaterial
			veil.set_shader_parameter(&"age", worn)
			veil.set_shader_parameter(&"power", 1.6 * minf(t / 0.05, 1.0) * (1.0 - worn))
		"beam":
			var mat3 := (node as MeshInstance3D).material_override as ShaderMaterial
			var delay3 := float(it["delay"])
			var a3 := 0.0
			if bool(it["thin"]):
				# 겨냥선: 예고 동안 가늘게 깜박이며 밝아짐 → 판정 순간 끝
				var u3 := clampf(t / maxf(delay3, 0.01), 0.0, 1.0)
				a3 = (0.25 + 0.55 * u3) * (0.75 + 0.25 * sin(t * 30.0))
				if t > delay3:
					a3 *= clampf(1.0 - (t - delay3) / 0.1, 0.0, 1.0)
			else:
				var fin3 := clampf(t / 0.04, 0.0, 1.0)
				var fout3 := clampf((float(it["life"]) - t) / (float(it["life"]) - 0.06), 0.0, 1.0)
				a3 = 1.6 * fin3 * fout3 * fout3
				var w := float(it["w"]) * (1.0 + 0.6 * (1.0 - fout3))
				node.scale = Vector3(float(it["len"]), w if bool(it["flat"]) else w * 1.4, 1.0)
			mat3.set_shader_parameter(&"power", a3)
			mat3.set_shader_parameter(&"age", 0.0 if bool(it["thin"]) else clampf(t / float(it["life"]), 0.0, 1.0))
		"rock":
			node.visible = true
			var fall := float(it["fall"])
			var land: Vector3 = it["land"]
			if t < fall:
				var u5 := t / fall
				node.position = land + Vector3(0, 10.0 * (1.0 - u5 * u5), 0)
				var sp: Vector3 = it["spin"]
				node.rotate_x(sp.x * get_process_delta_time())
				node.rotate_z(sp.y * get_process_delta_time())
			else:
				var sink := clampf((t - fall - 1.0) / 0.6, 0.0, 1.0)
				node.position = land - Vector3(0, sink * 0.8, 0)
		"stick":
			var fly := float(it["fly"])
			var from6: Vector3 = it["from"]
			var to6: Vector3 = it["to"]
			if t < fly:
				var u6 := t / fly
				node.position = from6.lerp(to6, u6) + Vector3(0, 3.0 * 4.0 * u6 * (1.0 - u6), 0)
				node.rotate_x(float(it["spin"]) * get_process_delta_time())
			else:
				node.position = to6 + Vector3(0, 0.07, 0)
				node.rotation = Vector3(PI * 0.5, node.rotation.y, 0)
		"chain":
			var mmi := node as MultiMeshInstance3D
			var mm := mmi.multimesh
			var from7: Vector3 = it["from"]
			var fwd7: Vector3 = it["fwd"]
			var len7 := float(it["len"])
			var ext := 0.0
			if t < 0.12:
				ext = t / 0.12
			else:
				ext = clampf(1.0 - (t - 0.15) / 0.33, 0.0, 1.0)
			var reach := len7 * ext
			var n := int(it["n"])
			var shown := clampi(int(float(n) * ext), 0, n)
			mm.visible_instance_count = shown
			var yaw := atan2(fwd7.x, fwd7.z)
			for j in shown:
				var p := from7 + fwd7 * reach * float(j) / maxf(float(n), 1.0) - Vector3(0, 0.6 * float(j) / float(n), 0)
				var bj := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.5 * float(j % 2)) * Basis(Vector3.RIGHT, PI * 0.5)
				mm.set_instance_transform(j, Transform3D(bj, p))
			var hook := it["hook"] as MeshInstance3D
			hook.visible = ext > 0.02
			hook.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.IDENTITY.scaled(Vector3(0.16, 0.45, 0.16))
			hook.position = from7 + fwd7 * reach - Vector3(0, 0.6, 0)
		"fire":
			var lfe := float(it["life"])
			var fo := clampf((lfe - t) / 0.4, 0.0, 1.0)
			node.scale = Vector3.ONE * maxf(fo, 0.05)
			(it["light"] as OmniLight3D).light_energy = 1.6 * fo
		"light":
			(node as OmniLight3D).light_energy = float(it["e"]) * (1.0 - t / float(it["life"]))
