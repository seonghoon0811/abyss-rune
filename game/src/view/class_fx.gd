class_name ClassFx
extends Node3D
## 길잡이·점등사 화면 연출(g1.3.114, knowledge/claude/직업-3종-스킬-기준서-v2.md). 파수꾼(대검)의 연출은 SkillFx가 맡고,
## 여기는 ClassCombat이 굴리는 것(화살·룬 탄·바닥에 남는 것·사냥감 표식·등불막)과 그 사건을 그린다.
## 색 규칙(아트 0-4 · 기준서 v2 2장): 빛 = 호박빛·금빛, 서리 문자 = 옅은 푸른빛, 잿불 문자 = 주황. 붉은색은 적 공격 전용이라 쓰지 않는다.
## '빛을 놓는다'가 세 직업 공통 동사라, 바닥에 남는 것은 모두 땅을 밝히는 빛(룬 원 셰이더 + 불빛)으로 그린다.
## 알갱이·땅 먼지·흔들림은 SkillFx의 것을 같이 쓴다(같은 셰이더·같은 그래픽 단계 규칙).

const RUNE_SEAL_SHADER: Shader = preload("res://src/view/shaders/rune_seal.gdshader")
const GLOW_SHADER: Shader = preload("res://src/view/shaders/fx_glow.gdshader")
const AMBER := Color(1.0, 0.56, 0.2)
const GOLD := Color(1.0, 0.8, 0.42)
const GUST_SHADER := preload("res://src/view/shaders/gust.gdshader")
const GUST_LIFE := 0.5                      ## 이어 쫓기의 바람이 지나가고 다 흩어지기까지(초)
const PALE := Color(1.0, 0.92, 0.72)       ## 화살 깃빛(흰 금)
const FROST := Color(0.55, 0.82, 1.0)      ## 서리 문자
const FROST_W := Color(0.88, 0.96, 1.0)
const EMBER := Color(1.0, 0.45, 0.12)      ## 잿불 문자·불길
const SHADOW := Color(0.62, 0.66, 0.8)     ## 메아리 화살(잔상)
const WIND := Color(0.62, 0.86, 0.8)       ## 바람길 바람(길잡이 몸 기술 g1.3.189 — 회오리·덫이 감는 바람, 옥빛. 더해 그리면 밝아지니 짙게)
const SKIP := Color(0.72, 0.9, 1.0)        ## 물수제비 튕김 물결
const PROJ_Y := 1.25                       ## 화살·탄이 나는 높이(m)
const N_GLOW := 260
const N_LIGHT := 4
## 파수꾼 몸 기술이 날리는 것(g1.3.181): 선회검「팽이」= 실제 대검이 눕혀 돌며 날아갔다 돌아옴,
## 검풍 일섬「칼바람」= 달궈진 칼바람 초승달(검기 파동과 같은 셰이더 — 바깥 날 흰 금빛 → 안쪽 잿불로 식음).
## 파수꾼은 이 노드의 다른 연출(표식·등불막)을 안 쓰지만 날아가는 것은 여기서 그린다.
const BLADE_STYLES := ["spin_blade", "crescent", "crescent_r", "crescent_big",
	"spin_blade_light", "sun_roll", "fire_pillar", "gate_wave", "sky_split"]   ## 파수꾼 진화 탄(g1.3.202): 빛 칼·굴러가는 해·불기둥·성문 빛·하늘 가르기
const SPIN_RATE := 21.0      ## 도는 칼 각속도(rad/s, 초당 3.3바퀴)
const SPIN_SCALE := 1.25     ## 던진 칼 크기(손에 든 것보다 조금 크게 — 쿼터뷰 거리에서 칼 모양이 읽히게)
const SPIN_PIVOT := 0.8      ## 칼(+Y 날) 위 도는 축 자리(m): 날밑 0.55 ~ 칼끝 1.6 사이
const KB_BIG_R := 3.5        ## 칼바람 셋째(큰) 검기 바깥 반지름 — 기술 연출표 「셋째 검기만 두 배로」(작은 검기 1.75의 두 배, 판정 너비 6m와 맞춤, g1.3.279)

## 바닥에 남는 것 종류 → [룬 원 색, 흰 핵 색, 불빛 색, 불빛 세기]
const ZONE_LOOK := {
	"flare": [GOLD, PALE, Color(1.0, 0.86, 0.6), 2.6],
	"rain": [GOLD, PALE, Color(1.0, 0.82, 0.55), 1.2],
	"lantern": [AMBER, PALE, Color(1.0, 0.7, 0.38), 2.0],
	"fire": [EMBER, GOLD, Color(1.0, 0.5, 0.2), 2.4],
	"frost": [FROST, FROST_W, Color(0.6, 0.85, 1.0), 0.9],
	"ember": [EMBER, GOLD, Color(1.0, 0.5, 0.2), 0.9],
	"trap": [GOLD, PALE, Color(1.0, 0.88, 0.6), 0.7],
	"wind": [WIND, PALE, Color(0.6, 0.9, 0.8), 0.3],          ## 바람의 길(돌개 a2)
	"wind_pit": [WIND, PALE, Color(0.6, 0.9, 0.8), 0.8],      ## 바람 구덩이(덫 b2)
	"crack": [EMBER, GOLD, Color(1.0, 0.5, 0.2), 0.8],        ## 하늘 가르기 땅 금(칼바람 b2)
	"sky_path": [PALE, PALE, Color(1.0, 0.9, 0.7), 0.4],      ## 하늘길(매눈 a2)
	"frost_field": [FROST, FROST_W, Color(0.6, 0.85, 1.0), 1.2],
	"fire_pillar": [EMBER, GOLD, Color(1.0, 0.5, 0.2), 3.0],
	"bolt_line": [Color(0.66, 0.6, 1.0), Color(0.9, 0.88, 1.0), Color(0.7, 0.65, 1.0), 0.6],   ## 번개살이 지난 줄(g1.3.294, 연출 전 — 색만)
	"bolt_net": [Color(0.66, 0.6, 1.0), Color(0.9, 0.88, 1.0), Color(0.7, 0.65, 1.0), 0.8],    ## 번개 그물(번개살 a2)
	# 활 전직(g1.3.297, 연출 전 — 색만 · 전용 이펙트는 그래픽 작업 때): 광휘의 비 빛기둥·하늘 문 = 화살비 색, 하늘을 매는 시위·어두운 하늘은 그림 없음
	"light_rain": [GOLD, PALE, Color(1.0, 0.82, 0.55), 1.2],
	"sky_gate": [GOLD, PALE, Color(1.0, 0.86, 0.6), 2.0],
	"sky_strings": [PALE, PALE, Color(0.85, 0.9, 1.0), 0.0],
	"dark_sky": [Color(0.2, 0.2, 0.3), Color(0.3, 0.3, 0.4), Color(0.3, 0.3, 0.45), 0.0],
	"star_river": [Color(0.8, 0.88, 1.0), Color(1.0, 1.0, 1.0), Color(0.85, 0.9, 1.0), 0.5],
	# 지팡이 다시 짬(g1.3.308·309, 연출 전 — 색만): 벼락·그늘 문자, 그믐 기둥 자리, 큰 진, 태양탑 빛 자리, 만월(화면만 해서 숨김)
	"bolt": [Color(0.66, 0.6, 1.0), Color(0.9, 0.88, 1.0), Color(0.7, 0.65, 1.0), 0.9],
	"shadow": [Color(0.35, 0.3, 0.5), Color(0.6, 0.55, 0.75), Color(0.45, 0.4, 0.7), 0.4],
	"dusk": [Color(0.35, 0.3, 0.5), Color(0.6, 0.55, 0.75), Color(0.45, 0.4, 0.7), 0.6],
	"glyph_array": [GOLD, PALE, Color(1.0, 0.86, 0.6), 1.4],
	"sun_tower": [AMBER, PALE, Color(1.0, 0.7, 0.38), 1.2],
	"full_moon": [Color(0.8, 0.88, 1.0), Color(1.0, 1.0, 1.0), Color(0.85, 0.9, 1.0), 0.0],
}
## 바닥 그림을 그리지 않는 장판(넓이가 화면만 해서 룬 고리로 그리면 판 전체가 금빛이 됨 — 전용 연출 전까지 판정만).
const ZONE_HIDE := ["sky_strings", "dark_sky", "storm_rain", "full_moon"]
## 룬 변화가 남긴 바닥(rune·fire)은 그 계열 색(g1.3.202 — 전엔 모두 금빛 신호탄 색이었다).
const ELEM_LOOK := {
	"ember": [EMBER, GOLD, Color(1.0, 0.5, 0.2), 1.6],
	"frost": [FROST, FROST_W, Color(0.6, 0.85, 1.0), 1.0],
	"bolt": [Color(0.66, 0.6, 1.0), Color(0.9, 0.88, 1.0), Color(0.7, 0.65, 1.0), 1.2],
	"shadow": [Color(0.4, 0.26, 0.6), Color(0.62, 0.48, 0.78), Color(0.45, 0.3, 0.62), 0.5],
	"blade": [Color(0.8, 0.88, 1.0), Color(1.0, 1.0, 1.0), Color(0.85, 0.9, 1.0), 0.6],
}

var world: World
var player_view: ActorView
var staff_fx: StaffFx                  ## 점등사 기술의 제 그림
var art_fx: ArtFx
var bolt_fx: BoltFx
var shield_fx: ShieldFx
var axe_fx: AxeFx
var twin_fx: TwinFx
var sfx: SkillFx
var fx: CombatFx
var quality := 1

var _glow: SkillFx.Particles
var _rng := RandomNumberGenerator.new()
var _proj: Dictionary = {}     ## id → {node, style}
var _zones: Dictionary = {}    ## id → {decal, mat, light, extra, kind, t, end_t(-1 = 살아 있음), r, pos}
var _mark: Node3D
var _mark_ring: MeshInstance3D
var _ward: MeshInstance3D
var _ward_mat: ShaderMaterial
var _ward_hit := 0.0   ## 막이 방금 깎인 만큼 번쩍(1 → 0)
var _ward_was := 0.0
var _ward_broke := 0
var _gusts: Array[Dictionary] = []   # 이어 쫓기의 바람 칼날 {node, mat, a, b, t, f, ids, n, r}
var _lanterns: Array[Node3D] = []
var vfx: VfxKit   ## 잔상 띠·번쩍·불티 줄(g1.3.130, WorldView가 넣음)
var _lights: Array[OmniLight3D] = []
var _light_t: PackedFloat32Array = PackedFloat32Array()
var _light_life: PackedFloat32Array = PackedFloat32Array()
var _light_e: PackedFloat32Array = PackedFloat32Array()
var _light_next := 0
var _clock := 0.0
var _blink_from := Vector2.INF
var enemy_at := Callable()     ## 적 번호 → 그려진 몸 자리(WorldView가 넣음)
var _mark_k := 0.0             ## 나타남·사라짐 0~1(표식 · 등불막 · 궤도 등불, g1.3.195 — 한 프레임에 불쑥 나타나지 않게)
var _mark_was := -1
var _ward_k := 0.0
var _lant_k := 0.0
var _last_dash_n := 0
var _mats: Dictionary = {}
var _held: Dictionary = {}     ## 바람 덫에 묶인 적 id → {node, end} (발목·무릎을 감고 도는 바람 고리)
var _art_last := -1.0          ## 지난 프레임의 기술 시간(매의 눈 만작 번쩍 한 번)
var _art_acc := 0.0


func setup(w: World, pv: ActorView, skill_fx: SkillFx, combat_fx: CombatFx) -> void:
	world = w
	player_view = pv
	sfx = skill_fx
	fx = combat_fx
	_rng.seed = 11
	var gm := ShaderMaterial.new()
	gm.shader = GLOW_SHADER
	_glow = SkillFx.Particles.new(self, N_GLOW, gm, 1.0)
	for i in N_LIGHT:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		add_child(l)
		_lights.append(l)
	_light_t.resize(N_LIGHT)
	_light_life.resize(N_LIGHT)
	_light_e.resize(N_LIGHT)
	for i in N_LIGHT:
		_light_t[i] = -1.0
	_build_mark()
	_build_ward()


## 지금 주인공이 이 연출을 쓰는 직업인가(파수꾼은 SkillFx).
func active() -> bool:
	return world.player != null and world.player.class_id != "berserker"


func clear_all() -> void:
	for id: int in _proj.keys():
		(_proj[id]["node"] as Node3D).queue_free()
	_proj.clear()
	for id: int in _zones.keys():
		_free_zone(_zones[id])
	_zones.clear()
	for id: int in _held.keys():
		(_held[id]["node"] as Node3D).queue_free()
	_held.clear()
	for g: Dictionary in _gusts:
		(g["node"] as Node3D).queue_free()
		for rid: int in g["ids"]:
			vfx.ribbon_end(rid)
	_gusts.clear()


# ------------------------------------------------------------------ 매 프레임

func render(alpha: float) -> void:
	var dt := get_process_delta_time()
	if dt <= 0.0:
		dt = 1.0 / 60.0
	_clock += dt
	if world.combat == null:
		return
	_sync_projectiles(alpha, dt)
	_sync_zones(dt)
	_tick_mark(dt)
	_tick_ward(dt)
	_tick_lanterns(alpha, dt)
	_tick_blink()
	_tick_arts(dt)
	_tick_held(dt)
	_tick_gusts(dt)
	_glow.tick(dt)
	_tick_lights(dt)


func _sync_projectiles(alpha: float, dt: float) -> void:
	var seen := {}
	var blades_out := 0
	for pr: Dictionary in world.combat.projectiles:
		var id := int(pr["id"])
		seen[id] = true
		var style := str(pr["style"])
		if style.begins_with("glyph") or style.begins_with("form_") or GlyphFx.takes(style) or (art_fx != null and art_fx.takes(style)) or (bolt_fx != null and bolt_fx.takes(style)) or (shield_fx != null and shield_fx.takes(pr)) or (axe_fx != null and axe_fx.takes(pr)):
			continue   # 날아가는 룬 문자는 RuneGlyphFx가 그린다(칼이 새긴 글자 그대로)
		if not _proj.has(id):
			var n := _make_proj(style)
			add_child(n)
			_proj[id] = {"node": n, "style": style, "last": Vector3.INF, "rib": _ribbon_for(style), "off": _launch_off(pr)}
		var rec: Dictionary = _proj[id]
		var node := rec["node"] as Node3D
		var a: Vector2 = pr["prev"]
		var b: Vector2 = pr["pos"]
		var p2 := a.lerp(b, alpha)
		var d: Vector2 = pr["dir"]
		var at := Vector3(p2.x, PROJ_Y, p2.y)
		var off: Vector3 = rec.get("off", Vector3.ZERO)
		if off != Vector3.ZERO:   # 활에서 떠남: 처음 LAUNCH_BLEND m 동안 활 자리 → 판정 길로 옮겨 붙음
			var flown := (pr["from"] as Vector2).distance_to(p2)
			at += off * (1.0 - smoothstep(0.0, LAUNCH_BLEND, flown))
		if style == "arrow_seek":   # 바람의 추적: 하늘로 솟았다가 쫓는 적 위에서 내리꽂힘
			at.y += _seek_lift(pr)
		node.position = at
		node.rotation = Vector3(0, -d.angle(), 0)
		if style == "arrow_seek" and rec["last"] != Vector3.INF:
			var v: Vector3 = at - (rec["last"] as Vector3)
			node.rotation.z = atan2(v.y, maxf(Vector2(v.x, v.z).length(), 0.001))
		elif style == "arrow_whirl":
			node.rotate_object_local(Vector3.RIGHT, _clock * 26.0)   # 화살이 제 축으로 돈다
			_whirl_wind(rec, at, Vector3(d.x, 0, d.y))
		elif style == "arrow_hawk" and vfx != null:
			if not rec.has("rib2"):
				rec["rib2"] = vfx.ribbon_begin(Color(EMBER.r, EMBER.g, EMBER.b, 0.6), 1.3, 0.3)
			vfx.ribbon_add(int(rec["rib2"]), at)
		if style.begins_with("bolt") or style == "book":
			node.rotate_object_local(Vector3.RIGHT, _clock * 9.0)
		_trail(style, rec, at, Vector3(d.x, 0, d.y), dt)
		if style in BLADE_STYLES:
			if style == "spin_blade":
				blades_out += 1
			_tick_blade_proj(pr, rec, node, at, Vector3(d.x, 0, d.y), dt)
		elif vfx != null:
			vfx.ribbon_add(int(rec["rib"]), at)
		rec["last"] = at
	for id: int in _proj.keys():
		if not seen.has(id):
			(_proj[id]["node"] as Node3D).queue_free()
			if vfx != null:
				vfx.ribbon_end(int(_proj[id]["rib"]))
				vfx.ribbon_end(int(_proj[id].get("rib2", -1)))
				for sp: int in _proj[id].get("sp", []):
					vfx.ribbon_end(sp)
			_proj.erase(id)
	# 선회검이 날아가 있는 동안 손에 든 칼을 숨긴다(빈손으로 기다렸다 받음)
	var m := player_view.model if player_view != null else null
	if m != null and m.weapon != null and m.weapon_kind == "greatsword" and m.weapon.visible != (blades_out == 0):
		m.weapon.visible = blades_out == 0


## 화살이 활에서 떠나 보이게(g1.3.217, 성훈 님 「화살이 몸에서 떨어진 땅에서 출발」): 판정 탄은 몸 앞 0.5m·높이 1.25m에서
## 나가지만 활은 그 순간 손에 있다 → 주인공이 쏜 화살은 처음 자리를 활(시위 받침)로 옮겨 그리고, LAUNCH_BLEND m 날며 판정 길에 붙인다.
const LAUNCH_BLEND := 2.5


func _launch_off(pr: Dictionary) -> Vector3:
	var style := str(pr["style"])
	if not style.begins_with("arrow") or player_view == null or player_view.model == null or str(pr["src"]) == "" \
			or player_view.model.weapon_kind != "bow":
		return Vector3.ZERO
	if (pr["from"] as Vector2).distance_to(world.player.pos) > 1.2:
		return Vector3.ZERO   # 몸에서 나가지 않은 탄(튕김·되짚음·터져 나온 것)
	var f: Vector2 = pr["from"]
	var tip := player_view.model.bow_launch_point()
	var off := tip - Vector3(f.x, PROJ_Y, f.y)
	return off if off.length() < 2.0 else Vector3.ZERO


## 날아가는 것 뒤의 잔상 띠(g1.3.130): 화살 = 가늘고 긴 흰 금빛, 꿰는 화살 = 굵고 오래, 룬 탄 = 호박빛 굵은 띠.
## 참고작처럼 점 알갱이가 아니라 이어진 띠 — 흰 핵은 HDR이라 빛이 번진다(fx_ribbon.gdshader).
func _ribbon_for(style: String) -> int:
	if vfx == null or style.begins_with("crescent"):
		return -1   # 칼바람 초승달은 셰이더 판 자체가 잔상(결이 뒤로 흐름)
	if style == "spin_blade":
		return -1   # 둘레의 불바람은 ArtFx가 그린다
	if style == "sun_roll":   # 칼끝이 그리는 잿불 고리(돌며 나아가 나선 띠가 남음)
		return vfx.ribbon_begin(Color(EMBER.r, EMBER.g, EMBER.b, 2.4), 1.2, 0.4)
	if style == "spin_blade_light":   # 빛 칼: 금빛 띠
		return vfx.ribbon_begin(Color(GOLD.r, GOLD.g, GOLD.b, 1.8), 0.36, 0.22)
	if style == "fire_pillar":
		return vfx.ribbon_begin(Color(EMBER.r, EMBER.g, EMBER.b, 1.8), 1.0, 0.3)
	if style == "gate_wave" or style == "sky_split":
		return -1
	var s := style.trim_prefix("shadow_")
	var c := Color(1.0, 0.62, 0.28, 1.3)   # 보통 화살: 호박 룬빛 꼬리(g1.3.217 — 흰 금빛 띠는 흰 레이저처럼 보였다)
	var w := 0.1
	var life := 0.14
	match s:
		"arrow_heavy":
			c = GOLD
			w = 0.24
			life = 0.2
		"arrow_pierce":
			c = Color(GOLD.r, GOLD.g, GOLD.b, 2.2)
			w = 0.55
			life = 0.4
		"arrow_rapid":   # 질풍 연사: 가늘고 짧게(여덟 줄이 겹쳐 빗줄기처럼)
			c = Color(PALE.r, PALE.g, PALE.b, 1.3)
			w = 0.13
			life = 0.14
		"arrow_whirl":
			c = Color(WIND.r, WIND.g, WIND.b, 1.4)
			w = 0.32
			life = 0.22
		"arrow_skip":
			c = Color(SKIP.r, SKIP.g, SKIP.b, 1.6)
			w = 0.2
			life = 0.4
		"arrow_hawk", "arrow_spear":   # 매의 눈: 굵은 흰 막대가 아니라 가는 불줄기 — 둘레 줄기는 _art_fire가 뿌린다
			c = Color(GOLD.r, GOLD.g, GOLD.b, 1.3)
			w = 0.42
			life = 0.34
		"arrow_seek":   # 바람의 추적: 휜 길이 다 보이게 길게
			c = Color(GOLD.r, GOLD.g, GOLD.b, 1.6)
			w = 0.22
			life = 0.6
		"feather":
			c = GOLD
			w = 0.2
			life = 0.3
		"bolt":
			c = Color(AMBER.r, AMBER.g, AMBER.b, 1.4)
			w = 0.34
			life = 0.18
		"bolt_big":
			c = Color(AMBER.r, AMBER.g, AMBER.b, 2.0)
			w = 0.6
			life = 0.26
		"book":
			c = AMBER
			w = 0.2
			life = 0.3
	if style.begins_with("shadow_"):
		c = Color(SHADOW.r, SHADOW.g, SHADOW.b, 0.8)
	return vfx.ribbon_begin(c, w, life)


## 날아가는 동안 뒤로 흩어지는 빛 알갱이(간격 0.18m 안팎).
func _trail(style: String, rec: Dictionary, at: Vector3, fwd: Vector3, _dt: float) -> void:
	var last: Vector3 = rec["last"]
	if last == Vector3.INF:
		return
	# g1.3.192(성훈 님 지적 24 「발밑에서 흰 점이 줄지어 흐름 — 오줌 싸?」): 보통 화살 뒤 흰 알갱이가 화살이 꽂힌 뒤에도
	# 0.3초 넘게 발밑부터 줄로 남아 떨어져 보였다. 화살은 이어진 띠(_ribbon_for)만 남기고 알갱이는 뺀다(무거운·꿰는 화살은 금빛 그대로).
	if style.trim_prefix("shadow_") in ["arrow", "feather"]:
		return
	var dist := at.distance_to(last)
	var gap := 0.18 if quality > 0 else 0.4
	var n := mini(int(dist / gap), 10)
	var c := PALE
	var sz := 0.17
	var life := 0.34
	match style:
		"arrow_heavy":
			c = GOLD
			sz = 0.2
			life = 0.4
		"arrow_pierce":
			c = GOLD
			sz = 0.3
			life = 0.55
		"arrow_rapid":
			sz = 0.1
			life = 0.18
		"arrow_whirl":
			c = WIND
			sz = 0.22
			life = 0.45
		"arrow_skip":
			c = SKIP
			sz = 0.15
			life = 0.4
		"arrow_hawk":
			c = GOLD
			sz = 0.36
			life = 0.6
		"arrow_seek":
			c = GOLD
			sz = 0.16
			life = 0.5
		"feather":
			c = GOLD
			sz = 0.16
		"bolt":
			c = AMBER
			sz = 0.22
			life = 0.32
		"bolt_big":
			c = AMBER
			sz = 0.36
			life = 0.45
		"book":
			c = AMBER
			sz = 0.14
		"spin_blade":
			c = EMBER
			sz = 0.15
			life = 0.4
		"crescent", "crescent_r":
			c = AMBER
			sz = 0.2
			life = 0.32
		"crescent_big":
			c = AMBER
			sz = 0.3
			life = 0.42
	if style.begins_with("shadow_"):
		c = SHADOW
	for i in n:
		var p := last.lerp(at, (float(i) + _rng.randf()) / float(maxi(n, 1)))
		var jit := Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.05, 0.05))
		_glow.emit(p + jit, -fwd * _rng.randf_range(0.3, 1.2) + jit * 4.0, sz, sz * 0.2, life, c, 0.4, 2.0, 0.0, _rng)


func _sync_zones(dt: float) -> void:
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if str(z.get("form", "")) != "" or RuneFx.loose(z) or LateFx.owns(z) or ArtFx.owns(z) or (bolt_fx != null and bolt_fx.owns(z)) or (shield_fx != null and shield_fx.owns(z)) or (axe_fx != null and axe_fx.owns(z)) or (twin_fx != null and twin_fx.owns(z)):   # FormFx·ArtFx가 그린다
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _make_zone(z)
		var rec: Dictionary = _zones[id]
		rec["t"] = float(rec["t"]) + dt
		rec["left"] = float(z["left"])
		if bool(z.get("follow", false)) or float(z.get("drift", 0.0)) > 0.0 or str(z.get("chase", "")) != "":
			_move_zone_rec(rec, z["pos"])
		_tick_zone(rec, dt)
	for id: int in _zones.keys():
		var rec: Dictionary = _zones[id]
		if not seen.has(id) and float(rec["end_t"]) < 0.0:
			rec["end_t"] = 0.0
		if float(rec["end_t"]) >= 0.0:
			rec["end_t"] = float(rec["end_t"]) + dt
			var f := clampf(float(rec["end_t"]) / 0.6, 0.0, 1.0)
			(rec["mat"] as ShaderMaterial).set_shader_parameter(&"fade", 1.0 - f)
			var l := rec["light"] as OmniLight3D
			if l != null:
				l.light_energy = float(rec["energy"]) * (1.0 - f) * float(rec.get("lit", 1.0))
			var ex := rec["extra"] as Node3D
			if ex != null:   # 빛 기둥은 가늘어지고 등불은 오므라들며 꺼진다(예전엔 끝나는 프레임에 툭 사라짐)
				var g := maxf(1.0 - f * f * (3.0 - 2.0 * f), 0.01)
				ex.scale = Vector3(g, 1.0, g) if str(rec["kind"]) == "flare" else Vector3.ONE * g
			if f >= 1.0:
				_free_zone(rec)
				_zones.erase(id)


## 움직이는 바닥(고유 룬 follow·drift): 그림·빛·위에 뜬 것을 같이 옮긴다.
func _move_zone_rec(rec: Dictionary, p2: Vector2) -> void:
	var to := Vector3(p2.x, 0, p2.y)
	var d: Vector3 = to - (rec["pos"] as Vector3)
	if d.length_squared() < 1e-6:
		return
	rec["pos"] = to
	for k: String in ["decal", "light", "extra"]:
		var n := rec.get(k) as Node3D
		if n != null and is_instance_valid(n):
			n.position += d


func _look(rec: Dictionary) -> Array:
	var k := str(rec["glyph"]) if str(rec["glyph"]) != "" else str(rec["kind"])
	var el := str(rec.get("elem", ""))
	if el != "" and (k == "rune" or k == "fire") and ELEM_LOOK.has(el):
		return ELEM_LOOK[el]
	if not ZONE_LOOK.has(k) and ELEM_LOOK.has(el):
		return ELEM_LOOK[el]
	return ZONE_LOOK.get(k, ZONE_LOOK["flare"])


func _make_zone(z: Dictionary) -> Dictionary:
	var pos: Vector2 = z["pos"]
	var r := float(z["r"])
	var rec := {"id": int(z["id"]), "kind": str(z["kind"]), "glyph": str(z["glyph"]), "pos": Vector3(pos.x, 0, pos.y), "r": r,
		"t": 0.0, "end_t": -1.0, "time": float(z["time"]), "left": float(z["left"]), "acc": 0.0, "elem": str(z.get("elem", ""))}
	var look := _look(rec)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	mi.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = RUNE_SEAL_SHADER
	m.set_shader_parameter(&"press", SkillFx.TEX_RUNE)
	m.set_shader_parameter(&"cell", Vector2(int(z["id"]) % 4, 0 if int(z["id"]) % 2 == 0 else 2))
	m.set_shader_parameter(&"seed", _rng.randf() * 10.0)
	m.set_shader_parameter(&"hot", look[0])
	m.set_shader_parameter(&"white", look[1])
	m.set_shader_parameter(&"rune", 1.0)
	m.set_shader_parameter(&"reveal", 0.0)
	m.set_shader_parameter(&"heat", 1.0)
	m.set_shader_parameter(&"fade", 1.0)
	m.set_shader_parameter(&"scorch", 0.55 if str(z["kind"]) == "fire" else 0.25)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, 0.04 + 0.001 * float(int(z["id"]) % 20), pos.y)
	var dsize := r * 2.0 * (1.0 if str(z["kind"]) != "rain" else 1.08)
	mi.scale = Vector3(dsize, 1.0, dsize)
	mi.visible = not ZONE_HIDE.has(str(z["kind"])) and not RuneFx.owns(z) and not PathFx.owns(z) and not EvoFx.owns(z) and not ArtFx.owns(z) and not (shield_fx != null and shield_fx.owns(z)) and not (axe_fx != null and axe_fx.owns(z)) and not (twin_fx != null and twin_fx.owns(z)) and not (staff_fx != null and staff_fx.owns(z))   # 타는 땅은 RuneFx가 불꽃·잉걸 금으로 그림
	add_child(mi)
	rec["decal"] = mi
	rec["mat"] = m
	rec["energy"] = float(look[3])
	rec["light"] = null
	if quality > 0:
		var l := OmniLight3D.new()
		l.light_color = look[2]
		l.omni_range = r * 1.6 + 1.5
		l.omni_attenuation = 1.2
		l.light_energy = 0.0
		l.position = Vector3(pos.x, 1.6 if str(z["kind"]) != "lantern" else 2.4, pos.y)
		add_child(l)
		rec["light"] = l
	var extra: Node3D = null
	match str(z["kind"]):
		"flare":   # 빛 기둥: 꽂힌 화살 위로 솟는 옅은 빛 기둥(더해 그리기)
			extra = _beam(r * 0.16, 5.5, GOLD)
			extra.position = Vector3(pos.x, 0, pos.y)
		"lantern":   # 공중에 뜬 큰 등불(쇠 살 + 호박 핵)
			extra = _lantern_node(1.6)
			extra.position = Vector3(pos.x, 2.4, pos.y)
		"trap":   # 바람 덫: 땅에 비스듬히 박힌 빛 화살 + 발목 높이에서 도는 바람 고리 — 활에서 호를 그리며 날아와 꽂힘
			extra = _trap_node()
			extra.position = Vector3(pos.x, 0, pos.y)
			extra.rotation.y = _rng.randf() * TAU
			extra.scale = Vector3.ONE * 0.01
			if vfx != null and player_view != null and player_view.model != null:
				var tip := player_view.model.bow_tip()
				vfx.arc(tip, Vector3(pos.x, 0.25, pos.y), Color(GOLD, 2.0), 0.12, 0.22, 0.6 + 0.06 * tip.distance_to(Vector3(pos.x, 0, pos.y)))
	if extra != null:
		add_child(extra)
	rec["extra"] = extra
	# 놓는 순간: 빛이 번쩍 + 둘레로 알갱이
	_burst(Vector3(pos.x, 0.3, pos.y), look[0], 14 if quality > 0 else 6, 3.0, 0.5)
	if vfx != null:   # 놓는 순간의 빛 줄기(신호탄은 하늘로 솟고, 화살비는 하늘에서 쏟아짐)
		var base := Vector3(pos.x, 0.1, pos.y)
		var col: Color = look[0]
		match str(z["kind"]):
			"flare":
				vfx.beam(base, base + Vector3(0, 16.0, 0), Color(col, 2.4), 0.7, 0.45)
				vfx.ring_burst(base, col, 20, 7.0)
			"rain":
				for k in 5:
					var off := Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r)) * 0.7
					vfx.beam(base + off + Vector3(-1.5, 14.0, -1.0), base + off, Color(col, 2.0), 0.22, 0.25)
			"glyph":
				vfx.star(base + Vector3(0, 1.0, 0), col, r * 0.8, 0.14, 4.0)
			"lantern":   # 꺼지지 않는 등「초롱」(g1.3.154): 땅에서 등까지 빛이 타고 올라 불이 붙고, 등 위로 가는 기둥 + 밝아질 둘레 고리
				var lamp := base + Vector3(0, 2.3, 0)
				vfx.beam(base, lamp, Color(AMBER, 1.8), 0.32, 0.45)
				vfx.beam(lamp, lamp + Vector3(0, 9.0, 0), Color(col, 1.6), 0.16, 0.5)
				vfx.star(lamp, col, 2.4, 0.2, 4.0)
				vfx.ring_burst(base, col, 18, r * 1.4)
				vfx.light(lamp, col, 4.0, r + 4.0, 0.5)
				fx.shock(base, r, 0.7, AMBER)
	return rec


func _tick_zone(rec: Dictionary, dt: float) -> void:
	var t := float(rec["t"])
	var m := rec["mat"] as ShaderMaterial
	m.set_shader_parameter(&"reveal", clampf(t / 0.25, 0.0, 1.0))
	# 남은 시간 마지막 1초 동안 식는다
	var left := float(rec["left"])
	m.set_shader_parameter(&"heat", clampf(0.45 + 0.55 * left, 0.45, 1.0))
	var l := rec["light"] as OmniLight3D
	var look := _look(rec)
	var pulse := 0.85 + 0.15 * sin(_clock * 5.0 + float(rec["id"]))
	if l != null and float(rec["end_t"]) < 0.0:
		var lit := pulse * clampf(left / 0.6, 0.3, 1.0)
		rec["lit"] = lit   # 끝날 때 이 밝기에서 이어 꺼진다
		l.light_energy = float(rec["energy"]) * smoothstep(0.0, 0.15, t) * lit
	var at: Vector3 = rec["pos"]
	var r := float(rec["r"])
	rec["acc"] = float(rec["acc"]) + dt
	var k := 1.0 if quality > 0 else 0.4
	match str(rec["kind"]):
		"flare":
			var ex := rec["extra"] as Node3D
			if ex != null:
				ex.scale = Vector3(1.0, clampf(t / 0.2, 0.05, 1.0), 1.0)
			while float(rec["acc"]) > 0.05 / k:
				rec["acc"] = float(rec["acc"]) - 0.05 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.35)
				_glow.emit(at + d + Vector3(0, 0.2, 0), Vector3(0, _rng.randf_range(2.0, 4.0), 0), 0.16, 0.05, 1.0, GOLD, 0.5, 0.6, 0.0, _rng)
		"rain":   # 하늘에서 빛 화살이 쏟아진다: 위에서 떨어지는 빛줄기 + 꽂힌 자리 흙먼지
			while float(rec["acc"]) > 0.022 / k:
				rec["acc"] = float(rec["acc"]) - 0.022 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * sqrt(_rng.randf()) * r
				var top := at + d + Vector3(-1.2, 7.0, -1.2)
				_glow.emit(top, Vector3(1.2, -7.0, 1.2) * 3.2, 0.2, 0.12, 0.32, PALE, 0.0, 0.0, 0.0, _rng)
				if _rng.randf() < 0.25:
					sfx._impact.dust(at + d, 1, 0.1, 1.2, 0.7, 0.3, Vector3.ZERO, 0.2)
				if vfx != null and _rng.randf() < 0.18:   # 몇 발은 빛 꼬리를 단 화살 + 꽂힌 자리 불티
					vfx.beam(top, at + d + Vector3(0, 0.05, 0), Color(GOLD, 1.8), 0.14, 0.14)
					vfx.sparks(at + d + Vector3(0, 0.1, 0), Vector3.UP, GOLD, 4, 4.0, 70.0, 0.3, 0.2, 10.0)
		"lantern":
			var ex := rec["extra"] as Node3D
			if ex != null:
				ex.position.y = 2.4 + 0.12 * sin(_clock * 2.0)
				ex.scale = Vector3.ONE * smoothstep(-0.03, 0.3, t)
				ex.rotation.y += dt * 0.8
			# 등불이 숨 쉬듯 1.6초마다 둘레(밝아진 땅 끝)까지 빛 고리를 민다 — 안이 지켜지는 곳임을 보이게(g1.3.154)
			var beat := int(t / 1.6)
			if beat != int(rec.get("beat", 0)) and float(rec["left"]) > 0.5:
				rec["beat"] = beat
				fx.shock(at + Vector3(0, 0.05, 0), r, 0.9, Color(AMBER, 0.7))
				if vfx != null:
					vfx.star(at + Vector3(0, 2.4, 0), AMBER, 1.2, 0.18, 2.5)
			while float(rec["acc"]) > 0.12 / k:
				rec["acc"] = float(rec["acc"]) - 0.12 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(r * 0.6, r)
				_glow.emit(at + d + Vector3(0, 0.1, 0), Vector3(0, _rng.randf_range(0.6, 1.4), 0), 0.12, 0.04, 1.4, AMBER, 0.2, 0.3, 0.0, _rng)
		"fire":   # 대일몰 뒤 불길: 땅에서 불티가 솟고 아지랑이처럼 흔들린다
			while float(rec["acc"]) > 0.03 / k:
				rec["acc"] = float(rec["acc"]) - 0.03 / k
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * sqrt(_rng.randf()) * r
				_glow.emit(at + d + Vector3(0, 0.1, 0), Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.5, 3.5), _rng.randf_range(-0.4, 0.4)),
					0.24, 0.06, _rng.randf_range(0.5, 0.9), EMBER if _rng.randf() < 0.6 else GOLD, 1.2, 0.8, 0.0, _rng)
		"trap":   # 꽂히는 순간(0.14초) 커지며 흙이 튐 → 걸린 뒤엔 고리가 돌고, 둘레로 바람 알갱이가 낮게 돈다
			var ex := rec["extra"] as Node3D
			if ex != null:
				var g := clampf((t - 0.12) / 0.08, 0.0, 1.0)
				ex.scale = Vector3.ONE * maxf(g, 0.01)
				var ring := ex.get_meta("ring") as Node3D
				ring.rotation.y += dt * (6.0 if t > 0.4 else 2.0)
				ring.position.y = 0.32 + 0.05 * sin(_clock * 3.0 + float(rec["id"]))
				if g >= 1.0 and not rec.has("landed"):
					rec["landed"] = true
					sfx._impact.dust(at, 4, 0.3, 2.0, 0.8, 0.35, Vector3.ZERO, 0.25)
					_burst(at + Vector3(0, 0.3, 0), GOLD, 10, 2.5, 0.3)
					if vfx != null:
						vfx.star(at + Vector3(0, 0.4, 0), GOLD, 1.0, 0.1, 3.0)
			while float(rec["acc"]) > 0.1 / k:
				rec["acc"] = float(rec["acc"]) - 0.1 / k
				var a := _clock * 2.5 + _rng.randf() * TAU
				var d := Vector3(cos(a), 0, sin(a)) * r * _rng.randf_range(0.7, 1.0)
				var tang := Vector3(-sin(a), 0, cos(a)) * 2.2
				_glow.emit(at + d + Vector3(0, 0.15, 0), tang + Vector3(0, 0.4, 0), 0.1, 0.03, 0.5, WIND if t > 0.4 else PALE, 0.0, 1.5, 0.0, _rng)
		"glyph":   # 새긴 문자: 문자 둘레로 천천히 도는 알갱이(서리 = 아래로 내려앉음, 잿불 = 위로 오름)
			var frost := str(rec["glyph"]) == "frost"
			while float(rec["acc"]) > 0.09 / k:
				rec["acc"] = float(rec["acc"]) - 0.09 / k
				var a := _clock * 1.3 + _rng.randf() * TAU
				var d := Vector3(cos(a), 0, sin(a)) * r * _rng.randf_range(0.75, 0.95)
				var v := Vector3(0, -0.3 if frost else _rng.randf_range(0.8, 1.8), 0)
				_glow.emit(at + d + Vector3(0, 0.4 if frost else 0.1, 0), v, 0.13, 0.04, 0.9, look[0], 0.0 if frost else 0.6, 0.5, 0.0, _rng)


func _free_zone(rec: Dictionary) -> void:
	for k: String in ["decal", "light", "extra"]:
		var n: Node = rec.get(k)
		if n != null and is_instance_valid(n):
			n.queue_free()


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> void:
	var est := str(e.get("style", ""))
	if e.has("art_drawn"):   # ArtFx가 그렸다 — 시위를 놓는 몸짓만 여기서
		if e["kind"] == &"proj_fire" and active() and est.begins_with("arrow") and player_view != null and player_view.model != null:
			player_view.model.bow_loose()
		return
	if est.begins_with("glyph") or est.begins_with("form_") or (not active() and not est in BLADE_STYLES and e["kind"] != &"ember_flare"):   # 불씨 고리는 파수꾼 것
		return
	if est in BLADE_STYLES:
		_blade_event(e, est)
		return
	match e["kind"]:
		&"proj_fire":
			var p: Vector2 = e["pos"]
			var d: Vector2 = e["dir"]
			var style := str(e["style"])
			var at := Vector3(p.x, PROJ_Y, p.y)
			if style.begins_with("arrow") and player_view != null and player_view.model != null:
				player_view.model.bow_loose()   # 시위를 놓는다(g1.3.188 — 당긴 시위·빛 화살이 이 순간 풀림)
			# g1.3.217: 화살 쏘는 번쩍은 흰빛(PALE) 대신 따뜻한 금빛 — 흰 번쩍·흰 띠가 「흰 레이저」로 읽혔다
			var c := AMBER if style.begins_with("bolt") or style == "book" else Color(1.0, 0.72, 0.38)
			if style.begins_with("shadow_"):
				c = SHADOW
			var big := style in ["arrow_heavy", "arrow_pierce", "bolt_big"]
			for i in (8 if big else 3):
				var v := Vector3(d.x, 0, d.y).rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * _rng.randf_range(1.0, 3.5)
				_glow.emit(at, v + Vector3(0, _rng.randf_range(0.0, 1.0), 0), 0.14 if big else 0.1, 0.03, 0.25, c, 0.0, 3.0, 0.0, _rng)
			if vfx != null:   # 활시위·지팡이 끝 번쩍(쏘는 순간이 보이게)
				var fwd := Vector3(d.x, 0, d.y)
				vfx.star(at + fwd * 0.4, c, 1.1 if big else 0.6, 0.1, 3.0 if big else 2.2)
				if big:
					vfx.sparks(at, fwd, c, 16, 14.0, 22.0, 0.8, 0.22, 2.0)
					vfx.sparks(at, -fwd + Vector3(0, 0.4, 0), c, 8, 5.0, 60.0, 0.4, 0.3, 6.0)
			if big:
				_flash(at, c, 1.6, 5.0, 0.18, 0.1)
				if style == "arrow_pierce":
					fx.shock(Vector3(p.x, 0.1, p.y) + Vector3(d.x, 0, d.y) * 0.8, 1.6, 0.25, GOLD)
					sfx.shake_req = maxf(sfx.shake_req, 0.14)
			_art_fire(style, at, Vector3(d.x, 0, d.y))
		&"proj_end":
			var p: Vector2 = e["pos"]
			var style := str(e["style"])
			if not style.begins_with("bolt"):
				_burst(Vector3(p.x, PROJ_Y * 0.6, p.y), PALE if not style.begins_with("shadow_") else SHADOW, 4, 1.5, 0.25)
			if style.begins_with("arrow") and vfx != null and bool(e.get("hit", true)):
				# 꽂힌 순간(g1.3.217): 촉 자리에 작은 호박빛 별 + 앞으로 튀는 불티(맞은 게 보이게, 흰 번쩍은 피함)
				var d2: Vector2 = e.get("dir", Vector2.ZERO)
				var hit_at := Vector3(p.x, PROJ_Y * 0.85, p.y)
				var c2 := SHADOW if style.begins_with("shadow_") else Color(1.0, 0.62, 0.28)
				vfx.star(hit_at, c2, 0.9, 0.09, 3.0)
				vfx.sparks(hit_at, Vector3(d2.x, 0.25, d2.y), c2, 7, 7.0, 55.0, 0.3, 0.2, 6.0)
		&"proj_burst":
			if e.has("rune_drawn"):
				return
			var p: Vector2 = e["pos"]
			var r := float(e["r"])
			var big := str(e["style"]) == "bolt_big"
			var at := Vector3(p.x, 0.0, p.y)
			fx.shock(at + Vector3(0, 0.08, 0), r * 1.1, 0.3, AMBER)
			_burst(at + Vector3(0, PROJ_Y * 0.8, 0), AMBER, 16 if big else 9, 4.5 if big else 3.0, 0.35)
			_flash(at + Vector3(0, 1.2, 0), AMBER, 2.4 if big else 1.4, r * 3.0 + 2.0, 0.22, 0.08)
			if big:
				sfx._impact.dust(at, 4, r * 0.5, 2.5, 1.0, 0.4, Vector3.ZERO, 0.3)
				sfx.shake_req = maxf(sfx.shake_req, 0.12)
		&"glyph_read":   # 문자가 읽혀 터짐: 문자 색의 빛기둥 + 땅을 미는 먼지 + 흔들림
			var p: Vector2 = e["pos"]
			var r := float(e["r"])
			var frost := str(e["glyph"]) == "frost"
			var c := FROST if frost else EMBER
			var at := Vector3(p.x, 0.0, p.y)
			fx.shock(at + Vector3(0, 0.1, 0), r * 1.3, 0.4, c)
			fx.shock(at + Vector3(0, 0.1, 0), r * 0.7, 0.3, FROST_W if frost else GOLD, 0.06)
			if vfx != null:   # 문자가 읽히며 하늘로 솟는 빛 기둥 + 사방 불티
				vfx.beam(at + Vector3(0, 0.1, 0), at + Vector3(0, 7.0, 0), Color(c, 2.6), r * 0.55, 0.32)
				var from: Vector2 = e.get("from", Vector2.INF)
				var pl := world.player
				var cur: Dictionary = pl.skills.get(pl.skill_key, {})
				if from == Vector2.INF and pl.act == Player.Act.SKILL and cur.has("strikes") and ((cur["strikes"] as Array)[0] as Dictionary).has("read"):
					from = pl.pos   # 6m 둘레 문자는 R의 서리 판정이 먼저 읽는다 — 그것도 읊어서 댕긴 것
				if from != Vector2.INF:   # 연쇄 점화「댕김」(g1.3.154): 읊은 자리(지팡이)에서 문자까지 불길이 호를 그리며 댕겨 간다
					var src := Vector3(from.x, 1.7, from.y)
					vfx.arc(src, at + Vector3(0, 0.6, 0), Color(c, 2.2), 0.16, 0.34, 1.2 + 0.08 * src.distance_to(at))
					vfx.arc(src, at + Vector3(0, 0.6, 0), Color(c, 0.8), 0.5, 0.42, 1.2 + 0.08 * src.distance_to(at))
				vfx.star(at + Vector3(0, 1.0, 0), c, r * 1.1, 0.16, 5.0)
				vfx.ring_burst(at, c, 30, 9.0)
			for i in (26 if quality > 0 else 12):
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.8)
				_glow.emit(at + d + Vector3(0, 0.2, 0), Vector3(d.x * 1.2, _rng.randf_range(4.0, 9.0), d.z * 1.2), 0.24, 0.06,
					_rng.randf_range(0.4, 0.7), c, -6.0 if frost else 0.5, 1.0, 0.0, _rng)
			sfx._impact.dust(at, 6, r * 0.6, 3.0, 1.2, 0.4, Vector3.ZERO, 0.3)
			_flash(at + Vector3(0, 1.4, 0), c, 3.0, r * 3.0 + 3.0, 0.35, 0.06)
			sfx.shake_req = maxf(sfx.shake_req, 0.2)
		&"mark_set":
			var p: Vector2 = e["pos"]
			_burst(Vector3(p.x, 1.6, p.y), GOLD, 8, 2.0, 0.3)
		&"ember_flare":   # 불씨를 태움: 낮게 깔린 불길이 고리로 번져 나감(태운 수만큼 크고 두꺼움)
			var p: Vector2 = e["pos"]
			var r := float(e["r"])
			var n := int(e["n"])
			var at := Vector3(p.x, 0.0, p.y)
			fx.shock(at + Vector3(0, 0.1, 0), r * 1.15, 0.38, EMBER)
			for i in (18 + 10 * n if quality > 0 else 12 + 4 * n):
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				var v := r / 0.34 * _rng.randf_range(0.55, 1.0)
				_glow.emit(at + d * 0.6 + Vector3(0, _rng.randf_range(0.1, 0.5), 0), d * v + Vector3(0, _rng.randf_range(0.6, 2.4), 0),
					_rng.randf_range(0.18, 0.4), 0.05, _rng.randf_range(0.3, 0.55), EMBER if i % 3 > 0 else GOLD, 1.5, 3.2, 0.0, _rng)
			sfx._impact.dust(at, 4 + n, r * 0.7, 4.0, 1.0, 0.4, Vector3.ZERO, 0.3)
			_flame_ring(at, r, n)
			_flash(at + Vector3(0, 0.9, 0), EMBER, 2.0 + 0.8 * float(n), r + 4.0, 0.45, 0.03)
			sfx.shake_req = maxf(sfx.shake_req, 0.05 * float(n))
		&"chase_line":   # 이어 쫓기: 쓰러진 사냥감에서 다음 사냥감까지 땅을 쓸며 내닫는 바람 칼날 — 이어질수록 높고 진함
			_gust(e["from"], e["to"], int(e["n"]))
		&"glyph_link":   # 이어 읽기: 문자에서 문자로 빛줄이 차례로 그어짐. 셋이면 안쪽 땅이 한 번 밝아짐
			var pts: Array = e["pts"]
			var gap := float(e["gap"])
			for j in pts.size() - 1:
				var a: Vector2 = pts[j]
				var b: Vector2 = pts[j + 1]
				if vfx != null:
					vfx.beam(Vector3(a.x, 0.25, a.y), Vector3(b.x, 0.25, b.y), Color(0.74, 0.6, 1.0, 1.0) * 2.0, 0.42, 0.3 + gap * float(j))
					vfx.beam(Vector3(a.x, 0.3, a.y), Vector3(b.x, 0.3, b.y), Color(1.0, 0.95, 0.85, 1.0) * 2.6, 0.12, 0.24 + gap * float(j))
				var m := mini(int(a.distance_to(b) / 0.25), 36)
				for i in m:
					var p := a.lerp(b, float(i) / float(maxi(m, 1)))
					_glow.emit(Vector3(p.x, 0.2, p.y), Vector3(0, _rng.randf_range(1.5, 4.0), 0), 0.15, 0.03, _rng.randf_range(0.3, 0.55),
						Color(0.8, 0.68, 1.0), 0.0, 1.5, gap * float(j) + 0.1 * float(i) / float(maxi(m, 1)), _rng)
			if pts.size() >= 3:
				var mid: Vector2 = (pts[0] + pts[1] + pts[2]) / 3.0
				var rr := maxf(mid.distance_to(pts[0]), maxf(mid.distance_to(pts[1]), mid.distance_to(pts[2])))
				fx.shock(Vector3(mid.x, 0.12, mid.y), rr, 0.45, Color(0.74, 0.6, 1.0))
				_flash(Vector3(mid.x, 1.6, mid.y), Color(0.78, 0.66, 1.0), 2.6, rr + 4.0, 0.4, gap * 2.0)
				sfx.shake_req = maxf(sfx.shake_req, 0.18)
		&"mark_hop":   # 표식이 옮아감: 쓰러진 자리에서 다음 사냥감까지 빛 알갱이 줄
			var a: Vector2 = e["from"]
			var b: Vector2 = e["to"]
			var n := int(a.distance_to(b) / 0.35)
			for i in mini(n, 40):
				var f := float(i) / float(maxi(n, 1))
				var p := a.lerp(b, f)
				_glow.emit(Vector3(p.x, 1.2 + sin(f * PI) * 1.4, p.y), Vector3.ZERO, 0.16, 0.05, 0.35, GOLD, 0.0, 0.0, f * 0.15, _rng)
		&"auto_chain":   # 번개 사슬 룬: 치명타가 튀는 길에 하얀 번개
			var pts: Array = e["pts"]
			for j in pts.size() - 1:
				var a: Vector2 = pts[j]
				var b: Vector2 = pts[j + 1]
				var n := int(a.distance_to(b) / 0.3)
				for i in mini(n, 30):
					var p := a.lerp(b, float(i) / float(maxi(n, 1)))
					var jit := Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.15, 0.15))
					_glow.emit(Vector3(p.x, 1.2, p.y) + jit, Vector3.ZERO, 0.14, 0.06, 0.18, FROST_W, 0.0, 0.0, 0.03 * j, _rng)
		&"auto_dash_mark":
			var p: Vector2 = e["pos"]
			_burst(Vector3(p.x, 0.3, p.y), FROST if str(e.get("glyph", "")) == "frost" else GOLD, 8, 2.0, 0.3)
		&"zone_tick":
			if str(e["kind"]) == "fire" and int(e["hits"]) > 0:
				var p: Vector2 = e["pos"]
				_burst(Vector3(p.x, 0.4, p.y), EMBER, 5, 2.0, 0.3)
		&"proj_hit":
			_art_hit(e)
		&"proj_bounce":   # 물수제비: 튕긴 자리에 물결 고리 둘이 퍼지고 번쩍 — 다음 적까지 낮은 호
			var p: Vector2 = e["pos"]
			var q: Vector2 = e["to"]
			var at := Vector3(p.x, 0.06, p.y)
			var n := int(e["n"])
			fx.shock(at, 0.9 + 0.12 * n, 0.3, Color(SKIP, 0.8))
			fx.shock(at, 1.5 + 0.15 * n, 0.4, Color(SKIP, 0.35), 0.08)
			if vfx != null:
				vfx.star(at + Vector3(0, 1.0, 0), SKIP, 1.0 + 0.15 * n, 0.1, 3.5)
				vfx.sparks(at + Vector3(0, 0.9, 0), Vector3(q.x - p.x, 1.2, q.y - p.y), SKIP, 10, 9.0, 50.0, 0.4, 0.25, 8.0)
				vfx.arc(Vector3(p.x, 1.1, p.y), Vector3(q.x, 1.1, q.y), Color(SKIP, 0.8), 0.06, 0.2, 0.8)
			for i in 8:
				var dd := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 8.0)
				_glow.emit(at + dd * 0.3, dd * 2.6 + Vector3(0, 2.5, 0), 0.1, 0.03, 0.35, SKIP, -9.0, 1.0, 0.0, _rng)
		&"trap_snap":
			if not e.has("form_drawn"):
				_trap_snap(e)
		&"skill_strike":
			_on_skill_strike(e)
		&"delayed_strike":
			var c2: Vector2 = e["center"]
			var at := Vector3(c2.x, 0, c2.y)
			match str(e["sub"]):
				"spark":   # 잿불 자국 룬: 쓰러진 자리 → 가까운 적에게 불씨가 튀어 터짐
					var a: Vector2 = e["from"]
					var n := int(a.distance_to(c2) / 0.3)
					for i in mini(n, 30):
						var f := float(i) / float(maxi(n, 1))
						var p := a.lerp(c2, f)
						_glow.emit(Vector3(p.x, 0.8 + sin(f * PI) * 1.2, p.y), Vector3.ZERO, 0.18, 0.05, 0.3, EMBER, 0.0, 0.0, f * 0.1, _rng)
					_burst(at + Vector3(0, 0.6, 0), EMBER, 10, 3.0, 0.35)
					fx.shock(at + Vector3(0, 0.08, 0), float(e["radius"]) * 1.2, 0.25, EMBER)
				"dash_mark":   # 덫·서린 발자국이 닫힘
					var frost := world.player.class_id == "mage"
					var c := FROST if frost else GOLD
					fx.shock(at + Vector3(0, 0.08, 0), float(e["radius"]), 0.3, c)
					_burst(at + Vector3(0, 0.3, 0), c, 14, 3.5, 0.4)
					if not frost:   # 덫: 땅에서 빛 이빨이 솟는다
						for i in 10:
							var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 10.0) * float(e["radius"]) * 0.8
							_glow.emit(at + d, -d * 1.5 + Vector3(0, 4.0, 0), 0.2, 0.05, 0.3, PALE, -12.0, 1.0, 0.0, _rng)
					sfx.shake_req = maxf(sfx.shake_req, 0.1 if int(e["hits"]) > 0 else 0.0)


## 이어 쫓기의 바람 칼날: 판정 폭(chase.width)만 한 낮은 바람이 a에서 b로 내닫고, 바람 줄기 하나와 흙먼지가 따라가다 찢어짐.
func _gust(a: Vector2, b: Vector2, n: int) -> void:
	var length := a.distance_to(b)
	if length < 0.3:
		return
	var width := float(world.data.balance["classes"]["hunter"]["mark"]["chase"]["width"])
	var high := 0.75 + 0.1 * float(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := maxi(6, int(length / 0.4))
	for i in nx + 1:
		for j in 9:
			var th := PI * float(j) / 8.0
			st.set_uv(Vector2(float(i) / float(nx), float(j) / 8.0))
			st.add_vertex(Vector3(cos(th) * width * 0.62, 0.12 + sin(th) * high, -length * float(i) / float(nx)))
	for i in nx:
		for j in 8:
			var k := i * 9 + j
			for q: int in [k, k + 1, k + 9, k + 1, k + 10, k + 9]:
				st.add_index(q)
	var mat := ShaderMaterial.new()
	mat.shader = GUST_SHADER
	mat.set_shader_parameter(&"tint", WIND)
	mat.set_shader_parameter(&"len_m", length)
	mat.set_shader_parameter(&"power", 0.4 + 0.2 * float(n))
	mat.set_shader_parameter(&"seed", _rng.randf() * 20.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(a.x, 0.0, a.y)
	mi.rotation.y = atan2(a.x - b.x, a.y - b.y)
	add_child(mi)
	var ids: Array = []
	if vfx != null:
		ids.append(vfx.ribbon_begin(Color(WIND.r, WIND.g, WIND.b, 0.3), 0.3 + 0.05 * float(n), 0.22))
	_gusts.append({"node": mi, "mat": mat, "a": Vector3(a.x, 0.55, a.y), "b": Vector3(b.x, 0.55, b.y), "t": 0.0, "f": 0.0, "ids": ids, "n": n, "r": width * 0.5})


func _tick_gusts(dt: float) -> void:
	for i in range(_gusts.size() - 1, -1, -1):
		var g: Dictionary = _gusts[i]
		g["t"] = float(g["t"]) + dt / GUST_LIFE
		var t := float(g["t"])
		(g["mat"] as ShaderMaterial).set_shader_parameter(&"t", minf(t, 1.0))
		var va: Vector3 = g["a"]
		var vb: Vector3 = g["b"]
		var fwd := (vb - va).normalized()
		var side := fwd.cross(Vector3.UP)
		var f0 := float(g["f"])
		var f1 := minf(t / 0.3, 1.0)
		if f0 < 1.0:
			var length := va.distance_to(vb)
			var sub := maxi(2, int((f1 - f0) * length / 0.22))
			for j in range(1, sub + 1):
				var f := lerpf(f0, f1, float(j) / float(sub))
				for k in (g["ids"] as Array).size():
					var th := f * PI * 1.5
					vfx.ribbon_add(int(g["ids"][k]), va.lerp(vb, f) + (side * cos(th) + Vector3.UP * sin(th) * 0.35) * float(g["r"]) * 0.7)
			var c := va.lerp(vb, f1)
			if sfx != null:
				sfx._impact.dust(Vector3(c.x, 0.0, c.z), 3 if quality > 0 else 1, 0.7, 2.4, 0.9, 0.34, fwd * 0.8, 0.2)
			g["f"] = f1
			if f1 >= 1.0:   # 다음 사냥감에 부딪혀 양옆으로 갈라지는 바람
				for id: int in g["ids"]:
					vfx.ribbon_end(id)
				if vfx != null:
					vfx.sparks(vb, fwd + Vector3.UP * 0.3, Color(0.7, 0.9, 0.85), 5 + 2 * int(g["n"]), 8.0, 55.0)
				for k in 8 + 3 * int(g["n"]):
					var s := side * (1.0 if k % 2 == 0 else -1.0)
					_glow.emit(vb, (s + fwd * _rng.randf_range(0.2, 1.0)).normalized() * _rng.randf_range(4.0, 8.0) + Vector3(0, _rng.randf_range(0.5, 2.5), 0),
						0.12, 0.03, _rng.randf_range(0.2, 0.4), WIND, 0.5, 3.0, 0.0, _rng)
		if t >= 1.0:
			(g["node"] as Node3D).queue_free()
			_gusts.remove_at(i)


## 직업 스킬 판정 순간의 큰 연출(바닥에 남는 것·화살은 따로 그린다 — 여기는 판정 자리의 충격만).
## 번져 나가는 불길 고리(파수꾼이 불씨를 태울 때): 불꽃들이 몸에서 밖으로 달려 나가며 키가 자랐다가 끝에서 스러짐.
func _flame_ring(at: Vector3, r: float, n: int) -> void:
	var m := (10 + 2 * n) if quality > 0 else 8 + n
	var off := _rng.randf() * TAU
	for i in m:
		var a := off + TAU * (float(i) + _rng.randf_range(-0.2, 0.2)) / float(m)
		var d := Vector3(cos(a), 0.0, sin(a))
		var f := FireFx.flame(at + d * 0.7, 0.5, 1.3 + 0.12 * float(n))
		add_child(f)
		f.scale = Vector3.ONE * 0.5
		var far := at + d * r * _rng.randf_range(0.84, 0.98)
		var tw := f.create_tween()
		tw.set_parallel(true)
		tw.tween_property(f, "position", far, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(f, "scale", Vector3(1.25, 1.1, 1.25), 0.2)
		tw.chain().tween_property(f, "scale", Vector3(1.0, 0.05, 1.0), _rng.randf_range(0.18, 0.32)).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(f.queue_free)


func _on_skill_strike(e: Dictionary) -> void:
	if e.has("form_drawn"):
		return
	var key: StringName = e["key"]
	var aim: Vector2 = e.get("aim", e["pos"])
	var at := Vector3(aim.x, 0, aim.y)
	var cid := world.player.class_id
	var sk: Dictionary = world.player.skills.get(key, {})
	var strikes: Array = sk.get("strikes", [{}])
	var p: Dictionary = strikes[clampi(int(e["i"]), 0, strikes.size() - 1)]
	var shape := str(p.get("shape", ""))
	var sid := StringName(str(sk.get("id", key)))   # 칸이 아니라 끼운 기술(g1.3.178)
	if shape == "circle":
		var r := float(p.get("radius", 3.0))
		var c := FROST if cid == "mage" and sid in [&"doenseori", &"daenggim"] else (EMBER if sid == &"haeneomi" else GOLD)
		fx.shock(at + Vector3(0, 0.1, 0), r, 0.4, c)
		_burst(at + Vector3(0, 0.5, 0), c, 18 if r > 4.0 else 10, r * 1.4, 0.45)
		sfx._impact.dust(at, 5, r * 0.5, 2.8, 1.1, 0.4, Vector3.ZERO, 0.3)
		if vfx != null:
			vfx.star(at + Vector3(0, 0.8, 0), c, r * (0.55 if sid == &"haeneomi" else 0.6), 0.16, 3.5 if sid == &"haeneomi" else 4.5)
			vfx.ring_burst(at, c, 40 if sid == &"haeneomi" else 18, r * 3.0)
		if sid == &"haeneomi":   # 대일몰: 하늘에서 해가 떨어지듯 — 내리꽂는 빛 줄기 + 큰 빛 + 땅 충격
			if vfx != null:
				var sky := at + Vector3(-3.0, 16.0, -2.5)   # 화면 왼쪽 위 하늘에서 비스듬히(+z는 카메라 쪽 = 화면 아래라 땅을 가르는 막대처럼 보였다)
				vfx.beam(sky, at, Color(GOLD, 2.2), r * 0.12, 0.3)
				vfx.beam(sky, at, Color(EMBER, 1.0), r * 0.3, 0.4)
				vfx.light(at + Vector3(0, 2.5, 0), GOLD, 7.0, r * 3.0 + 6.0, 0.6)
			sfx._impact.slam(at, e["dir"], r * 0.7)
			for i in (40 if quality > 0 else 18):
				var d := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.0, r * 0.7)
				_glow.emit(at + d + Vector3(0, 0.3, 0), Vector3(d.x * 0.5, _rng.randf_range(5.0, 11.0), d.z * 0.5), 0.3, 0.08,
					_rng.randf_range(0.5, 0.9), GOLD if _rng.randf() < 0.5 else EMBER, -5.0, 0.8, 0.0, _rng)
			_flash(at + Vector3(0, 3.0, 0), GOLD, 6.0, 16.0, 0.7, 0.05)
			sfx.shake_req = maxf(sfx.shake_req, 0.5)
		else:
			_flash(at + Vector3(0, 1.2, 0), c, 2.2, r * 2.5 + 2.0, 0.3, 0.08)
			sfx.shake_req = maxf(sfx.shake_req, 0.16 if int(e["hits"]) > 0 else 0.08)


# ------------------------------------------------------------------ 길잡이 몸 기술(g1.3.189)

## 놓는 순간 기술별 연출(공용 번쩍·불티 뒤에 더함).
func _art_fire(style: String, at: Vector3, fwd: Vector3) -> void:
	if vfx == null:
		return
	var ground := Vector3(at.x, 0.06, at.z)
	match style:
		"arrow_hawk":   # 매의 눈: 화살이 지나간 자리를 따라 길이가 다른 불줄기들이 나란히 찢기고, 그 밑 땅이 갈려 불씨가 인다
			var side := fwd.cross(Vector3.UP).normalized()
			vfx.beam(at + fwd * 0.6, at + fwd * 26.0, Color(GOLD, 1.5), 0.12, 0.16)
			for i in 9:
				var a0 := _rng.randf_range(0.5, 14.0)
				var off := side * _rng.randf_range(-0.45, 0.45) + Vector3(0, _rng.randf_range(-0.35, 0.35), 0)
				vfx.beam(at + fwd * a0 + off, at + fwd * (a0 + _rng.randf_range(4.0, 11.0)) + off * 1.6,
					Color(GOLD if i % 3 else EMBER, _rng.randf_range(0.5, 1.1)), _rng.randf_range(0.04, 0.09), _rng.randf_range(0.18, 0.4))
			for i in (34 if quality > 0 else 14):
				var g := ground + fwd * _rng.randf_range(1.0, 25.0) + side * _rng.randf_range(-0.3, 0.3)
				_glow.emit(g, side * _rng.randf_range(-2.5, 2.5) + fwd * 3.0 + Vector3(0, _rng.randf_range(1.0, 4.5), 0), 0.09, 0.02,
					_rng.randf_range(0.4, 0.9), EMBER, -7.0, 1.0, 0.0, _rng)
			for i in 6:
				sfx._impact.dust(Vector3(at.x, 0, at.z) + fwd * (2.0 + 4.0 * float(i)), 4, 0.5, 2.2, 1.1, 0.5, fwd, 0.3)
			vfx.star(at + fwd * 0.6, GOLD, 1.5, 0.1, 3.0)
			vfx.sparks(at, fwd, GOLD, 26, 22.0, 18.0, 1.0, 0.25, 1.0)
			vfx.sparks(at, -fwd + Vector3(0, 0.5, 0), PALE, 14, 6.0, 70.0, 0.5, 0.35, 6.0)
			vfx.light(at + fwd * 2.0, GOLD, 6.0, 14.0, 0.3)
			fx.shock(ground, 2.6, 0.35, GOLD)
			fx.shock(ground + fwd * 1.5, 1.6, 0.25, PALE, 0.05)
			sfx._impact.dust(Vector3(at.x, 0, at.z), 8, 0.6, 3.5, 1.4, 0.4, -fwd, 0.3)
			_flash(at, GOLD, 2.6, 10.0, 0.26, 0.05)
			sfx.shake_req = maxf(sfx.shake_req, 0.34)
		"arrow_whirl":   # 회오리 화살: 활 앞에서 바람이 소용돌이쳐 터지며 흙이 둥글게 쓸림
			vfx.star(at + fwd * 0.5, WIND, 1.4, 0.12, 3.0)
			vfx.sparks(at, fwd, WIND, 14, 12.0, 40.0, 0.7, 0.3, 2.0)
			fx.shock(ground + fwd * 0.6, 1.8, 0.3, Color(WIND, 0.6))
			sfx._impact.dust(Vector3(at.x, 0, at.z) + fwd * 0.6, 8, 0.5, 2.6, 1.2, 0.4, fwd, 0.3)
			for i in 16:
				var a := TAU * float(i) / 16.0
				var side := fwd.cross(Vector3.UP).normalized()
				var off := (side * cos(a) + Vector3.UP * sin(a)) * 0.5
				_glow.emit(at + fwd * 0.5 + off, off * 6.0 + fwd * 3.0, 0.12, 0.03, 0.35, WIND, 0.0, 2.0, 0.0, _rng)
			_flash(at, WIND, 1.4, 7.0, 0.2, 0.05)
			sfx.shake_req = maxf(sfx.shake_req, 0.16)
		"arrow_skip":   # 도탄 사격: 낮게 놓는 순간 발 앞 땅에 물결 고리
			fx.shock(ground + fwd * 0.8, 1.2, 0.3, SKIP)
			vfx.star(at + fwd * 0.4, SKIP, 1.3, 0.1, 3.5)
			vfx.sparks(at, fwd, SKIP, 10, 12.0, 25.0, 0.6, 0.22, 2.0)
		"arrow_seek":   # 바람의 추적: 하늘로 솟는 빛 줄과 위로 튀는 깃 빛
			vfx.star(at + Vector3(0, 0.3, 0), GOLD, 1.3, 0.12, 3.5)
			vfx.sparks(at, fwd * 0.4 + Vector3(0, 1.0, 0), GOLD, 10, 9.0, 30.0, 0.6, 0.3, 4.0)
		"arrow_rapid":   # 질풍 연사: 활 앞 작은 번쩍만(여덟 번 — 크면 화면이 하얘짐)
			vfx.star(at + fwd * 0.4, GOLD, 0.8, 0.07, 2.8)
			vfx.sparks(at, fwd, PALE, 5, 10.0, 20.0, 0.4, 0.14, 1.0)


## 맞힌 순간 기술별 연출.
func _art_hit(e: Dictionary) -> void:
	var p: Vector2 = e["pos"]
	var d: Vector2 = e["dir"]
	var at := Vector3(p.x, 1.1, p.y)
	var fwd := Vector3(d.x, 0, d.y)
	match str(e["style"]):
		"arrow_hawk":   # 꿰인 자리마다 번쩍 + 앞으로 터지는 빛 줄
			if vfx != null:
				vfx.star(at, GOLD, 1.1, 0.1, 3.0)
				vfx.sparks(at, fwd, GOLD, 16, 16.0, 30.0, 0.9, 0.25, 2.0)
			_burst(at, EMBER, 10, 4.0, 0.4)
			_flash(at, GOLD, 2.6, 6.0, 0.18, 0.05)
		"arrow_whirl":   # 바람에 휘말려 옆으로 튐: 흙먼지 + 바람 알갱이
			if sfx != null:
				sfx._impact.dust(Vector3(p.x, 0, p.y), 4, 0.4, 2.4, 1.0, 0.35, Vector3.ZERO, 0.25)
			_burst(at, WIND, 5, 4.0, 0.3)
		"arrow_seek":   # 하늘에서 내리꽂힘
			if vfx != null:
				vfx.star(at, GOLD, 1.6, 0.12, 4.0)
				vfx.ring_burst(Vector3(p.x, 0, p.y), GOLD, 12, 5.0)
			fx.shock(Vector3(p.x, 0.06, p.y), 1.2, 0.25, GOLD)


## 덫이 터짐: 바람이 나선으로 휘말려 솟고(띠 셋), 땅에 고리, 묶인 적에게 바람 고리를 감는다.
func _trap_snap(e: Dictionary) -> void:
	var p: Vector2 = e["pos"]
	var r := float(e["r"])
	var at := Vector3(p.x, 0.0, p.y)
	fx.shock(at + Vector3(0, 0.06, 0), r, 0.38, GOLD)
	fx.shock(at + Vector3(0, 0.06, 0), r * 0.6, 0.3, WIND, 0.06)
	if vfx != null:
		for k in 3:   # 나선 바람 줄기: 바깥 아래에서 안쪽 위로 감아 오름
			var id := vfx.ribbon_begin(Color(WIND.r, WIND.g, WIND.b, 0.9 if k == 0 else 0.6), 0.12, 0.45)
			for j in 44:
				var f := float(j) / 43.0
				var a := TAU * f * 1.4 + TAU * float(k) / 3.0
				var rad := r * (0.85 - f * 0.65)
				vfx.ribbon_add(id, at + Vector3(cos(a) * rad, 0.15 + f * 2.4, sin(a) * rad))
			vfx.ribbon_end(id)
		vfx.star(at + Vector3(0, 0.8, 0), GOLD, 1.5, 0.12, 3.5)
		vfx.ring_burst(at, WIND, 20, r * 2.4)
		vfx.light(at + Vector3(0, 1.2, 0), GOLD, 3.5, r * 3.0 + 3.0, 0.35)
	for i in (24 if quality > 0 else 10):
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		_glow.emit(at + d * r * 0.9 + Vector3(0, 0.2, 0), Vector3(-d.z, 0, d.x) * 5.0 - d * 2.0 + Vector3(0, _rng.randf_range(2.0, 5.0), 0),
			0.16, 0.04, _rng.randf_range(0.4, 0.7), WIND if i % 2 == 0 else PALE, -2.0, 1.0, 0.0, _rng)
	sfx._impact.dust(at, 6, r * 0.5, 2.8, 1.2, 0.4, Vector3.ZERO, 0.3)
	_flash(at + Vector3(0, 1.0, 0), GOLD, 2.4, r * 2.5 + 3.0, 0.3, 0.06)
	sfx.shake_req = maxf(sfx.shake_req, 0.18 if int(e["hits"]) > 0 else 0.08)
	var until := _clock + float(e.get("root", 0.0))
	for id: int in e.get("held", []):
		if _held.has(id):
			_held[id]["end"] = until
			continue
		var n := Node3D.new()
		var rings: Array = []
		for j in 2:
			var tor := TorusMesh.new()
			tor.inner_radius = 0.42 - 0.1 * j
			tor.outer_radius = 0.445 - 0.1 * j
			tor.rings = 24
			tor.ring_segments = 3
			var rg := _part(tor, _emit_mat(WIND if j == 0 else GOLD, 1.1, 0.32), Transform3D(Basis(Vector3.RIGHT, 0.35 - 0.75 * j), Vector3(0, 0.22 + 0.5 * j, 0)))
			n.add_child(rg)
			rings.append(rg)
		add_child(n)
		_held[id] = {"node": n, "rings": rings, "end": until, "t": 0.0}


## 묶인 적: 발목·무릎을 감은 바람 고리가 서로 반대로 돌고, 풀리면 흩어짐.
func _tick_held(dt: float) -> void:
	for id: int in _held.keys():
		var h: Dictionary = _held[id]
		var en := world.enemy_by_id(id)
		var n := h["node"] as Node3D
		h["t"] = float(h["t"]) + dt
		var gone := en == null or en.state == Enemy.State.DEAD or en.root_t <= 0.0
		if gone:
			if en != null and vfx != null:
				vfx.sparks(Vector3(en.pos.x, 0.5, en.pos.y), Vector3.UP, WIND, 10, 5.0, 140.0, 0.4, 0.3, 4.0)
			n.queue_free()
			_held.erase(id)
			continue
		n.position = Vector3(en.pos.x, 0, en.pos.y)
		var grow := clampf(float(h["t"]) / 0.15, 0.0, 1.0)
		var fade := clampf(en.root_t / 0.3, 0.0, 1.0)
		var sc := en.radius / 0.45 * (0.6 + 0.4 * grow) * (0.7 + 0.3 * fade)
		n.scale = Vector3(sc, 1.0, sc)
		var rings: Array = h["rings"]
		for j in rings.size():
			(rings[j] as Node3D).rotation.y += dt * (7.0 if j == 0 else -9.0)
		if _rng.randf() < 0.3:
			var a := _rng.randf() * TAU
			_glow.emit(n.position + Vector3(cos(a) * 0.6, 0.3 + _rng.randf() * 0.6, sin(a) * 0.6), Vector3(-sin(a), 0.6, cos(a)) * 2.0,
				0.1, 0.03, 0.3, WIND, 0.0, 1.0, 0.0, _rng)


## 쏘기 전 모으는 연출: 매의 눈 = 당기는 동안 촉에 빛이 모이고 겨눔 줄이 점점 또렷해짐(만작 순간 번쩍),
## 회오리 화살 = 감는 동안 둘레 바람이 활로 빨려 들어감.
func _tick_arts(dt: float) -> void:
	var pl := world.player
	if pl == null or pl.act != Player.Act.SKILL or player_view == null or player_view.model == null or vfx == null:
		_art_last = -1.0
		return
	var t := pl.act_t
	var tip := player_view.model.bow_tip()
	var fwd := Vector3(pl.skill_dir.x, 0, pl.skill_dir.y)
	_art_acc += dt
	match pl.look_id():
		&"maenun":
			if t >= 0.3 and t < 1.0:
				var k := clampf((t - 0.3) / 0.45, 0.0, 1.0)
				if _art_acc >= 0.05:
					_art_acc = 0.0
					var from := Vector3(tip.x, PROJ_Y, tip.z)
					var sx := fwd.cross(Vector3.UP).normalized() * _rng.randf_range(-0.7, 0.7) * (1.2 - k)
					var fa := _rng.randf_range(2.0, 7.0)   # 활 쪽으로 빨려 드는 짧은 바람 줄(긴 조준 막대 대신)
					vfx.beam(from + fwd * fa + sx, from + fwd * 0.4 + sx * 0.2, Color(GOLD, 0.25 + 0.5 * k), 0.05, 0.14)
				for i in (2 if quality > 0 else 1):
					var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(0.8, 1.6)
					_glow.emit(tip + off, -off * 3.2, 0.12 + 0.08 * k, 0.03, 0.3, GOLD, 0.0, 0.0, 0.0, _rng)
				if _art_last < 0.75 and t >= 0.75:   # 만작: 촉에서 번쩍 + 매 눈 같은 빛 고리
					vfx.star(tip, GOLD, 1.8, 0.16, 4.5)
					_flash(tip, GOLD, 1.6, 4.0, 0.25, 0.0)
		&"dolgae":
			if t >= 0.05 and t < 0.42:
				var side := fwd.cross(Vector3.UP).normalized()
				for i in (2 if quality > 0 else 1):
					var a := _clock * 12.0 + _rng.randf() * TAU
					var off := (side * cos(a) + Vector3.UP * sin(a)) * _rng.randf_range(1.0, 1.6)
					_glow.emit(tip + off, -off * 3.0 + side.cross(off).normalized() * 3.0, 0.13, 0.03, 0.3, WIND, 0.0, 0.0, 0.0, _rng)
	_art_last = t


func _trap_node() -> Node3D:
	var n := Node3D.new()
	var arrow := Node3D.new()
	arrow.rotation = Vector3(0, 0, deg_to_rad(-62.0))   # +X(화살 앞)이 땅 속으로 비스듬히
	arrow.position = Vector3(0, 0.05, 0)
	n.add_child(arrow)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.016
	shaft.bottom_radius = 0.016
	shaft.height = 0.7
	shaft.radial_segments = 5
	shaft.rings = 1
	arrow.add_child(_part(shaft, _solid_mat(Color(0.16, 0.11, 0.07)), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.3, 0, 0))))
	var glow := CylinderMesh.new()   # 자루를 따라 흐르는 빛 홈
	glow.top_radius = 0.022
	glow.bottom_radius = 0.022
	glow.height = 0.5
	glow.radial_segments = 5
	glow.rings = 1
	arrow.add_child(_part(glow, _emit_mat(GOLD, 1.4, 0.45), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.3, 0, 0))))
	var fl := PrismMesh.new()
	fl.size = Vector3(0.09, 0.2, 0.012)
	for sgn: float in [1.0, -1.0]:
		arrow.add_child(_part(fl, _emit_mat(PALE, 1.2, 0.85), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * sgn) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.6, 0, 0))))
	var ring := Node3D.new()
	n.add_child(ring)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.34
	tor.outer_radius = 0.38
	tor.rings = 20
	tor.ring_segments = 3
	ring.add_child(_part(tor, _emit_mat(WIND, 1.4, 0.45), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3.ZERO)))
	var tor2 := TorusMesh.new()
	tor2.inner_radius = 0.22
	tor2.outer_radius = 0.25
	tor2.rings = 16
	tor2.ring_segments = 3
	ring.add_child(_part(tor2, _emit_mat(GOLD, 1.6, 0.5), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.12, 0))))
	n.set_meta("ring", ring)
	if quality > 0:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.86, 0.6)
		l.light_energy = 0.8
		l.omni_range = 2.6
		l.shadow_enabled = false
		l.position = Vector3(0, 0.5, 0)
		n.add_child(l)
	return n


# ------------------------------------------------------------------ 표식·등불막·등불 궤도·점멸

func _build_mark() -> void:
	_mark = Node3D.new()
	_mark.visible = false
	add_child(_mark)
	var m := StandardMaterial3D.new()   # 떠서 도는 달군 쇠 촉(납작한 노란 마름모 대신 빛을 받는 덩어리)
	m.albedo_color = Color(0.62, 0.42, 0.2)
	m.metallic = 0.85
	m.roughness = 0.38
	m.emission_enabled = true
	m.emission = EMBER
	m.emission_energy_multiplier = 0.45
	for k in 2:
		var gem := CylinderMesh.new()
		gem.top_radius = 0.09
		gem.bottom_radius = 0.0
		gem.height = 0.34 if k == 0 else 0.13
		gem.radial_segments = 4
		gem.rings = 1
		var a := MeshInstance3D.new()
		a.mesh = gem
		a.material_override = m
		a.position.y = 0.0 if k == 0 else 0.235
		a.rotation.x = 0.0 if k == 0 else PI
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark.add_child(a)
	_mark_ring = MeshInstance3D.new()   # 발밑 사냥감 자국: 땅에 그을어 새긴 발톱 자국 넷(fx_huntmark)
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.7, 2.7)
	_mark_ring.mesh = pm
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://src/view/shaders/fx_huntmark.gdshader")
	hm.set_shader_parameter(&"noise3", RuneFx.NOISE3)
	_mark_ring.material_override = hm
	_mark_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark_ring.visible = false
	add_child(_mark_ring)


func _tick_mark(dt: float) -> void:
	var id := world.combat.mark_id
	var e: Enemy = world.enemy_by_id(id) if id >= 0 else null
	var on := active() and e != null
	if on and id != _mark_was:   # 다른 사냥감으로 옮기면 그 자리에서 새로 돋는다
		_mark_was = id
		_mark_k = 0.0
	_mark_k = move_toward(_mark_k, 1.0 if on else 0.0, dt / 0.15)
	_mark.visible = _mark_k > 0.01
	_mark_ring.visible = _mark.visible
	if not _mark.visible:
		_mark_was = -1
		return
	var g := smoothstep(0.0, 1.0, _mark_k)
	_mark.scale = Vector3.ONE * g
	if not on:   # 놓친 자리에서 줄어들며 사라진다
		_mark_ring.scale *= Vector3(0.9, 1.0, 0.9)
		return
	var ep := Vector3(e.pos.x, 0.0, e.pos.y)
	if enemy_at.is_valid():
		var seen: Vector3 = enemy_at.call(id)
		if seen != Vector3.INF:
			ep = seen
	var h := float(e.get("height")) if e.get("height") != null else 1.8
	_mark.position = ep + Vector3(0.0, h + 0.55 + 0.08 * sin(_clock * 4.0), 0.0)
	_mark.rotation.y = _clock * 2.5
	_mark_ring.position = Vector3(ep.x, 0.06, ep.z)
	var s := (e.radius * 1.5 + 0.2) * (1.6 - 0.6 * g)   # 넓은 고리가 조여 들며 잡는다
	_mark_ring.scale = Vector3(s, 0.2, s)


func _build_ward() -> void:
	_ward = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.95
	sp.height = 2.1
	sp.radial_segments = 24
	sp.rings = 12
	_ward.mesh = sp
	_ward_mat = ShaderMaterial.new()
	_ward_mat.shader = preload("res://src/view/shaders/ward_shell.gdshader")
	_ward.material_override = _ward_mat
	_ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ward.visible = false
	add_child(_ward)


## 등불막(점등사): 막이 남은 만큼 옅은 호박빛 껍질 — 맞으면 번쩍, 깨지면 조각.
func _tick_ward(dt: float) -> void:
	var pl := world.player
	var on := active() and player_view.visible and pl.ward_max > 0.0 and pl.ward > 0.5 and pl.alive
	_ward_k = move_toward(_ward_k, 1.0 if on else 0.0, dt / (0.18 if on else 0.12))
	_ward.visible = _ward_k > 0.01
	if pl.ward_broke_n != _ward_broke:
		_ward_broke = pl.ward_broke_n
		var at := player_view.position + Vector3(0, 1.0, 0)
		_burst(at, AMBER, 18, 4.0, 0.4)
		fx.shock(player_view.position + Vector3(0, 0.1, 0), 2.2, 0.3, AMBER)
	if not _ward.visible:
		return
	var f := pl.ward / maxf(pl.ward_max, 1.0)
	_ward.position = player_view.position + Vector3(0, 1.0, 0)
	_ward.scale = Vector3.ONE * lerpf(0.8, 1.0, smoothstep(0.0, 1.0, _ward_k))
	_ward_mat.set_shader_parameter(&"power", _ward_k * (0.92 + 0.08 * sin(_clock * 3.0)))
	_ward_mat.set_shader_parameter(&"full", f)
	_ward_hit = 1.0 if pl.ward < _ward_was - 0.5 else move_toward(_ward_hit, 0.0, dt / 0.25)
	_ward_was = pl.ward
	_ward_mat.set_shader_parameter(&"hit", _ward_hit)


## 등불 궤도 룬(점등사 자동): SkillFx 칼날 궤도와 같은 자리 공식(World 판정과 같게) — 칼 대신 작은 등불.
func _tick_lanterns(alpha: float, dt: float) -> void:
	var auto: Dictionary = world.data.section("auto")
	var bl: Dictionary = auto.get("blades", {})
	var want := active() and str(bl.get("style", "")) == "lantern"
	if not want:
		for n in _lanterns:
			n.visible = false
		return
	var st := world.blades_state()
	var on := world.auto_on and bool(st["active"]) and world.player.alive and world.quests.scene == ""   # 이야기하는 동안엔 거둔다(SkillFx와 같음)
	_lant_k = move_toward(_lant_k, 1.0 if on else 0.0, dt / 0.25)
	var n := int(bl.get("count", 2))
	while _lanterns.size() < n:
		var ln := _lantern_node(0.55)
		add_child(ln)
		_lanterns.append(ln)
	var R := float(bl["radius"])
	var spin := float(bl["spin"])
	var tt := world.time - (1.0 - alpha) * world.dt
	var c := player_view.position
	for k in _lanterns.size():
		var ln := _lanterns[k]
		ln.visible = _lant_k > 0.01 and k < n
		if not ln.visible:
			continue
		var a := tt * spin + TAU * float(k) / float(n)
		ln.position = c + Vector3(cos(a), 0, sin(a)) * R + Vector3(0, 1.3 + 0.1 * sin(tt * 3.0 + float(k)), 0)
		ln.scale = Vector3.ONE * smoothstep(0.0, 1.0, _lant_k)
		if on and _rng.randf() < 30.0 * dt:
			_glow.emit(ln.position, Vector3(0, 0.3, 0), 0.1, 0.03, 0.4, AMBER, 0.0, 1.0, 0.0, _rng)


## 점멸(점등사 대시): 떠난 자리와 나타난 자리에 빛 알갱이가 터진다.
func _tick_blink() -> void:
	var pl := world.player
	if not active() or not pl.dash_blink:
		_last_dash_n = pl.dash_n
		return
	if pl.dash_n != _last_dash_n:
		_last_dash_n = pl.dash_n
		var a: Vector2 = pl.dash_from
		var b := pl.pos
		_burst(Vector3(a.x, 1.0, a.y), AMBER, 16, 3.0, 0.4)
		_burst(Vector3(b.x, 1.0, b.y), GOLD, 12, 2.0, 0.35)
		var n := int(a.distance_to(b) / 0.4)
		for i in mini(n, 24):
			var p := a.lerp(b, float(i) / float(maxi(n, 1)))
			_glow.emit(Vector3(p.x, 1.0, p.y), Vector3(0, 0.4, 0), 0.12, 0.03, 0.3, AMBER, 0.0, 0.0, 0.0, _rng)
		_flash(Vector3(b.x, 1.3, b.y), GOLD, 1.4, 5.0, 0.2, 0.1)


# ------------------------------------------------------------------ 조각

func _emit_mat(c: Color, energy: float, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(), energy, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows = true
	_mats[key] = m
	return m


func _solid_mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var key := "s|%s" % c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m


func _part(mesh: Mesh, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 날아가는 것 하나(앞 = +X).
func _make_proj(style: String) -> Node3D:
	var n := Node3D.new()
	var shadow := style.begins_with("shadow_")
	var s := style.trim_prefix("shadow_")
	var glow_c := SHADOW if shadow else (AMBER if s.begins_with("bolt") or s == "book" else PALE)
	match s:
		"spin_blade":   # 선회검「맴」: 손에 들었던 그 대검이 눕혀 돈다 + 잿불빛(바닥·적을 비춤)
			var spin := Node3D.new()
			spin.position = Vector3(0, -0.35, 0)   # 허리 높이(1.25 → 0.9m)
			spin.rotation.z = deg_to_rad(7.0)        # 살짝 기울어 도는 팽이
			n.add_child(spin)
			var sw := CharacterModel.GREATSWORD.instantiate() as Node3D
			# 칼(+Y 날)을 눕혀 앞(+X)으로, 날 면(+Z)이 위를 보게 — 도는 축은 날 가운데쯤(SPIN_PIVOT)
			sw.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)).scaled(Vector3.ONE * SPIN_SCALE),
				Vector3(-SPIN_PIVOT * SPIN_SCALE, 0, 0))
			for mi: Node in sw.find_children("*", "GeometryInstance3D", true, false):
				(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			spin.add_child(sw)
			n.set_meta("spin", spin)
			if quality > 0:
				var l := OmniLight3D.new()
				l.light_color = EMBER
				l.light_energy = 1.5
				l.omni_range = 4.5
				l.shadow_enabled = false
				n.add_child(l)
		"spin_blade_light", "sun_roll":   # 쌍팽이·칼의 숲의 빛 칼(같은 대검 꼴, 금빛 겉) · 굴러가는 태양(도는 칼 둘레로 해처럼 불길이 감김)
			var spin := Node3D.new()
			spin.position = Vector3(0, -0.35, 0)
			spin.rotation.z = deg_to_rad(7.0)
			n.add_child(spin)
			var sw := CharacterModel.GREATSWORD.instantiate() as Node3D
			sw.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)).scaled(Vector3.ONE * SPIN_SCALE),
				Vector3(-SPIN_PIVOT * SPIN_SCALE, 0, 0))
			var ghost := s == "spin_blade_light"
			for mi: Node in sw.find_children("*", "GeometryInstance3D", true, false):
				var gi := mi as GeometryInstance3D
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				if ghost:
					gi.material_override = _emit_mat(GOLD, 1.6, 0.55)
			spin.add_child(sw)
			var wheel := SkillFx._arc_mesh(0.75, 1.35, 150.0)
			var mats: Array = []
			for k in 2:
				var wm := _wave_mat()
				mats.append(wm)
				spin.add_child(_part(wheel, wm, Transform3D(Basis(Vector3.UP, PI * float(k) - deg_to_rad(75.0)), Vector3.ZERO)))
			if s == "sun_roll":   # 해: 칼 둘레 둥근 불 원판 + 불 테 + 바깥 불길 호 넷
				var disc := SphereMesh.new()
				disc.radius = 1.7
				disc.height = 0.5
				spin.add_child(_part(disc, _emit_mat(EMBER, 1.1, 0.32), Transform3D.IDENTITY))
				var rim := TorusMesh.new()
				rim.inner_radius = 1.6
				rim.outer_radius = 1.85
				rim.rings = 32
				rim.ring_segments = 4
				spin.add_child(_part(rim, _emit_mat(GOLD, 2.4, 0.8), Transform3D.IDENTITY))
				var flame := SkillFx._arc_mesh(1.8, 2.6, 60.0)
				for k in 4:
					var fm := _wave_mat()
					mats.append(fm)
					spin.add_child(_part(flame, fm, Transform3D(Basis(Vector3.UP, TAU * float(k) / 4.0), Vector3.ZERO)))
			n.set_meta("mats", mats)
			n.set_meta("spin", spin)
			if quality > 0:
				var l := OmniLight3D.new()
				l.light_color = GOLD if ghost else EMBER
				l.light_energy = 1.2 if ghost else 3.0
				l.omni_range = 4.5 if ghost else 7.0
				l.shadow_enabled = false
				n.add_child(l)
		"fire_pillar":   # 잿불 태풍 끝: 사람 키 두 배 불기둥이 사방으로 달려 나감(땅에 선 채로, 연소 시뮬 불꽃 묶음)
			n.add_child(FireFx.flame(Vector3(0, -PROJ_Y, 0), 0.55, 3.4, "forge", "bonfire"))
			n.add_child(FireFx.flame(Vector3(-0.3, -PROJ_Y, 0), 0.3, 2.4, "ember", "torch"))
			if quality > 0:
				var l := OmniLight3D.new()
				l.light_color = EMBER
				l.light_energy = 2.2
				l.omni_range = 5.0
				l.shadow_enabled = false
				n.add_child(l)
		"gate_wave":   # 성채 함락: 달려 나가는 반투명 성문 모양의 빛(기둥 둘 + 아치 + 빛 판)
			var gm := _emit_mat(GOLD, 1.8, 0.7)
			var pm := _emit_mat(PALE, 0.7, 0.22)
			pm.cull_mode = BaseMaterial3D.CULL_DISABLED
			var post := BoxMesh.new()
			post.size = Vector3(0.3, 3.0, 0.3)
			for sgn: float in [-1.0, 1.0]:
				n.add_child(_part(post, gm, Transform3D(Basis(), Vector3(0, 1.5 - PROJ_Y, 1.5 * sgn))))
			var arch := SkillFx._arc_mesh(1.35, 1.7, 180.0)
			n.add_child(_part(arch, gm, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.5), Vector3(0, 3.0 - PROJ_Y, 0))))
			var panel := QuadMesh.new()
			panel.size = Vector2(3.0, 3.4)
			n.add_child(_part(panel, pm, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1.7 - PROJ_Y, 0))))
			if quality > 0:
				var l := OmniLight3D.new()
				l.light_color = GOLD
				l.light_energy = 2.0
				l.omni_range = 6.0
				l.shadow_enabled = false
				n.add_child(l)
		"sky_split":   # 하늘 가르기: 세로로 선 큰 초승달(땅을 가르며) + 눕힌 초승달
			var mats: Array = []
			var big_arc := SkillFx._arc_mesh(2.2, 3.6, 140.0)
			var up := _wave_mat()
			mats.append(up)
			n.add_child(_part(big_arc, up, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-2.8, 0.6, 0))))
			var flat := _wave_mat()
			mats.append(flat)
			n.add_child(_part(SkillFx._arc_mesh(1.4, 2.4, 120.0), flat, Transform3D(Basis(), Vector3(-1.9, -0.6, 0))))
			n.set_meta("mats", mats)
			if quality > 0:
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.7, 0.35)
				l.light_energy = 3.0
				l.omni_range = 7.0
				l.shadow_enabled = false
				n.add_child(l)
		"crescent", "crescent_r", "crescent_big":   # 칼바람 초승달: 달궈진 칼바람(바깥 날 흰 금 → 안쪽 잿불), 휘두른 쪽으로 기울어 남
			var big := s == "crescent_big"
			var r1 := KB_BIG_R if big else 1.75
			var mesh := SkillFx._arc_mesh(r1 - (1.7 if big else 0.85), r1, 130.0 if big else 118.0)
			var tilt := 0.0 if big else (deg_to_rad(16.0) if s == "crescent" else deg_to_rad(-16.0))
			var mats: Array = []
			var flat := _wave_mat()
			mats.append(flat)
			n.add_child(_part(mesh, flat, Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(-r1 * 0.8, -0.5, 0))))
			if big:   # 세 번째 = 내려 그은 큰 칼바람: 눕힌 초승달 + 땅을 가르며 선 초승달(십자)
				var up := _wave_mat()
				mats.append(up)
				n.add_child(_part(mesh, up, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(1.0, 0.62, 1.0)), Vector3(-r1 * 0.75, -0.55, 0))))
				if quality > 0:
					var l := OmniLight3D.new()
					l.light_color = Color(1.0, 0.6, 0.25)
					l.light_energy = 1.6
					l.omni_range = 5.0
					l.shadow_enabled = false
					n.add_child(l)
			n.set_meta("mats", mats)
		"bolt", "bolt_big":   # 룬 탄: 흰 핵 + 호박빛 겉불 + 도는 문자 고리
			var big := s == "bolt_big"
			var core := SphereMesh.new()
			core.radius = 0.09 if not big else 0.15
			core.height = core.radius * 2.0
			n.add_child(_part(core, _emit_mat(PALE, 3.0), Transform3D.IDENTITY))
			var shell := SphereMesh.new()
			shell.radius = 0.2 if not big else 0.34
			shell.height = shell.radius * 2.0
			n.add_child(_part(shell, _emit_mat(glow_c, 1.2, 0.4), Transform3D.IDENTITY))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.24 if not big else 0.4
			ring.outer_radius = 0.27 if not big else 0.45
			ring.rings = 16
			ring.ring_segments = 3
			n.add_child(_part(ring, _emit_mat(glow_c, 2.0), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO)))
			if big:
				var r2 := _part(ring, _emit_mat(glow_c, 2.0), Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO))
				n.add_child(r2)
		"book":   # 떠도는 책: 펼친 작은 책 + 빛나는 쪽
			var cover := BoxMesh.new()
			cover.size = Vector3(0.24, 0.03, 0.3)
			n.add_child(_part(cover, _solid_mat(Color(0.22, 0.12, 0.07)), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0, -0.07))))
			n.add_child(_part(cover, _solid_mat(Color(0.22, 0.12, 0.07)), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 0, 0.07))))
			var page := BoxMesh.new()
			page.size = Vector3(0.2, 0.01, 0.26)
			n.add_child(_part(page, _emit_mat(GOLD, 1.6), Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, 0.02, -0.06))))
			n.add_child(_part(page, _emit_mat(GOLD, 1.6), Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 0.02, 0.06))))
		"feather":   # 추적 깃: 빛 깃털(납작한 마름모 둘)
			var f := PrismMesh.new()
			f.size = Vector3(0.12, 0.5, 0.02)
			n.add_child(_part(f, _emit_mat(GOLD, 2.2), Transform3D(Basis(Vector3.FORWARD, -PI * 0.5), Vector3(0.1, 0, 0))))
			n.add_child(_part(f, _emit_mat(PALE, 1.4, 0.6), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.15, 0, 0))))
		_:   # 화살(arrow · arrow_heavy · arrow_pierce): 검은 자루 + 쇠 촉(빛남) + 흰 깃 + 겉빛
			var k := 1.0
			if s == "arrow_heavy":
				k = 1.25
			elif s == "arrow_pierce":
				k = 1.6
			elif s == "arrow_hawk":   # 매의 눈: 굵은 빛 창
				k = 2.3
			elif s == "arrow_whirl":
				k = 1.35
			elif s == "arrow_seek" or s == "arrow_skip":
				k = 1.15
			elif s == "arrow_rapid":
				k = 0.9
			elif s == "arrow_spear":   # 끊임없는 시위 끝: 창만 한 화살
				k = 3.4
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.012 * k
			shaft.bottom_radius = 0.012 * k
			shaft.height = 0.8 * k
			shaft.radial_segments = 5
			shaft.rings = 1
			var wood := _emit_mat(SHADOW, 1.0, 0.5) if shadow else _solid_mat(Color(0.16, 0.11, 0.07))
			n.add_child(_part(shaft, wood, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.2 * k, 0, 0))))
			# 촉(g1.3.555, 12-24 「갈래바람 촉 빛이 동그란 판이라 숟가락처럼 보임」): 예전 촉은 납작한 세모 판이 거꾸로(넓은 밑변이 앞) 서 있어
			# 쿼터뷰 위에서는 선 하나로만 보였고, 그 둘레 촉 빛은 둥근 알이라 자루 끝의 둥근 판으로 읽혔다.
			# → 네 모 뿔을 끝이 앞으로 가게 세우고(어느 쪽에서 봐도 마름모 끝), 촉 빛도 같은 뿔 꼴(_dart)로 앞이 뾰족하게.
			var head := CylinderMesh.new()
			head.top_radius = 0.0
			head.bottom_radius = 0.042 * k
			head.height = 0.18 * k
			head.radial_segments = 4
			head.rings = 1
			n.add_child(_part(head, _emit_mat(glow_c if shadow else GOLD, 2.6), Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.27 * k, 0, 0))))
			var fl := PrismMesh.new()
			fl.size = Vector3(0.06 * k, 0.14 * k, 0.01)
			# g1.3.217(성훈 님 12-22 「;;」 — 화살이 흰 막대·레이저처럼 보임): 몸 전체를 감싸던 0.9m 흰 겉빛을 빼고, 빛은 촉에만 모은다
			# (촉 = 룬빛 점, 자루 = 검은 나무, 깃 = 호박빛). 날아간 길은 뒤의 호박빛 띠(_ribbon_for)가 남긴다.
			var fc := SHADOW if shadow else Color(1.0, 0.66, 0.3)
			for sgn: float in [1.0, -1.0]:
				n.add_child(_part(fl, _emit_mat(fc, 0.9, 0.85), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * sgn) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.55 * k, 0, 0))))
			# 촉 빛: 쿼터뷰 거리에서 촉이 빛으로 읽히게. 둥근 알 대신 앞이 길고 뒤가 짧은 마름모 연(_dart) — 위에서 보면 뾰족한 촉 꼴.
			var big_arrow := s in ["arrow_hawk", "arrow_spear", "arrow_pierce", "arrow_whirl"]
			if big_arrow:   # 굵은 빛 창·꿰는 화살은 몸 전체가 빛(기술 화살 — 평타와 구별): 앞은 촉보다 조금 더 나간 뾰족 끝, 뒤로 길게 가늘어지는 창 꼴
				_dart(n, Vector3(0.12 * k, 0, 0), 0.1 * k, 0.33 * k, 0.72 * k, _emit_mat(glow_c, 1.0, 0.35))
			else:
				_dart(n, Vector3(0.17 * k, 0, 0), 0.07 * k, 0.24 * k, 0.12 * k, _emit_mat(glow_c if shadow else GOLD, 1.6, 0.5))
			if s == "arrow_hawk" or s == "arrow_whirl" or s == "arrow_spear":   # 둘레를 실제로 비추는 빛(어둠 속에서 날아가는 길이 땅에 보이게)
				if quality > 0:
					var l := OmniLight3D.new()
					l.light_color = GOLD if s == "arrow_hawk" else WIND
					l.light_energy = 2.4 if s == "arrow_hawk" else 1.4
					l.omni_range = 6.0 if s == "arrow_hawk" else 4.5
					l.shadow_enabled = false
					n.add_child(l)
			if s == "arrow_whirl":   # 화살을 감싼 바람 고리 둘(돌며 날아감)
				for j in 2:
					var ring := TorusMesh.new()
					ring.inner_radius = 0.42 + 0.3 * j
					ring.outer_radius = 0.47 + 0.3 * j
					ring.rings = 20
					ring.ring_segments = 3
					n.add_child(_part(ring, _emit_mat(WIND, 1.3, 0.35), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.3 - 0.35 * j, 0, 0))))
	return n


## 화살 촉 빛(g1.3.555): at에서 가장 넓고(반지름 r) 앞(+X)으로 fwd m, 뒤로 back m 뻗어 끝이 뾰족한 네 모 뿔 둘(마름모 연).
## 위아래는 0.55배로 눌러 쿼터뷰 위에서 넓은 면이 보이게. 두 뿔이 맞닿는 밑면은 빼서(더하기 빛이 겹쳐 금이 생김) 하나로 보이게.
func _dart(n: Node3D, at: Vector3, r: float, fwd: float, back: float, mat: Material) -> void:
	var flat := Basis.from_scale(Vector3(1.0, 0.55, 1.0))
	for side: float in [1.0, -1.0]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = r
		cone.height = fwd if side > 0.0 else back
		cone.radial_segments = 4
		cone.rings = 1
		cone.cap_bottom = false
		var turn := Basis(Vector3.BACK, -PI * 0.5 * side)   # 뿔 끝(+Y)을 앞(+X)·뒤(−X)로
		n.add_child(_part(cone, mat, Transform3D(flat * turn, at + Vector3(side * cone.height * 0.5, 0, 0))))


## 회오리 화살이 감은 바람: 화살 둘레를 도는 바람 줄기 셋(나선 띠) + 바깥으로 흩어지는 바람 알갱이 + 땅을 쓸고 간 흙먼지.
func _whirl_wind(rec: Dictionary, at: Vector3, fwd: Vector3) -> void:
	if vfx == null:
		return
	if not rec.has("sp"):
		var ids: Array = []
		for k in (3 if quality > 0 else 2):
			ids.append(vfx.ribbon_begin(Color(WIND.r, WIND.g, WIND.b, 0.9 if k == 0 else 0.6), 0.16, 0.3))
		rec["sp"] = ids
	var side := fwd.cross(Vector3.UP).normalized()
	var ids2: Array = rec["sp"]
	# 나선은 한 프레임에 1라디안 넘게 돌아 꺾은선(육각형)이 되었다 → 지난 프레임과 사이를 잘게 나눠 부드러운 나선으로
	var last: Vector3 = rec["last"] if rec["last"] != Vector3.INF else at
	var th0 := float(rec.get("th", _clock * 22.0))
	var th1 := _clock * 22.0
	var sub := 6 if quality > 0 else 3
	for j in range(1, sub + 1):
		var f := float(j) / float(sub)
		var c := last.lerp(at, f)
		var th := lerpf(th0, th1, f)
		for k in ids2.size():
			var a := th + TAU * float(k) / float(ids2.size())
			var rad := 0.85 + 0.12 * sin(th * 0.4 + float(k))
			vfx.ribbon_add(int(ids2[k]), c + (side * cos(a) + Vector3.UP * sin(a) * 0.75) * rad)
	rec["th"] = th1
	if _rng.randf() < 0.7:
		var a2 := _rng.randf() * TAU
		var off := (side * cos(a2) + Vector3.UP * sin(a2) * 0.8) * 1.1
		_glow.emit(at + off, off.normalized() * _rng.randf_range(2.0, 4.0) - fwd * 2.0, 0.13, 0.03, 0.35, WIND, 0.0, 1.5, 0.0, _rng)
	var dist := float(rec.get("dust", 0.0)) + (0.0 if rec["last"] == Vector3.INF else at.distance_to(rec["last"]))
	if dist >= 0.7 and quality > 0 and sfx != null:
		dist -= 0.7
		sfx._impact.dust(Vector3(at.x, 0.0, at.z), 2, 0.8, 2.2, 1.0, 0.3, side * (1.0 if _rng.randf() < 0.5 else -1.0), 0.25)
	rec["dust"] = dist


## 바람의 추적 화살이 땅 위로 뜬 높이(m): 0.3초에 4m 남짓 솟았다가, 쫓는 적에 가까워질수록 내려와 꽂힘.
func _seek_lift(pr: Dictionary) -> float:
	var rise := 3.8 * smoothstep(0.0, 0.3, float(pr["age"]))
	var te := world.enemy_by_id(int(pr["target"]))
	var near := float(pr["left"]) * 0.5
	if te != null and float(pr["age"]) >= float(pr["seek_delay"]):
		near = te.pos.distance_to(pr["pos"])
	var k := clampf((near - 0.4) / 3.2, 0.0, 1.0)   # 적 3.6m 앞까지 높이 떠 있다가 가파르게 내리꽂힘
	return rise * k - (PROJ_Y - 0.9) * (1.0 - k)


func _wave_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SkillFx.WAVE_SHADER
	m.set_shader_parameter(&"noise_tex", SkillFx.TRAIL_NOISE)
	m.set_shader_parameter(&"seed", _rng.randf() * 10.0)
	m.set_shader_parameter(&"fade", 0.0)
	return m


## 파수꾼이 날린 것 매 프레임(g1.3.181): 도는 칼 = 돌리기 + 칼끝 잿불 고리 띠, 칼바람 = 나타남·사라짐 + 땅을 쓸고 간 흙먼지.
func _tick_blade_proj(pr: Dictionary, rec: Dictionary, node: Node3D, at: Vector3, fwd: Vector3, dt: float) -> void:
	if node.has_meta("spin"):
		var spin := node.get_meta("spin") as Node3D
		spin.rotation.y = _clock * SPIN_RATE
		if vfx != null and str(pr["style"]) != "spin_blade":
			var tip := spin.global_transform * Vector3((1.6 - SPIN_PIVOT) * SPIN_SCALE, 0, 0)
			vfx.ribbon_add(int(rec["rib"]), tip)
			if not rec.has("rib2"):
				rec["rib2"] = vfx.ribbon_begin(Color(GOLD.r, GOLD.g, GOLD.b, 1.2), 0.12, 0.14)
			vfx.ribbon_add(int(rec["rib2"]), tip)
		if _rng.randf() < 0.5:   # 칼끝에서 바깥으로 튕겨 나가는 불티
			var tip2 := (node.get_meta("spin") as Node3D).global_transform * Vector3((1.5 - SPIN_PIVOT) * SPIN_SCALE, 0, 0)
			var out := (tip2 - at).normalized()
			_glow.emit(tip2, out * _rng.randf_range(2.0, 4.0) + Vector3(0, _rng.randf_range(0.4, 1.4), 0), 0.08, 0.02,
				_rng.randf_range(0.2, 0.35), EMBER, -6.0, 1.0, 0.0, _rng)
	if node.has_meta("mats"):
		var f := smoothstep(0.0, 0.06, float(pr.get("age", 0.0)))
		if not bool(pr.get("back", false)) or bool(pr.get("returning", false)):   # 도는 칼은 꺾이는 순간 깜빡이지 않게 돌아올 때만 줄임
			f *= clampf(float(pr["left"]) / 1.6, 0.0, 1.0)
		for m: ShaderMaterial in node.get_meta("mats"):
			m.set_shader_parameter(&"fade", f)
		var dist := float(rec.get("dust", 0.0)) + (0.0 if rec["last"] == Vector3.INF else at.distance_to(rec["last"]))
		if dist >= 0.8 and quality > 0 and sfx != null:   # 칼바람이 땅을 쓸고 간 자리 — 낮은 흙먼지가 양옆으로 갈라짐
			dist -= 0.8
			sfx._impact.dust(Vector3(at.x, 0.0, at.z) - fwd * 0.6, 2, 0.6, 1.4, 1.0 if str(pr["style"]) == "crescent_big" else 0.8, 0.3, -fwd * 0.5, 0.25)
		rec["dust"] = dist


## 파수꾼이 날린 것의 사건: 놓음 = 손끝 번쩍 + 불티, 꺾임 = 그 자리 불꽃, 받음 = 손에서 번쩍 + 작은 흔들림, 칼바람 끝 = 흩어짐.
func _blade_event(e: Dictionary, style: String) -> void:
	var p: Vector2 = e["pos"]
	var at := Vector3(p.x, PROJ_Y, p.y)
	var big := style in ["crescent_big", "spin_blade", "sun_roll", "fire_pillar", "gate_wave", "sky_split"]
	match e["kind"]:
		&"proj_fire":
			var d: Vector2 = e["dir"]
			var fwd := Vector3(d.x, 0, d.y)
			for i in (10 if big else 6):
				var v := fwd.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9)) * _rng.randf_range(2.0, 5.0)
				_glow.emit(at - Vector3(0, 0.4, 0), v + Vector3(0, _rng.randf_range(0.2, 1.4), 0), 0.12, 0.03, 0.3, EMBER, -4.0, 2.0, 0.0, _rng)
			if vfx != null:
				vfx.star(at + fwd * 0.5 - Vector3(0, 0.3, 0), AMBER, 1.6 if big else 1.0, 0.11, 4.0 if big else 3.0)
				vfx.sparks(at - Vector3(0, 0.3, 0), fwd, EMBER, 14 if big else 8, 12.0, 40.0, 0.6, 0.24, 4.0)
			_flash(at, EMBER, 1.8 if big else 1.2, 5.0, 0.16, 0.05)
		&"proj_turn":   # 사거리 끝에서 꺾여 돌아옴: 칼이 공기를 박차는 불꽃
			if vfx != null:
				vfx.star(at - Vector3(0, 0.35, 0), AMBER, 1.2, 0.1, 3.0)
				vfx.sparks(at - Vector3(0, 0.35, 0), Vector3.UP, EMBER, 12, 8.0, 160.0, 0.5, 0.3, 6.0)
		&"proj_end":
			if bool(e.get("caught", false)):   # 받음: 손에서 잿불이 튀고 칼날 룬이 번쩍
				var hand := player_view.position + Vector3(0, 1.2, 0)
				if vfx != null:
					vfx.star(hand, GOLD, 1.3, 0.12, 3.5)
					vfx.sparks(hand, Vector3.UP, EMBER, 14, 7.0, 170.0, 0.45, 0.3, 8.0)
				_flash(hand, AMBER, 1.6, 5.0, 0.2, 0.05)
				if sfx != null:
					sfx.shake_req = maxf(sfx.shake_req, 0.1)
			elif style.begins_with("crescent") or style == "sky_split" or style == "gate_wave":   # 칼바람이 다 가서 흩어짐
				_burst(at - Vector3(0, 0.5, 0), GOLD if style == "gate_wave" else AMBER, 10 if big else 6, 2.5, 0.35)
			elif style == "fire_pillar":   # 불기둥이 다 달려 나가 스러짐
				_burst(at, EMBER, 14, 3.0, 0.5)
				fx.shock(Vector3(p.x, 0.08, p.y), 1.4, 0.3, EMBER)


func _beam(radius: float, height: float, c: Color) -> Node3D:
	var n := Node3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.6
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	# g1.3.114 촬영: 0.22 불투명·흰 핵 0.5는 더해 그리기에서 하얀 기둥 덩어리가 되어 둘레를 가렸다 → 아주 옅게
	var m := _emit_mat(c, 0.45, 0.07)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	n.add_child(_part(cyl, m, Transform3D(Basis(), Vector3(0, height * 0.5, 0))))
	var core := CylinderMesh.new()
	core.top_radius = radius * 0.12
	core.bottom_radius = radius * 0.2
	core.height = height
	core.radial_segments = 8
	core.rings = 1
	n.add_child(_part(core, _emit_mat(PALE, 0.8, 0.16), Transform3D(Basis(), Vector3(0, height * 0.5, 0))))
	return n


func _lantern_node(size: float) -> Node3D:
	var n := Node3D.new()
	var iron := _solid_mat(Color(0.1, 0.09, 0.085), 0.5)
	var cage := CylinderMesh.new()
	cage.top_radius = 0.16 * size
	cage.bottom_radius = 0.2 * size
	cage.height = 0.5 * size
	cage.radial_segments = 6
	cage.rings = 1
	var core := _part(cage, _emit_mat(AMBER, 2.4), Transform3D(Basis().scaled(Vector3(0.75, 0.85, 0.75)), Vector3.ZERO))
	n.add_child(core)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var bar := BoxMesh.new()
		bar.size = Vector3(0.025 * size, 0.52 * size, 0.025 * size)
		n.add_child(_part(bar, iron, Transform3D(Basis(), Vector3(cos(a), 0, sin(a)) * 0.19 * size)))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.02 * size
	cap.bottom_radius = 0.22 * size
	cap.height = 0.14 * size
	cap.radial_segments = 6
	cap.rings = 1
	n.add_child(_part(cap, iron, Transform3D(Basis(), Vector3(0, 0.32 * size, 0))))
	var halo := SphereMesh.new()
	halo.radius = 0.4 * size
	halo.height = 0.8 * size
	n.add_child(_part(halo, _emit_mat(AMBER, 0.6, 0.25), Transform3D.IDENTITY))
	return n


func _burst(at: Vector3, c: Color, n: int, speed: float, life: float) -> void:
	for i in (n if quality > 0 else maxi(n / 2, 1)):
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 1.0), _rng.randf_range(-1, 1)).normalized()
		_glow.emit(at, d * speed * _rng.randf_range(0.4, 1.0), 0.16, 0.04, life * _rng.randf_range(0.7, 1.2), c, -2.0, 2.5, 0.0, _rng)


func _flash(at: Vector3, color: Color, energy: float, rng: float, life: float, rise: float) -> void:
	if quality <= 0:
		return
	var i := _light_next
	_light_next = (_light_next + 1) % N_LIGHT
	var l := _lights[i]
	l.position = at
	l.light_color = color
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.light_energy = 0.0
	l.visible = true
	_light_t[i] = 0.0
	_light_life[i] = life
	_light_e[i] = energy
	l.set_meta(&"rise", rise)


func _tick_lights(dt: float) -> void:
	for i in N_LIGHT:
		if _light_t[i] < 0.0:
			continue
		_light_t[i] += dt
		var f := _light_t[i] / _light_life[i]
		if f >= 1.0:
			_light_t[i] = -1.0
			_lights[i].visible = false
			continue
		var r := float(_lights[i].get_meta(&"rise", 0.1))
		var e := f / r if f < r and r > 0.0 else pow(1.0 - (f - r) / (1.0 - r), 2.0)
		_lights[i].light_energy = _light_e[i] * e
