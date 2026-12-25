class_name MapView
extends Node3D
## 지도(MapDef) → 3D 장면. 규칙은 바꾸지 않고 모양·look만 읽어 그린다.
##  바닥: look별 질감 재질(EnvKit) + 24m 조각(화면 밖 조각은 안 그림)
##  가장자리: 걷는 곳에서 떨어진 거리(거리장) + 가장 가까운 걷는 곳의 꾸밈 방식(edge)으로
##    죽은 숲 · 무너진 건물 · 절벽 · 돌무더기를 놓는다. MultiMesh를 조각별로 묶는다
##  가림 방지: 카메라 쪽 가장자리는 낮은 것만, 걷는 곳 가까이 키 큰 것은 가림 처리 재질(플레이어 둘레가 옅어짐)
##  폐허: 막힌 모양 look "ruin"(꺾은선)·"rampart"(성벽)을 따라 무너진 벽 조각(tools/assets/ruins_kit.py)을 세운다
##  소품(props)·큰길 길가 돌·룬 등불 기둥·랜드마크·표식 + 불빛
## 무작위 배치는 연출 난수(지도 id로 시드)만 쓴다 → 규칙 결과와 무관, 매번 같은 모양.

## look → 바닥 높이. 겹치는 바닥끼리 깜빡이지 않게 층을 나눈다.
## 구역의 제 물건(own_*.py) 가운데 불이 살아 있는 것: [불 자리, 세기, 닿는 거리]
const OWN_LIT := {"oa_drying": [Vector3(0, 0.75, 0.7), 0.8, 7.0], "oa_signalmast": [Vector3(0, 3.4, 0.3), 1.0, 11.0], "or_lastlight": [Vector3(0, 0.75, 0.15), 0.8, 7.5], "or_lampman": [Vector3(0.52, 1.35, 0.8), 0.8, 7.5]}
const LOOKS := {
	"grass": 0.00, "farm": 0.004, "stone": 0.012, "ash": 0.002, "char": 0.005, "trail": 0.02, "road": 0.03, "crypt": 0.0,
	"yard": 0.001, "glowmoss": 0.001, "dig": 0.003, "wood": 0.0005, "canyon": 0.0005, "hama": 0.0005, "hamaway": 0.024, "glim": 0.0005, "glimway": 0.024, "cog": 0.0005, "cogfrost": 0.001, "cogway": 0.024, "foundry": 0.0, "cistern": 0.0, "tomb": 0.0, "ember": 0.0, "echo": 0.0, "seal": 0.0, "span": 0.0, "mine": 0.0, "vault": 0.0, "minster": 0.0, "fort": 0.0, "aqueduct": 0.0, "shrine": 0.0, "rift": 0.0,
	"hall": 0.009, "cave": 0.0015, "cavegrass": 0.0, "ancient": 0.006,   # g1.3.126 지하 필드
}
const DIST_CELL := 2.0          ## 가장자리 거리장 칸 크기(m)
const DIST_MAX := 18.0          ## 이 거리까지 꾸민다
const TERRAIN_REACH := 40.0     ## 들판 거리장·지형 높낮이를 이 거리까지(g1.3.93 — 꾸밈 DIST_MAX보다 멀리, 화면 가장자리까지 땅이 이어지게)
const OCC_REACH := 8.0          ## 걷는 곳에서 이 거리 안의 키 큰 것만 플레이어를 가릴 수 있다(가림 처리 재질)
const ROCKS_LO := ["rock_dark_a_lo", "rock_dark_b_lo", "rock_grey_lo"]
const TREES := ["dead_tree_a", "dead_tree_b", "dead_tree_c", "tr_twist", "tr_hollow", "tr_copse"]
const PINES := ["dead_pine_a", "dead_pine_b", "dead_pine_c"]   ## 숲 가장자리를 빽빽하게 메우는 죽은 침엽수(g1.2.2)
const ROCKS_BIG := ["rock_dark_a_lo", "rock_dark_b_lo", "boulder_big"]
const CRAGS := ["crag_a", "crag_b", "crag_c"]   ## 땅에서 드러난 켜진 암반(12-23, heap_kit). 바위 턱은 이것으로 잇는다 — 낱돌을 세워 늘어놓으면 이빨처럼 보였다
const STYLES := ["rocks", "forest", "ruin", "cliff", "camp", "town", "farm", "cave", "hall", "bank", "wood", "canyon", "city", "hang", "cog"]   # hall = 건물 벽(HallView, g1.3.178) · g1.3.131 cave = 지하 필드 지층 벽   ## 가장자리 꾸밈 방식(MapShape.edge), 번호 = 거리장 칸 값
## g1.3.129 R1 잿빛 폐허(월드 설계 v2 8장 · 시안 a01): 성읍(town) = 무너진 집·성문 터 고리·룬 등탑·우물,
## 농가(farm) = 말라 죽은 밭·부서진 울타리·짚더미·외딴 맨가지 나무. 숲(forest)은 북쪽 숲 어귀(R2 문)에만.
## g1.3.131: 집·등·우물·아치는 잿빛 황혼 시대 양식(둥근 돔 집·판 지붕 긴 농가 — 주운 고대 석판·합금판, 재 벽돌·석회 회벽).
## 129의 목골조 집(시안 a07)은 중세 양식이라 뺐다(성훈 님 12-21 16:03 「중세 느낌 금지」).
const TOWN_HOUSES := ["town_house_a", "town_house_b", "town_corner"]
## camp = 잿불 야영지 쪽: 경계는 말뚝 담(막힌 모양 "palisade")이 맡고, 바깥(야영지 안)은 랜드마크가 꾸민다
const TREE_ROOTS := 7.0   ## 이끼 낀 거목 뿌리가 닿는 반지름(m, tree_kit 판뿌리 + 기는 뿌리)
const EYES_SHADER := preload("res://src/view/shaders/beast_eyes.gdshader")
const MIST_SHADER := preload("res://src/view/shaders/dark_mist.gdshader")
const ROAD_SHADER := preload("res://src/view/shaders/road.gdshader")
const LAMP_LIGHT := Color(1.0, 0.74, 0.46)              ## 룬 등불 빛(안전한 원) — 흰빛이 아닌 따뜻한 등잔 빛
const LANTERN_AT := Vector3(0.64, 1.9, 0.0)              ## 룬 등불 모델 속 등 자리(camp_kit.LANTERN_AT)
## 땅에 붙은 낮은 것: 그림자를 그려도 거의 안 보여서 그림자 그리기에서 뺀다(그림자 비용 약 10%).
var laid: Array[CharacterModel] = []   ## 숨진 채 누운 사람(바닥 그림자는 WorldView가 넣는다)
var npcs: Array[CharacterModel] = []   ## 야영지 사람들(tick_npcs가 거리로 켜고 끔)
var _npc_on: Array[bool] = []      ## 보여도 되는 사람인가(거점 해방 뒤에 오는 사람은 처음엔 false, g1.3.70)
var animals: Array[CampAnimal] = []   ## 야영지 짐승(g1.3.91, 지도 데이터 props m="animal") — 사람처럼 가까이만 움직임
var _npc_src: Array[Dictionary] = []    ## 사람마다 지도 데이터(after·until·group — World.shown이 봄, g1.3.201)
var _hold_props: Array[Array] = []  ## [노드, 구역 id] — 거점을 되찾으면 사라지는 것(약탈단 깃발)
var _pit_n := 0                     ## 숯불 바닥 수(자리마다 다른 숯 모양 씨앗, g1.3.99)
var _npc_routine: Array[PackedStringArray] = []   ## 사람마다 돌려 가며 하는 동작(첫째가 바탕, g1.3.40)
var _npc_next: PackedFloat64Array = []             ## 다음에 동작을 바꿀 시각(초)
var _npc_rng := RandomNumberGenerator.new()
## 지나가며 하는 말(g1.3.75, 로스트아크 마을 말풍선 · 디아블로4 마을 사람들 혼잣말 → 우리: 창을 열지 않고 머리 위 한 줄).
## 한 번에 한 사람만 말한다(여럿이 한꺼번에 떠들면 글자가 겹쳐 읽히지 않음). 시계는 그리는 프레임 수(느린 캡처에서도 같게).
const SAY_R := 4.2          ## 이만큼(m) 다가가면 말을 건다
const SAY_SHOW := 4.6       ## 한 줄이 떠 있는 시간(초)
const SAY_AGAIN := 22.0     ## 같은 사람이 다시 말하기까지(초)
var _npc_name: Array[String] = []
var away := ""   ## 지금 다른 자리에 와 있어 제자리에서 감추는 사람(프롤로그 끝의 문지기, g1.3.366)
var _npc_talk: Array[String] = []   ## 말 걸 수 있는 사람의 talk 키(data/npcs.json, NPC 상호작용 기준서 v1 — 없으면 "")
var _talk_i := -1                   ## 지금 주인공과 말하는 사람(-1 = 없음)
var _talk_to := Vector3.ZERO        ## 그 사람이 바라볼 곳(주인공 자리)
var _talk_yaw0 := 0.0               ## 말 걸기 전 몸 방향(끝나면 천천히 되돌림)
var _talk_clip := "talk"            ## 말하는 동안의 동작(발을 옮겨 돌고 난 뒤 돌아갈 것)
var _talk_back := -1                ## 몸을 되돌리는 중인 사람
var _npc_head: PackedFloat32Array = []             ## 머리 위 높이(앉은 사람은 낮게)
var _npc_base: Array[PackedStringArray] = []       ## 늘 하는 말
var _npc_more: Array[Dictionary] = []              ## 구역 id → 그 거점을 되찾은 뒤 먼저 하는 말
var _npc_lines: Array[PackedStringArray] = []      ## 지금 할 말(apply_holds가 되찾은 구역 말을 앞에 붙임)
var _npc_say_i: PackedInt32Array = []
var _npc_say_next: PackedFloat64Array = []
var _fire_shadows: Array = []   ## [그림자 판, 불빛, 사람 번호] — 불이 진짜 그림자를 안 드리울 때만 보인다(g1.3.86)
var _say_who := -1
var _say_t := 0.0
var _say_clock := 0.0
var _say_text := ""
var marked: Dictionary = {}  ## 느낌표·밝은 물음표가 뜬 사람(talk 키): 혼잣말로 표시를 가리지 않는다(g1.3.275)
var hush := false            ## 이야기 장면이 나오는 동안 둘레 혼잣말을 쉰다(g1.3.275)
var _pools: Array[Vector4] = []   ## 빛 웅덩이(x, z, 반지름, 세기) — 지도를 다 지은 뒤 한 번에 그린다(_build_pools)
const FLOOD_Y := 0.11   ## 고인 물 낯 높이(m) — 발목
const POOL_SHADER: Shader = preload("res://src/view/shaders/light_pool.gdshader")
const POOL_FP := 0.35   ## 고급 그리기에서 그린 빛 웅덩이 세기 배율(g1.3.81)
## 돌을 쌓은 폐허 담 모델(ruins_kit.make_wall, g1.3.107) → 담 몸 (길이, 두께) m. 높이는 모델 aabb로 잰다.
const RUIN_WALLS := {
	"ruin_wall_low": Vector2(5.0, 0.75), "ruin_wall_mid": Vector2(5.0, 0.75), "ruin_wall_half": Vector2(6.0, 0.75),
	"ruin_wall_tall": Vector2(6.0, 1.0), "ruin_wall_window": Vector2(5.0, 0.75),
}
const NO_SHADOW := ["bh_floor_a", "bh_floor_b", "bh_floor_c", "wd_fern", "wd_fern_b", "wd_mossbed", "wd_paving", "rg_stair", "rg_vault", "rg_floor", "rubble_a", "cb_rut", "cb_dug", "cb_sunk", "cb_alloy", "ht_pit", "ht_ash", "ht_den", "rb_brick", "rb_slab", "rb_shale", "rb_burnt", "rb_grave", "rubble_b", "curb_stones", "ruin_beam", "ruin_wall_low", "flagstones", "grass_tuft",
	"grass_short", "log_bench", "grave_mound", "crypt_candles", "dirt_heap", "grave_slab"]

## 밑이 평평해 낭떠러지 가장자리에 걸치면 한쪽이 뜨는 꾸밈(g1.3.119) — _place_batch가 걸치면 놓지 않는다.
const FLAT_BASE := ["bh_floor_a", "bh_floor_b", "bh_floor_c", "bh_wall_a", "bh_wall_b", "bh_brood", "fh_bank", "fh_char", "fh_drown", "fh_drystone", "fh_plates", "fh_roots", "fh_rope", "fh_thorn", "rg_stair", "rg_vault", "rg_floor", "rubble_a", "cb_rut", "cb_dug", "cb_sunk", "cb_alloy", "lg_split", "lg_sawn", "lg_hollow", "lg_drift", "ht_pit", "ht_ash", "ht_den", "rb_brick", "rb_slab", "rb_shale", "rb_burnt", "rb_grave", "fn_wattle", "fn_bare", "fn_mended", "rubble_b", "ruin_beam", "curb_stones", "flagstones", "dirt_heap", "fallen_log",
	"field_dead", "town_fence", "town_fence_b", "town_lamp_b"]

## 큰길 길가 돌·소품을 놓나(측정용 스위치: tests/perf.gd --mode=noprops).
static var dressing := true
## 가장자리 꾸밈을 놓나(측정용: --mode=noedges).
static var edges := true
## 땅 꾸밈(풀·잔돌)을 놓나(측정용: --mode=noscatter).
static var scatter := true
## 담 밖 안개·밤짐승 눈을 놓나(측정용: --mode=nodark).
static var darkness := true

var map: MapDef
var nav: NavGrid
var kit := EnvKit.new()
var below: MapDef                    ## 등탑 위에서 내려다보이는 아래 지도(g1.3.178) — 짓기 전에 WorldView가 넣는다
var halls: HallView                  ## 안팎이 한 지도인 건물(g1.3.178) — 없으면 null
var doors: HallView                  ## 문을 그리는 것: 건물이 있으면 halls, 없으면 문만 지은 것 — 문도 없으면 null
var crypt_view: CryptView            ## 묘소의 관·종(g1.3.336)
var inter_view: InteractView          ## 탐험 상호작용 그림(g1.3.126)
var cam_dir := Vector2(0, 1)   ## 땅 위에서 본 '카메라 쪽' 방향(지도 좌표, y = 남쪽). 카메라 yaw로 정한다
var _vr := RandomNumberGenerator.new()
var _dist := PackedFloat32Array()   ## 바깥 칸 → 가장 가까운 걷는 곳까지 거리(m)
var _dist_origin := Vector2.ZERO
var _dist_w := 0
var _dist_h := 0
var _marks: Dictionary = {}          ## 생김새 → 그 큰 표식들
var _batch_slots: Dictionary = {}    ## 모델 → {칸·그림자·가림: _batches와 같은 목록} (글 열쇠를 물건마다 짓지 않게)
var _batches: Dictionary = {}        ## "모델|cx|cy|그림자|가림" → Array[Transform3D]
var _candle_xfs: Array[Transform3D] = []   ## 촛불 판 자리(지도 기준) — _build_candles가 MultiMesh 하나로
var _style := PackedByteArray()      ## 거리장 칸 → 가장 가까운 걷는 곳의 꾸밈 방식(STYLES 번호)
var _src := PackedInt32Array()       ## 거리장 칸 → 가장 가까운 걷는 곳 칸 번호(g1.3.93 지형 — 바깥 방향 재기)
var terrain: FieldTerrain            ## 들판 높낮이(g1.3.93). 지하·들판 외엔 null
var _cover := PackedByteArray()      ## 거리장 칸 → 가장 가까운 걷는 곳 구역의 땅 덮개(COVERS 번호, g1.3.98)
var _cover_w := PackedColorArray()   ## 거리장 칸 → 흐린 덮개 무게(r 풀 · g 이끼 · b 자갈) — 바닥·지형 꼭짓점 색
const COVERS := ["", "grass", "moss", "gravel"]   ## MapShape.cover 이름, 번호 = _cover 값
static var relief := true            ## 지형 높낮이 켜기(시험·비교용)
var _taken: Dictionary = {}          ## 간격 지키기용 공간 해시: "무리|cx|cy" → PackedVector2Array
var _relics: Array[Vector3] = []     ## 고대 잔해 자리(x, z, 반지름) — 바깥 꾸밈이 그 위에 서지 않게(g1.3.263)
var lamps: Dictionary = {}           ## 귀환 등불 id → 등불 노드
var _inside := PackedByteArray()     ## 0.5m 칸: 걷는 모양(areas) 안이면 1 — map.inside_areas를 칸마다 부르지 않게(웹에서 느림)
var _in_look := PackedByteArray()    ## 0.5m 칸: 그 칸 바닥 look 번호 + 1(_looks). 길(path)이 넓은 모양 위에 덮인다
var _looks := PackedStringArray()
var _in_origin := Vector2.ZERO
var _in_w := 0
var _in_h := 0
const IN_CELL := 0.5


## 지도 하나를 짓는다(한 번에 끝까지).
func build(m: MapDef, grid: NavGrid) -> void:
	for step in build_steps(m, grid):
		step.call()


## 짓는 차례를 토막으로: 불러오는 화면이 사이사이 그려지게 한 토막씩 부른다(WorldView.prepare_maps, g1.3.361). 차례를 바꾸거나 빼면 안 된다.
func build_steps(m: MapDef, grid: NavGrid) -> Array[Callable]:
	map = m
	nav = grid
	_vr.seed = hash(m.id)
	for c in get_children():
		remove_child(c)  # 바로 떼어 내야 새 불빛 목록에 옛 불빛이 섞이지 않는다
		c.queue_free()
	_batches.clear()
	_batch_slots.clear()
	_candle_xfs.clear()
	_taken.clear()
	_relics.clear()
	_pools.clear()
	_houses.clear()
	_marks.clear()
	halls = null
	doors = null
	if not m.buildings.is_empty():
		halls = HallView.new()
		halls.prepare(m)
		add_child(halls)
	_fires.clear()
	_trod.clear()
	for pr: Dictionary in m.props:
		if str(pr.get("m", "")) == "fire_pit" and bool(pr.get("fire", false)):
			_fires.append(MapDef.marker_pos(pr))
		var way: Array = pr["carry"] if pr.has("carry") else (pr["water"] as Array).slice(2) if pr.has("water") else []
		if not way.is_empty():
			_trod.append(Vector4(float(pr["at"][0]), float(pr["at"][1]), float(way[0]), float(way[1])))
	return [_build_inside, _build_void, _build_distance, _step_floor, _step_paving, _build_terrain, _build_floods, _build_edges, _build_blocks,
		_step_halls, _step_roads, _step_props, _step_scatter, _step_marks, _build_dark, _build_glow_mist, _seal_edges, _flush_batches, _build_candles]


func _step_floor() -> void:
	if map.kind == "dungeon":
		if halls == null:   # 건물이 있는 지하·높은 곳(g1.3.178)은 바닥·벽도 HallView가 짓는다
			_build_dungeon_shell()
		if map.theme == "tower":
			_build_below()
	else:
		_start_side()
		_build_ground()


func _step_paving() -> void:
	if map.kind != "dungeon":
		_build_paving()
		_hills.wait()


func _step_halls() -> void:
	if halls != null:
		halls.build(self, map)
		doors = halls
	elif not map.doors.is_empty() or not map.floors.is_empty():
		doors = HallView.new()
		add_child(doors)
		doors.build_doors(self, map)


func _step_roads() -> void:
	if dressing:
		_build_roads()


func _step_props() -> void:
	if dressing:
		_build_props()


func _step_scatter() -> void:
	if dressing:
		_join_scatter()
		_build_flat_rocks()
		if map.kind == "dungeon" and halls == null:
			_build_theme_dressing()
	elif _side_task >= 0:   # 꾸밈을 껐어도 실은 거둔다
		WorkerThreadPool.wait_for_task_completion(_side_task)
		_side_task = -1


func _step_marks() -> void:
	_build_landmarks()
	if not behind:
		_build_people()
	_build_markers()
	_build_pools()


## 높낮이 셈과 풀·곡식 뿌리기(큰 들판 약 20만 포기)는 바닥과 가장자리를 짓는 동안 옆 실에서 함께 한다(g1.3.356, 켜는 시간).
## 자리는 거들 화면(_side)에 따로 모았다가 _join_scatter에서 합친다. 옆 실은 셈만 한다 — 그리기 자원을 만들면
## 이쪽이 기다리는 동안 서로 멈출 수 있어(g1.3.342), 쓸 모델 크기는 미리 재고 빛 버섯 땅(노드를 만든다)은 이쪽에서 뿌린다.
const SCATTER_MODELS := ["grass_tuft", "grass_short", "rubble_a", "ld_char", "ld_char_b", "wd_mossbed", "wd_fern", "wd_fern_b", "wd_crystal"]
var _side: MapView
var _side_task := -1
var _hills := Semaphore.new()

func _start_side() -> void:
	_side = null
	if map.kind == "field" and dressing and scatter and not _looks.has("glowmoss"):
		_side = MapView.new()
		_side.map = map
		_side.nav = nav
		_side.halls = halls
		_side.cam_dir = cam_dir
		_side._vr.seed = hash(map.id) + 356
		for key: String in ["_dist", "_dist_origin", "_dist_w", "_dist_h", "_cover_w", "_in_look", "_looks", "_inside", "_in_origin", "_in_w", "_in_h", "_fires", "_trod"]:
			_side.set(key, get(key))
		for model: String in SCATTER_MODELS + ROCKS_LO:
			_side.kit.borrow(kit, model)
	_side_task = WorkerThreadPool.add_task(_side_work, true)


func _side_work() -> void:
	compute_terrain()
	if _side != null:
		_side.terrain = terrain
	_hills.post()
	if _side != null:
		_side._build_scatter()


func _join_scatter() -> void:
	if _side_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_side_task)
	_side_task = -1
	if _side == null:
		_build_scatter()
		return
	for model: String in _side._batch_slots:
		var slots: Dictionary = _side._batch_slots[model]
		var mine: Dictionary = _batch_slots.get_or_add(model, {})
		for at: Vector3i in slots:
			if mine.has(at):
				(mine[at] as Array[Transform3D]).append_array(slots[at])
			else:
				mine[at] = slots[at]
				_batches["%s|%d|%d|%d|%d" % [model, at.x, at.y, at.z >> 1, at.z & 1]] = slots[at]
	_batch_n += _side._batch_n
	_pools.append_array(_side._pools)
	_side.free()
	_side = null


## 다음 장을 뒤(다른 실)에서 지을 때 true: 사람·짐승은 본 화면과 함께 쓰는 동작·재질 표를 만지므로 빼 두었다가
## finish_step으로 본 실에서 한 번에 하나씩 세운다.
var behind := false
var _late: Array[Dictionary] = []


func late_left() -> int:
	return _late.size()


## 빼 둔 것 하나를 세운다. 다 끝났으면 true.
func finish_step() -> bool:
	if not behind:
		return true
	if not _late.is_empty():
		var pr: Dictionary = _late.pop_front()
		if str(pr["m"]) == "npc":
			_npc(pr)
		else:
			_animal(pr)
		return false
	behind = false
	_build_people()
	return true


## 사람이 다 선 다음에 하는 것: 불빛 그림자 · 말 걸 사람과 만질 것.
func _build_people() -> void:
	_build_fire_shadows()
	inter_view = InteractView.new()
	add_child(inter_view)
	inter_view.build(self, map)
	if not map.bells.is_empty():
		crypt_view = CryptView.new()
		add_child(crypt_view)
		crypt_view.build(self, map)


const BELOW_Y := -17.0       ## 등탑 위에서 내려다본 아래 땅 높이

## 등탑 위(theme tower, g1.3.178): 아래에 수도원 지붕들이 안개에 잠겨 내려다보인다. 두 지도의 좌표가 같아 그대로 겹친다.
func _build_below() -> void:
	if below != null:
		var hv := HallView.new()
		hv.position.y = BELOW_Y
		add_child(hv)
		hv.build_roofs(self, below)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(260, 260)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = BELOW_Y
	mi.material_override = kit.ground("outer", "far")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ 바닥

func _build_inside() -> void:
	var box := map.bounds.grow(DIST_MAX + 8.0)
	_in_origin = box.position
	_in_w = ceili(box.size.x / IN_CELL)
	_in_h = ceili(box.size.y / IN_CELL)
	_inside = PackedByteArray()
	_inside.resize(_in_w * _in_h)
	_in_look = PackedByteArray()
	_in_look.resize(_in_w * _in_h)
	_looks = PackedStringArray()
	var order: Array[MapShape] = []
	for a in map.areas:
		if a.kind != MapShape.Kind.PATH:
			order.append(a)
	for a in map.areas:
		if a.kind == MapShape.Kind.PATH:
			order.append(a)
	for a in order:
		var li := _looks.find(a.look)
		if li < 0:
			_looks.append(a.look)
			li = _looks.size() - 1
		var sp := a.spans(_in_origin, IN_CELL, 0.5, _in_w, _in_h)
		for k in range(0, sp.size(), 3):
			var row := sp[k] * _in_w
			for x in range(sp[k + 1], sp[k + 2] + 1):
				_inside[row + x] = 1
				_in_look[row + x] = li + 1


## 점 p의 바닥 look(모양 밖이면 "").
func look_at_point(p: Vector2) -> String:
	return _look_at(p)


func _look_at(p: Vector2) -> String:
	var x := floori((p.x - _in_origin.x) / IN_CELL)
	var y := floori((p.y - _in_origin.y) / IN_CELL)
	if x < 0 or y < 0 or x >= _in_w or y >= _in_h:
		return ""
	var v := _in_look[y * _in_w + x]
	return _looks[v - 1] if v > 0 else ""


## 걷는 모양(areas) 안인가(0.5m 칸 근사, 화면 꾸밈용).
func _in_areas(p: Vector2) -> bool:
	var x := floori((p.x - _in_origin.x) / IN_CELL)
	var y := floori((p.y - _in_origin.y) / IN_CELL)
	return x >= 0 and y >= 0 and x < _in_w and y < _in_h and _inside[y * _in_w + x] == 1


func _build_void() -> void:
	if map.theme == "tower":
		return
	var mesh := PlaneMesh.new()
	mesh.size = map.bounds.size + Vector2(2.0, 2.0) * (DIST_MAX + 30.0)
	mesh.subdivide_width = 8
	mesh.subdivide_depth = 8
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(map.bounds.get_center().x, -0.04, map.bounds.get_center().y)
	if map.kind == "field" and relief:
		mi.position.y = FieldTerrain.FLOOR_Y   # g1.3.93: 높낮이 땅(_build_terrain)이 덮는다 — 그 밖 먼 바닥은 낭떠러지·대심연 구덩이 밑
	if map.kind == "field":
		mi.material_override = kit.ground("cave_outer" if _under() else "outer", "far")
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.02, 0.02, 0.025)
		mat.roughness = 1.0
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 바닥은 look별 + CHUNK m 조각별로 나눠 만든다: 화면 밖 조각은 그리지 않고(시야 잘라내기),
## 불빛도 닿는 조각만 다시 그리게 된다(큰 한 덩어리면 불빛마다 지도 전체를 다시 그림).
const CHUNK := 24.0
## 필드 바닥 격자(m)와 모양 밖으로 늘리는 폭(m). 가장자리는 이 폭 안에서 잡음으로 잘린다(ground.gdshader).
const GROUND_CELL := 1.0
const GROUND_BLUR := 2


## 필드 바닥(g1.1.4): look마다 격자점에 '그 모양 안인가'(0/1)를 굽고 두 번 흐리게 해 0~1 값을 만든 뒤
## 값이 조금이라도 있는 칸만 사각형으로 깔고 값을 꼭짓점 색에 넣는다. 셰이더가 값 + 잡음으로 잘라 내서
## 다각형 모서리 직선(경계선)이 사라지고 바닥끼리 들쭉날쭉 섞인다.
func _build_ground() -> void:
	var box := map.bounds.grow(6.0)
	var org := (box.position / GROUND_CELL).floor() * GROUND_CELL
	var gw := ceili((box.end.x - org.x) / GROUND_CELL) + 1
	var gh := ceili((box.end.y - org.y) / GROUND_CELL) + 1
	var masks: Dictionary = {}   ## look → PackedFloat32Array(gw*gh)
	var spans: Dictionary = {}   ## look → Rect2i(닿은 격자 범위)
	for s in map.areas:
		if not masks.has(s.look):
			var arr := PackedFloat32Array()
			arr.resize(gw * gh)
			masks[s.look] = arr
		var mk: PackedFloat32Array = masks[s.look]
		var x0 := clampi(floori((s.bbox.position.x - org.x) / GROUND_CELL), 0, gw - 1)
		var x1 := clampi(ceili((s.bbox.end.x - org.x) / GROUND_CELL), 0, gw - 1)
		var y0 := clampi(floori((s.bbox.position.y - org.y) / GROUND_CELL), 0, gh - 1)
		var y1 := clampi(ceili((s.bbox.end.y - org.y) / GROUND_CELL), 0, gh - 1)
		var sp := s.spans(org, GROUND_CELL, 0.0, gw, gh)   # 격자점이 모양 안인 칸(줄 구간)
		for k in range(0, sp.size(), 3):
			var row := sp[k] * gw
			for x in range(sp[k + 1], sp[k + 2] + 1):
				mk[row + x] = 1.0
		var r := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
		spans[s.look] = r if not spans.has(s.look) else (spans[s.look] as Rect2i).merge(r)
	var pad := GROUND_BLUR * 2 + 2
	var names: Array = masks.keys()
	for look_name: String in names:
		spans[look_name] = (spans[look_name] as Rect2i).grow(pad).intersection(Rect2i(0, 0, gw, gh))
	# 바닥 종류마다 제 칸만 흐리므로 한꺼번에(여러 실) 한다
	var blur := WorkerThreadPool.add_group_task(func(k: int) -> void:
		for _pass in 2:
			_blur_span(masks[names[k]], gw, spans[names[k]], GROUND_BLUR), names.size(), -1, true)
	# 위층(높이가 높은 look)부터 깐다. 위층이 완전히 덮은 칸은 아래층에서 빼서 같은 화소를 두 번 칠하지 않는다.
	var order: Array = masks.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return float(LOOKS.get(a, 0.0)) > float(LOOKS.get(b, 0.0)))
	var covered := PackedByteArray()
	covered.resize(gw * gh)
	var cov := PackedColorArray()   # 격자점마다 땅 덮개 무게(g1.3.98)
	cov.resize(gw * gh)
	cov.fill(Color(0, 0, 0, 0))
	if not _cover_w.is_empty():
		# 가로줄 묶음마다 따로 셈해 이어 붙인다(여러 실)
		var parts: Array[PackedColorArray] = []
		parts.resize(8)
		var rows := WorkerThreadPool.add_group_task(func(k: int) -> void:
			var part := PackedColorArray()
			for y in range(gh * k / 8, gh * (k + 1) / 8):
				for x in gw:
					part.append(cover_at(org + Vector2(x, y) * GROUND_CELL))
			parts[k] = part, 8, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(rows)
		cov.clear()
		for part in parts:
			cov.append_array(part)
	WorkerThreadPool.wait_for_group_task_completion(blur)
	for look_name: String in order:
		if look_name == "span":   # 매단 다리: 바닥은 널 발판(cn_deck)이고 그 밑은 틈이다
			continue
		_emit_ground(look_name, masks[look_name], gw, spans[look_name], org, covered, cov)


## 덮개 무게가 거의 같은가(바닥 띠를 이어 붙여도 되는가).
static func _same_cov(p: Color, q: Color) -> bool:
	return absf(p.r - q.r) < 0.02 and absf(p.g - q.g) < 0.02 and absf(p.b - q.b) < 0.02


## 점 p의 땅 덮개 무게(r 풀 · g 이끼 · b 자갈, 거리장 칸 사이는 섞음). 들판이 아니거나 덮개가 없으면 0.
func cover_at(p: Vector2) -> Color:
	if _cover_w.is_empty():
		return Color(0, 0, 0, 0)
	var q := (p - _dist_origin) / DIST_CELL - Vector2(0.5, 0.5)
	var x := clampi(floori(q.x), 0, _dist_w - 2)
	var y := clampi(floori(q.y), 0, _dist_h - 2)
	var fx := clampf(q.x - x, 0.0, 1.0)
	var fy := clampf(q.y - y, 0.0, 1.0)
	var i := y * _dist_w + x
	return _cover_w[i].lerp(_cover_w[i + 1], fx).lerp(_cover_w[i + _dist_w].lerp(_cover_w[i + _dist_w + 1], fx), fy)


## 범위 안만 가로·세로 상자 흐림(미끄러지는 합으로 칸마다 일정한 비용).
func _blur_span(v: PackedFloat32Array, gw: int, span: Rect2i, r: int) -> void:
	var tmp := v.duplicate()
	var k := 1.0 / float(2 * r + 1)
	var x0 := span.position.x
	var x1 := span.end.x - 1
	var y0 := span.position.y
	var y1 := span.end.y - 1
	for y in range(y0, y1 + 1):
		var row := y * gw
		var acc := 0.0
		for d in range(-r, r + 1):
			acc += v[row + clampi(x0 + d, x0, x1)]
		for x in range(x0, x1 + 1):
			tmp[row + x] = acc * k
			acc += v[row + clampi(x + r + 1, x0, x1)] - v[row + clampi(x - r, x0, x1)]
	for x in range(x0, x1 + 1):
		var acc := 0.0
		for d in range(-r, r + 1):
			acc += tmp[clampi(y0 + d, y0, y1) * gw + x]
		for y in range(y0, y1 + 1):
			v[y * gw + x] = acc * k
			acc += tmp[clampi(y + r + 1, y0, y1) * gw + x] - tmp[clampi(y - r, y0, y1) * gw + x]


## 값이 있는 칸을 조각(CHUNK)별 메시로 만든다. 칸 종류:
##  - 안쪽 칸(네 꼭짓점 모두 1): 잘라 내기 없는 셰이더(solid). 가로로 이어 붙여 삼각형을 아낀다
##  - 가장자리 칸: 잡음으로 잘라 내는 셰이더(edge)
##  - 위층이 이미 완전히 덮은 칸(covered): 건너뜀. 이 look이 완전히 덮은 칸은 covered에 표시해 아래층이 건너뛰게
func _emit_ground(look_name: String, v: PackedFloat32Array, gw: int, span: Rect2i, org: Vector2,
		covered: PackedByteArray, cov: PackedColorArray) -> void:
	var y_off := float(LOOKS.get(look_name, 0.0))
	var per_chunk := maxi(1, roundi(CHUNK / GROUND_CELL))
	var tools: Dictionary = {}   ## "cx|cy|part" → [정점 PackedVector3Array, 색 PackedColorArray] (SurfaceTool보다 몇 배 빠름)
	for y in range(span.position.y, span.end.y - 1):
		var x := span.position.x
		while x < span.end.x - 1:
			var i := y * gw + x
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + gw + 1]
			var d := v[i + gw]
			if covered[i] == 1 or maxf(maxf(a, b), maxf(c, d)) < 0.04:
				x += 1
				continue
			var solid := minf(minf(a, b), minf(c, d)) > 0.999
			var x_end := x + 1
			if solid:
				covered[i] = 1
				while x_end < span.end.x - 1 and x_end % per_chunk != 0:
					var j := y * gw + x_end
					if covered[j] == 1 or v[j + 1] <= 0.999 or v[j + gw + 1] <= 0.999:
						break
					if not (_same_cov(cov[i], cov[j + 1]) and _same_cov(cov[i + gw], cov[j + gw + 1])):
						break   # 덮개 무게가 바뀌는 곳(구역 경계)에서는 긴 띠를 끊는다 — 꼭짓점 색이 띠 끝에만 있으므로
					covered[j] = 1
					x_end += 1
				b = 1.0
				c = 1.0
			var p0 := org + Vector2(x, y) * GROUND_CELL
			var p1 := org + Vector2(x_end, y + 1) * GROUND_CELL
			var key := "%d|%d|%s" % [floori(p0.x / CHUNK), floori(p0.y / CHUNK), "solid" if solid else "edge"]
			if not tools.has(key):
				tools[key] = [PackedVector3Array(), PackedColorArray()]
			var vs: PackedVector3Array = tools[key][0]
			var cs: PackedColorArray = tools[key][1]
			# 위에서 볼 때 앞면(시계 방향)이 되게: p0 → (p1.x, p0.y) → p1, p0 → p1 → (p0.x, p1.y)
			var v0 := Vector3(p0.x, y_off, p0.y)
			var v1 := Vector3(p1.x, y_off, p0.y)
			var v2 := Vector3(p1.x, y_off, p1.y)
			var v3 := Vector3(p0.x, y_off, p1.y)
			vs.append_array([v0, v1, v2, v0, v2, v3])
			# 꼭짓점 색: r = 모양 안쪽 정도(가장자리 자르기), g·b·a = 땅 덮개 무게(풀·이끼·자갈, g1.3.98)
			var k0 := cov[i]
			var k1 := cov[y * gw + x_end]
			var k2 := cov[(y + 1) * gw + x_end]
			var k3 := cov[(y + 1) * gw + x]
			var c0 := Color(a, k0.r, k0.g, k0.b)
			var c2 := Color(c, k2.r, k2.g, k2.b)
			cs.append_array([c0, Color(b, k1.r, k1.g, k1.b), c2, c0, c2, Color(d, k3.r, k3.g, k3.b)])
			tools[key][0] = vs   # 묶음 배열은 값으로 다뤄지므로 다시 넣는다
			tools[key][1] = cs
			x = x_end
	for key: String in tools:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts: PackedVector3Array = tools[key][0]
		var nrm := PackedVector3Array()
		nrm.resize(verts.size())
		nrm.fill(Vector3.UP)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_COLOR] = tools[key][1]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = kit.ground("ash_under" if look_name == "ash" and _under() else look_name, key.get_slice("|", 2))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# ------------------------------------------------------------------ 가장자리 거리장

## 지도 바깥 칸마다 "가장 가까운 걷는 곳까지 거리"를 2m 칸으로 구한다(안쪽 칸에서 출발한 너비 우선 퍼짐).
## 장애물(블록)은 안쪽으로 치므로 들판 한가운데 나무 둘레에는 꾸밈이 생기지 않는다.
func _build_distance() -> void:
	var reach := TERRAIN_REACH if map.kind == "field" and relief else DIST_MAX
	var box := map.bounds.grow(reach + 4.0)
	_dist_origin = box.position
	_dist_w = int(ceil(box.size.x / DIST_CELL))
	_dist_h = int(ceil(box.size.y / DIST_CELL))
	_dist = PackedFloat32Array()
	_dist.resize(_dist_w * _dist_h)
	_dist.fill(INF)
	_style = PackedByteArray()
	_style.resize(_dist_w * _dist_h)
	_src = PackedInt32Array()
	_src.resize(_dist_w * _dist_h)
	_src.fill(-1)
	_cover = PackedByteArray()
	_cover.resize(_dist_w * _dist_h)
	# 걷는 곳 칸 = 거리 0. 꾸밈 방식은 edge가 적힌 모양이 먼저(목록 앞 것), 없으면 0(rocks).
	var edge_set := PackedByteArray()
	edge_set.resize(_dist_w * _dist_h)
	for a in map.areas:
		var code := maxi(STYLES.find(a.edge), 0) if a.edge != "" else -1
		var cc := maxi(COVERS.find(a.cover), 0)
		var sp := a.spans(_dist_origin, DIST_CELL, 0.5, _dist_w, _dist_h)
		for k in range(0, sp.size(), 3):
			var row := sp[k] * _dist_w
			for x in range(sp[k + 1], sp[k + 2] + 1):
				var i := row + x
				if cc > 0 and _cover[i] == 0:
					_cover[i] = cc   # 덮개는 먼저 적힌 구역 것(꾸밈 방식과 같이)
				if edge_set[i] == 0:
					if code >= 0:
						_style[i] = code
						edge_set[i] = 1
					elif _dist[i] != 0.0:
						_style[i] = 0
				_dist[i] = 0.0
	var queue: Array[int] = []
	for i in _dist.size():
		if _dist[i] == 0.0:
			queue.append(i)
			_src[i] = i
	var head := 0
	var steps := [Vector3i(1, 0, 10), Vector3i(-1, 0, 10), Vector3i(0, 1, 10), Vector3i(0, -1, 10),
		Vector3i(1, 1, 14), Vector3i(-1, 1, 14), Vector3i(1, -1, 14), Vector3i(-1, -1, 14)]
	while head < queue.size():
		var i := queue[head]
		head += 1
		var cx := i % _dist_w
		var cy := i / _dist_w
		var d := _dist[i]
		if d >= reach:
			continue
		for s: Vector3i in steps:
			var nx := cx + s.x
			var ny := cy + s.y
			if nx < 0 or ny < 0 or nx >= _dist_w or ny >= _dist_h:
				continue
			var j := ny * _dist_w + nx
			var nd := d + DIST_CELL * float(s.z) / 10.0
			if nd < _dist[j]:
				_dist[j] = nd
				_style[j] = _style[i]   # 가장 가까운 걷는 곳의 꾸밈 방식을 함께 퍼뜨린다(보로노이 칠하기)
				_src[j] = _src[i]
				_cover[j] = _cover[i]
				queue.append(j)
	_build_cover_weights()


## g1.3.98 땅 덮개 무게: 칸마다 덮개 번호(_cover)를 풀·이끼·자갈 세 값으로 펴고 두 번 흐린다(약 4m) —
## 구역 경계에서 풀밭이 이끼·자갈로 부드럽게 바뀌게. 들판만(지하는 덮개 없음 — 빈 배열).
func _build_cover_weights() -> void:
	_cover_w = PackedColorArray()
	if map.kind != "field":
		return
	var n := _dist_w * _dist_h
	var ch: Array[PackedFloat32Array] = []
	var any := false
	for c in 3:
		var arr := PackedFloat32Array()
		arr.resize(n)
		ch.append(arr)
	for i in n:
		var c := int(_cover[i]) - 1
		if c >= 0:
			ch[c][i] = 1.0
			any = true
	if not any:
		return
	var full := Rect2i(0, 0, _dist_w, _dist_h)
	for c in 3:
		for _pass in 2:
			_blur_span(ch[c], _dist_w, full, 1)
	_cover_w.resize(n)
	for i in n:
		_cover_w[i] = Color(ch[0][i], ch[1][i], ch[2][i], 0.0)


## 칸 p의 꾸밈 방식 이름.
func _style_at(p: Vector2) -> String:
	var q := ((p - _dist_origin) / DIST_CELL).floor()
	var x := clampi(int(q.x), 0, _dist_w - 1)
	var y := clampi(int(q.y), 0, _dist_h - 1)
	return STYLES[_style[y * _dist_w + x]]


## 가장자리 바깥쪽 방향(거리가 늘어나는 쪽, 단위 벡터). 벽 조각을 가장자리를 따라 눕힐 때 쓴다.
func _out_dir(p: Vector2) -> Vector2:
	var e := DIST_CELL * 0.6
	var g := Vector2(_dist_at(p + Vector2(e, 0)) - _dist_at(p - Vector2(e, 0)),
		_dist_at(p + Vector2(0, e)) - _dist_at(p - Vector2(0, e)))
	return g.normalized() if g.length() > 0.001 else Vector2.UP


## 간격 지키기: 무리(group)에서 p 둘레 r 안에 이미 놓인 것이 있으면 false, 없으면 자리를 잡고 true.
## 6m 칸 공간 해시라 이웃 9칸만 본다(전체를 훑지 않음).
## r 안에 같은 무리가 없나만 본다(차지하지 않음) — 6m 칸 셋 안(반지름 약 6m까지 정확).
func _free(group: String, p: Vector2, r: float) -> bool:
	var c := Vector2i(floori(p.x / 6.0), floori(p.y / 6.0))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var key := "%s|%d|%d" % [group, c.x + dx, c.y + dy]
			if _taken.has(key):
				for q: Vector2 in _taken[key]:
					if q.distance_squared_to(p) < r * r:
						return false
	return true


## 드문 것(거리 등·우물·화로·수레, g1.3.129)을 r(6m보다 큼) 넘게 띄워 놓는다 — 목록을 다 훑는다(수가 적음).
func _spaced(group: String, p: Vector2, r: float) -> bool:
	var arr: PackedVector2Array = _taken.get("far|" + group, PackedVector2Array())
	for q: Vector2 in arr:
		if q.distance_squared_to(p) < r * r:
			return false
	arr.append(p)
	_taken["far|" + group] = arr
	return true


func _claim(group: String, p: Vector2, r: float) -> bool:
	var c := Vector2i(floori(p.x / 6.0), floori(p.y / 6.0))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var key := "%s|%d|%d" % [group, c.x + dx, c.y + dy]
			if _taken.has(key):
				for q: Vector2 in _taken[key]:
					if q.distance_squared_to(p) < r * r:
						return false
	var own := "%s|%d|%d" % [group, c.x, c.y]
	if not _taken.has(own):
		_taken[own] = PackedVector2Array()
	var arr: PackedVector2Array = _taken[own]
	arr.append(p)
	_taken[own] = arr
	return true


## 점 p에서 가장 가까운 걷는 곳까지 거리(칸 사이는 두 칸 값을 섞어 부드럽게).
func _dist_at(p: Vector2) -> float:
	var q := (p - _dist_origin) / DIST_CELL - Vector2(0.5, 0.5)
	var x := clampi(floori(q.x), 0, _dist_w - 2)
	var y := clampi(floori(q.y), 0, _dist_h - 2)
	var fx := clampf(q.x - x, 0.0, 1.0)
	var fy := clampf(q.y - y, 0.0, 1.0)
	var a := minf(_dist[y * _dist_w + x], 99.0)
	var b := minf(_dist[y * _dist_w + x + 1], 99.0)
	var c := minf(_dist[(y + 1) * _dist_w + x], 99.0)
	var d := minf(_dist[(y + 1) * _dist_w + x + 1], 99.0)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy) - DIST_CELL * 0.5


## 이 점이 걷는 곳의 카메라 쪽이라 키 큰 것을 두면 캐릭터를 가리는가.
func _occludes(p: Vector2, reach: float) -> bool:
	var d := 1.5
	while d <= reach:
		if _in_areas(p - cam_dir * d):
			return true
		d += 1.5
	return false


const EYE_REACH := 21.0   ## 카메라가 걷는 곳에서 카메라 쪽 16m·높이 16m에 뜬다 — 키 10m가 넘는 것이 이 안에 서면 눈앞을 막는다(12-25 잔광 도시 꺼진 골목)


## 넓은 것(집·벼랑 덩이)이 가리는가: 가운데와 양 끝에서 함께 본다. 한 길의 뒷벽이 바로 아래 다른 길의 앞을 덮지 않게(12-25 해마루 둘째 등탑 들머리).
func _hides_walk(p: Vector2, reach: float, half: float) -> bool:
	var side := cam_dir.orthogonal() * half
	return _occludes(p, reach) or _occludes(p + side, reach) or _occludes(p - side, reach)


# ------------------------------------------------------------------ 가장자리 꾸미기

## g1.3.93 들판 높낮이(FieldTerrain): 거리장(_dist·_src·_style)으로 걷는 곳 밖 땅 높이를 굽고, 조각 메시로 깐다.
## 탑·화로·심연 전망 같은 큰 표식 둘레는 평지로 둔다.
func _build_terrain() -> void:
	if map.kind == "dungeon":
		terrain = null
	if terrain == null:
		return
	var mat := kit.terrain_material("cave_outer", Color(0.62, 0.6, 0.58), 0.0) if _under() else kit.terrain_material()
	for style: String in WALL_KITS:
		if map.zones.any(func(z: Dictionary) -> bool: return str(z.get("kind", "")) == style):
			mat = kit.terrain_material(WALL_KITS[style]["ground"], WALL_KITS[style]["rock"], 0.0)
	var pit := _abyss_pit()
	mat.set_shader_parameter("pit", Vector4(pit.x, pit.y, pit.z, 0.0))
	terrain.cover = _cover_w   # g1.3.98 땅 덮개 무게(같은 2m 칸) → 지형 꼭짓점 색
	for mi: MeshInstance3D in terrain.build_meshes(CHUNK, mat):
		add_child(mi)
	for rv in map.rivers:
		if not rv.get("dry", false):   # 마른 틈(사슬 황무지)은 물이 없다
			_build_water(rv)


## 땅을 덮은 것(물·얼음·재…). 높낮이 땅과 따로 짓는다: 던전에는 높낮이 땅이 없어, 거기 묶여 있던 동안 던전의 물이 한 번도 안 보였다(g1.3.661).
func _build_floods() -> void:
	for fl in map.floods:
		_build_flood(fl)


## 고인 물: 칸마다 적힌 깊이를 꼭짓점 색으로 넘긴 얕은 판. 48m씩 끊어 화면 밖 조각은 그리지 않는다.
## 걷는 땅은 평평하므로(높이 0) 물낯은 발목 높이 한 장이면 된다. 그리는 차례를 앞에 두어 적의 바닥 예고가 물 위로 보인다.
func _build_flood(fl: Dictionary) -> void:
	var rows: Array = fl["rows"]
	var cell := float(fl["cell"])
	var at := Vector2(float(fl["at"][0]), float(fl["at"][1]))
	var kind := str(fl.get("kind", "water"))
	var mat: Material = kit.named("flood" if kind == "water" else "sheet_" + kind)
	if kind in ["furrow", "trod"]:
		mat = mat.duplicate()
		(mat as ShaderMaterial).set_shader_parameter("line", Vector2(float(fl.get("line", [0, 0])[0]), float(fl.get("line", [0, 0])[1])))
		(mat as ShaderMaterial).set_shader_parameter("deg", deg_to_rad(float(fl.get("deg", 0.0))))
	if kind == "water":   # 재질은 지도끼리 나눠 쓴다 → 지도마다 다시 적는다
		(mat as ShaderMaterial).set_shader_parameter("roof", 1.0 if map.kind == "dungeon" or _under() else 0.0)
	mat.render_priority = -10
	var level := FLOOD_Y if kind == "water" else 0.055   # 돌길 낯(0.03)과 같으면 가로줄로 지글거린다
	var step := int(48.0 / cell)
	var wide := str(rows[0]).length()
	for cy in range(0, rows.size() - 1, step):
		for cx in range(0, wide - 1, step):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var ids := {}
			for y in range(cy, mini(cy + step, rows.size() - 1)):
				var a: String = rows[y]
				var b: String = rows[y + 1]
				for x in range(cx, mini(cx + step, wide - 1)):
					var deep := [a.unicode_at(x) - 48, a.unicode_at(x + 1) - 48, b.unicode_at(x) - 48, b.unicode_at(x + 1) - 48]
					if deep[0] + deep[1] + deep[2] + deep[3] == 0:
						continue
					var q: Array[int] = []
					for k in 4:
						var gx := x + k % 2
						var gy := y + (k >> 1)
						var key := gy * wide + gx
						if not ids.has(key):
							ids[key] = ids.size()
							st.set_normal(Vector3.UP)
							st.set_color(Color(float(deep[k]) / 9.0, 0, 0))
							st.add_vertex(Vector3(at.x + gx * cell, level, at.y + gy * cell))
						q.append(ids[key])
					for k: int in [0, 1, 2, 2, 1, 3]:
						st.add_index(q[k])
			if ids.is_empty():
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)


## 강물: 강 가운데를 따라 놓은 띠 하나(물결은 재질이 세계 좌표로 만든다). 바닥보다 조금 위라 비탈이 물가가 된다.
func _build_water(rv: Dictionary) -> void:
	var pts: PackedVector2Array = rv["pts"]
	var half := float(rv.get("w", 20.0)) * 0.5
	var y := -float(rv.get("depth", 4.0)) * 0.72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.0   # 물길을 따라 온 거리(물결이 이 방향으로 흐른다)
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-dir.y, dir.x) * half
		run += pts[i].distance_to(pts[maxi(i - 1, 0)])
		for s: float in [-1.0, 1.0]:
			var q := pts[i] + side * s
			st.set_normal(Vector3.UP)
			st.set_tangent(Plane(side.normalized().x, 0.0, side.normalized().y, 1.0))
			st.set_uv(Vector2(s * 0.5 + 0.5, run))
			st.set_uv2(Vector2(half * 2.0, 0.0))
			st.add_vertex(Vector3(q.x, y, q.y))
	for i in pts.size() - 1:
		var a := i * 2
		for k: int in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = kit.named("river")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 강 위에 놓인 돌다리(landmark causeway): 걷는 바닥은 길 그대로이고 여기서는 양옆 벽·버팀벽·난간·어두운 물길 구멍을 세운다.
## size = [길이, 폭], h = 물바닥까지 깊이. 군데군데 난간이 빠져 있다(같은 자리를 지도 도구가 막는 것에서도 뺐다).
func _build_causeway(root: Node3D, lm: Dictionary) -> void:
	var length := float(lm["size"][0])
	var wide := float(lm["size"][1])
	var deep := float(lm.get("h", 5.0))
	root.rotation.y = deg_to_rad(float(lm.get("yaw", 0.0)))
	var stone := kit.wall("stone", Color(0.6, 0.6, 0.62))
	var dark := _plain(Color(0.015, 0.017, 0.02), 1.0)
	var bay := 6.0
	var bays := int(length / bay)
	var gone: Array = lm.get("gone", [])
	for side: float in [-1.0, 1.0]:
		var z := side * (wide * 0.5 + 0.1)
		root.add_child(_mesh(_box(Vector3(length, deep, 0.9)), stone, Vector3(0, -deep * 0.5 + 0.04, z)))
		for i in bays:
			var x := (float(i) + 0.5) * bay - float(bays) * bay * 0.5
			root.add_child(_mesh(_box(Vector3(1.3, deep, 1.5)), stone, Vector3(x - bay * 0.5, -deep * 0.5 + 0.1, z + side * 0.5)))
			var arch := _cyl(1.75, 1.75, 0.16)
			var am := _mesh(arch, dark, Vector3(x, -deep * 0.72, z + side * 0.42))
			am.rotation.x = PI * 0.5
			root.add_child(am)
			if gone.has([side, float(i)]) or gone.has([int(side), i]):
				_place_batch("rubble_a", Vector2(root.position.x, root.position.z) + Vector2(x, z - side * 0.7).rotated(-root.rotation.y), 2.4, -1.0, _vr.randf_range(0, TAU), -0.05)
				continue
			root.add_child(_mesh(_box(Vector3(bay - 0.5, 0.95, 0.6)), stone, Vector3(x, 0.45, z - side * 0.1)))
			root.add_child(_mesh(_box(Vector3(bay - 0.2, 0.2, 0.95)), stone, Vector3(x, 1.0, z - side * 0.1)))
			root.add_child(_mesh(_box(Vector3(0.95, 1.5, 1.0)), stone, Vector3(x - bay * 0.5, 0.72, z - side * 0.1)))


## 지하 필드(g1.3.126, theme "under"): 들판처럼 넓게 짓지만 하늘이 없다 — 바깥 땅·벽·빛이 동굴 것.
func _under() -> bool:
	return map.kind == "field" and map.theme == "under"


## 대심연 구덩이(abyss_edge 표식) 가운데 xz·반지름. 없으면 z = -1.
func _abyss_pit() -> Vector3:
	for lm in map.landmarks:
		if str(lm.get("look", "")) == "abyss_edge" and lm.has("r"):
			return Vector3(float(lm["at"][0]), float(lm["at"][1]), float(lm["r"]))
	return Vector3(0, 0, -1)


## 거리장(_build_distance 뒤)에서 들판 높낮이만 굽는다(메시 없이 — 시험도 이걸 부른다). 지하·relief 끔이면 terrain = null.
func compute_terrain() -> void:
	terrain = null
	if map.kind != "field" or not relief:
		return
	var flat: Array[Vector3] = []
	var pits: Array[Vector3] = []
	for lm in map.landmarks:
		if str(lm.get("look", "")) == "giant_keep":
			# 무너진 성(g1.3.95): 긴 네모 발자국(동서 26m) — 서·가운데·동 둥근 평지 셋(뒤 언덕은 남긴다)
			var c := Vector2(float(lm["at"][0]), float(lm["at"][1]))
			var hx := float(lm["size"][0]) * 0.5 - 4.5
			for k in 3:
				# g1.3.129: 6.5m(발자국 네 모서리 6.2m까지) — 성 서쪽 샛길(b3)이 숲 → 폐허 가장자리(높낮이 1배)가 되자 모서리 땅이 0.1m 들렸다
				flat.append(Vector3(c.x + hx * float(k - 1), c.y, 6.5))
		if lm.has("r"):
			var at := Vector2(float(lm["at"][0]), float(lm["at"][1]))
			var abyss := str(lm.get("look", "")) == "abyss_edge"
			var pad := 6.0 if abyss else 2.0
			if str(lm.get("look", "")) == "giant_tree":
				pad = TREE_ROOTS - float(lm["r"]) + 1.0   # g1.3.96 거목: 땅 위 뿌리가 떠 있거나 묻히지 않게 뿌리 끝까지 평지
			flat.append(Vector3(at.x, at.y, float(lm["r"]) + pad))
			if abyss:
				pits.append(Vector3(at.x, at.y, float(lm["r"])))   # g1.3.94: 자주 원판 대신 진짜 구덩이
		if str(lm.get("look", "")) == "sinkhole":
			# g1.3.126 꺼진 구멍(들판 → 지하 필드): 걷는 곳 바로 밖 땅을 판다(평지로 두지 않음 — 위 flat에서 빼고 구덩이로)
			flat.pop_back()
			pits.append(Vector3(float(lm["at"][0]), float(lm["at"][1]), float(lm["r"])))
	terrain = FieldTerrain.new()
	for code: String in WALL_KITS:
		terrain.terraces.append(STYLES.find(code))
	terrain.compute(_dist, _src, _style, _dist_origin, _dist_w, _dist_h, STYLES.find("camp"),
		PackedInt32Array([STYLES.find("forest"), STYLES.find("town"), STYLES.find("farm"), STYLES.find("bank"), STYLES.find("wood")]), flat, TERRAIN_REACH, pits, _wall_codes(), STYLES.find("hall"), map.rivers)


## 먼 쪽 땅이 벽으로 솟는 가장자리(지하 지층 벽과 벼랑 지역)의 번호.
func _wall_codes() -> PackedInt32Array:
	var out := PackedInt32Array([STYLES.find("cave")])
	for style: String in WALL_KITS:
		out.append(STYLES.find(style))
	return out


func _build_edges() -> void:
	if map.kind == "dungeon" or not edges:
		return   # 벽은 _build_dungeon_shell에서
	var box := map.bounds.grow(DIST_MAX)
	# 1) 경계 띠(걷는 곳 바로 바깥): 꾸밈 방식마다 '여기서 못 간다'를 보여 주는 덩어리
	var step := 1.4
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.4, 0.4), y + _vr.randf_range(-0.4, 0.4))
			var d := _dist_at(p)
			if d > 0.2 and d < 2.6 and not _in_areas(p) and not _in_flat(p) and not _in_abyss(p, 5.0) and not _in_keep(p, 1.5) and not _in_tree(p, 0.0):
				_edge_band(p, d, _style_at(p), _occludes(p, 6.0) or _in_keep(p, 8.0))   # 성 둘레는 낮은 것만(성을 가리지 않게)
			x += step
		y += step
	# 1.5) 성읍·농가 집(g1.3.129): 담·나무·밭보다 먼저 자리를 잡는다(뒤에 오는 꾸밈은 집 둘레 6m를 비킨다).
	#      화면 위쪽(카메라 반대) 가장자리 뒤 4~10m에만 — 카메라 쪽 집은 주인공을 가린다.
	_place_houses()
	# 1.6) 고대 문명 잔해(g1.3.263): 집 다음, 바깥 꾸밈 전(나무·바위가 잔해를 뚫지 않게)
	_place_relics()
	# 2) 바깥 꾸밈: 거리가 멀수록 키 큰 것(숲·벽·절벽)
	step = 2.2
	y = box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.9, 0.9), y + _vr.randf_range(-0.9, 0.9))
			var d := _dist_at(p)
			if d >= 2.6 and d <= DIST_MAX and (terrain == null or terrain.river_in(p) < -2.0) and not _in_flat(p) and not _in_abyss(p, 6.0) and not _in_keep(p, 2.5) and not _in_tree(p, 0.5):
				_outer_piece(p, d, _style_at(p))
			x += step
		y += step


## 사람이 지은 성·도시 안(표식 look "flat", g1.3.208): 담 안의 못 가는 틈에 바깥 나무·바위를 심지 않는다. 땅도 평평하다.
func _in_flat(p: Vector2) -> bool:
	for lm in _marks_of("flat"):
		if p.distance_to(MapDef.marker_pos(lm)) < float(lm.get("r", 0.0)):
			return true
	return false


## 생김새가 look인 큰 표식들(물건 자리마다 모든 표식의 이름을 맞춰 보지 않게 모아 둔다).
func _marks_of(look: String) -> Array[Dictionary]:
	if not _marks.has(look):
		var got: Array[Dictionary] = []
		for lm in map.landmarks:
			if str(lm.get("look", "")) == look:
				got.append(lm)
		_marks[look] = got
	return _marks[look]


## 대심연 전망(abyss_edge 표식) 구덩이 위·둘레 margin 안인가 — 바깥 숲·바위가 구덩이를 덮지 않게(g1.3.62).
func _in_abyss(p: Vector2, margin: float) -> bool:
	for lm in _marks_of("abyss_edge"):
		var at := Vector2(float(lm["at"][0]), float(lm["at"][1]))
		if p.distance_to(at) < float(lm.get("r", 15.0)) + margin:
			return true
	return false


## 무너진 성(giant_keep, g1.3.95)·광맥 절벽(ore_cliff, g1.3.97) 표식(축 맞춘 네모 발자국) 위·둘레 margin 안인가 —
## 바깥 숲·바위·담 조각이 성벽·바위 기둥을 뚫고 서거나 앞을 가리지 않게.
func _in_keep(p: Vector2, margin: float) -> bool:
	for look: String in ["giant_keep", "ore_cliff"]:
		for lm in _marks_of(look):
			var c := Vector2(float(lm["at"][0]), float(lm["at"][1]))
			var half := Vector2(float(lm["size"][0]), float(lm["size"][1])) * 0.5 + Vector2(margin, margin)
			if absf(p.x - c.x) < half.x and absf(p.y - c.y) < half.y:
				return true
	return false


## 이끼 낀 거목(giant_tree 표식, g1.3.96) 뿌리 자리(줄기에서 TREE_ROOTS m) + margin 안인가 — 뿌리 위에 바위·그루터기·죽은 나무가 서지 않게.
func _in_tree(p: Vector2, margin: float) -> bool:
	for lm in _marks_of("giant_tree"):
		var c := Vector2(float(lm["at"][0]), float(lm["at"][1]))
		var rr := TREE_ROOTS + margin
		if c.distance_squared_to(p) < rr * rr:
			return true
	return false


## 건물(HallView)에서 r m 안인가 — 바깥 꾸밈이 벽·지붕을 뚫고 서지 않게(g1.3.178).
func _near_hall(p: Vector2, r: float) -> bool:
	return halls != null and halls.depth(p) > -r


func _edge_band(p: Vector2, d: float, style: String, low: bool) -> void:
	if style == "camp" or style == "hall" or _near_hall(p, 3.4):
		return
	var r := _vr.randf()
	if terrain and terrain.river_in(p) > 0.0 and WALL_KITS.has(style):   # 갈라진 틈: 벽은 비워 두고 바닥에만 드러난 광맥
		return
	if terrain and terrain.river_in(p) > 0.0:   # 강가: 울타리·집 대신 드문 바위만
		if r < 0.3 and _claim("rock", p, 2.6):
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 2.4), _vr.randf_range(0.3, 0.8), _vr.randf_range(0, TAU), -0.15)
		return
	match style:
		"forest":
			if low:   # 카메라 쪽: 그루터기·쓰러진 통나무·낮은 바위
				if r < 0.35:
					_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.2, 2.0),
						_vr.randf_range(0.4, 0.8), _vr.randf_range(0, TAU), -0.1)
				elif r < 0.55:
					_place_batch("stump", p, _vr.randf_range(0.9, 1.4), -1.0, _vr.randf_range(0, TAU), 0.0)
				elif r < 0.65 and _claim("log", p, 3.0):
					_place_batch("fallen_log", p, _vr.randf_range(3.0, 4.5), -1.0, _vr.randf_range(0, TAU), 0.0)
				return
			if d > 0.7 and r < 0.5 and _claim("tree", p, 1.9):
				_place_batch(TREES[_vr.randi() % TREES.size()], p, -1.0, _vr.randf_range(4.5, 7.5), _vr.randf_range(0, TAU), 0.0)
			elif r < 0.75:
				_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.3, 2.4),
					_vr.randf_range(0.8, 1.8), _vr.randf_range(0, TAU), -0.12)
			else:
				_place_batch("stump", p, _vr.randf_range(1.0, 1.5), -1.0, _vr.randf_range(0, TAU), 0.0)
		"ruin":
			# 가장자리를 따라 눕힌 무너진 벽 조각 + 사이를 메우는 흙더미
			var out := _out_dir(p)
			var tan := Vector2(-out.y, out.x)
			var yaw := atan2(-tan.y, tan.x)
			if d > 0.9 and d < 2.2 and _claim("wall", p, 4.6):
				var h := _vr.randf_range(0.6, 1.0) if low else _vr.randf_range(1.6, 4.2)
				_ruin_piece(p, yaw, _vr.randf_range(4.2, 5.4), h, _vr.randf_range(0.7, 1.0))
			elif _claim("rubble", p, 2.6):
				var m := "rubble_b" if _vr.randf() < 0.5 else "rubble_a"
				_place_batch(m, p, _vr.randf_range(2.6, 4.2), -1.0, yaw, -0.05)
			elif r < 0.4:
				_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 1.8),
					_vr.randf_range(0.4, 0.9), _vr.randf_range(0, TAU), -0.1)
		"wood":
			_wood_band(p, d, low, r)
		"canyon", "city", "hang", "cog":
			_wall_kit_band(p, style, low, r)
		"town":
			_town_band(p, d, low, r)
		"farm":
			_farm_band(p, d, low, r)
		"bank":
			_bank_band(p, d, low, r)
		"rocks":
			_rocks_band(p, d, low, r)
		"cave":
			# 지하 필드 벽 발치(g1.3.126): 무너져 내린 돌·흙 + 군데군데 빛 버섯(자연 발광 — 시안 g01) · 카메라 쪽은 낮은 돌만
			if low:
				if r < 0.45:
					_place_batch(CAVE_ROCKS[_vr.randi() % CAVE_ROCKS.size()], p, _vr.randf_range(1.2, 2.2), _vr.randf_range(0.4, 0.8),
						_vr.randf_range(0, TAU), -0.12)
				return
			# 벽 앞을 바위 무더기로 두르지 않는다(첫 캡처: 바위 고리가 지층 벽을 다 가려 '돌무더기 굴'로 읽혔다) — 드문드문 낮은 돌만
			if r < 0.1 and _claim("shroom", p, 5.0):
				_place_batch("glow_shrooms", p, _vr.randf_range(0.9, 1.5), -1.0, _vr.randf_range(0, TAU), 0.0)
			elif r < 0.6:
				_place_batch(CAVE_ROCKS[_vr.randi() % CAVE_ROCKS.size()], p, _vr.randf_range(1.3, 2.4), _vr.randf_range(0.6, 1.3),
					_vr.randf_range(0, TAU), -0.12)
		"cliff":
			if low:
				_edge_rock(p, true)
				return
			if _claim("cliff", p, 2.4):
				var m: String = ROCKS_BIG[_vr.randi() % ROCKS_BIG.size()]
				_place_batch(m, p, _vr.randf_range(3.2, 5.0), _vr.randf_range(2.6, 4.8), _vr.randf_range(0, TAU), -0.3)
			else:
				_edge_rock(p, false)
		_:
			_edge_rock(p, low)


# ------------------------------------------------------------------ R1 잿빛 폐허: 성읍·농가 가장자리(g1.3.129)
# 성훈 님 12-21 「너무 똑같은 오브젝트만 활용 — 특색에 맞게 레퍼런스로 종류를 더 다양하게」. 걷는 곳 곁 12m 안에 같은 바위 3종
# 2,274개·죽은 나무 3종 523개·그루터기 324개였다(가장자리 48곳 중 17곳이 숲). 월드 설계 v2 8장 R1 목록 + 시안 a01(등 기둥·
# 외딴 맨가지 나무·흙길·울타리 말뚝)로: 바위·그루터기는 드문 양념만. 집·등의 모양은 g1.3.131 시대 양식(tools/assets/town_kit.py).

## 빛 결정 숲의 나무(forest_kit.py). 모두 모델 +x 쪽으로 기울어 있다 → 새는 도관 쪽(북)을 보게 세운다.
## 벼랑이 막는 지역의 가장자리: 화면 위쪽은 큰 벽 모델을 이어 세우고, 앞쪽과 옆은 낮은 것만 둔다.
## walls 벽(모델 앞 +z가 길을 본다)과 폭·간격 · back 벽 뒤에 솟은 것 · low 낮은 것 · side 옆쪽 중간 키 · rock 땅바닥 바위 곱색 · deep 갈라진 틈 바닥
const WALL_KITS := {
	"canyon": {"walls": ["cn_wall_a", "cn_wall_b", "cn_wall_a", "cn_wall_c"], "wide": [10.5, 13.5], "every": 8.2, "seal": ["se_c_ledge", "se_c_slump", "se_c_ledge", "se_c_hook"], "lots": ["se_c_lot_a", "se_c_lot_b"], "back": ["cn_stack"], "low": ["cn_rubble", "lw_c_scree", "lw_c_fins", "crag_a", "lw_c_thorn", "lw_c_cut"], "side": ["cn_wall_c"],
		"ground": "canyon_outer", "rock": Color(0.86, 0.6, 0.47), "deep": "cn_vein"},
	# 해마루: 집이 길을 막는다. lean = 땅이 주저앉은 쪽(대성당) — 거리의 집이 모두 그쪽으로 몇 도 기운다
	"city": {"walls": ["hm_row_a", "hm_row_b", "hm_row_a", "hm_row_b", "hm_row_c"], "wide": [10.4, 11.8], "every": 9.6, "seal": ["se_h_wall", "se_h_slab", "se_h_rail"], "lots": ["se_h_lot_a", "se_h_lot_b"], "back": ["hm_block"], "low": ["hm_slab", "lw_h_tiles", "lw_h_steps", "hm_shard", "lw_h_awning", "lw_h_drift"], "side": ["hm_row_c", "hm_row_b"],
		"side_tall": [3.4, 5.2], "ground": "city_outer", "rock": Color(0.62, 0.61, 0.59), "lean": Vector2(3938.0, 1378.0), "lean_deg": 5.5},
	# 잔광 도시: 천장에서 내려온 집이 길을 막는다. 밑동이 바닥에 닿을락 말락 하고 켜진 창만 어둠에 뜬다
	"hang": {"walls": ["gl_row_a", "gl_row_b", "gl_row_a", "gl_row_c"], "wide": [10.0, 11.6], "every": 9.4, "seal": ["se_g_wall", "se_g_beams", "se_g_bank"], "lots": ["se_g_lot_a", "se_g_lot_b"], "back": ["gl_block"], "low": ["gl_low", "lw_g_beams", "lw_g_chimney", "cave_rock_b", "lw_g_balcony", "lw_g_drip"], "side": ["gl_row_c"],
		"side_tall": [4.6, 6.4], "ground": "hang_outer", "rock": Color(0.42, 0.43, 0.46)},
	# 룬 기관 홀: 멈춘 기관이 벽이다. 톱니 틀과 관과 부품 선반이 길을 따라 이어지고 그 너머로 굵은 기둥이 어둠 위로 오른다
	"cog": {"walls": ["cg_row_a", "cg_row_b", "cg_row_c", "cg_row_b"], "wide": [10.0, 11.2], "every": 9.4, "seal": ["se_m_pipe", "se_m_plinth", "se_m_tray"], "lots": ["se_m_lot_a", "se_m_lot_b"], "back": ["cg_pylon"], "low": ["cg_low", "lw_m_rods", "lw_m_casing", "cg_parts", "lw_m_cable", "lw_m_slag"], "side": ["cg_row_c"],
		"side_tall": [4.2, 6.0], "ground": "cog_outer", "rock": Color(0.44, 0.42, 0.4)},
}
## 둘레 r m가 거의 평평한가(높이 차이 slack 아래). 넓은 터가 비탈에서 뜨거나 파묻히지 않게.
func _level(p: Vector2, r: float, slack: float) -> bool:
	if terrain == null:
		return true
	var h := terrain.height_at(p)
	for o: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if absf(terrain.height_at(p + o) - h) > slack:
			return false
	return true


const WOODS := ["wd_tree_a", "wd_tree_b", "wd_tree_c"]


func _lean_yaw() -> float:
	return PI * 0.5 + _vr.randf_range(-0.3, 0.3)


## 숲길 가장자리: 줄기 사이를 메운 뿌리 담과 이끼. 카메라 쪽(low)은 고사리·이끼뿐이라 길이 가리지 않는다.
func _wall_kit_piece(p: Vector2, d: float, style: String) -> void:
	var kit_def: Dictionary = WALL_KITS[style]
	var out := _out_dir(p)
	var toward := out.dot(cam_dir)
	var r := _vr.randf()
	var yaw := atan2(-out.x, -out.y) + _vr.randf_range(-0.16, 0.16)
	var wall0 := kit.aabb(kit_def["walls"][0]).size
	var rise := wall0.y / wall0.x * float(kit_def["wide"][1]) * 1.1 + 2.0   # 45도 카메라에서는 키만큼 뒤 땅을 가린다
	if rise > 10.0:
		rise = EYE_REACH
	if toward < -0.15 and d >= 2.2 and d < 5.0 and not _hides_walk(p, rise, 4.0) and _claim("strata", p, float(kit_def["every"])):
		var m: String = kit_def["walls"][_vr.randi() % (kit_def["walls"] as Array).size()]
		var bb := kit.aabb(m)
		var sx := _vr.randf_range(kit_def["wide"][0], kit_def["wide"][1]) / bb.size.x
		var sy := _vr.randf_range(0.9, 1.25) * sx
		var turn := Basis(Vector3.UP, yaw)
		if kit_def.has("lean"):
			var to: Vector2 = ((kit_def["lean"] as Vector2) - p).normalized()
			turn = Basis(Vector3(to.y, 0.0, -to.x), deg_to_rad(float(kit_def["lean_deg"]) * _vr.randf_range(0.5, 1.3))) * turn
		_add_batch(m, Transform3D(turn * Basis.from_scale(Vector3(sx, sy, sx)), Vector3(p.x, -0.5 - bb.position.y * sy * 0.6, p.y)), p, true, true)
	elif toward < -0.15 and d >= 9.0 and r < 0.1 and not _hides_walk(p, EYE_REACH, 5.0) and _claim("cliff", p, 11.0):
		_place_batch(kit_def["back"][_vr.randi() % (kit_def["back"] as Array).size()], p, -1.0, _vr.randf_range(6.0, 11.0), _vr.randf_range(0, TAU), -0.6)
	elif toward >= -0.15 and d >= 6.0 and d < 15.0 and _level(p, 4.0, 0.45) and _claim("lot", p, 11.5):
		# g1.3.664: 카메라 쪽 턱 너머. 키 큰 것은 못 세우니 무너진 집터·너럭바위처럼 낮고 넓은 것으로 땅의 정체를 잇는다
		_place_batch(kit_def["lots"][_vr.randi() % (kit_def["lots"] as Array).size()], p, _vr.randf_range(8.6, 10.6), -1.0,
			yaw + PI * 0.5 * float(_vr.randi() % 4), -0.06)
	elif absf(toward) <= 0.35 and d >= 2.4 and d < 5.0 and r < 0.5 and not _hides_walk(p, 7.5, 3.0) and _claim("strata", p, 8.0):
		var tall: Array = kit_def.get("side_tall", [2.2, 3.4])
		_place_batch(kit_def["side"][_vr.randi() % (kit_def["side"] as Array).size()], p, _vr.randf_range(6.5, 8.5), _vr.randf_range(tall[0], tall[1]), yaw, -0.5)
	elif d < 9.0 and r < 0.42 and _claim("rubble", p, 2.9):
		var low_m: String = kit_def["low"][_vr.randi() % (kit_def["low"] as Array).size()]
		_place_batch(low_m, p, _vr.randf_range(1.5, 2.4) if low_m.begins_with("lw_") else _vr.randf_range(1.8, 3.6), -1.0 if low_m.begins_with("lw_") else _vr.randf_range(0.4, 1.0), _vr.randf_range(0, TAU), -0.12)


## 벼랑 지역의 경계 띠: 길을 따라 떨어진 켜 조각. 큰 벽은 바깥 꾸밈이 세운다.
func _wall_kit_band(p: Vector2, style: String, low: bool, r: float) -> void:
	var kit_def: Dictionary = WALL_KITS[style]
	if r < 0.7 and _claim("rubble", p, 1.9):
		var m: String = kit_def["low"][_vr.randi() % (kit_def["low"] as Array).size()]
		# 모양이 뚜렷한 낮은 조각(lw_)은 제 비율대로 — 폭만 늘리면 판때기로 납작해진다
		if m.begins_with("lw_"):
			_place_batch(m, p, _vr.randf_range(1.3, 2.1), -1.0, _vr.randf_range(0, TAU), -0.04)
		else:
			_place_batch(m, p, _vr.randf_range(1.4, 2.8), _vr.randf_range(0.35, 0.7) if low else _vr.randf_range(0.6, 1.3), _vr.randf_range(0, TAU), -0.1)


func _wood_band(p: Vector2, d: float, low: bool, r: float) -> void:
	var out := _out_dir(p)
	var along := atan2(-out.x, -out.y)
	if low:
		if r < 0.3 and _claim("wd_root", p, 5.2):
			_place_batch("wd_rootwall", p, _vr.randf_range(4.0, 5.4), _vr.randf_range(0.4, 0.7), along, -0.1, false)
		elif r < 0.62 and _claim("wd_low", p, 1.7):
			_place_batch(["wd_fern", "wd_fern_b", "wd_mossbed"][_vr.randi() % 3], p, _vr.randf_range(1.6, 2.8), -1.0, _vr.randf_range(0, TAU), 0.0, false)
		return
	if d > 0.9 and _claim("wd_tree", p, 3.4):
		_place_batch(WOODS[_vr.randi() % 3], p, -1.0, _vr.randf_range(8.5, 12.5), _lean_yaw(), -0.1)
	elif d < 1.8 and r < 0.6 and _claim("wd_root", p, 4.8):
		_place_batch("wd_rootwall", p, _vr.randf_range(4.4, 6.0), _vr.randf_range(0.9, 1.7), along + _vr.randf_range(-0.15, 0.15), -0.1)
	elif r < 0.8 and _claim("wd_low", p, 1.5):
		_place_batch(["wd_fern", "wd_fern_b", "wd_mossbed", "wd_sapling"][_vr.randi() % 4], p, _vr.randf_range(1.5, 2.6), -1.0, _lean_yaw(), 0.0, false)


## 숲 속(못 가는 땅): 줄기가 빽빽하고 밑은 이끼와 고사리. 카메라 쪽 11m는 키 큰 것을 세우지 않는다.
func _wood_outer(p: Vector2, d: float, south: bool, r: float) -> void:
	if not south and r < 0.62 and _claim("wd_tree", p, 3.7 if d < 9.0 else 4.6):
		_place_batch(WOODS[_vr.randi() % 3], p, -1.0, _vr.randf_range(9.0, 14.0), _lean_yaw(), -0.1, d < 9.0)
	elif r < 0.66 and _spaced("wd_fallen", p, 34.0):
		_place_batch("wd_fallen", p, _vr.randf_range(7.0, 9.5), -1.0, _vr.randf_range(0, TAU), 0.0)
	elif d < 12.0 and r < 0.94 and _claim("wd_low", p, 1.9):
		_place_batch(["wd_fern_b", "wd_mossbed", "wd_fern"][_vr.randi() % 3], p, _vr.randf_range(1.9, 3.4), -1.0, _vr.randf_range(0, TAU), 0.0, false)


## 모델 +x를 지도 방향 v로 돌리는 yaw(Basis(UP, yaw) · +x → (cos, -sin)).
func _yaw_x(v: Vector2) -> float:
	return atan2(-v.y, v.x)


## 가장자리 짚더미도 네 가지로(g1.3.771). 자리로 고른다: 난수를 더 쓰면 뒤에 놓일 것이 모두 밀린다.
func _hay_model(p: Vector2) -> String:
	return ["hay_rot", "lw_f_slump", "lw_f_bales", "lw_f_rick"][absi(int(p.x * 7.3) + int(p.y * 5.1)) % 4]


## 울타리 둘 중 하나(g1.3.131): 나무 말뚝 울타리 · 말뚝 사이를 주운 합금판으로 막은 울타리 — 한 모델만 564번 되풀이되던 것.
func _fence_model() -> String:
	var k := _vr.randf()
	return "town_fence_b" if k < 0.2 else ("fn_wattle" if k < 0.42 else ("fn_bare" if k < 0.62 else ("fn_mended" if k < 0.74 else "town_fence")))


## 성읍 길가 띠: 룬 등탑(13m마다) · 집 앞 낮은 담 · 무너진 돌 · 떨어진 들보 · 식은 화로.
func _town_band(p: Vector2, d: float, low: bool, _r: float) -> void:
	var out := _out_dir(p)
	var tan := Vector2(-out.y, out.x)
	if not low and d > 0.45 and d < 1.2 and _spaced("lamp", p, 13.0):
		# g1.3.131 룬 등탑(꺼짐, 약 5m) — 129의 쇠 거리 등은 중세 거리 등이라 시대 양식(룬 등탑)으로 바꿈
		if _vr.randf() < 0.78:
			_place_batch("town_lamp", p, -1.0, _vr.randf_range(4.4, 5.2), _yaw_x(-out) + _vr.randf_range(-0.2, 0.2), 0.0)
		else:
			_place_batch("town_lamp_b", p, _vr.randf_range(4.2, 5.0), -1.0, _vr.randf_range(0, TAU), 0.0)
		return
	if d > 0.9 and d < 2.3 and _claim("bwall", p, 5.0):   # 길가 담은 따로 센다(집은 띠 뒤 2.4m부터라 겹치지 않음)
		var h := _vr.randf_range(0.45, 0.9) if low else _vr.randf_range(0.6, 1.5)
		_ruin_piece(p, _yaw_x(tan) + _vr.randf_range(-0.15, 0.15), _vr.randf_range(3.6, 5.2), h, _vr.randf_range(0.55, 0.75))
	elif _claim("rubble", p, 3.2):
		var k := _vr.randf()
		if k < 0.45:
			_place_batch("rubble_a" if _vr.randf() < 0.5 else "rubble_b", p, _vr.randf_range(2.2, 3.6), -1.0, _yaw_x(tan), -0.05)
		elif k < 0.7:
			_place_batch("ruin_beam", p, _vr.randf_range(2.6, 3.8), -1.0, _vr.randf_range(0, TAU), 0.0)
		elif k < 0.78 and _spaced("brazier", p, 28.0):
			_place_batch("ash_brazier", p, _vr.randf_range(1.7, 2.1), -1.0, _vr.randf_range(0, TAU), 0.0)
		elif k < 0.86:
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(0.8, 1.4), _vr.randf_range(0.3, 0.6),
				_vr.randf_range(0, TAU), -0.1)


## 농가 길가 띠: 드문 룬 등탑(24m 넘게) · 길을 따라 부서진 울타리(시안 a01 말뚝 · 합금판) · 드문 바위·그루터기.
func _farm_band(p: Vector2, d: float, low: bool, r: float) -> void:
	var out := _out_dir(p)
	var tan := Vector2(-out.y, out.x)
	if not low and d > 0.45 and d < 1.2 and _vr.randf() < 0.3 and _spaced("lamp", p, 24.0):
		# 시안 a01: 들판 흙길 가에 드문 등(성읍보다 성기게) — g1.3.131 룬 등탑
		if _vr.randf() < 0.8:
			_place_batch("town_lamp", p, -1.0, _vr.randf_range(4.2, 4.9), _yaw_x(-out) + _vr.randf_range(-0.2, 0.2), 0.0)
		else:
			_place_batch("town_lamp_b", p, _vr.randf_range(4.2, 5.0), -1.0, _vr.randf_range(0, TAU), 0.0)
		return
	if d > 0.5 and d < 1.4 and _claim("fence", p, 4.4):
		if _vr.randf() < 0.82:
			_place_batch(_fence_model(), p, _vr.randf_range(4.8, 5.6), -1.0, _yaw_x(tan) + _vr.randf_range(-0.12, 0.12), 0.0)
		return
	if r < 0.12 and _claim("rubble", p, 3.0):
		_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(0.8, 1.5), _vr.randf_range(0.3, 0.6),
			_vr.randf_range(0, TAU), -0.1)
	elif r < 0.17 and not low:
		_place_batch("stump", p, _vr.randf_range(0.8, 1.2), -1.0, _vr.randf_range(0, TAU), 0.0)


## 밭둑 띠(큰 들판): 돌을 골라내 쌓은 낮은 밭담이 이어지다 무너지고, 둑 위에는 바람막이로 심은 나무가 줄지어 선다.
## 울타리는 담이 헐린 자리를 메운 것이라 드물다. 카메라 쪽(low)은 낮은 담과 그루터기만.
func _bank_band(p: Vector2, d: float, low: bool, r: float) -> void:
	var tan := _out_dir(p).orthogonal()
	if d > 0.5 and d < 1.5 and _claim("fence", p, 4.3):
		var k := _vr.randf()
		if k < 0.62:
			_ruin_piece(p, _yaw_x(tan) + _vr.randf_range(-0.08, 0.08), _vr.randf_range(4.2, 5.2), _vr.randf_range(0.45, 0.75) if low else _vr.randf_range(0.55, 1.05),
				_vr.randf_range(0.6, 0.8))
		elif k < 0.78:
			_place_batch("town_fence", p, _vr.randf_range(4.8, 5.6), -1.0, _yaw_x(tan) + _vr.randf_range(-0.12, 0.12), 0.0)
		elif k < 0.9:
			_place_batch("rubble_a", p, _vr.randf_range(1.8, 2.8), -1.0, _yaw_x(tan), -0.05)
		return
	if d > 1.3 and not low and _claim("tree", p, 7.5):
		if _vr.randf() < 0.8:
			_place_batch(TREES[_vr.randi() % TREES.size()], p, -1.0, _vr.randf_range(4.0, 6.5), _vr.randf_range(0, TAU), 0.0)
		else:
			_place_batch("stump", p, _vr.randf_range(0.9, 1.3), -1.0, _vr.randf_range(0, TAU), 0.0)
	elif r < 0.14 and _claim("rubble", p, 2.6):
		_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(0.8, 1.5), _vr.randf_range(0.3, 0.6), _vr.randf_range(0, TAU), -0.1)


## 성읍·농가 바깥(걷는 곳에서 2.6m 넘게): 집·아치·우물 / 밭·짚더미·외딴 나무. 카메라 쪽(south)은 낮은 것만.
func _r1_outer(p: Vector2, d: float, style: String, south: bool, r: float) -> void:
	var out := _out_dir(p)
	var tan := Vector2(-out.y, out.x)
	var town := style == "town"
	if south:
		if not town and r < 0.16 and _claim("field", p, 7.5):
			_place_batch("field_dead", p, _vr.randf_range(7.2, 9.0), -1.0, _yaw_x(tan) + _vr.randf_range(-0.2, 0.2), 0.02)
		elif town and r < 0.14 and _claim("wall", p, 4.6):
			_ruin_piece(p, _vr.randf_range(0, TAU), _vr.randf_range(3.5, 5.0), _vr.randf_range(0.5, 0.9), 0.7)
		elif r < 0.22 and _claim("rubble", p, 3.0):
			_place_batch("rubble_a" if town else _hay_model(p), p, _vr.randf_range(1.8, 2.8), -1.0, _vr.randf_range(0, TAU), -0.05)
		return
	if town:
		if not _free("house", p, 6.0):
			return   # 집 둘레는 비워 둔다(아치·우물·담·나무가 집을 뚫지 않게)
		if d > 4.0 and r < 0.16 and _spaced("arch", p, 30.0):
			if _town_arch(p, tan, out):
				_claim("house", p, 0.1)   # 뒤에 오는 집이 8.6m 안에 서지 않게
				return
		if d < 7.0 and r < 0.2 and _spaced("well", p, 34.0):
			_place_batch("town_well", p, _vr.randf_range(3.6, 4.1), -1.0, _vr.randf_range(0, TAU), 0.0)
			_claim("house", p, 0.1)
			return
		if r < 0.3 and _claim("wall", p, 4.6):
			_ruin_piece(p, _yaw_x(tan) + _vr.randf_range(-0.4, 0.4), _vr.randf_range(3.8, 5.4), _vr.randf_range(1.6, 3.6),
				_vr.randf_range(0.6, 0.9))
		elif r < 0.42 and _claim("rubble", p, 3.0):
			_place_batch("rubble_b", p, _vr.randf_range(3.0, 4.4), -1.0, _yaw_x(tan), -0.05)
		elif r < 0.47 and _claim("tree", p, 9.0):
			_place_batch(TREES[_vr.randi() % TREES.size()], p, -1.0, _vr.randf_range(5.0, 7.5), _vr.randf_range(0, TAU), 0.0, d < 9.0)
		elif r < 0.5:
			_place_batch("ruin_beam", p, _vr.randf_range(2.8, 3.8), -1.0, _vr.randf_range(0, TAU), 0.0)
		return
	# 농가
	if not _free("house", p, 6.5):
		return
	if r < 0.4 and _claim("field", p, 7.5):
		_place_batch("field_dead", p, _vr.randf_range(7.2, 9.0), -1.0, _yaw_x(tan) + _vr.randf_range(-0.25, 0.25), 0.02)
	elif r < 0.47 and _claim("hay", p, 10.0):
		_place_batch(_hay_model(p), p, _vr.randf_range(2.4, 3.2), -1.0, _vr.randf_range(0, TAU), -0.05)
	elif r < 0.6 and _claim("tree", p, 8.0):   # 외딴 맨가지 나무(시안 a01) — 숲이 아니라 한 그루씩
		_place_batch(TREES[_vr.randi() % TREES.size()], p, -1.0, _vr.randf_range(5.0, 8.0), _vr.randf_range(0, TAU), 0.0, d < 9.0)
	elif r < 0.63 and _spaced("cart", p, 40.0):
		_place_batch("cart_wreck", p, _vr.randf_range(4.2, 4.8), -1.0, _vr.randf_range(0, TAU), 0.0)
		_claim("house", p, 0.1)
	elif r < 0.68 and _claim("fence", p, 5.0):
		_place_batch(_fence_model(), p, _vr.randf_range(4.8, 5.6), -1.0, _yaw_x(tan) + _vr.randf_range(-0.5, 0.5), 0.0)
	elif r < 0.72:
		_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 2.0), _vr.randf_range(0.4, 1.0),
			_vr.randf_range(0, TAU), -0.12)


## 바위 고원·언덕길 띠(g1.3.129): 1.4m 칸마다 같은 바위 3종을 한 줄로 세우던 것(스샷 11) → 큰 바위 노두(露頭)를 3.4m 넘게
## 띄워 세우고 사이는 성긴 작은 바위, 드물게 돌무지(길 표지). 카메라 쪽은 낮은 바위만 더 성기게.
func _rocks_band(p: Vector2, d: float, low: bool, r: float) -> void:
	if low:   # 간격·크기를 흩어 점선처럼 고르게 늘어서지 않게
		if _vr.randf() < 0.6 and _claim("rock", p, _vr.randf_range(1.8, 3.4)):
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(0.9, 2.4),
				_vr.randf_range(0.3, 0.9), _vr.randf_range(0, TAU), -0.12)
		return
	if d > 0.9 and d < 2.6 and _claim("cliff", p, _vr.randf_range(2.8, 4.4)):
		_place_batch(CRAGS[_vr.randi() % 3], p, _vr.randf_range(3.2, 5.6), -1.0, _vr.randf_range(0, TAU), -0.12)
	elif r < 0.03 and _spaced("cairn", p, 26.0):
		_place_batch("cairn", p, _vr.randf_range(1.2, 1.6), -1.0, _vr.randf_range(0, TAU), 0.0)
	elif _vr.randf() < 0.55 and _claim("rock", p, 2.2):
		_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 2.2),
			_vr.randf_range(0.3, 0.8), _vr.randf_range(0, TAU), -0.12)


func _place_houses() -> void:
	var box := map.bounds.grow(DIST_MAX)
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.9, 0.9), y + _vr.randf_range(-0.9, 0.9))
			var d := _dist_at(p)
			x += 2.2
			if d < 4.0 or d > 10.0:
				continue
			var style := _style_at(p)
			if style != "town" and style != "farm":
				continue
			var farm := style == "farm"
			if _vr.randf() > (0.12 if farm else 0.4) or _occludes(p, 11.0) or _in_keep(p, 8.0) or _in_tree(p, 0.5):
				continue
			if _free("house", p, 14.0 if farm else 8.6) and _town_house(p, _out_dir(p), farm):
				_claim("house", p, 0.1)
		y += 2.2


## 지붕 무너진 집 하나(앞 = 모델 +z가 걷는 곳 쪽). 발자국이 길가 띠(2.4m)에 닿거나 땅이 2m 넘게 기울면 놓지 않는다.
func _town_house(p: Vector2, out: Vector2, farm := false) -> bool:
	var k := _vr.randf()
	# g1.3.261 시대 양식(둥근 평면 마을 — 기준서 2장): 성읍은 둥근 돔 집이 절반 넘게, 농가 띠는 판 지붕 긴 농가가 많게
	var model: String = ("town_house_b" if k < 0.5 else ("town_house_a" if k < 0.72 else "town_corner")) if farm else \
		("town_house_a" if k < 0.6 else ("town_house_b" if k < 0.8 else "town_corner"))
	var yaw := atan2(-out.x, -out.y) + _vr.randf_range(-0.22, 0.22)
	var s := _vr.randf_range(0.92, 1.08)
	var bb := kit.aabb(model)
	var ax := Vector2(cos(yaw), -sin(yaw))     # 모델 +x → 지도
	var az := Vector2(sin(yaw), cos(yaw))      # 모델 +z(앞) → 지도
	var c := p + ax * (bb.get_center().x * s) + az * (bb.get_center().z * s)
	var hx := bb.size.x * 0.5 * s
	var hz := bb.size.z * 0.5 * s
	var pts: Array[Vector2] = []
	if model == "town_house_a":
		# 둥근 집: 네모 발자국 모서리(몸 밖 빈 땅)까지 재면 거의 못 놓였다(g1.3.131 첫 판 3채) → 몸 둘레(처마 3.3m) 여덟 점 + 문 앞 차양
		pts.append(p)
		for i in 8:
			var a := TAU * float(i) / 8.0
			pts.append(p + Vector2(cos(a), sin(a)) * 3.35 * s)
		pts.append(p + az * 3.95 * s)
	else:
		for a: float in [-1.0, 0.0, 1.0]:
			for b: float in [-1.0, 0.0, 1.0]:
				pts.append(c + ax * (hx * a) + az * (hz * b))
	var lo := INF
	var hi := -INF
	for q: Vector2 in pts:
		if _dist_at(q) < 2.4 or _in_areas(q) or _in_keep(q, 1.0) or _in_tree(q, 0.5):
			return false   # 2.4m = 길가 띠(거리 등·낮은 담·무더기, 2.3m까지) 뒤에 선다
		var hq := terrain.height_at(q) if terrain else 0.0
		lo = minf(lo, hq)
		hi = maxf(hi, hq)
	if hi - lo > 2.0 or lo < -2.0:
		return false   # 가장 낮은 모서리에 맞춰 앉힌다 — 오르막(걷는 곳 반대쪽 = 집 뒤)은 비탈에 묻힌 집처럼
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s))
	var origin := Vector3(p.x, lo - 0.06 - bb.position.y * s, p.y)
	_add_batch(model, Transform3D(basis, origin), p, true, _dist_at(p) < OCC_REACH + 4.0)
	return true


## 고대 문명 잔해(g1.3.263, 들판 풍경 — 시대 양식 기준서 2장 「고대 룬 공학 문명: 이음매 없는 검은 석재·흰빛 합금, 사람 것의 5~20배」).
## R1 잿빛 들판은 묻힌 고대 왕국 위다(지하 컨셉 기준서) → 걷는 곳 밖 땅에서 그 뼈가 드러난다: 묻힌 거대 고리 · 쓰러진 기둥 · 솟았다 들어가는 도관 ·
## 거대한 무엇의 합금 늑골. 들판(theme field)에만. 화면 위쪽(카메라 반대) 가장자리 뒤 4~9.5m(게임 화면 위 끝이 주인공 앞 약 10m), 서로 30m 넘게 띄움.
## 게임 카메라는 앞 12m·높이 7m 안팎까지만 비치므로 잔해 밑동이 길 옆에 들어오고 위는 화면 밖으로 잘려 크기가 읽힌다.
const RELICS := {
	# 모델: [반지름(m, 바깥 꾸밈이 비키는 원), 묻는 깊이(m), 놓는 무게, 돌림(앞에서 더함, 라디안), 가장자리에서 최소·최대 거리(m)]
	# 기둥은 쓰러진 마디(앞으로 11m)가 걷는 곳을 덮지 않게 옆으로 눕히고, 고리(폭 20m)는 조금 더 뒤에 둔다.
	"anc_ring": [9.5, 0.0, 0.26, 0.0, 5.5, 11.0], "anc_pylon": [6.0, 0.15, 0.26, PI * 0.5, 4.0, 9.5],
	"anc_conduit": [8.0, 0.0, 0.24, 0.0, 4.0, 9.5], "anc_rib": [5.5, 0.1, 0.24, 0.0, 4.0, 9.5],
}


func _place_relics() -> void:
	if map.kind != "field" or map.theme != "field":
		return
	var box := map.bounds.grow(DIST_MAX)
	var order: Array = RELICS.keys()
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-1.2, 1.2), y + _vr.randf_range(-1.2, 1.2))
			x += 3.0
			var d := _dist_at(p)
			if d < 4.0 or d > 11.0:
				continue
			var style := _style_at(p)
			if not style in ["ruin", "rocks", "farm", "town", "bank"]:
				continue
			if _vr.randf() > 0.35 or _occludes(p, 16.0) or _in_keep(p, 10.0) or _in_tree(p, 2.0) or _in_abyss(p, 8.0) or not _free("house", p, 10.0):
				continue
			# 무게대로 하나 고르고, 그 자리에 안 맞으면(몸이 걷는 곳에 닿음) 나머지를 차례로 해 본다 — 넓은 고리·도관도 자리를 얻게
			var k := _vr.randf()
			var first := order.size() - 1
			var acc := 0.0
			for i in order.size():
				acc += float(RELICS[order[i]][2])
				if k < acc:
					first = i
					break
			if not _spaced("relic", p, 30.0):
				continue
			var ok := false
			for j in order.size():
				var m: String = order[(first + j) % order.size()]
				if d >= float(RELICS[m][4]) and d <= float(RELICS[m][5]) and _relic(m, p, _out_dir(p)):
					ok = true
					break
			if not ok:
				var arr: PackedVector2Array = _taken["far|relic"]
				arr.remove_at(arr.size() - 1)   # 못 놓았으면 자리를 돌려준다
				_taken["far|relic"] = arr
		y += 3.0


## 잔해 하나(모델 앞 -y(블렌더) = 게임 +z가 걷는 곳을 봄). 몸이 가장자리 띠(2.6m)에 닿거나 땅이 3m 넘게 기울면 놓지 않는다.
func _relic(model: String, p: Vector2, out: Vector2) -> bool:
	var info: Array = RELICS[model]
	var r := float(info[0])
	var yaw := atan2(-out.x, -out.y) + float(info[3]) * (1.0 if _vr.randf() < 0.5 else -1.0) + _vr.randf_range(-0.35, 0.35)
	var bb := kit.aabb(model)
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	var c := p + ax * bb.get_center().x + az * bb.get_center().z
	var lo := INF
	var hi := -INF
	for a: float in [-0.42, -0.21, 0.0, 0.21, 0.42]:   # 끝의 돌 부스러기는 가장자리 띠에 걸려도 된다 — 몸통만 본다
		for b: float in [-0.42, 0.0, 0.42]:
			var q := c + ax * (bb.size.x * a) + az * (bb.size.z * b)
			if _dist_at(q) < 2.6 or _in_areas(q) or _in_keep(q, 2.0) or _in_tree(q, 1.0) or _near_hall(q, 3.0):
				return false
			var hq := terrain.height_at(q) if terrain else 0.0
			lo = minf(lo, hq)
			hi = maxf(hi, hq)
	if hi - lo > 3.0 or lo < -2.0:
		return false
	var ty := lerpf(lo, terrain.height_at(p) if terrain else 0.0, 0.5)
	var origin := Vector3(p.x, ty - float(info[1]), p.y)
	_add_batch(model, Transform3D(Basis(Vector3.UP, yaw), origin), p, true, false)
	_relics.append(Vector3(c.x, c.y, r))
	_claim("house", p, 0.1)   # 뒤에 오는 집·거리 등이 잔해 곁 10m 안에 서지 않게
	return true


func _in_relic(p: Vector2, margin: float) -> bool:
	for z: Vector3 in _relics:
		var rr := z.z + margin
		if Vector2(z.x, z.y).distance_squared_to(p) < rr * rr:
			return true
	return false


## 무너진 골목 아치(가장자리를 따라 서고, 뒤 골목은 무너진 돌로 막힘 — 길처럼 읽혀 못 가는 곳이 되지 않게).
func _town_arch(p: Vector2, tan: Vector2, out: Vector2) -> bool:
	var yaw := _yaw_x(tan) + _vr.randf_range(-0.12, 0.12)
	var bb := kit.aabb("town_arch")
	var ax := Vector2(cos(yaw), -sin(yaw))
	var lo := INF
	var hi := -INF
	for a: float in [-0.5, 0.0, 0.5]:
		var q := p + ax * (bb.size.x * a)
		if _dist_at(q) < 1.5 or _in_areas(q):
			return false
		var hq := terrain.height_at(q) if terrain else 0.0
		lo = minf(lo, hq)
		hi = maxf(hi, hq)
	if hi - lo > 0.9:
		return false
	_add_batch("town_arch", Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, lo - 0.05 - bb.position.y, p.y)), p, true,
		_dist_at(p) < OCC_REACH + 2.0)
	_place_batch("rubble_b", p + out * 1.9, _vr.randf_range(3.4, 4.2), -1.0, yaw, -0.05)
	return true


func _edge_rock(p: Vector2, low: bool) -> void:
	if not low and _claim("cliff", p, _vr.randf_range(2.8, 4.2)):
		_place_batch(CRAGS[_vr.randi() % 3], p, _vr.randf_range(3.0, 5.4), -1.0, _vr.randf_range(0, TAU), -0.12)
		return
	var model: String = ROCKS_LO[_vr.randi() % ROCKS_LO.size()]
	var wid := _vr.randf_range(1.2, 2.4)
	var hgt := _vr.randf_range(0.35, 0.85)
	_place_batch(model, p, wid, hgt, _vr.randf_range(0, TAU), -0.12)


func _outer_piece(p: Vector2, d: float, style: String) -> void:
	if _near_hall(p, 4.6) or _in_relic(p, 0.5):
		return
	if style == "hall":
		style = "ruin"
	var camp := style == "camp"
	if camp:
		# 야영지 담 밖: 담(두께 1.2m)에서 조금 떨어져 성긴 죽은 숲(빈터 안 요새). 그 너머는 검은 안개가 덮어서
		# 나무를 빽빽이 둘 필요가 없고 그림자도 안 보인다(그리기 비용 — 시작 화면이 가장 무거웠음)
		if d < 4.2 or _vr.randf() < 0.45:
			return
		style = "forest"
	var south := _occludes(p, 11.0) or _in_keep(p, 8.0)   # g1.3.95: 무너진 성 둘레 8m도 낮은 것만(큰 바위·나무가 성벽을 가렸다)
	if style == "cave":
		_cave_piece(p, d, south)
		return
	var r := _vr.randf()
	if style == "wood":
		_wood_outer(p, d, south, r)
		return
	if WALL_KITS.has(style):
		var into := terrain.river_in(p) if terrain else -99.0
		if into > 5.0 and _claim("deep", p, 6.5):
			_place_batch(WALL_KITS[style]["deep"], p, _vr.randf_range(5.0, 8.0), -1.0, _vr.randf_range(0, TAU), 0.05, false)
		elif into < -1.0:
			_wall_kit_piece(p, d, style)
		return
	if style == "town" or style == "farm" or style == "bank":
		_r1_outer(p, d, style, south, r)
		return
	if south:
		# 카메라 쪽: 낮은 것만 드문드문(폐허면 낮은 담·흙더미)
		if style == "ruin" and r < 0.12 and _claim("wall", p, 4.6):
			_ruin_piece(p, _vr.randf_range(0, TAU), _vr.randf_range(3.5, 5.0), _vr.randf_range(0.5, 0.9), 0.8)
		elif r < 0.22:
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.0, 2.2),
				_vr.randf_range(0.4, 0.9), _vr.randf_range(0, TAU), -0.1)
		elif r < 0.3:
			_place_batch("stump", p, _vr.randf_range(0.9, 1.4), -1.0, _vr.randf_range(0, TAU), 0.0)
		return
	var tree_chance := clampf((d - 2.0) / 7.0, 0.15, 0.62)
	var wall_chance := 0.0
	var big_chance := 0.0
	match style:
		"forest":
			tree_chance = clampf((d - 1.0) / 5.0, 0.4, 0.78)
		"ruin":
			tree_chance *= 0.45
			wall_chance = 0.16
		"cliff":
			tree_chance *= 0.3
			big_chance = clampf((d - 2.0) / 6.0, 0.25, 0.6)
		"rocks":
			# g1.3.129: 바위 고원 바깥 = 노두 + 성긴 외딴 나무 + 드문 옛 길 돌(선돌·부러진 기둥·묻힌 석상 — 시안 a05)
			tree_chance *= 0.35
			big_chance = 0.0   # 노두는 아래에서 잿빛 바위로(ROCKS_BIG의 어두운 바위는 안 씀)
			if r < 0.04 and d > 4.0:
				var k := _vr.randf()
				if k < 0.45 and _spaced("menhir", p, 38.0):   # 선돌(룬 없는 길쭉한 바위 — 빛나는 룬 선돌은 상호작용처럼 보여 안 씀)
					_place_batch("rock_grey_lo", p, _vr.randf_range(1.2, 1.6), _vr.randf_range(2.3, 3.0), _vr.randf_range(0, TAU), -0.3)
					return
				if k >= 0.45 and k < 0.75 and _spaced("column", p, 42.0):
					_place_batch("broken_column", p, -1.0, _vr.randf_range(2.4, 3.6), _vr.randf_range(0, TAU), -0.1)
					return
				if k >= 0.75 and _spaced("statue", p, 60.0):
					_place_batch("statue_buried", p, -1.0, _vr.randf_range(2.2, 2.8), _vr.randf_range(0, TAU), -0.2)
					return
			if r >= 0.04 and r < 0.16 and _claim("cliff", p, 3.0):
				var w := _vr.randf_range(2.8, 4.6)
				_place_batch(CRAGS[_vr.randi() % 3], p, w * 1.3, -1.0, _vr.randf_range(0, TAU), -0.2)
				return
	if r < big_chance:
		if _claim("cliff", p, 2.8):
			_place_batch(ROCKS_BIG[_vr.randi() % ROCKS_BIG.size()], p, _vr.randf_range(3.6, 6.0),
				_vr.randf_range(3.0, 6.5), _vr.randf_range(0, TAU), -0.4)
		return
	r -= big_chance
	if r < wall_chance:
		if _claim("wall", p, 4.6):
			var out := _out_dir(p)
			_ruin_piece(p, atan2(out.x, out.y) + _vr.randf_range(-0.5, 0.5), _vr.randf_range(4.0, 5.6),
				_vr.randf_range(2.2, 4.6), _vr.randf_range(0.7, 1.1))
		elif _vr.randf() < 0.5:
			_place_batch("rubble_b", p, _vr.randf_range(3.0, 4.5), -1.0, _vr.randf_range(0, TAU), -0.05)
		return
	r -= wall_chance
	if r < tree_chance:
		# 숲(가장자리·야영지 담 밖)은 키 큰 죽은 침엽수가 대부분(빽빽한 숲 = 못 들어감), 사이사이 마른 활엽수
		var pine := (style == "forest" or camp) and _vr.randf() < 0.68
		var h := _vr.randf_range(7.5, 11.0) if pine else _vr.randf_range(5.0, 8.0)
		var list: Array = PINES if pine else TREES
		_place_batch(list[_vr.randi() % list.size()], p, -1.0, h, _vr.randf_range(0, TAU), 0.0, d < 9.0 and not camp)
	elif r < tree_chance + 0.16:
		_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(1.6, 3.4),
			_vr.randf_range(1.0, 2.8), _vr.randf_range(0, TAU), -0.15)
	elif r < tree_chance + 0.22:
		_place_batch("stump", p, _vr.randf_range(0.9, 1.6), -1.0, _vr.randf_range(0, TAU), 0.0)
	elif r < tree_chance + 0.26:
		_place_batch("fallen_log", p, _vr.randf_range(3.0, 5.0), -1.0, _vr.randf_range(0, TAU), 0.0)


## 지하 필드 벽(g1.3.126, 지하 컨셉 기준서 v1 2장 「벽 = 시대 단면」 · 시안 board_strata): 솟은 땅(FieldTerrain cave) 앞에
## 지층 벽(흙·뿌리 → 나중 나라 돌 → 밑동 고대 검은 석재)을 걷는 곳을 보고 세운다. 고대 석축(바닥 look ancient) 가까이는
## 고대 층이 두꺼운 벽(b), 꺼진 구멍 둘레는 고대 층 없는 흙벽(c). 카메라 쪽은 낮은 돌·흙더미만.
const CAVE_ROCKS := ["cave_rock_a", "cave_rock_b", "cave_rock_c"]   ## 굴 바위(ember_kit.py): 바닥 암반과 같은 돌결이라 따로 놀지 않는다
const CAVE_FLATS := ["cave_flat_a", "cave_flat_b", "cave_flat_c"]

func _cave_piece(p: Vector2, d: float, south: bool) -> void:
	var r := _vr.randf()
	if south:
		if r < 0.3:
			_place_batch(CAVE_ROCKS[_vr.randi() % CAVE_ROCKS.size()], p, _vr.randf_range(1.2, 2.6), _vr.randf_range(0.4, 1.0),
				_vr.randf_range(0, TAU), -0.1)
		elif r < 0.36 and _claim("shroom", p, 6.0):
			_place_batch("glow_shrooms", p, _vr.randf_range(0.8, 1.3), -1.0, _vr.randf_range(0, TAU), 0.0)
		return
	var out0 := _out_dir(p)
	# 지층 벽은 화면 위쪽 절반(벽 바깥 방향이 카메라 반대쪽)에만 — 옆쪽 벽이 화면 아래 모서리에서 검은 판으로 앞을 막았다(3차 캡처)
	var far := out0.dot(cam_dir) < -0.15
	if far and d >= 2.6 and d < 4.8 and not _hides_walk(p, 9.0, 4.0) and _claim("strata", p, 6.6):
		var out := out0
		var yaw := atan2(-out.x, -out.y) + _vr.randf_range(-0.22, 0.22)   # 모델 앞(+z)이 걷는 곳을 본다
		var src := _src_pos(p)
		var lk := _look_at(src)
		var m := "strata_wall_a"
		if lk == "ancient":
			m = "strata_wall_b"
		elif lk == "cavegrass" or (lk != "ancient" and _vr.randf() < 0.3):
			m = "strata_wall_c"
		var bb := kit.aabb(m)
		var wid := _vr.randf_range(8.5, 11.5)
		var ty := terrain.height_at(p) if terrain else 0.0
		var sx := wid / bb.size.x
		var sy := _vr.randf_range(0.9, 1.15) * sx
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
		_add_batch(m, Transform3D(basis, Vector3(p.x, ty - 1.2 - bb.position.y * sy, p.y)), p, true, d < OCC_REACH)
		if m != "strata_wall_b" and _vr.randf() < 0.45:
			# 벽 위에서 늘어진 지상 나무뿌리(시안 board_strata — 맨 위 흙층에서 뿌리가 내려온다): 흙 덩이가 벽 윗단에 오게
			var fp := p - out * 0.9 + Vector2(-out.y, out.x) * _vr.randf_range(-3.0, 3.0)
			var top := ty - 1.2 + bb.size.y * sy * 0.92
			var gy := terrain.height_at(fp) if terrain else 0.0
			if top - gy > 4.0:
				_place_batch("hang_roots", fp, -1.0, top - gy, yaw + _vr.randf_range(-0.4, 0.4), 0.0)
		return
	if not far and d >= 2.6 and d < 6.0 and r < 0.4 and _claim("cliff", p, 3.2):
		# 옆쪽 벽: 무너진 큰 바위(어두운 돌) — 키를 낮게 해 화면 옆 모서리를 막지 않게
		_place_batch(ROCKS_BIG[_vr.randi() % ROCKS_BIG.size()], p, _vr.randf_range(3.0, 4.6), _vr.randf_range(2.0, 3.6),
			_vr.randf_range(0, TAU), -0.4)
	elif d > 6.0 and d < 10.0 and r < 0.12 and _claim("cliff", p, 4.0):
		_place_batch(ROCKS_BIG[_vr.randi() % ROCKS_BIG.size()], p, _vr.randf_range(3.0, 5.0), _vr.randf_range(2.4, 5.0),
			_vr.randf_range(0, TAU), -0.4)


## 거리장 칸 p에서 가장 가까운 걷는 곳 칸의 자리(지도 좌표).
func _src_pos(p: Vector2) -> Vector2:
	var q := ((p - _dist_origin) / DIST_CELL).floor()
	var i := clampi(int(q.y), 0, _dist_h - 1) * _dist_w + clampi(int(q.x), 0, _dist_w - 1)
	var s := _src[i]
	if s < 0:
		return p
	return _dist_origin + (Vector2(s % _dist_w, s / _dist_w) + Vector2(0.5, 0.5)) * DIST_CELL


## 무너진 벽 조각 하나: 가운데 p, yaw(벽 길이 방향 = 모델 x축), 길이·높이·두께(m)에 맞춰 늘린다.
## 높이로 조각 종류를 고른다(높은 벽·창 벽 / 반쯤 남은 벽 / 낮은 담). 세계 좌표 질감이라 늘려도 돌 크기는 같다.
func _ruin_piece(p: Vector2, yaw: float, length: float, h: float, thick: float, rampart := false, solid := false) -> void:
	# g1.3.119 낭떠러지에 걸친 담(성훈 님 12-21 「건물이 절벽보다 튀어나와 어색」): 담 몸 네 모서리·양 끝 아래 땅을 재서
	# 가운데보다 0.5m 넘게 꺼진 곳이 있으면 — 꾸밈 담은 놓지 않고, 막힘 담(지도 블록·solid)은 밑을 가장 낮은 땅까지 내려 쌓는다
	# (축대처럼). 들판 전체에서 22곳이 0.6~2.4m 떠 있었다(tests/_cliffwall 탐침).
	var base := terrain.height_at(p) if terrain else 0.0
	var low := base
	if terrain:
		var dir := Vector2(cos(yaw), -sin(yaw))
		var nrm := Vector2(-dir.y, dir.x)
		for a: float in [-0.5, 0.0, 0.5]:
			for b: float in [-0.5, 0.5]:
				# 담 몸 + 밑에 흩은 무너진 돌(담 가운데서 두께 반 + 0.5m)까지
				low = minf(low, terrain.height_at(p + dir * (length * a) + nrm * ((thick + 1.0) * b)))
	var drop := base - low
	var h_eff := h + (drop if solid and drop > 0.5 else 0.0)
	# g1.3.112 돌을 쌓은 담: 남은 높이에 가장 가까운 높이 단계를 골라 늘림을 0.7~1.3배로(예전엔 3단계라 낮은 담이 1.8배까지
	# 늘어 돌 사진이 길쭉해졌다). 길이·두께는 모델 담 몸 크기로 잰다 — 둘레에 흩은 무너진 돌이 aabb에 들어가 담이 얇아지지 않게.
	var model := "ruin_wall_low"
	var best := INF
	for m: String in RUIN_WALLS:
		if m == "ruin_wall_window":
			continue
		var d := absf(log(h_eff / kit.aabb(m).size.y))
		if d < best:
			best = d
			model = m
	# 창 담: 무작위 수는 예전과 같은 때만 뽑는다(_vr 순서가 바뀌면 지도 꾸밈 자리가 다 바뀜) + 10m 안에 창 담 둘이 나란히 서지 않게
	var roll := _vr.randf() if (h >= 3.2 and not rampart and length >= 4.0) else 1.0
	if model == "ruin_wall_tall" and roll < 0.35 and _claim("window", p, 10.0):
		model = "ruin_wall_window"
	var dims: Vector2 = RUIN_WALLS[model]
	var bb := kit.aabb(model)
	# 모델 높이는 윗단이 들쭉날쭉한 최고점 → 남은 높이 h가 최고점이 되게
	var sc := Vector3(length / dims.x * 1.04, h_eff / bb.size.y, thick / dims.y)
	if _vr.randf() < 0.5:
		yaw += PI   # 반 바퀴 돌려 같은 조각이 반복돼 보이지 않게(거울 뒤집기는 묶음 그리기에서 면 방향이 뒤집혀 안 씀)
	if nav != null and not solid and h_eff > STEP_OVER:
		# g1.3.288: 꾸밈 담이 걷는 칸까지 뻗으면 짧게, 그래도 덮으면 뺀다(몸이 담을 뚫고 지나가던 것)
		var fit := 0.0
		for f: float in [1.0, 0.75, 0.5]:
			if _on_walk(p, Vector2(length * f, thick) * 0.5, yaw) <= 0.08:
				fit = f
				break
		if fit <= 0.0:
			return
		sc.x *= fit
	if drop > 0.5 and not solid:
		return   # 꾸밈 담이 낭떠러지에 걸침(무작위 수는 위에서 다 뽑아 둬 다른 꾸밈 자리는 그대로)
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(sc)
	var origin := Vector3(p.x, -0.02 + (base - (drop if solid and drop > 0.5 else 0.0)), p.y)
	var near := _dist_at(p)
	_add_batch(model, Transform3D(basis, origin), p, h >= 1.0 and near < 12.0, h >= 1.6 and near < OCC_REACH)


## g1.3.120 가장자리 틈 메우기(성훈 님 12-21 15:28 「아직도 막히는 길이 너무 많아, 안 보이는 벽에 막혀」):
## 걷는 곳 바로 바깥(못 가는 첫 칸)마다 몸 높이(0.45m 넘음)의 무엇이 서 있는지 보고, 비었으면 그 자리 꾸밈 방식대로
## 바위·그루터기·무너진 담 토막을 놓아 '여기서 막힌다'가 보이게 한다. 전에는 가장자리 띠가 마구잡이(1.4m 간격·확률)라
## 카메라 쪽 가장자리는 낮은 돌만 드문드문 → 풀밭이 그대로 이어지는데 못 가는 곳이 들판에서만 약 870㎡였다(tests/wall_audit.gd).
const SEAL_CELL := 0.5
var _seal_cov: Dictionary = {}   ## 0.5m 칸 → true: 몸 높이 무엇이 서 있음
var _prop_feet: Dictionary = {}   ## 4m 칸 → [Vector3(x, z, 반지름)] 놓은 물건 발치
var seal_count := 0           ## 마지막으로 메운 조각 수(점검용)
var seal_ms := 0              ## 틈 메우기에 든 시간(점검용)
var _batch_n := 0             ## 묶음에 넣은 모델 수(지도마다)


func _seal_edges() -> void:
	seal_count = 0
	if not edges or nav == null:
		return
	var dungeon := map.kind == "dungeon"
	_seal_cov.clear()
	var t0 := Time.get_ticks_msec()
	var near := _near_walk(ceili(0.75 / nav.cell))
	var asked := _asked_blocks(near)
	for key: String in _batches:
		var bb := kit.aabb(key.get_slice("|", 0))
		var reach := Vector3(maxf(absf(bb.position.x), absf(bb.end.x)), 0.0, maxf(absf(bb.position.z), absf(bb.end.z))).length()
		var small := reach * 3.0 < SEAL_BLOCK
		for xf: Transform3D in _batches[key]:
			# 풀 포기처럼 작은 것은 메울 자리(걷는 곳 가장자리) 곁에 있을 때만 — 들판 한가운데 풀 20만 포기는 볼 것이 없다
			if small and xf.basis.x.length() < 3.0 and not asked.has(Vector2i(floori(xf.origin.x / SEAL_BLOCK), floori(xf.origin.z / SEAL_BLOCK))):
				continue
			_cover_box(xf, bb)
	_cover_nodes(self, Transform3D.IDENTITY)
	var keep_out: Array[Vector3] = []
	for mk in map.markers:
		if str(mk.get("type", "")) == "exit":
			var at := MapDef.marker_pos(mk)
			keep_out.append(Vector3(at.x, at.y, 4.5))
	for lm in map.landmarks:
		if str(lm.get("look", "")) in ["gate", "camp_gate"]:
			keep_out.append(Vector3(float(lm["at"][0]), float(lm["at"][1]), 3.5))
	var i := near.find(1)   # 걷는 칸이 0.75m 안에 있는 첫 바깥 칸만
	while i >= 0:
		var p := nav.center_of(Vector2i(i % nav.w, i / nav.w))
		i = near.find(1, i + 1)
		# 들판 = 걷는 곳 바깥 가장자리 · 지하 = 바닥 안 막힘(관·기둥 자리에 놓은 테마 꾸밈이 막힘보다 작은 곳). 지하 벽은 등고선 벽이 막는다
		if _covered(p) or _in_areas_exact(p) != dungeon:
			continue
		var skip := false
		for k in keep_out:
			if p.distance_squared_to(Vector2(k.x, k.y)) < k.z * k.z:
				skip = true
				break
		if skip or _in_abyss(p, 3.0) or _in_keep(p, 0.5) or _in_tree(p, 0.0):
			continue
		if dungeon:
			_seal_inner(p)
			continue
		var style := _style_at(p)
		if style == "camp" or _near_hall(p, 1.75):
			continue   # 건물 벽(두께 1.2m)이 이미 막고 있다
		if style == "hall" or _near_hall(p, 3.4):
			style = "rocks"
		_seal_piece(p, style, _occludes(p, 6.0) or _in_keep(p, 8.0))
	seal_ms = Time.get_ticks_msec() - t0


## 메울 자리가 든 SEAL_BLOCK 칸과 그 이웃 칸들.
const SEAL_BLOCK := 4.0

func _asked_blocks(near: PackedByteArray) -> Dictionary:
	var own := {}
	var i := near.find(1)
	while i >= 0:
		var p := nav.center_of(Vector2i(i % nav.w, i / nav.w))
		own[Vector2i(floori(p.x / SEAL_BLOCK), floori(p.y / SEAL_BLOCK))] = true
		i = near.find(1, i + 1)
	var out := {}
	for c: Vector2i in own:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				out[c + Vector2i(dx, dy)] = true
	return out


## 가장자리를 따라 눕힌 켜진 암반 한 토막. 낱돌만 늘어놓으면 구슬을 꿴 것 같다.
func _seal_crag(p: Vector2, out: Vector2, tan: Vector2, low: bool) -> void:
	var length := _vr.randf_range(2.6, 3.8)
	var c := p + out * 0.45
	var before := _batch_total()
	_place_batch(CRAGS[_vr.randi() % CRAGS.size()], c, length, _vr.randf_range(0.6, 0.9) if low else _vr.randf_range(1.0, 2.0),
		atan2(-tan.y, tan.x) + _vr.randf_range(-0.2, 0.2), -0.14, not low)
	if _batch_total() > before:
		seal_count += 1
		_cover_disc(c, tan, length * 0.46, 0.6)
	else:
		_cover_disc(p, tan, 0.4, 0.4)


func _seal_piece(p: Vector2, style: String, low: bool) -> void:
	var out := _out_dir(p)
	var tan := Vector2(-out.y, out.x)
	var r := _vr.randf()
	var wid := _vr.randf_range(1.5, 2.3)
	var at := p + out * (wid * 0.18)
	var before := _batch_total()
	match style:
		"ruin":
			if r < 0.55:
				var length := _vr.randf_range(2.4, 3.4)
				var h := _vr.randf_range(0.7, 1.0) if low else _vr.randf_range(1.1, 2.0)
				_ruin_piece(p + out * 0.45, atan2(-tan.y, tan.x), length, h, _vr.randf_range(0.7, 0.9))
				if _batch_total() > before:   # g1.3.200: 비탈에 걸쳐 못 세운 담도 메운 것으로 쳐서 빈 채로 남았다 → 바위로
					_cover_disc(p + out * 0.45, tan, length * 0.5, 0.6)
					seal_count += 1
					return
			_seal_crag(p, out, tan, low)
			return
		"forest":
			if r < 0.16:
				# 가장자리를 따라 눕힌 쓰러진 통나무 — 바위만 줄지어 담처럼 보이지 않게
				var length := _vr.randf_range(3.0, 4.2)
				_place_batch("fallen_log", p + out * 0.35, length, -1.0, atan2(-tan.y, tan.x) + _vr.randf_range(-0.2, 0.2), 0.0, not low)
				if _batch_total() > before:
					seal_count += 1
					_cover_disc(p + out * 0.35, tan, length * 0.48, 0.5)
				else:
					_cover_disc(p, tan, 0.4, 0.4)
				return
			elif r < 0.34:
				_place_batch("stump", at, _vr.randf_range(1.1, 1.5), -1.0, _vr.randf_range(0, TAU), 0.0, not low)
				wid = 1.2
			elif r < 0.46 and not low:
				_place_batch(PINES[_vr.randi() % PINES.size()], p + out * 0.6, -1.0, _vr.randf_range(4.5, 7.0), _vr.randf_range(0, TAU), 0.0)
				wid = 1.1
			else:
				_seal_crag(p, out, tan, low)
				return
		"wood":
			if r < 0.5:
				# 길을 따라 누운 뿌리 담: 쓰러진 것 위로 이끼가 덮여 턱이 된다
				var length := _vr.randf_range(3.2, 4.6)
				_place_batch("wd_rootwall", p + out * 0.4, length, _vr.randf_range(0.5, 0.8) if low else _vr.randf_range(0.9, 1.5), atan2(-tan.y, tan.x) + _vr.randf_range(-0.15, 0.15), -0.1, not low)
				if _batch_total() > before:
					seal_count += 1
					_cover_disc(p + out * 0.4, tan, length * 0.48, 0.5)
				else:
					_cover_disc(p, tan, 0.4, 0.4)
				return
			if r < 0.72 and not low:
				_place_batch(WOODS[_vr.randi() % 3], p + out * 0.9, -1.0, _vr.randf_range(8.5, 11.5), _lean_yaw(), -0.1)
				wid = 1.5
			else:
				_place_batch("wd_mossbed" if r < 0.86 else "wd_fern_b", at, _vr.randf_range(2.2, 3.0), -1.0, _vr.randf_range(0, TAU), 0.0, false)
				wid = 1.8
		"farm", "town", "bank":
			# g1.3.129 잿빛 들판 성읍·농가: 같은 바위 대신 가장자리를 따라 부서진 울타리(시안 a01 말뚝) · 성읍은 낮은 담 토막
			if (style == "town" and r < 0.5) or (style == "bank" and r < 0.72):
				var length := _vr.randf_range(2.4, 3.4)
				_ruin_piece(p + out * 0.45, atan2(-tan.y, tan.x), length, _vr.randf_range(0.6, 0.9) if low else _vr.randf_range(0.8, 1.3),
					_vr.randf_range(0.6, 0.8))
				if _batch_total() > before:   # g1.3.200: 비탈에 걸쳐 못 세운 담도 메운 것으로 쳐서 빈 채로 남았다 → 바위로
					_cover_disc(p + out * 0.45, tan, length * 0.5, 0.6)
					seal_count += 1
					return
			if r < 0.8:
				var length := _vr.randf_range(4.2, 5.2)
				var c := p + out * 0.3
				_place_batch("town_fence" if style == "bank" else _fence_model(), c, length, -1.0, atan2(-tan.y, tan.x) + _vr.randf_range(-0.1, 0.1), 0.0, not low)
				if _batch_total() > before:
					seal_count += 1
					_cover_disc(c, tan, length * 0.48, 0.45)
				else:
					_cover_disc(p, tan, 0.4, 0.4)
				return
			if r < 0.9 and style != "town":
				_place_batch(_hay_model(at), at, _vr.randf_range(1.8, 2.4), -1.0, _vr.randf_range(0, TAU), -0.05, not low)
			else:
				_seal_crag(p, out, tan, low)
				return
		"cave":
			# 지하 필드(g1.3.128): 어두운 돌만(잿빛 돌은 어둠 속에서 하얗게 뜬다) · 가끔 빛 버섯 덤불
			if r < 0.12 and not low:
				_place_batch("glow_shrooms", at, _vr.randf_range(1.0, 1.4), -1.0, _vr.randf_range(0, TAU), 0.0)
				wid = 1.1
			else:
				_place_batch(CAVE_ROCKS[_vr.randi() % CAVE_ROCKS.size()], at, wid, _vr.randf_range(0.6, 1.0) if low else _vr.randf_range(0.9, 1.6),
					_vr.randf_range(0, TAU), -0.12, not low)
		"canyon", "city", "hang", "cog":
			# g1.3.663: 땅마다 제 턱(edge_kit)을 길을 따라 이어 놓는다. 전에는 아래 「그 밖」의 둥근 바위가 목걸이처럼 늘어섰다
			var runs: Array = WALL_KITS[style]["seal"]
			var length := _vr.randf_range(3.6, 4.8)
			var c := p + out * 0.5
			_place_batch(runs[_vr.randi() % runs.size()], c, length, _vr.randf_range(0.65, 0.9) if low else _vr.randf_range(0.95, 1.45),
				atan2(-tan.y, tan.x) + _vr.randf_range(-0.07, 0.07) + (PI if r < 0.5 else 0.0), -0.08, not low)
			if _batch_total() > before:
				seal_count += 1
				_cover_disc(c, tan, length * 0.47, 0.6)
			else:
				_cover_disc(p, tan, 0.4, 0.4)
			return
		"rocks", "cliff":
			if r < 0.7:
				_seal_crag(p, out, tan, low)
				return
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], at, wid, _vr.randf_range(0.6, 1.0) if low else _vr.randf_range(1.2, 2.4),
				_vr.randf_range(0, TAU), -0.12, not low)
		_:
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], at, wid, _vr.randf_range(0.6, 1.0) if low else _vr.randf_range(1.2, 2.4),
				_vr.randf_range(0, TAU), -0.12, not low)
	if _batch_total() > before:
		seal_count += 1
		_cover_disc(at, tan, wid * 0.48, wid * 0.42)
	else:
		_cover_disc(at, tan, 0.4, 0.4)   # 비탈 등으로 못 놓은 자리 — 다시 시도하지 않게


## 지하 바닥 안 막힘의 빈 가장자리: 테마에 맞는 작은 덩어리(묘역 돌무더기 · 광산 바위 · 공방 룬 결정 · 균열 비틀린 가시)
func _seal_inner(p: Vector2) -> void:
	if halls != null:
		# 건물 안(g1.3.200): 막는 것이 가구·선반이라 그 자체가 보인다 — 밑에 돌무더기를 두르지 않는다
		_cover_disc(p, Vector2.RIGHT, 0.6, 0.6)
		return
	if _near_prop(p):
		# 도면에 놓은 물건이 막는 자리는 그 물건이 이미 보인다. 의자 열둘을 청록 결정이 둘러 대기실이 결정밭으로 읽혔다
		_cover_disc(p, Vector2.RIGHT, 0.6, 0.6)
		return
	var before := _batch_total()
	var wid := _vr.randf_range(0.9, 1.3)
	match map.theme:
		"vault":
			_place_batch("rubble_b", p, wid * 1.2, -1.0, _vr.randf_range(0, TAU), -0.05)
		"rift":
			_place_sunk("twist_spike_b", p, _vr.randf_range(0.6, 0.8), _vr.randf() * TAU)
		"mine":
			_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, wid, _vr.randf_range(0.5, 0.8), _vr.randf_range(0, TAU), -0.08)
		_:
			_place_batch("rubble_a", p, wid * 1.3, -1.0, _vr.randf_range(0, TAU), -0.05)
	if _batch_total() > before:
		seal_count += 1
	_cover_disc(p, Vector2.RIGHT, wid * 0.5, wid * 0.5)


## 도면에 놓은 물건(지도 props)의 발치인가.
func _near_prop(p: Vector2) -> bool:
	if _prop_feet.is_empty():
		for pr: Dictionary in map.props:
			var model := str(pr["m"])
			if model == "light_pool" or not ResourceLoader.exists("res://assets/env/%s.glb" % model):
				continue
			var bb := kit.aabb(model).size
			var base := maxf(bb.x, bb.z)
			var reach := maxf(float(pr.get("w", base)) * 0.5, float(pr.get("r", 0.0))) + 0.5
			var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
			for y in range(floori((at.y - reach) / 4.0), floori((at.y + reach) / 4.0) + 1):
				for x in range(floori((at.x - reach) / 4.0), floori((at.x + reach) / 4.0) + 1):
					(_prop_feet.get_or_add(Vector2i(x, y), []) as Array).append(Vector3(at.x, at.y, reach))
	for f: Vector3 in _prop_feet.get(Vector2i((p / 4.0).floor()), []):
		if p.distance_squared_to(Vector2(f.x, f.y)) < f.z * f.z:
			return true
	return false


func _in_areas_exact(p: Vector2) -> bool:
	return map.inside_areas(p)


func _batch_total() -> int:
	return _batch_n


## 걷는 칸에서 가로·세로 k칸 안인 바깥 칸(raw 0) = 1. 큰 들판은 격자가 560만 칸이라 칸을 훑지 않고 걷는 줄 구간의 둘레만 본다.
func _near_walk(k: int) -> PackedByteArray:
	var w := nav.w
	var h := nav.h
	var out := PackedByteArray()
	out.resize(w * h)
	out.fill(0)
	for y in h:
		var row := y * w
		var a := nav.walk.find(1, row)
		while a >= 0 and a < row + w:
			var b := nav.walk.find(0, a)
			if b < 0 or b > row + w:
				b = row + w
			for yy in range(maxi(y - k, 0), mini(y + k, h - 1) + 1):
				var r2 := yy * w
				var stop := r2 + mini(b - 1 - row + k, w - 1)
				var i := nav.raw.find(0, r2 + maxi(a - row - k, 0))
				while i >= 0 and i <= stop:
					out[i] = 1
					i = nav.raw.find(0, i + 1)
			if b >= row + w:
				break
			a = nav.walk.find(1, b)
	return out


func _covered(p: Vector2) -> bool:
	return _seal_cov.has(Vector2i(floori(p.x / SEAL_CELL), floori(p.y / SEAL_CELL)))


## 가장자리 방향(tan)으로 half_a, 바깥쪽으로 half_b인 둥근 네모를 덮었다고 적는다
func _cover_disc(c: Vector2, tan: Vector2, half_a: float, half_b: float) -> void:
	var nrm := Vector2(-tan.y, tan.x)
	var rr := maxf(half_a, half_b)
	var a := ((c - Vector2(rr, rr)) / SEAL_CELL).floor()
	var b := ((c + Vector2(rr, rr)) / SEAL_CELL).floor()
	for y in range(int(a.y), int(b.y) + 1):
		for x in range(int(a.x), int(b.x) + 1):
			var q := (Vector2(x, y) + Vector2(0.5, 0.5)) * SEAL_CELL - c
			var u := q.dot(tan) / half_a
			var v := q.dot(nrm) / half_b
			if u * u + v * v <= 1.3:
				_seal_cov[Vector2i(x, y)] = true


## 모델 상자(bb)를 xf로 놓았을 때 바닥 발자국(안쪽 85%)을 덮었다고 적는다. 몸 높이가 안 되는 것·땅 판처럼 큰 것은 뺀다.
func _cover_box(xf: Transform3D, bb: AABB) -> void:
	var tall := (xf.basis * Vector3(0, bb.size.y, 0)).length()
	if tall < 0.45:
		return
	var cy := bb.position.y + bb.size.y * 0.5
	# 키 큰 둥근 것(나무): 상자는 가지까지 덮는다 → 몸 높이에 실제로 서 있는 건 줄기뿐 → 가운데 30%만
	var sx := (xf.basis * Vector3(bb.size.x, 0, 0)).length()
	var sz := (xf.basis * Vector3(0, 0, bb.size.z)).length()
	var e := 0.075
	if tall > 3.0 and maxf(sx, sz) < 1.6 * minf(sx, sz):
		e = 0.35
	var pts := PackedVector2Array()
	for k: Vector2 in [Vector2(e, e), Vector2(1.0 - e, e), Vector2(1.0 - e, 1.0 - e), Vector2(e, 1.0 - e)]:
		var w := xf * Vector3(bb.position.x + bb.size.x * k.x, cy, bb.position.z + bb.size.z * k.y)
		pts.append(Vector2(w.x, w.z))
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	if minf(box.size.x, box.size.y) > 8.0:
		return   # 땅 판·높낮이 조각
	var a := (box.position / SEAL_CELL).floor()
	var b := (box.end / SEAL_CELL).floor()
	for y in range(int(a.y), int(b.y) + 1):
		for x in range(int(a.x), int(b.x) + 1):
			var q := (Vector2(x, y) + Vector2(0.5, 0.5)) * SEAL_CELL
			if Geometry2D.is_point_in_polygon(q, pts):
				_seal_cov[Vector2i(x, y)] = true
	# 작은 것(칸보다 작아 칸 가운데를 못 덮는 것)도 그 칸은 덮은 것으로
	var mid := (pts[0] + pts[2]) * 0.5
	_seal_cov[Vector2i(floori(mid.x / SEAL_CELL), floori(mid.y / SEAL_CELL))] = true


func _cover_nodes(node: Node, xf: Transform3D) -> void:
	for ch in node.get_children():
		if not (ch is Node3D):
			continue
		var n3 := ch as Node3D
		if not n3.visible:
			continue
		var cx := xf * n3.transform
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
			_cover_box(cx, (ch as MeshInstance3D).mesh.get_aabb())
		elif ch is MultiMeshInstance3D:
			var mm := (ch as MultiMeshInstance3D).multimesh
			if mm != null and mm.mesh != null and mm.mesh.get_aabb().size.y > 0.05:
				for k in mm.instance_count:
					_cover_box(cx * mm.get_instance_transform(k), mm.mesh.get_aabb())
		_cover_nodes(ch, cx)


## 모델 하나를 MultiMesh 묶음에 넣는다. wid = 가로 크기(m, -1이면 hgt 비율로), hgt = 높이(m, -1이면 wid 비율로).
## shadow: 해 그림자를 드리우나. 낮은 것(1m 밑)·걷는 곳에서 먼 것은 끈다 — 그림자 그리기 비용(g1.1.8 측정 25%)을 줄인다.
var _trod: Array[Vector4] = []   ## 일하는 사람이 늘 오가는 두 자리(x, y, x, y): 밟혀서 둘레 TROD_BARE 안에는 풀이 없다
const TROD_BARE := 1.7
var _fires: Array[Vector2] = []   ## 타는 모닥불 자리: 둘레 FIRE_BARE 안에는 풀이 없다
const FIRE_BARE := 4.2


## 줄지어 밟고 간 흙길(floods의 trod) 위인가: 풀도 자갈도 남지 않는다.
func _trodden(p: Vector2) -> bool:
	for fl: Dictionary in map.floods:
		if str(fl["kind"]) != "trod":
			continue
		var cell := float(fl["cell"])
		var at := (p - Vector2(float(fl["at"][0]), float(fl["at"][1]))) / cell
		var rows: Array = fl["rows"]
		var x := roundi(at.x)
		var y := roundi(at.y)
		if y >= 0 and y < rows.size() and x >= 0 and x < str(rows[y]).length() and str(rows[y])[x] > "3":
			return true
	return false


func _place_batch(model: String, p: Vector2, wid: float, hgt: float, yaw: float, sink: float, shadow := true) -> void:
	if not _fires.is_empty() and model.begins_with("grass_"):
		for f in _fires:
			if f.distance_squared_to(p) < FIRE_BARE * FIRE_BARE:
				return
	if _trodden(p):
		return
	if not _trod.is_empty() and model.begins_with("grass_"):
		for w in _trod:
			if Geometry2D.get_closest_point_to_segment(p, Vector2(w.x, w.y), Vector2(w.z, w.w)).distance_squared_to(p) < TROD_BARE * TROD_BARE:
				return
	var bb := kit.aabb(model)
	var base_w := maxf(bb.size.x, bb.size.z)
	var sx := wid / base_w if wid > 0.0 else hgt / bb.size.y
	var sy := hgt / bb.size.y if hgt > 0.0 else sx
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
	var ty := 0.0
	var is_a := _kind_of(model)
	if terrain:
		# g1.3.93: 높낮이 땅 위에 — 가파른 절벽 면엔 나무·그루터기·통나무를 세우지 않는다(바위는 박아 넣음)
		if is_a & IS_TRUNK:
			if terrain.slope_at(p) > 0.55:
				return
		ty = terrain.height_at(p)
		if ty < -2.5:
			return   # 안개 바다 밑(낭떠러지 속)엔 아무것도 두지 않는다 — 안개 위로 끝만 삐죽 뜬 나무가 안 보이게
		if is_a & IS_FLAT:
			# g1.3.119: 밑이 평평한 무더기·들보·쓰러진 통나무가 낭떠러지 가장자리에 걸쳐 한쪽이 허공에 뜨지 않게(탐침에서 0.7~1.3m)
			var half := Vector2(bb.size.x * sx, bb.size.z * sx) * 0.5
			var rot := Vector2(cos(yaw), -sin(yaw))
			var side := Vector2(-rot.y, rot.x)
			for a: float in [-1.0, 1.0]:
				for b: float in [-1.0, 1.0]:
					if ty - terrain.height_at(p + rot * (half.x * a) + side * (half.y * b)) > 0.6:
						return
		if ty < -0.5 or terrain.slope_at(p) > 0.4:
			ty -= 0.25 * wid if wid > 0.0 else 0.0   # 비탈·낭떠러지에선 더 묻어 밑이 뜨지 않게
	var tall := bb.size.y * sy
	if nav != null and tall > STEP_OVER and (is_a & IS_HEAP or (is_a & IS_JUT and not _hand)):
		# g1.3.267: 무더기·낮은 담이 걷는 칸을 덮으면 화면에선 몸이 돌더미를 뚫고 지나간다 → 담은 빼고, 무더기는 밟고 넘을 높이로 낮춘다
		if _on_walk(p, Vector2(bb.size.x * sx, bb.size.z * sx) * 0.4, yaw) > 0.12:
			if model.begins_with("ruin_wall"):
				return
			if model not in HEAPS:   # 뒤틀린 가시·큰 바위: 낮추면 모양이 무너지므로 통째로 작게, 그래도 덮으면 뺀다
				for f: float in [0.8, 0.6]:
					if _on_walk(p, Vector2(bb.size.x * sx, bb.size.z * sx) * 0.4 * f, yaw) <= 0.12:
						basis = Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx) * f)
						_add_batch(model, Transform3D(basis, Vector3(p.x, (sink - bb.position.y * sy) * f + ty, p.y)), p, shadow and tall * f >= 1.0,
							tall * f >= 1.6 and _dist_at(p) < OCC_REACH)
						return
				return
			sy *= STEP_OVER / tall
			tall = STEP_OVER
			basis = Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
	if not map.lean.is_empty():
		basis = _lean(model, p, yaw) * basis
	var origin := Vector3(p.x, sink - bb.position.y * sy + ty, p.y)
	# 걷는 곳 가까이 있는 키 큰 모델만 가림 처리 재질(잘라 내기 셰이더는 조금 비싸서 먼 숲은 보통 재질)
	_add_batch(model, Transform3D(basis, origin), p, shadow and tall >= 1.0, tall >= 1.6 and _dist_at(p) < OCC_REACH)


## 기운 쪽(기획서 29의 4-1): 버려진 것은 땅이 주저앉은 구멍 쪽으로 눕는다. 울타리는 길이 쪽으로는 눕지 않고(한끝이 뜬다) 옆으로만 눕는다.
## 쌓은 것(돌담·둑·돌탑)과 사람이 나중에 세운 것(고친 울타리·말뚝·등)은 여기 없다 = 곧게 선다.
const LEAN_RAILS := ["town_fence", "town_fence_b", "fn_bare", "fn_wattle", "fh_plates", "fh_char", "fh_thorn", "fh_rope"]
const LEAN_POSTS := ["dead_tree_a", "dead_tree_b", "dead_tree_c", "tr_pollard", "tr_char", "tr_snap", "tr_hollow", "tr_copse", "tr_twist", "tr_bolt", "grave_marker", "broken_column"]


func _lean(model: String, p: Vector2, yaw: float) -> Basis:
	var rail := model in LEAN_RAILS
	if not rail and model not in LEAN_POSTS:
		return Basis.IDENTITY
	var far := float(map.lean["far"])
	var to := Vector2.INF
	for at: Array in map.lean["to"]:
		var hole := Vector2(at[0], at[1])
		if hole.distance_squared_to(p) < to.distance_squared_to(p):
			to = hole
	var d := to.distance_to(p)
	if d >= far or d < 0.5:
		return Basis.IDENTITY
	var dir := (to - p) / d
	var deg := float(map.lean["deg"]) * 2.0 * (1.0 - d / far) * (0.8 + 0.4 * float(absi(hash(Vector2i(p * 10.0))) % 100) / 100.0)
	if rail:
		var side := Vector2(sin(yaw), cos(yaw))
		deg *= dir.dot(side)
		dir = side
	return Basis(Vector3(dir.y, 0.0, -dir.x), deg_to_rad(deg))


## 무더기·잔해·낮은 담(걷는 곳을 덮으면 낮추거나 뺀다) · 밟고 넘어가 보이는 높이(m)
const HEAPS := ["rg_stair", "rg_vault", "rg_floor", "dirt_heap", "ht_pit", "ht_ash", "ht_den", "rb_brick", "rb_slab", "rb_shale", "rb_burnt", "rb_grave", "rubble_a", "rubble_b", "hay_rot", "ruin_wall_low"]
const STEP_OVER := 0.4
var _hand := false   ## 지도에 손으로 놓은 소품을 세우는 중(빼거나 줄이지 않는다 — 막힘이 따로 있음)
const JUTS := ["bo_split", "bo_scale", "bo_worn", "twist_spike", "twist_spike_b", "boulder_big", "wall_slump", "broken_column", "mine_cart", "town_fence", "fn_wattle", "fn_bare", "fn_mended", "cart_wreck"]   ## 가장자리 큰 덩이


## 모델 바닥 네모(half = 반 너비) 25점 중 걸을 수 있는 자리의 몫 0~1.
func _on_walk(p: Vector2, half: Vector2, yaw: float) -> float:
	var n := 0
	for a: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for b: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			if nav.walkable(p + Vector2(a * half.x, b * half.y).rotated(-yaw)):
				n += 1
	return n / 25.0


## 모델 성질 묶음(이름표 찾기를 모델마다 한 번만 — 큰 들판은 28만 번 부른다, g1.3.356)
const IS_TRUNK := 1
const IS_FLAT := 2
const IS_HEAP := 4
const IS_JUT := 8
const IS_NO_SHADOW := 16
var _kinds: Dictionary = {}   ## 모델 → 성질 비트

func _kind_of(model: String) -> int:
	if _kinds.has(model):
		return _kinds[model]
	var k := 0
	if model in TREES or model in PINES or model in WILD_TREES or model in WILD_LOGS or model in WOODS or model in ["stump", "sp_rot", "sp_shoots", "sp_snapped", "fallen_log"]:
		k |= IS_TRUNK
	if model in FLAT_BASE:
		k |= IS_FLAT
	if model in HEAPS:
		k |= IS_HEAP
	if model in JUTS:
		k |= IS_JUT
	if model in NO_SHADOW:
		k |= IS_NO_SHADOW
	_kinds[model] = k
	return k


func _add_batch(model: String, xf: Transform3D, p: Vector2, casts: bool, occ: bool) -> void:
	if _kind_of(model) & IS_NO_SHADOW:
		casts = false
	var slots: Dictionary = _batch_slots.get_or_add(model, {})
	var at := Vector3i(floori(p.x / CHUNK), floori(p.y / CHUNK), (2 if casts else 0) + (1 if occ else 0))
	if not slots.has(at):
		var made: Array[Transform3D] = []
		slots[at] = made
		_batches["%s|%d|%d|%d|%d" % [model, at.x, at.y, 1 if casts else 0, 1 if occ else 0]] = made
	(slots[at] as Array[Transform3D]).append(xf)
	_batch_n += 1


func _flush_batches() -> void:
	for key: String in _batches:
		var model := key.get_slice("|", 0)
		var list: Array[Transform3D] = _batches[key]
		# 촛불 끝(candle_flame 면)마다 진짜 촛불 판 하나(g1.3.78) — 가림 처리 사본은 재질 이름이 달라 원래 메시로 찾는다
		for src in kit.meshes(model):
			for tip in FireFx.flame_tips(src):
				var cx := FireFx.candle_xf(tip)
				for xf in list:
					_candle_xfs.append(xf * cx)
		var meshes := kit.meshes(model, key.get_slice("|", 4) == "1")
		for mesh in meshes:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if key.get_slice("|", 3) == "0":
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	_batches.clear()
	_batch_slots.clear()


## 던전 바닥·벽: 걷는 곳 모양의 매끈한 등고선으로 짓는다(ContourMesh). 톱니 없음, 모서리 둥글게,
## 카메라와 바닥 사이에 선 앞벽은 허리 높이로 낮춘다.
const WALL_TALL := 4.2
const WALL_LOW := 0.9
const WALL_THICK := 1.2
const ROCK_REACH := 9.0   ## 벽 뒤 암반이 이어지는 거리(m)

## 정해진 도면의 던전 넷(대성당·요새·수로·성소)의 벽과 꾸밈.
## wall 벽 판돌 [곱색, 밝기, 색 짙기, 판 크기, 줄눈, 깨짐] · back 벽 뒤 암반 · edge 벽에 붙는 것 [몫, 모델, 크기 최소·최대, 벽 속으로 넣는 거리] ·
## pillar 기둥 모델(반지름 1.15m로 맞춘다) · low 카메라 쪽 낮은 것 · fire 벽 횃불("" = 없음: 교단은 불을 끈다)
const HALLS := {
	"minster": {"wall": [Color(0.66, 0.68, 0.72), 100.0, 0.18, Vector2(4.6, 2.3), 0.014, 0.04], "back": Color(0.27, 0.275, 0.29), "pillar": "ms_pillar", "low": "rubble_b", "fire": "ember",
		"edge": [[0.42, "ms_rib", 0.82, 1.0, 0.55], [0.18, "ms_slump", 0.6, 0.85, 0.5], [0.16, "ms_textwall", 0.7, 0.85, 0.35]]},
	"fort": {"wall": [Color(0.5, 0.52, 0.56), 82.0, 0.16, Vector2(3.2, 1.6), 0.02, 0.05], "back": Color(0.24, 0.245, 0.26), "pillar": "kp_post", "low": "rubble_b", "fire": "ember",
		"edge": [[0.5, "kp_bay", 0.7, 0.8, 0.5], [0.12, "weapon_rack", 1.0, 1.0, -0.5]]},
	"aqueduct": {"wall": [Color(0.44, 0.5, 0.5), 80.0, 0.24, Vector2(2.4, 1.2), 0.03, 0.1], "back": Color(0.23, 0.25, 0.25), "pillar": "kp_riser", "low": "cave_rock_b", "fire": "rune",
		"edge": [[0.46, "kp_pipes", 0.72, 0.85, 0.5], [0.12, "kp_valve", 0.8, 0.95, 0.4], [0.1, "glow_shrooms", 0.8, 1.2, -0.3]]},
	"shrine": {"wall": [Color(0.38, 0.37, 0.4), 70.0, 0.14, Vector2(2.8, 1.4), 0.02, 0.06], "back": Color(0.2, 0.195, 0.21), "pillar": "kp_stub", "low": "rubble_b", "fire": "",
		"edge": [[0.55, "kp_drape", 0.74, 0.88, 0.4], [0.12, "kp_wicks", 0.7, 0.85, 0.35]]},
	"foundry": {"wall": [Color(0.5, 0.46, 0.42), 80.0, 0.24, Vector2(4.0, 2.0), 0.02, 0.05], "back": Color(0.24, 0.225, 0.21), "pillar": "fy_pillar", "low": "cg_low", "fire": "ember",
		"edge": [[0.5, "fy_bay", 0.68, 0.78, 0.5], [0.14, "cg_arm", 0.9, 1.1, -0.6]]},
	"cistern": {"wall": [Color(0.5, 0.56, 0.6), 92.0, 0.2, Vector2(3.0, 1.5), 0.02, 0.06], "back": Color(0.26, 0.29, 0.31), "pillar": "cs_pillar", "low": "cave_rock_b", "fire": "rune",
		"edge": [[0.62, "cs_bay", 0.72, 0.84, 0.5]]},
	"tomb": {"wall": [Color(0.52, 0.47, 0.41), 84.0, 0.26, Vector2(2.6, 1.3), 0.018, 0.05], "back": Color(0.25, 0.23, 0.2), "pillar": "tb_pillar", "low": "rubble_b", "fire": "ember",
		"edge": [[0.66, "tb_bay", 0.7, 0.8, 0.45]]},
	# 7막: 재로 된 거리(집 앞면이 이어진다) · 룬을 갉아 판 굴(벌집 벽) · 봉인을 만든 이들의 큰 돌판
	"ember": {"wall": [Color(0.44, 0.4, 0.38), 82.0, 0.14, Vector2(2.8, 1.4), 0.012, 0.03], "back": Color(0.22, 0.2, 0.195), "pillar": "em_pillar", "low": "rubble_b", "fire": "ember",
		"edge": [[0.8, "em_bay", 0.82, 0.95, 0.45]]},
	"echo": {"wall": [Color(0.42, 0.37, 0.41), 80.0, 0.2, Vector2(3.0, 1.6), 0.02, 0.06], "back": Color(0.21, 0.18, 0.205), "pillar": "ec_pillar", "low": "cave_rock_b", "fire": "rune",
		"edge": [[0.6, "ec_bay", 0.75, 0.95, 0.4]]},
	"seal": {"wall": [Color(0.45, 0.46, 0.49), 88.0, 0.14, Vector2(4.0, 2.2), 0.012, 0.03], "back": Color(0.24, 0.245, 0.26), "pillar": "ec_pillar", "low": "rubble_b", "fire": "ember",
		"edge": [[0.72, "sl_bay", 0.72, 0.82, 0.45]]},
}


func _build_dungeon_shell() -> void:
	var cm := ContourMesh.new()
	cm.bake(map, 0.5, 2, LOOKS)
	for item: Array in cm.floor_meshes(CHUNK, LOOKS):
		var mi := MeshInstance3D.new()
		mi.mesh = item[1]
		mi.material_override = kit.ground(str(item[0]), "solid_nc")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	# 지하 성격별 벽(g1.3.61): 묘소 = 쌓은 돌 · 광산 = 갈색 바위 · 룬 공방 = 이음매 없는 검은 석재(아트 규칙 0-7) · 작은 심연 = 자줏빛 바위
	# rough = 벽면과 벽 뒤 암반의 울퉁불퉁함(m). 사람이 다듬은 곳은 반듯하게, 파 들어간 곳과 찢어진 곳은 거칠게
	var mat: Material
	var back: Material
	var rough := 0.0
	match map.theme:
		"mine":
			mat = kit.wall("rock", Color(0.62, 0.5, 0.38))
			rough = 0.75
		"vault":
			mat = kit.block_wall("stone_block", Color(0.5, 0.5, 0.55), 62.0, 0.25, Vector2(2.7, 1.42), 0.012, 0.03)   # 틈이 거의 안 보이게 맞춘 큰 판돌
		"minster", "fort", "aqueduct", "shrine", "foundry", "cistern", "tomb", "ember", "echo", "seal":
			var w: Array = HALLS[map.theme]["wall"]
			mat = kit.block_wall("stone_block", w[0], w[1], w[2], w[3], w[4], w[5])
			back = kit.wall("rock", HALLS[map.theme]["back"])
		"rift":
			mat = kit.wall("rock", Color(0.42, 0.3, 0.44))
			rough = 0.95
		_:
			mat = kit.block_wall("stone_block", Color(0.62, 0.6, 0.58), 108.0, 0.45, Vector2(1.75, 0.82), 0.02, 0.09)
			# 묘소는 땅을 파고 돌을 쌓은 곳이라 벽 뒤는 흙이다(벽돌 결이 땅 위까지 번져 지붕처럼 읽혔다)
			back = kit.wall("rock", Color(0.34, 0.31, 0.29))
	var shell: Array[ArrayMesh] = [cm.wall_mesh(cam_dir, WALL_TALL, WALL_LOW, WALL_THICK, rough)]
	var made := shell.size()
	shell.append_array(cm.rock_meshes(cam_dir, WALL_TALL, WALL_LOW, ROCK_REACH, maxf(rough, 0.35), CHUNK))
	for i in shell.size():
		var mi := MeshInstance3D.new()
		mi.mesh = shell[i]
		mi.material_override = mat if i < made or back == null else back
		if i >= made:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# ------------------------------------------------------------------ 안쪽 장애물

func _build_blocks() -> void:
	for b in map.blocks:
		if b.look in ["tower", "house", "gate", "brazier", "altar", "camp_gate", "crypt_stair", "giant_keep", "giant_tree", "ore_cliff"]:
			continue  # 랜드마크는 따로 그림
		var node := _block_node(b)
		if node != null:
			add_child(node)


func _block_node(b: MapShape) -> Node3D:
	var h := maxf(b.height, 0.3)
	match b.look:
		"tree":
			_place_batch(TREES[_vr.randi() % TREES.size()], b.center, -1.0, clampf(h * 1.15, 4.5, 9.0),
				_vr.randf_range(0, TAU), 0.0)
			return null
		"rock":
			var model: String = ["rock_dark_a_lo", "rock_dark_b_lo", "boulder_big"][_vr.randi() % 3]
			return _model_node(model, b.center, b.r * 2.2, h, _vr.randf_range(0, TAU), -0.1)
		"bones":
			if map.kind == "dungeon":
				if _theme_block(b, "bones"):
					return null
				_grave_group(b.center, b.r)
				return null
			return _model_node("rock_grey_lo", b.center, b.r * 2.0, h * 0.8, _vr.randf_range(0, TAU), -0.05)
		"pillar":
			if map.kind == "dungeon" and _theme_block(b, "pillar"):
				return null
			if map.kind == "dungeon":
				# 묘역(g1.3.2): 부러진 돌기둥 + 쓰러진 토막(무너진 묘역 컨셉) — 막힌 원 안에 들어가게
				if b.r <= 1.6:
					_place_batch("column_stub", b.center, b.r * 2.05, -1.0, _vr.randf_range(0, TAU), -0.04)
					return null
				# 대회랑 가운데(g1.3.12): 민무늬 원통(6m, '벽돌 굴뚝') → 위가 부러진 납골 기둥(감실·촛불·유골 단지).
				# 촛불 감실 하나가 카메라 쪽을 보게 돌리고, 촛불 감실 셋 앞 바닥에 빛 웅덩이. 밑동 둘레에 무너져 내린 돌·흙
				var cam := Vector2(1, 1).normalized()
				_place_batch("great_pillar", b.center, b.r * 2.1, -1.0, -PI * 0.75, -0.04)
				for k: int in [-1, 0, 1]:
					var pd := cam.rotated(deg_to_rad(72.0) * k)
					_pools.append(Vector4(b.center.x + pd.x * b.r * 1.25, b.center.y + pd.y * b.r * 1.25, 2.4, 0.9))
				for k in 3:
					var a := TAU * k / 3.0 + 0.9 + _vr.randf_range(-0.3, 0.3)
					_place_batch("rubble_a", b.center + Vector2.from_angle(a) * b.r * 1.3, _vr.randf_range(2.6, 3.4), -1.0,
						a + PI * 0.5, -0.1)
				return null
			return _mesh(_cyl(b.r, b.r * 1.1, h), kit.wall("stone", Color(0.62, 0.62, 0.66)), _v3(b.center) + Vector3(0, h * 0.5, 0))
		"ruin":
			_ruin_run(b, h, 0.85, false)
			return null
		"rampart":
			_ruin_run(b, h, 3.0, true)
			return null
		"palisade", "fort_wall", "fort_wall_low":
			_wall_run(b, h, b.look)
			return null
		"prop", "marker":
			return null   # 소품 자리(_build_props가 그림) · 표식 자리(쉼터 모닥불 — _build_markers가 그림)
		"coffin":
			if map.kind == "dungeon" and _theme_block(b, "coffin"):
				return null
			if map.kind == "dungeon":
				var csize := b.rmax - b.rmin
				_place_batch("sarcophagus", (b.rmin + b.rmax) * 0.5, maxf(csize.x, csize.y) * 0.95, -1.0,
					0.0 if csize.x >= csize.y else PI * 0.5, -0.03)
				return null
			var size_c := Vector3(b.rmax.x - b.rmin.x, h, b.rmax.y - b.rmin.y)
			var mid_c := (b.rmin + b.rmax) * 0.5
			return _mesh(_box(size_c), kit.wall("floor", Color(0.5, 0.5, 0.55)), Vector3(mid_c.x, h * 0.5, mid_c.y))
		"wall", "fence":
			var size := Vector3(b.rmax.x - b.rmin.x, h, b.rmax.y - b.rmin.y)
			var mid := (b.rmin + b.rmax) * 0.5
			var mat: Material = kit.wall("stone", Color(0.7, 0.68, 0.66))
			if b.look == "fence":
				mat = _plain(Color(0.2, 0.15, 0.11), 0.9)
			elif b.look == "coffin":
				mat = kit.wall("floor", Color(0.5, 0.5, 0.55))
			return _mesh(_box(size), mat, Vector3(mid.x, h * 0.5, mid.y))
	if b.kind == MapShape.Kind.CIRCLE:
		return _mesh(_cyl(b.r, b.r, h), kit.wall(), _v3(b.center) + Vector3(0, h * 0.5, 0))
	return null


## 묘 한 자리(막힌 원 반지름 r): 흙 봉분 + 머리맡 기운 묘비 + 발치 촛불 무리(#ffcf7a 빛 재질 — 불빛 수는 늘리지 않음).
func _grave_group(c: Vector2, r: float) -> void:
	var yaw := _vr.randf_range(0, TAU)
	var along := Vector2(cos(yaw), -sin(yaw))   # 모델 x축(봉분 긴 쪽)의 지도 방향
	_place_batch("grave_mound", c, r * 1.9, -1.0, yaw, -0.06)
	var head := c + along * r * 0.95
	_place_batch("grave_slab", head, 0.0, _vr.randf_range(0.95, 1.2), yaw - PI * 0.5 + _vr.randf_range(-0.3, 0.3), -0.08)
	if _vr.randf() < 0.75:
		var foot := c - along * r * 0.9 + along.orthogonal() * _vr.randf_range(-0.4, 0.4)
		_place_batch("crypt_candles", foot, 0.0, 0.52, _vr.randf_range(0, TAU), -0.02)
		_pools.append(Vector4(foot.x, foot.y, 2.6, 1.0))


## 묘역 벽 밑(g1.3.2, 성훈 님 12-16 「던전에도 무너진 벽이나 흙더미」): 걷는 곳 가장자리를 1.5m 간격으로 훑어
## 벽에서 쏟아진 흙더미·돌무더기·기울어 떨어진 벽 덩어리·부러진 기둥·묘비를 벽에 붙여 놓는다.
## 벽과 바닥이 만나는 한 줄(선처럼 보이던 이음매)을 덮고 벽 윗선을 들쭉날쭉하게 깬다. 걷는 곳 안으로는 1m 남짓만 나온다.
## 카메라 쪽 벽(낮은 벽)에는 낮은 것만(흙더미·돌무더기) — 키 큰 것이 캐릭터를 가리지 않게.
func _build_crypt_edges() -> void:
	var cands: Array[Array] = []
	var box := map.bounds
	var step := 1.5
	var dirs: Array[Vector2] = []
	for k in 12:
		dirs.append(Vector2.from_angle(TAU * k / 12.0))
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x, y)
			if _in_areas(p):
				var out := Vector2.ZERO
				for d in dirs:
					if not _in_areas(p + d * 1.6):
						out += d
				if out.length_squared() > 0.01:
					cands.append([p, out.normalized()])
			x += step
		y += step
	# 고르게 섞어(지도마다 같은 순서) 간격을 두고 놓는다
	for i in range(cands.size() - 1, 0, -1):
		var j := _vr.randi() % (i + 1)
		var t: Array = cands[i]
		cands[i] = cands[j]
		cands[j] = t
	for c: Array in cands:
		var p: Vector2 = c[0]
		var n_out: Vector2 = c[1]
		if _near_marker(p, 5.0):
			continue
		if not _claim("crypt_edge", p, 3.4):
			continue
		var cam_side := n_out.dot(cam_dir) > 0.35   # 이 벽이 카메라 쪽(낮은 벽)
		var inward := -n_out
		var face_yaw := atan2(inward.x, inward.y)   # 모델 앞(+z)이 방 안쪽을 보게
		var roll := _vr.randf()
		# 크기(wid)는 모델 전체 폭: 흙더미 모델은 지름 6.4m·높이 1.4m, 돌무더기는 3.5m·1.1m
		var along := face_yaw + PI * 0.5   # 벽을 따라 길게
		if cam_side:
			if roll < 0.55:
				_place_batch("dirt_heap", p + n_out * 0.6, 0.0, _vr.randf_range(0.6, 0.85), along + _vr.randf_range(-0.3, 0.3), -0.12)
			elif roll < 0.85:
				_place_batch("rubble_a", p + n_out * 0.4, 0.0, _vr.randf_range(0.6, 0.8), along, -0.05)
			continue
		if roll < 0.32:
			_place_batch("dirt_heap", p + n_out * 0.5, 0.0, _vr.randf_range(1.0, 1.5), along + _vr.randf_range(-0.3, 0.3), -0.12)
		elif roll < 0.54:
			_place_batch("wall_slump", p + n_out * 0.15, _vr.randf_range(2.6, 3.2), -1.0, face_yaw + _vr.randf_range(-0.25, 0.25), -0.05)
		elif roll < 0.72:
			_place_batch("rubble_b" if _vr.randf() < 0.5 else "rubble_a", p + n_out * 0.35, 0.0, _vr.randf_range(0.8, 1.1),
				along + _vr.randf_range(-0.3, 0.3), -0.05)
		elif roll < 0.8:
			_place_batch("broken_column", p, _vr.randf_range(2.4, 2.8), -1.0, _vr.randf_range(0, TAU), -0.04)
		elif roll < 0.9:
			# 벽에 붙여 세운 묘비 둘 + 촛불
			var side := inward.orthogonal()
			for k in 2:
				var q := p + n_out * 0.35 + side * (float(k) - 0.5) * 1.1
				_place_batch("grave_slab", q, 0.0, _vr.randf_range(0.85, 1.15), face_yaw + _vr.randf_range(-0.25, 0.25), -0.08)
			if _vr.randf() < 0.6:
				_place_batch("crypt_candles", p + inward * 0.5, 0.0, 0.5, _vr.randf_range(0, TAU), -0.02)
				var cp := p + inward * 0.5
				_pools.append(Vector4(cp.x, cp.y, 2.4, 0.9))
		else:
			# 재로 굳은 시체(g1.3.39): 벽에 기대 웅크리거나 벽 밑에 쓰러진 채 재가 된 먼저 내려간 이
			var m: String = ["ash_huddle", "ash_kneel", "ash_lying_b"][_vr.randi() % 3]
			var q := p + n_out * (0.25 if m != "ash_lying_b" else -0.2)
			var yaw := face_yaw + _vr.randf_range(-0.35, 0.35)
			if m == "ash_lying_b":
				yaw = along + (0.0 if _vr.randf() < 0.5 else PI) + _vr.randf_range(-0.3, 0.3)   # 벽을 따라 누움
			_place_batch(m, q, -1.0, kit.aabb(m).size.y, yaw, -0.02)
			_pools.append(Vector4(q.x, q.y, 1.5, 0.4))


## 지하 성격별 꾸밈(g1.3.61, 세계관 v0.7 「지상 → 여러 지하 → 여러 작은 심연 → 대심연」 · 성훈 님 12-16 15:09
## 「이 지하가 어떤 지하인지 보여 주는 게」 · 12-17 02:15 「예배당 같은 지하 하나만 두지 말고」).
## 묘소 = 무너진 묘역(벽 밑 흙더미·묘비·바닥 묘석, g1.3.2~5) · 광산 = 버팀목 틀·광차·드러난 청록 룬 광맥·광부 등 ·
## 룬 공방 = 이음매 없는 검은 석재 + 금빛 회로 도관·청록 결정·떠 있는 룬 핵(아트 규칙 0-7) ·
## 작은 심연 = 뒤틀린 자줏빛 결정 가시·벌어진 균열·떠 있는 결정 조각(아트 규칙 0-4).
## 참고작은 가져오지 않고 맞춘다(세계 구조 개편안 v1 3장): 디아블로4의 '던전마다 그 땅의 사연' → 지상 입구의 사연이 지하 꾸밈으로,
## 라스트 에포크의 '구역마다 하나의 성격' → 지하 하나에 재질·빛 색 하나.
func _build_theme_dressing() -> void:
	match map.theme:
		"mine", "vault", "minster", "fort", "aqueduct", "shrine", "foundry", "cistern", "tomb", "ember", "echo", "seal", "rift":
			pass
		_:
			_build_crypt_edges()
			_build_crypt_floor()
			_wall_torches("ember", 11.0)
			return
	var cands := _wall_cands(1.5)
	for c: Array in cands:
		var p: Vector2 = c[0]
		var n_out: Vector2 = c[1]
		if _near_marker(p, 5.0) or _near_landmark(p, 4.0):
			continue
		if not _claim("theme_edge", p, 3.4):
			continue
		var cam_side := n_out.dot(cam_dir) > 0.35
		var inward := -n_out
		var face_yaw := atan2(inward.x, inward.y)
		var along := face_yaw + PI * 0.5
		var roll := _vr.randf()
		if cam_side:
			# 카메라 쪽(낮은 벽): 낮은 것만
			if roll < 0.5:
				_place_batch("dirt_heap", p + n_out * 0.6, 0.0, _vr.randf_range(0.6, 0.85), along + _vr.randf_range(-0.3, 0.3), -0.12)
			elif roll < 0.8:
				var low: String = HALLS[map.theme]["low"] if HALLS.has(map.theme) else {"mine": "rubble_a", "vault": "rubble_b", "rift": "twist_spike_b"}[map.theme]
				_place_sunk(low, p + n_out * 0.3, _vr.randf_range(0.7, 0.9), along)
			continue
		match map.theme:
			"mine":
				_mine_edge(p, n_out, inward, face_yaw, along, roll)
			"vault":
				_vault_edge(p, n_out, inward, face_yaw, along, roll)
			"minster", "fort", "aqueduct", "shrine", "foundry", "cistern", "tomb", "ember", "echo", "seal":
				_hall_edge(p, n_out, face_yaw, roll)
			"rift":
				_rift_edge(p, n_out, inward, face_yaw, along, roll)
	_theme_floor()
	# 대성당 위 두 층은 왕관의 군대가 건 횃불, 아래 두 층은 고대 등
	var fire: String = "rune" if map.theme == "vault" or map.id in ["cathedral_03", "cathedral_04"] else "ember" if map.theme == "mine" else str(HALLS[map.theme]["fire"]) if HALLS.has(map.theme) else ""
	if fire != "":
		_wall_torches(fire, 12.0)
	if map.theme == "vault" or map.id == "cathedral_04":
		_build_floor_runes(0)
	elif map.theme == "rift":
		_build_floor_runes(1)


## 지하 바닥 룬 무늬(g1.3.62): 걷는 곳에만 얇은 덧판 하나(floor_runes.gdshader).
## 공방 = 검은 석재 바닥에 새긴 회로 홈(대부분 죽고 군데군데 금빛으로 살아 흐름), 균열 = 자줏빛 실금이 번진 땅.
## 걷는 곳 가리개 = 1m 한 칸 흑백 그림(nav.walkable) — 벽 밖 어둠에는 무늬가 뜨지 않는다.
func _build_floor_runes(kind: int) -> void:
	var box := map.bounds
	var w := int(ceil(box.size.x)) + 2
	var h := int(ceil(box.size.y)) + 2
	var img := Image.create(w, h, false, Image.FORMAT_L8)
	var b_pos := box.position - Vector2.ONE
	for j in h:
		for i in w:
			var p := b_pos + Vector2(float(i) + 0.5, float(j) + 0.5)
			img.set_pixel(i, j, Color.WHITE if nav.walkable(p) else Color.BLACK)
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_RUNES_SHADER
	mat.set_shader_parameter("walk_mask", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("b_pos", b_pos)
	mat.set_shader_parameter("b_size", Vector2(w, h))
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("slab_tex", load("res://assets/textures/%s.jpg" % ("ancient_stone_diff" if kind == 0 else "cliff_rock_diff")))
	if kind == 0:
		mat.set_shader_parameter("slab_nor", load("res://assets/textures/ancient_stone_nor.jpg"))
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(b_pos.x + w * 0.5, 0.018, b_pos.y + h * 0.5)
	add_child(mi)


## 벽 밑 후보: 걷는 곳 가장자리(바깥이 1.6m 안에 있는 칸)를 step 간격으로 훑어 [자리, 바깥 방향] — 섞어서 돌려준다.
func _wall_cands(step: float) -> Array[Array]:
	var cands: Array[Array] = []
	var dirs: Array[Vector2] = []
	for k in 12:
		dirs.append(Vector2.from_angle(TAU * k / 12.0))
	var box := map.bounds
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x, y)
			if _in_areas(p):
				var out := Vector2.ZERO
				for d in dirs:
					if not _in_areas(p + d * 1.6):
						out += d
				if out.length_squared() > 0.01:
					cands.append([p, out.normalized()])
			x += step
		y += step
	for i in range(cands.size() - 1, 0, -1):
		var j := _vr.randi() % (i + 1)
		var t: Array = cands[i]
		cands[i] = cands[j]
		cands[j] = t
	return cands


## 땅속까지 지은 조각(WORLD_SUNK)을 묶음으로: 모델 원점(땅)을 땅에 맞추고 크기 배율 k.
func _place_sunk(model: String, p: Vector2, k: float, yaw: float) -> void:
	var bb := kit.aabb(model)
	var sunk := model in WORLD_SUNK or model in RUNETECH_SUNK
	_place_batch(model, p, maxf(bb.size.x, bb.size.z) * k, bb.size.y * k, yaw, bb.position.y * k if sunk else -0.03)


## 광산 벽: 갱도 버팀목 틀(벽을 따라) · 드러난 청록 룬 광맥 · 광차 · 짐 · 흙더미 · 광부 등(호박빛 웅덩이) · 재가 된 광부.
func _mine_edge(p: Vector2, n_out: Vector2, inward: Vector2, face_yaw: float, along: float, roll: float) -> void:
	if roll < 0.36:
		_place_batch("mine_support", p + n_out * 0.15, 0.0, _vr.randf_range(3.1, 3.6), face_yaw + _vr.randf_range(-0.08, 0.08), -0.02)
		if _vr.randf() < 0.55:
			var lp := p + inward * 0.5
			var lq := lp + inward.orthogonal() * 1.4
			_place_batch("lantern", lq, 0.0, 0.45, 0.0, -0.01)
			# 등 속 심지 불(g1.3.78): 나무 등(wooden_lantern_01) 유리 안 가운데
			_candle_xfs.append(FireFx.candle_xf(AABB(Vector3(lq.x - 0.012, 0.15, lq.y - 0.012), Vector3(0.024, 0.06, 0.024))))
			_pools.append(Vector4(lp.x, lp.y, 3.0, 1.0))
	elif roll < 0.44:
		_place_sunk("ore_vein", p + n_out * 0.25, _vr.randf_range(0.9, 1.3), face_yaw + _vr.randf_range(-0.4, 0.4))
		_pools.append(Vector4(p.x + inward.x * 0.6, p.y + inward.y * 0.6, 2.4, 100.8))
	elif roll < 0.56:
		_place_batch("mine_cart", p + inward * 0.7, 0.0, 1.19, along + _vr.randf_range(-0.2, 0.2), -0.02)
	elif roll < 0.68:
		_place_batch("crate", p + inward * 0.3, 0.9, -1.0, _vr.randf_range(0, TAU), 0.0)
		_place_batch("barrel", p + inward * 0.4 + inward.orthogonal() * 1.0, 0.7, -1.0, 0.0, 0.0)
	elif roll < 0.86:
		_place_batch("dirt_heap", p + n_out * 0.5, 0.0, _vr.randf_range(1.0, 1.5), along + _vr.randf_range(-0.3, 0.3), -0.12)
		_place_batch("rubble_b", p + inward * 0.4, 0.0, _vr.randf_range(0.7, 1.0), along, -0.05)
	else:
		var m: String = ["ash_huddle", "ash_kneel", "ash_lying_b"][_vr.randi() % 3]
		_place_batch(m, p + n_out * 0.2, -1.0, kit.aabb(m).size.y, face_yaw + _vr.randf_range(-0.35, 0.35), -0.02)
		_pools.append(Vector4(p.x, p.y, 1.5, 0.4))


## 룬 공방 벽: 금빛 회로 도관(벽을 따라 눕힘) · 청록 결정 · 부서진 룬 기둥(룬 공학 조각) · 룬 비석 · 무너진 덩어리.
func _vault_edge(p: Vector2, n_out: Vector2, inward: Vector2, face_yaw: float, along: float, roll: float) -> void:
	if roll < 0.26:
		# 벽을 따라 끊긴 고대 도관(돌 수로 + 꺼져 가는 호박빛 홈) — 줄무늬 합금관(rt_vein)은 어둠 속에서 흰 띠로 튀어 빼냄
		_place_batch("conduit_frag", p + inward * 0.5, _vr.randf_range(2.6, 3.4), -1.0, along + _vr.randf_range(-0.1, 0.1), -0.03)
		_pools.append(Vector4(p.x + inward.x * 0.8, p.y + inward.y * 0.8, 3.0, 0.8))
	elif roll < 0.44:
		# 청록 결정은 원석을 다루는 방에만 도면으로 둔다. 벽가에 아무 데나 돋으면 공방이 아니라 결정 동굴로 읽혔다
		_place_batch("rubble_b", p + n_out * 0.1, 0.0, _vr.randf_range(0.5, 0.8), _vr.randf_range(0, TAU), -0.05)
	elif roll < 0.56:
		# 부서진 룬 기둥: 거대 구조물 조각을 작게(땅에 박혀 비스듬히)
		_place_sunk("rt_shard", p + n_out * 0.3, _vr.randf_range(0.28, 0.38), face_yaw + _vr.randf_range(-0.5, 0.5))
		_pools.append(Vector4(p.x, p.y, 2.0, 0.7))
	elif roll < 0.68:
		_place_batch("rune_stone", p + inward * 0.3, 0.0, _vr.randf_range(1.6, 2.2), face_yaw, -0.05)
	elif roll < 0.88:
		_place_batch("wall_slump", p + n_out * 0.15, _vr.randf_range(2.6, 3.2), -1.0, face_yaw + _vr.randf_range(-0.25, 0.25), -0.05)
	else:
		var m: String = ["ash_huddle", "ash_lying_a"][_vr.randi() % 2]
		_place_batch(m, p + n_out * 0.2, -1.0, kit.aabb(m).size.y, face_yaw + _vr.randf_range(-0.35, 0.35), -0.02)
		_pools.append(Vector4(p.x, p.y, 1.5, 0.4))


## HALLS의 벽 꾸밈: 표에 적힌 몫만큼 모델을 세우고 남는 자리는 맨벽으로 둔다.
func _hall_edge(p: Vector2, n_out: Vector2, face_yaw: float, roll: float) -> void:
	for row: Array in HALLS[map.theme]["edge"]:
		roll -= float(row[0])
		if roll < 0.0:
			_place_sunk(str(row[1]), p + n_out * float(row[4]), _vr.randf_range(row[2], row[3]), face_yaw + _vr.randf_range(-0.06, 0.06))
			return


## 작은 심연 벽: 뒤틀린 결정 가시(크고 작게, 자줏빛 웅덩이) · 벽에 벌어진 균열 · 아직 살아 있는 빛 버섯(드물게) · 무너진 흙.
func _rift_edge(p: Vector2, n_out: Vector2, inward: Vector2, face_yaw: float, along: float, roll: float) -> void:
	if roll < 0.34:
		_place_sunk("twist_spike", p + n_out * 0.2, _vr.randf_range(0.9, 1.6), _vr.randf_range(0, TAU))
		_pools.append(Vector4(p.x + inward.x * 0.5, p.y + inward.y * 0.5, 2.8, -1.0))
	elif roll < 0.52:
		for k in 2:
			_place_sunk("twist_spike_b", p + inward * 0.4 + inward.orthogonal() * (float(k) - 0.5) * 1.3, _vr.randf_range(0.8, 1.3),
				_vr.randf_range(0, TAU))
		_pools.append(Vector4(p.x, p.y, 2.0, -0.8))
	elif roll < 0.62:
		var ck := _vr.randf_range(0.45, 0.6)
		var cy := along + _vr.randf_range(-0.2, 0.2)
		var cq := p + inward * 0.6
		_place_sunk("rift_crack", cq, ck, cy)
		_rift_flames(self, cy, ck, _v3(cq))
		_pools.append(Vector4(p.x + inward.x * 0.6, p.y + inward.y * 0.6, 3.0, -1.1))
	elif roll < 0.7:
		_place_batch("glow_shrooms", p + inward * 0.3, 0.0, _vr.randf_range(0.5, 0.8), _vr.randf_range(0, TAU), -0.02)
		_pools.append(Vector4(p.x, p.y, 1.8, 100.6))
	elif roll < 0.9:
		_place_batch("dirt_heap", p + n_out * 0.5, 0.0, _vr.randf_range(1.0, 1.4), along + _vr.randf_range(-0.3, 0.3), -0.12)
	else:
		var m: String = ["ash_crawl", "ash_kneel", "ash_lying_b"][_vr.randi() % 3]
		_place_batch(m, p + n_out * 0.2, -1.0, kit.aabb(m).size.y, face_yaw + _vr.randf_range(-0.35, 0.35), -0.02)
		_pools.append(Vector4(p.x, p.y, 1.6, -0.5))


## 지하 성격별 바닥: 방 안쪽(벽에서 3.6m 안, 표식·랜드마크와 떨어진 곳) 몇 자리에
## 광산 = 떨어진 광석 무더기 + 호박빛 등 웅덩이 · 룬 공방 = 금빛 회로 웅덩이 고리 + 떠 있는 룬 핵(방마다 하나, 천천히 돎) ·
## 작은 심연 = 바닥 균열의 자줏빛 + 떠 있는 결정 조각(천천히 돎). 밟고 지나가는 높이·허공이라 길 찾기·전투 공간은 그대로.
func _theme_floor() -> void:
	var spots: Array[Vector2] = []
	var box := map.bounds
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x, y)
			if nav.walkable(p) and nav.walkable(p + Vector2(3, 0)) and nav.walkable(p - Vector2(3, 0)) \
					and nav.walkable(p + Vector2(0, 3)) and nav.walkable(p - Vector2(0, 3)):
				spots.append(p)
			x += 3.0
		y += 3.0
	for i in range(spots.size() - 1, 0, -1):
		var j := _vr.randi() % (i + 1)
		var t := spots[i]
		spots[i] = spots[j]
		spots[j] = t
	var floaters := 0
	for p in spots:
		if _near_marker(p, 7.0) or _near_landmark(p, 6.0) or not _claim("theme_floor", p, 9.0):
			continue
		match map.theme:
			"mine":
				_place_batch("rubble_a", p, 0.0, _vr.randf_range(0.35, 0.5), _vr.randf_range(0, TAU), -0.05)   # 불 없는 돌무더기 밑 주황 웅덩이는 뺌
			"vault":
				# 바닥 무늬는 _build_floor_runes(회로 홈) — 둘레 빛 웅덩이 넷은 불빛 없는 주황 얼룩으로 읽혀 뺌(g1.3.62)
				if floaters < 6:
					floaters += 1
					var core := kit.instance("rt_core")
					core.position = Vector3(p.x, 3.0, p.y)
					core.scale = Vector3.ONE * 0.8
					add_child(core)
					_spin.append([core, 1, _vr.randf() * TAU, 3.0])
					add_child(_motes(Vector3(p.x, 2.6, p.y), 1.8, 6, RUNE_GOLD))
					_pools.append(Vector4(p.x, p.y, 3.2, 0.9))
			"rift":
				# 9m마다 깔리던 자주 웅덩이는 빛나는 물건 없이 바닥만 밝아 뺌
				if floaters < 8:
					floaters += 1
					var sh := kit.instance("twist_spike_b")
					var hy := _vr.randf_range(2.6, 3.6)
					sh.position = Vector3(p.x, hy, p.y)
					sh.rotation = Vector3(_vr.randf_range(-0.6, 0.6), _vr.randf() * TAU, _vr.randf_range(2.4, 3.6))
					sh.scale = Vector3.ONE * _vr.randf_range(0.7, 1.1)
					add_child(sh)
					_spin.append([sh, 1, _vr.randf() * TAU, hy])
					add_child(_motes(Vector3(p.x, 1.2, p.y), 2.0, 6, TWIST))


## 기둥·관·뼈 자리(던전 생성기 막힘)를 지하 성격에 맞춰 그린다. 다룬 것이면 true(묘역은 false → 묘역 그림).
func _theme_block(b: MapShape, kind: String) -> bool:
	match map.theme:
		"mine":
			match kind:
				"pillar":
					# 남겨 둔 바위 기둥(갱도를 받치려 파지 않고 둔 덩어리) + 버팀목
					var big := b.r > 1.6
					_place_batch("boulder_big" if big else ["rock_dark_a_lo", "rock_dark_b_lo"][_vr.randi() % 2], b.center, b.r * 2.3,
						-1.0, _vr.randf_range(0, TAU), -0.15)
					if big:
						for k in 3:
							var a := TAU * k / 3.0 + _vr.randf_range(-0.3, 0.3)
							var q := b.center + Vector2.from_angle(a) * (b.r + 0.6)
							_place_batch("mine_support", q, 0.0, 3.3, -a + PI * 0.5, -0.02)
					elif _vr.randf() < 0.5:
						_place_sunk("ore_vein", b.center + Vector2.from_angle(_vr.randf() * TAU) * b.r, 0.9, _vr.randf() * TAU)
						_pools.append(Vector4(b.center.x, b.center.y, b.r + 1.6, 100.6))
				"coffin":
					var cs := b.rmax - b.rmin
					_place_batch("mine_cart", (b.rmin + b.rmax) * 0.5, maxf(cs.x, cs.y) * 0.9, -1.0,
						PI * 0.5 if cs.x >= cs.y else 0.0, -0.02)
				_:
					_place_batch("rubble_b", b.center, b.r * 2.2, -1.0, _vr.randf_range(0, TAU), -0.05)
					_place_sunk("ore_vein", b.center, b.r * 0.6, _vr.randf() * TAU)
					_pools.append(Vector4(b.center.x, b.center.y, b.r + 1.4, 100.7))
			return true
		"vault":
			match kind:
				"pillar":
					_place_sunk("rt_shard", b.center, b.r * 0.3, _vr.randf_range(0, TAU))
					_pools.append(Vector4(b.center.x, b.center.y, b.r + 2.2, 0.9))
				"coffin":
					# 룬 판(바닥에 누운 검은 석판 둘 — 새긴 룬이 희미하게 빛남)
					var cs2 := b.rmax - b.rmin
					var mid := (b.rmin + b.rmax) * 0.5
					var ax := Vector2(1, 0) if cs2.x >= cs2.y else Vector2(0, 1)
					for k in 2:
						_place_batch("rune_stone", mid + ax * (float(k) - 0.5) * maxf(cs2.x, cs2.y) * 0.45, 0.0, 1.5,
							atan2(ax.x, ax.y) + _vr.randf_range(-0.2, 0.2), -0.05)
					_pools.append(Vector4(mid.x, mid.y, 2.6, 0.8))
				_:
					_place_batch("crystal_cluster_a", b.center, b.r * 1.8, -1.0, _vr.randf_range(0, TAU), -0.05)
					_pools.append(Vector4(b.center.x, b.center.y, b.r + 1.8, 101.0))
			return true
		"minster", "fort", "aqueduct", "shrine", "foundry", "cistern", "tomb", "ember", "echo", "seal":
			if kind == "pillar":
				_place_sunk(HALLS[map.theme]["pillar"], b.center, b.r / 1.15, _vr.randf_range(0, TAU))
			return true
		"rift":
			match kind:
				"pillar":
					# 가운데는 바위 덩이, 그 어깨를 뚫고 가시가 솟는다(가시만 두르면 빈 고리로 보였다)
					_place_batch("boulder_big", b.center, b.r * 2.3, b.r * 1.5, _vr.randf_range(0, TAU), -0.25)
					for k in 3:
						_place_sunk("twist_spike", b.center + Vector2.from_angle(TAU * k / 3.0 + _vr.randf() * 0.7) * b.r * 0.7,
							clampf(b.r * 0.6, 0.8, 1.5), _vr.randf_range(0, TAU))
					_pools.append(Vector4(b.center.x, b.center.y, b.r + 2.4, -1.2))
				"coffin":
					var mid2 := (b.rmin + b.rmax) * 0.5
					var cs3 := b.rmax - b.rmin
					_place_sunk("rift_crack", mid2, maxf(cs3.x, cs3.y) / 7.3, 0.0 if cs3.x >= cs3.y else PI * 0.5)
					_rift_flames(self, 0.0 if cs3.x >= cs3.y else PI * 0.5, maxf(cs3.x, cs3.y) / 7.3, _v3(mid2))
					_pools.append(Vector4(mid2.x, mid2.y, 3.0, -1.2))
				_:
					for k in 2:
						_place_sunk("twist_spike_b", b.center + Vector2.from_angle(TAU * k / 2.0 + _vr.randf()) * b.r * 0.4,
							_vr.randf_range(0.9, 1.3), _vr.randf() * TAU)
					_pools.append(Vector4(b.center.x, b.center.y, b.r + 1.2, -0.8))
			return true
	return false


## 봉인: 균열 위에 눕혀 띄운 금빛 룬 고리(룬 공학 고리 문의 안쪽 고리)가 천천히 돈다 — "고대인이 막아 둔 길".
func _seal_ring(root: Node3D, height: float, k: float) -> void:
	var ring := kit.instance("rt_ring_inner")
	ring.position = Vector3(0, height, 0)
	ring.rotation.x = -PI * 0.5
	ring.scale = Vector3.ONE * k
	root.add_child(ring)
	_spin.append([ring, 0, 0.0, height])
	_light(root, Vector3(0, height + 0.4, 0), RUNE_GOLD, 0.9, 6.0, false)


## 표식(입구·출구·쉼터·보스 자리) 둘레는 비워 둔다.
## 묘역 바닥(g1.3.5): 방 벽에서 2~3.5m 안쪽에 바닥 묘석(바닥에 박힌 납작한 비석) 줄 2~4장 + 벽 쪽 머리맡 촛불·빛 웅덩이.
## 디아블로4 지하 묘지의 바닥 묘석 줄 — 밟고 지나갈 수 있는 높이(5cm)라 길 찾기·전투 공간은 그대로.
## 묘석 = ledger_stone 모델(crypt_kit: 새긴 테두리·룬·비문·깨진 모서리) — 다른 꾸밈과 같은 MultiMesh 묶음.
func _build_crypt_floor() -> void:
	var dirs: Array[Vector2] = []
	for k in 12:
		dirs.append(Vector2.from_angle(TAU * k / 12.0))
	var spots: Array[Array] = []
	var box := map.bounds
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x, y)
			if nav.walkable(p):
				var ok := true
				for d in dirs:
					if not nav.walkable(p + d * 1.9):
						ok = false
						break
				if ok:
					var out := Vector2.ZERO
					for d in dirs:
						if not _in_areas(p + d * 3.6):
							out += d
					if out.length_squared() > 0.01:
						spots.append([p, out.normalized()])
			x += 2.0
		y += 2.0
	for i in range(spots.size() - 1, 0, -1):
		var j := _vr.randi() % (i + 1)
		var t: Array = spots[i]
		spots[i] = spots[j]
		spots[j] = t
	for sp: Array in spots:
		var p: Vector2 = sp[0]
		var out: Vector2 = sp[1]
		if _near_marker(p, 6.0) or _near_landmark(p, 6.5) or not _claim("ledger", p, 6.0):
			continue
		var tan := out.orthogonal()
		var n := _vr.randi_range(2, 4)
		var yaw := atan2(out.x, out.y)   # 판의 긴 쪽(+z)이 벽을 향하게
		for k in n:
			var q := p + tan * (float(k) - float(n - 1) * 0.5) * 1.2 + out * _vr.randf_range(-0.12, 0.12)
			if not nav.walkable(q) or not nav.walkable(q + out * 1.0) or not nav.walkable(q - out * 1.0):
				continue
			# 깨진 모서리가 판마다 다른 쪽에 오도록 가끔 뒤집는다(PI)
			var flip := PI if _vr.randf() < 0.5 else 0.0
			_place_batch("ledger_stone", q, 1.95, -1.0, yaw + flip + _vr.randf_range(-0.05, 0.05), -0.035, false)
		var head := p + out * 1.45
		if nav.walkable(head) and _vr.randf() < 0.8:
			_place_batch("crypt_candles", head, 0.0, 0.5, _vr.randf_range(0, TAU), -0.02)
			_pools.append(Vector4(head.x, head.y, 2.7, 1.0))


func _near_landmark(p: Vector2, r: float) -> bool:
	for lm in map.landmarks:
		if Vector2(float(lm["at"][0]), float(lm["at"][1])).distance_squared_to(p) < r * r:
			return true
	return false


func _near_marker(p: Vector2, r: float) -> bool:
	for mk in map.markers:
		if MapDef.marker_pos(mk).distance_squared_to(p) < r * r:
			return true
	if map.spawn.distance_squared_to(p) < r * r:
		return true
	return false


## 막힌 모양을 따라 무너진 벽 조각을 잇는다. 꺾은선(path)은 마디마다, 사각형은 긴 쪽 방향으로.
## 조각 길이는 4~5.6m가 되게 나누고, 이음매에는 흙더미를 두어 끊긴 곳을 덮는다. 성벽(rampart)은 두껍게.
func _ruin_run(b: MapShape, h: float, thick: float, rampart: bool) -> void:
	var segs: Array[PackedVector2Array] = []
	if b.kind == MapShape.Kind.PATH:
		for i in b.pts.size() - 1:
			segs.append(PackedVector2Array([b.pts[i], b.pts[i + 1]]))
		thick = maxf(thick, b.half_w * 2.0)
	elif b.kind == MapShape.Kind.RECT:
		var size := b.rmax - b.rmin
		var mid := (b.rmin + b.rmax) * 0.5
		if size.x >= size.y:
			segs.append(PackedVector2Array([Vector2(b.rmin.x, mid.y), Vector2(b.rmax.x, mid.y)]))
			thick = size.y
		else:
			segs.append(PackedVector2Array([Vector2(mid.x, b.rmin.y), Vector2(mid.x, b.rmax.y)]))
			thick = size.x
	for sg in segs:
		var a := sg[0]
		var c := sg[1]
		var length := a.distance_to(c)
		if length < 0.5:
			continue
		var dir := (c - a) / length
		var n := maxi(1, roundi(length / (5.6 if rampart else 4.6)))
		var piece := length / float(n)
		var yaw := atan2(-dir.y, dir.x)
		for k in n:
			var at := a + dir * (piece * (float(k) + 0.5))
			# 남은 높이는 조각마다 조금씩 다르게(성벽은 군데군데 크게 무너짐)
			var hk := h * _vr.randf_range(0.75, 1.05)
			if rampart and _vr.randf() < 0.22:
				hk = h * _vr.randf_range(0.35, 0.55)
			_ruin_piece(at, yaw, piece + 0.3, hk, thick, rampart, true)
		# 끝·이음매: 무너져 내린 돌·흙
		for q: Vector2 in [a, c]:
			if _vr.randf() < (0.8 if rampart else 0.45) and _claim("rubble", q, 2.0):
				var m := "rubble_b" if rampart else "rubble_a"
				_place_batch(m, q + dir.orthogonal() * _vr.randf_range(-0.6, 0.6), _vr.randf_range(2.2, 3.6) * (1.4 if rampart else 1.0),
					-1.0, yaw + _vr.randf_range(-0.4, 0.4), -0.05)


## g1.3.92 야영지 빛 구역: 지상은 흐린 잿빛 황혼(아트 규칙 0-6)이지만 야영지는 「어둠 속 빛의 원」(바이블 3-1, 시안 b01 s202 L* 24) —
## 주인공이 담 안 마당(camp_yard) 둘레 상자에 있으면 1, 상자 밖으로 CAMP_LIGHT_FADE m 멀어지면 0. world_view가 하늘빛·바탕빛·가장자리 어둠을 섞는다.
const CAMP_LIGHT_FADE := 40.0
var _camp_box := Rect2()
var _camp_box_done := false

func camp_light_weight(p: Vector2) -> float:
	if not _camp_box_done:
		_camp_box_done = true
		for a in map.areas:
			if a.id == "camp_yard" and a.pts.size() >= 3:
				_camp_box = Rect2(a.pts[0], Vector2.ZERO)
				for q in a.pts:
					_camp_box = _camp_box.expand(q)
	if _camp_box.size == Vector2.ZERO:
		return 0.0
	var c := p.clamp(_camp_box.position, _camp_box.end)
	return 1.0 - smoothstep(0.0, CAMP_LIGHT_FADE, p.distance_to(c))


## 야영지 광장 가운데(걷는 곳 camp_plaza 원). 없으면 INF.
func _camp_center() -> Vector2:
	for a in map.areas:
		if a.id == "camp_plaza":
			return a.center
	return Vector2.INF


## 야영지 담: 막힌 사각형의 긴 쪽을 따라 4m 칸(palisade · fort_wall · fort_wall_low)을 잇는다.
## 앞면(묶은 띠 쪽)은 걷는 곳을 본다. 높은 담은 가림 처리(담 뒤 캐릭터 둘레가 옅어짐).
func _wall_run(b: MapShape, h: float, model: String) -> void:
	var size := b.rmax - b.rmin
	var mid := (b.rmin + b.rmax) * 0.5
	var a := Vector2(b.rmin.x, mid.y) if size.x >= size.y else Vector2(mid.x, b.rmin.y)
	var c := Vector2(b.rmax.x, mid.y) if size.x >= size.y else Vector2(mid.x, b.rmax.y)
	var length := a.distance_to(c)
	var dir := (c - a) / length
	var nrm := dir.orthogonal()
	var camp_c := _camp_center()
	if model != "palisade" and camp_c != Vector2.INF:
		# g1.3.89: 야영지 담은 안팎이 모두 걷는 곳(마당 · 들판)이라 아래 판별이 방향을 못 정해 동쪽 담의 걷는 판이
		# 바깥(들판 쪽)을 보고 있었다 → 걷는 판·앞면은 늘 야영지 광장 쪽
		if nrm.dot(camp_c - mid) < 0.0:
			nrm = -nrm
	elif _in_areas(mid - nrm * 4.0) and not _in_areas(mid + nrm * 4.0):
		nrm = -nrm
	elif not _in_areas(mid + nrm * 4.0) and not _in_areas(mid - nrm * 4.0):
		nrm = -nrm if nrm.dot(map.bounds.get_center() - mid) < 0.0 else nrm   # 꺾인 끝 칸: 지도 가운데 쪽
	var yaw := atan2(nrm.x, nrm.y)   # 모델 앞(+z) → 지도 (sin yaw, cos yaw)
	var n := maxi(1, roundi(length / 4.0))
	var piece := length / float(n)
	var bb := kit.aabb(model)
	var occ := h >= 2.0
	for k in n:
		var at := a + dir * (piece * (float(k) + 0.5))
		var sc := Vector3(piece / bb.size.x * 1.03, h / bb.size.y * _vr.randf_range(0.92, 1.04), 1.0)
		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), Vector3(at.x, -0.05, at.y))
		# g1.3.77 요새 담 두 가지(고대 석재 덩어리 왼쪽·오른쪽, 매단 등·가죽 / 합금 판·방패)를 섞어 4m마다 같은 칸이 되풀이되지 않게
		var m := "fort_wall_b" if model == "fort_wall" and _vr.randf() < 0.45 else model
		if m == "fort_wall_b":
			xf.basis = xf.basis * Basis.from_scale(Vector3(1, 1, 0.72))   # 매단 등 쪽이 1.5m 튀어나와 막힘 밖 걷는 칸을 덮던 것(g1.3.288)
		_add_batch(m, xf, at, true, occ)


# ------------------------------------------------------------------ 큰길·소품

## 큰길 포장(g1.2.5): look "road" 길 꺾은선을 따라 돌을 깐 띠(road.gdshader). 바닥 look "road"는 그 아래 다진 흙.
## 길 방향을 따라 UV를 펴서 돌 줄이 길을 가로질러 놓인다 — 세계 좌표로 깐 질감 띠(줄 그은 느낌)와 다르다.
## 포장 폭은 걷는 폭의 72%(최대 반폭 3m) — 양옆은 흙 갓길. 마디는 꺾인 각의 이등분선으로 이어 틈이 없게,
## 30m마다 메시를 끊어 화면 밖 조각은 안 그린다. 삼각형: 1.5m × 4칸 = 길 100m에 약 530개.
const PAVE_STEP := 1.5
const PAVE_CHUNK := 30.0
static var _road_mat: ShaderMaterial
## 큰길 포장 돌 바탕색 목표(sRGB 중간, g1.3.84) — 셰이더 기본 곱색(0.45, sRGB로 읽혀 선형 0.17배)이라 화면 바탕색이 51이었다.
## 마당 흙(110)보다 어둡게: 시안 b02·a01r·a07의 포장 길은 흙보다 짙은 잿빛 돌(g1.3.84: 51 → 88 — 참고작 밝기 숫자 100이 아니라 시안 기준).
## 줄눈은 흙으로 채워(road.gdshader sand_*) 돌이 흙 위 검은 격자로 뜨지 않게.
const ROAD_ALB := 88.0


static func road_tint() -> Color:
	return EnvKit.albedo_tint("road_cobble", Color(0.5, 0.49, 0.47), ROAD_ALB)

func _build_paving() -> void:
	for a in map.areas:
		if a.kind != MapShape.Kind.PATH or a.look != "road" or a.pts.size() < 2:
			continue
		var hw := minf(a.half_w * 0.72, 3.0)
		_pave_strip(a.pts, hw, hw + 0.9)


func _pave_strip(pts: PackedVector2Array, hw: float, mesh_hw: float) -> void:
	if _road_mat == null:
		_road_mat = ShaderMaterial.new()
		_road_mat.shader = ROAD_SHADER
		_road_mat.set_shader_parameter("albedo_tex", kit._tex("road_cobble", "diff"))
		_road_mat.set_shader_parameter("normal_tex", kit._tex("road_cobble", "nor"))
		_road_mat.set_shader_parameter("arm_tex", kit._tex("road_cobble", "arm"))
		_road_mat.set_shader_parameter("noise_rg", load(EnvKit.TEX + "noise_rg.png") as Texture2D)
		_road_mat.set_shader_parameter("tint", road_tint())
		var rg: Dictionary = EnvKit.GROUND["road"]
		_road_mat.set_shader_parameter("sand_tex", kit._tex(str(rg["a"]), "diff"))
		_road_mat.set_shader_parameter("sand_tint", EnvKit.ground_tints(rg)[0])
		_road_mat.set_shader_parameter("sand_scale", float(rg["sa"]))
		_road_mat.set_shader_parameter("sand_sat", EnvKit.sat_k(float(rg["sat"])))
		_road_mat.set_shader_parameter("sand_fill", 0.85)
		# g1.3.264 돌 틈·가장자리 풀 = 땅 덮개 풀과 같은 질감·색(포장 끝에서 풀밭으로 이어지게)
		var gc: Dictionary = EnvKit.COVER["grass"]
		_road_mat.set_shader_parameter("grass_tex", kit._tex(str(gc["tex"]), "diff"))
		_road_mat.set_shader_parameter("grass_tint", EnvKit.albedo_tint(str(gc["tex"]), gc["hue"], float(gc["alb"])))
		_road_mat.set_shader_parameter("grass_s", float(gc["s"]))
		_road_mat.set_shader_parameter("grass_sat", float(gc["sat"]))
		_road_mat.set_shader_parameter("grass_k", 1.0)
	# 마디마다 옆 방향(꺾인 곳은 두 선분 옆 방향의 이등분, 길이는 1/cos로 늘려 폭 유지)
	var n := pts.size()
	var sides: Array[Vector2] = []
	for i in n:
		var d_in := (pts[i] - pts[i - 1]).normalized() if i > 0 else (pts[1] - pts[0]).normalized()
		var d_out := (pts[i + 1] - pts[i]).normalized() if i < n - 1 else d_in
		var s_in := Vector2(-d_in.y, d_in.x)
		var s_out := Vector2(-d_out.y, d_out.x)
		var sd := (s_in + s_out).normalized()
		sides.append(sd / clampf(sd.dot(s_out), 0.5, 1.0))
	var cols: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
	var vs := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var tans := PackedFloat32Array()
	var along := 0.0
	var chunk_start := 0.0
	var prev_row: Array = []
	for i in n - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var seg := p0.distance_to(p1)
		var dir := (p1 - p0) / seg
		var steps := maxi(1, ceili(seg / PAVE_STEP))
		for k in steps + 1:
			if k == 0 and i > 0:
				continue
			var t := float(k) / float(steps)
			var c := p0.lerp(p1, t)
			var side: Vector2 = sides[i].lerp(sides[i + 1], t) if k > 0 and k < steps else (sides[i] if k == 0 else sides[i + 1])
			var v := along + seg * t
			var row: Array = []
			for u: float in cols:
				var q := c + side * u * mesh_hw
				row.append([Vector3(q.x, 0.045, q.y), Vector2(u * mesh_hw, v)])
			if not prev_row.is_empty():
				var tang := Vector3(side.x, 0, side.y).normalized()
				for j in cols.size() - 1:
					var a0: Array = prev_row[j]
					var a1: Array = prev_row[j + 1]
					var b0: Array = row[j]
					var b1: Array = row[j + 1]
					for e: Array in [a0, b1, a1, a0, b0, b1]:
						vs.append(e[0])
						uvs.append(e[1])
						uv2s.append(Vector2(0, hw))
						# 접선 = +u(옆), w = 이음 방향 부호(법선 × 접선이 +v(길 따라)와 같은 쪽이면 1)
						var bi := Vector3.UP.cross(tang)
						tans.append_array([tang.x, tang.y, tang.z, 1.0 if bi.dot(Vector3(dir.x, 0, dir.y)) > 0.0 else -1.0])
				if v - chunk_start >= PAVE_CHUNK:
					_pave_flush(vs, uvs, uv2s, tans)
					vs = PackedVector3Array()
					uvs = PackedVector2Array()
					uv2s = PackedVector2Array()
					tans = PackedFloat32Array()
					chunk_start = v
			prev_row = row
		along += seg
	_pave_flush(vs, uvs, uv2s, tans)


func _pave_flush(vs: PackedVector3Array, uvs: PackedVector2Array, uv2s: PackedVector2Array, tans: PackedFloat32Array) -> void:
	if vs.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var nrm := PackedVector3Array()
	nrm.resize(vs.size())
	nrm.fill(Vector3.UP)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = _road_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 큰길(look "road" 길 모양) 양옆에 길가 돌을 잇고 흩어진 돌을 둔다 → 줄 그은 띠가 아니라 '돌로 쌓은 길'.
## 다른 길(샛길·고리)과 겹치는 곳·꺾이는 마디 둘레는 비워 길이 이어져 보이게 한다.
func _build_roads() -> void:
	for a in map.areas:
		if a.kind != MapShape.Kind.PATH or a.id.begins_with("camp"):
			continue   # 야영지 안 길은 다진 흙·판석만(길가 돌 줄은 담 밖 길에만)
		var is_road := a.look == "road"
		for i in a.pts.size() - 1:
			var p0 := a.pts[i]
			var p1 := a.pts[i + 1]
			var length := p0.distance_to(p1)
			var dir := (p1 - p0) / length
			var nrm := dir.orthogonal()
			var yaw := atan2(-dir.y, dir.x)
			var t := 2.6
			while t < length - 2.6:
				var c := p0 + dir * t
				for side: float in [-1.0, 1.0]:
					var q := c + nrm * side * (a.half_w + 0.05)
					if _on_other_path(a, q):
						continue
					# 깨진 옛길 갓길: 포장(_build_paving)에서 떨어져 나온 판석이 반쯤 묻혀 흩어짐(드문드문)
					if is_road and _vr.randf() < 0.22:
						var f := q - nrm * side * _vr.randf_range(0.2, 0.9) + dir * _vr.randf_range(-1.0, 1.0)
						_place_batch("flagstones", f, _vr.randf_range(1.8, 2.6), -1.0, yaw + _vr.randf_range(-0.35, 0.35),
							-0.06, false)
					# 흩어진 돌(길가 안팎)
					if _vr.randf() < (0.55 if is_road else 0.35):
						var r := q + nrm * side * _vr.randf_range(-1.2, 1.6) + dir * _vr.randf_range(-1.5, 1.5)
						_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], r, _vr.randf_range(0.25, 0.6),
							_vr.randf_range(0.12, 0.3), _vr.randf_range(0, TAU), -0.05, false)
				t += 4.1


## 땅 꾸밈(g1.2.0): 마른 풀 포기·작은 돌을 바닥 look별 밀도로 흩뿌린다(잡음으로 무리 지게). 묶음·그림자 없음.
## 풀은 걷는 곳 가장자리(벽·바위 밑)에 더 많다 — 발길이 안 닿는 곳. 야영지 마당·길 가운데는 거의 없다.
const SCATTER := {"grass": 0.85, "farm": 0.45, "ash": 0.4, "stone": 0.25, "trail": 0.18, "road": 0.08, "yard": 0.12, "glowmoss": 0.7, "dig": 0.15, "wood": 0.0, "canyon": 0.0, "hama": 0.0, "hamaway": 0.0, "glim": 0.0, "glimway": 0.0, "cog": 0.0, "cogway": 0.0, "cogfrost": 0.0, "span": 0.0}

func _build_scatter() -> void:
	if map.kind != "field" or not scatter:
		return
	var noise := FastNoiseLite.new()
	noise.seed = hash(map.id) & 0xffff
	noise.frequency = 0.06
	var rg := RandomNumberGenerator.new()   # g1.3.98 땅 덮개 풀 포기 — _vr과 따로(다른 꾸밈 자리를 바꾸지 않게)
	rg.seed = hash(map.id) + 98
	# 풀숲 띠(성훈 님 12-22 「들판이라 해놓고 어딜 봐서 이게 들판이야」): 풀 바닥에는 무릎~허리 높이 풀이 30m쯤 되는 띠로 모여 눕는다.
	# 띠 사이는 지금처럼 성긴 풀이라 싸울 자리와 길은 트여 있다.
	var meadow := FastNoiseLite.new()
	meadow.seed = noise.seed + 7
	meadow.frequency = 0.022
	meadow.fractal_octaves = 2
	var box := map.bounds
	var step := 1.35
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + _vr.randf_range(-0.6, 0.6), y + _vr.randf_range(-0.6, 0.6))
			x += step
			var look := _look_at(p)
			if look == "" or not nav.inside_raw(p) or _near_hall(p, 0.0):
				continue
			var edge := 0.0
			for o: Vector2 in [Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(0, 2.5), Vector2(0, -2.5)]:
				if not nav.inside_raw(p + o):
					edge = 1.0
					break
			var chance := float(SCATTER.get(look, 0.2)) * clampf(noise.get_noise_2dv(p) * 1.4 + 0.55, 0.0, 1.0)
			chance = clampf(chance + edge * 0.35, 0.0, 0.95)
			var r := _vr.randf()
			if look == "glowmoss" and r < 0.16 and _claim("glow_scatter", p, 1.8):
				# 빛 결정 숲 바닥(g1.3.62, 아트 규칙 0-6 「룬이 스며든 자연 = 스스로 빛남」): 작은 빛 버섯·결정 +
				# 그 밑 청록 웅덩이(불빛 수는 그대로). 12m마다 떠다니는 빛 홀씨.
				# g1.3.85(시안 a02 룬 이끼 숲): 땅 자체가 빛나고(ground_core glow) 빛 버섯을 두 배 넘게 — 결정은 드물게(15%)
				if _vr.randf() < 0.85:
					_place_batch("glow_shrooms", p, 0.0, _vr.randf_range(0.3, 0.55), _vr.randf_range(0, TAU), -0.02, false)
					_pools.append(Vector4(p.x, p.y, 1.5, 100.55))
				else:
					_place_batch("crystal_cluster_b", p, 0.0, _vr.randf_range(0.45, 0.85), _vr.randf_range(0, TAU), -0.04, false)
					_pools.append(Vector4(p.x, p.y, 1.7, 100.65))
				if _claim("glow_motes", p, 12.0):
					add_child(_motes(Vector3(p.x, 1.2, p.y), 4.0, 10, RUNE_TEAL))
				continue
			if look == "wood":   # 마른 풀이 없는 숲: 길 가운데는 비우고 가장자리에만 이끼 방석
				var thick := meadow.get_noise_2dv(p) + edge * 0.35   # 고사리밭과 이끼 방석이 덩이로 모인다
				if edge > 0.0 and r < 0.10 and _claim("wd_seed", p, 9.0) and not _in_shade(p):   # 뿌리 밑에 돋은 어린 결정: 제 둘레만 물들인다
					_place_batch("wd_crystal", p, _vr.randf_range(0.7, 1.3), -1.0, _lean_yaw(), -0.05, false)
					_pools.append(Vector4(p.x, p.y, 2.6, 100.75))
				elif thick > -0.12 and r < 0.34 + thick * 0.9 and _claim("wd_low", p, 1.05):
					var k := _vr.randf()
					var m := "wd_fern" if k < 0.4 else ("wd_fern_b" if k < 0.65 else "wd_mossbed")
					_place_batch(m, p, _vr.randf_range(1.1, 2.1), -1.0, _vr.randf_range(0, TAU), -0.02, false)
				continue
			if look == "dig" and r < 0.05 and _claim("dig_scatter", p, 4.0):
				_place_batch("rubble_a", p, 0.0, _vr.randf_range(0.3, 0.5), _vr.randf_range(0, TAU), -0.05, false)
				continue
			if look == "grass":
				var band := meadow.get_noise_2dv(p)
				if band > 0.05 and rg.randf() < clampf(0.35 + band * 2.2, 0.0, 0.92):
					for k in 2:
						var q := p + Vector2(rg.randf_range(-0.65, 0.65), rg.randf_range(-0.65, 0.65))
						_place_batch("grass_tuft", q, -1.0, rg.randf_range(1.35, 2.1) * kit.aabb("grass_tuft").size.y, rg.randf_range(0, TAU), 0.0, false)
			var grassy := _cover_w.size() > 0 and cover_at(p).r > 0.5   # g1.3.98 마른 풀 덮개 구역(들판·성벽·마을)
			if r < chance:
				var tall := (look in ["grass", "farm"] or grassy) and _vr.randf() < 0.6
				var m := "grass_tuft" if tall else "grass_short"
				_place_batch(m, p, -1.0, _vr.randf_range(0.85, 1.5) * kit.aabb(m).size.y, _vr.randf_range(0, TAU), 0.0, false)
				if tall and _vr.randf() < 0.5:   # 포기는 둘셋씩 모여 난다
					var q := p + Vector2(_vr.randf_range(-0.5, 0.5), _vr.randf_range(-0.5, 0.5))
					_place_batch("grass_short", q, -1.0, _vr.randf_range(0.8, 1.2) * kit.aabb("grass_short").size.y,
						_vr.randf_range(0, TAU), 0.0, false)
			elif r < chance + 0.05 and look != "yard":
				_place_batch(ROCKS_LO[_vr.randi() % ROCKS_LO.size()], p, _vr.randf_range(0.18, 0.45),
					_vr.randf_range(0.08, 0.2), _vr.randf_range(0, TAU), -0.04, false)
			elif grassy and look in ["grass", "ash", "stone", "farm"] and rg.randf() < 0.5:
				_tuft(rg, p, 0.7)   # 풀 덮개 구역은 포기를 더(따로 뽑는 수 — 다른 꾸밈 자리는 그대로)
		y += step
	_build_crops(rg)
	_fringe_tufts(rg, noise)
	_paving_tufts(rg, noise)


## 덮으면 어두워지는 자리(표식 type "shade") 안인가: 어린 결정이 남아 있으면 덮어도 밝다.
func _in_shade(p: Vector2) -> bool:
	return map.markers_of("shade").any(func(mk: Dictionary) -> bool: return p.distance_to(MapDef.marker_pos(mk)) < float(mk["r"]) * 0.7)


## 지하 바닥에 드러난 납작한 바위(12-23 「땅도 작업해」, 그림 R05 앞쪽 돌바닥): 질감만으로는 45도 시점에서 종이처럼 평평하다.
## 밟고 지나가는 높이(18cm 아래)의 돌을 덩이로 모아 깔아 불빛이 돌 모서리에 걸리게 한다. 막지 않고 그림자도 만들지 않는다.
const FLAT_ROCK := {"cave": 0.30, "cavegrass": 0.2, "ancient": 0.14, "glowmoss": 0.12, "ash": 0.16, "mine": 0.3, "rift": 0.32, "crypt": 0.1}
const FLAT_ROCK_FIELD := {"canyon": 0.1, "grass": 0.05, "ash": 0.1, "dig": 0.12, "stone": 0.05, "glowmoss": 0.08, "trail": 0.03}   ## 들판: 흙이 씻겨 드러난 암반(구역의 성긴 곳에만)

func _build_flat_rocks() -> void:
	var under := map.theme == "under"
	if halls != null or not (under or map.kind == "field" or FLAT_ROCK.has(map.theme)):
		return
	var table := FLAT_ROCK if under or map.kind == "dungeon" else FLAT_ROCK_FIELD
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(map.id) + 1223
	var lump := FastNoiseLite.new()
	lump.seed = rg.seed & 0xffff
	lump.frequency = 0.09
	var pick := ["rubble_b"] if map.theme == "crypt" else ["cn_rubble"] if map.id.begins_with("chain_") else CAVE_FLATS
	var y := map.bounds.position.y
	while y < map.bounds.end.y:
		var x := map.bounds.position.x
		while x < map.bounds.end.x:
			var p := Vector2(x + rg.randf_range(-1.2, 1.2), y + rg.randf_range(-1.2, 1.2))
			x += 2.6
			if not nav.inside_raw(p):
				continue
			var look := map.theme if map.kind == "dungeon" else _look_at(p)
			var k := float(table.get(look, 0.0)) * clampf(lump.get_noise_2dv(p) * 3.0 + 0.55, 0.0, 2.2)
			if rg.randf() < k:
				_place_batch(pick[rg.randi() % pick.size()], p, rg.randf_range(1.3, 3.8), rg.randf_range(0.1, 0.2), rg.randf_range(0, TAU), -0.03, false)
		y += 2.6


## 곡식밭(큰 들판): 이랑을 따라 줄 맞춰 선 포기. grain = 허리 높이로 빽빽이 · stubble = 베고 남은 발목 높이 그루 · dead = 듬성듬성 쓰러진 키 큰 줄기.
## 이랑이 곧아야 풀밭과 한눈에 갈린다 → 줄 사이는 고르게, 줄 안에서만 흩는다. 소품·담 자리는 비운다.
const CROPS := {"grain": [1.0, 0.62, 1.5, 1.9, 0.95], "stubble": [1.1, 0.7, 0.42, 0.6, 0.8], "dead": [1.5, 1.0, 1.1, 1.7, 0.5], "char": [1.2, 0.6, 0.9, 1.7, 0.72],
	"reed": [0.75, 0.6, 1.9, 2.9, 0.8]}   # 줄 사이, 포기 사이, 키 배율 최소·최대, 남은 비율

## 해가 없으니 곡식은 켜진 등불 둘레에서만 산다(g1.3.362, 성훈 님 12-23 「태양이 없는데 농사 등의 재배를 어떻게 해?」).
const LIVE_R := 7.5
var _lit_at := PackedVector2Array()
var _lit_done := false

## 가장 가까운 켜진 등불까지 거리.
func _to_light(p: Vector2) -> float:
	if not _lit_done:
		_lit_done = true
		for pr: Dictionary in map.props:
			if bool(pr.get("lit", false)) or pr.has("glow"):
				_lit_at.append(Vector2(float(pr["at"][0]), float(pr["at"][1])))
	var best := INF
	for q in _lit_at:
		best = minf(best, p.distance_to(q))
	return best


func _build_crops(rg: RandomNumberGenerator) -> void:
	for cr in map.crops:
		var spec: Array = CROPS.get(str(cr.get("kind", "")), [])
		if spec.is_empty():
			continue
		var pts: PackedVector2Array = cr["pts"]
		var u := Vector2.RIGHT.rotated(deg_to_rad(float(cr.get("deg", 0.0))))
		var v := u.orthogonal()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in pts:
			var k := Vector2(q.dot(u), q.dot(v))
			lo = lo.min(k)
			hi = hi.max(k)
		var row := lo.y + 0.5
		while row < hi.y:
			var t := lo.x + rg.randf_range(0.0, float(spec[1]))
			while t < hi.x:
				var p := u * t + v * (row + rg.randf_range(-0.09, 0.09) * (1.0 if str(cr["kind"]) != "reed" else 5.0))
				t += float(spec[1]) * rg.randf_range(0.8, 1.2)
				if rg.randf() > float(spec[4]) or not Geometry2D.is_point_in_polygon(p, pts) or not nav.inside_raw(p):
					continue
				var tall := rg.randf_range(float(spec[2]), float(spec[3]))
				var m := "grass_tuft~ash"
				if str(cr["kind"]) == "grain":
					var far := _to_light(p) + rg.randf_range(-1.6, 1.6)
					if far < LIVE_R:
						m = "grass_tuft~live"
						tall *= lerpf(1.0, 0.7, smoothstep(LIVE_R * 0.5, LIVE_R, far))
					else:   # 빛이 끊긴 이랑: 듬성듬성 말라 섰다
						if rg.randf() < 0.45:
							continue
						tall *= 0.62
				elif str(cr["kind"]) == "char":   # 아직 붉은 데가 남은 포기는 열에 하나, 바람 등진 데에 모여서
					m = "ld_char_b" if rg.randf() < clampf(sin(p.x * 0.31) * cos(p.y * 0.27) - 0.45, 0.02, 0.4) else "ld_char"
				_place_batch(m, p, -1.0, tall * kit.aabb(m).size.y, rg.randf_range(0, TAU), 0.0, false)
			row += float(spec[0])


## g1.3.98 땅 덮개: 풀 포기 하나(키 큰 것 tall 몫, 둘셋씩 모여 남). rg = 꾸밈 자리와 따로 뽑는 수.
func _tuft(rg: RandomNumberGenerator, p: Vector2, tall_k: float) -> void:
	var tall := rg.randf() < tall_k
	var m := "grass_tuft" if tall else "grass_short"
	_place_batch(m, p, -1.0, rg.randf_range(0.85, 1.5) * kit.aabb(m).size.y, rg.randf_range(0, TAU), 0.0, false)
	if tall and rg.randf() < 0.5:
		var q := p + Vector2(rg.randf_range(-0.5, 0.5), rg.randf_range(-0.5, 0.5))
		_place_batch("grass_short", q, -1.0, rg.randf_range(0.8, 1.2) * kit.aabb("grass_short").size.y, rg.randf_range(0, TAU), 0.0, false)


## g1.3.264 돌길 가장자리 풀 포기(12-22 「풀과 돌길 경계가 가위로 오린 듯」): 포장 끝(_build_paving 반폭) 안팎 ±0.6m에
## 마른 풀 포기를 무리 지어 — 돌 틈에서 자라 경계선을 덮는다. 다른 길과 겹치는 곳·건물 곁은 건너뜀. rg = _vr과 따로.
func _paving_tufts(rg: RandomNumberGenerator, noise: FastNoiseLite) -> void:
	for a in map.areas:
		if a.kind != MapShape.Kind.PATH or a.look != "road" or a.pts.size() < 2:
			continue
		var hw := minf(a.half_w * 0.72, 3.0)
		for i in a.pts.size() - 1:
			var p0 := a.pts[i]
			var p1 := a.pts[i + 1]
			var length := p0.distance_to(p1)
			var dir := (p1 - p0) / length
			var nrm := dir.orthogonal()
			var t := rg.randf_range(0.0, 0.8)
			while t < length:
				for side: float in [-1.0, 1.0]:
					var q := p0 + dir * t + nrm * side * (hw + rg.randf_range(-0.6, 0.6))
					if _on_other_path(a, q) or _near_hall(q, 1.0):
						continue
					if rg.randf() < 0.6 * clampf(noise.get_noise_2dv(q) * 1.4 + 0.8, 0.0, 1.0):
						_tuft(rg, q, 0.55)
				t += rg.randf_range(0.7, 1.3)


## g1.3.98 길섶 풀(시안 a01: 흙길 양옆이 누런 풀숲): 걷는 곳 밖 5m 띠의 평평한 땅, 마른 풀 덮개 구역에만 포기를 놓는다.
## 낭떠러지 밑·가파른 비탈·벼랑 위는 건너뜀.
func _fringe_tufts(rg: RandomNumberGenerator, noise: FastNoiseLite) -> void:
	if _cover_w.is_empty():
		return
	var box := map.bounds.grow(6.0)
	var step := 1.5
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + rg.randf_range(-0.6, 0.6), y + rg.randf_range(-0.6, 0.6))
			x += step
			var d := _dist_at(p)
			if d < 0.4 or d > 5.0 or _in_areas(p) or cover_at(p).r < 0.5:
				continue
			if terrain and (terrain.slope_at(p) > 0.3 or absf(terrain.height_at(p)) > 1.5):
				continue
			if _in_keep(p, 1.0) or _in_tree(p, 0.5):
				continue
			if rg.randf() < 0.5 * clampf(noise.get_noise_2dv(p) * 1.4 + 0.75, 0.0, 1.0):
				_tuft(rg, p, 0.75)
		y += step


func _on_other_path(own: MapShape, q: Vector2) -> bool:
	for a in map.areas:
		if a != own and a.kind == MapShape.Kind.PATH and a.contains(q):
			return true
	return false


## 길가 이야기 소품(g1.3.6, road_kit.py — 지도 데이터 build_maps.ROADSIDE가 큰길 따라 놓음)
## g1.3.11: 성문 앞 마당의 마른 룬 샘·무너진 열주도 같은 방식(묶음, 모델 크기 그대로)
## g1.3.20: 야영지 문 밖 룬 말뚝·무덤 터(봉분·무덤 말뚝·새 무덤 흙더미)도 같은 방식
## g1.3.24: 야영지 살림(장작더미·가죽 틀·솥 걸이·짐 자루)도 같은 방식, 솥 밑 숯은 빛 웅덩이만
const ROADSIDE := ["cart_wreck", "cairn", "traveler_pack", "wayside_shrine", "banner_pole",
		"rune_fountain", "broken_column", "column_stub", "ward_post", "grave_marker", "grave_mound", "dirt_heap",
		"firewood", "hide_rack", "cauldron", "sacks",
		"ash_lying_a", "ash_lying_b", "ash_kneel", "ash_crawl", "ash_huddle"]   # g1.3.39 재로 굳은 시체(tools/assets/ash_people.py)
## 들판의 흔한 것을 땅마다 가른 새 모델(wild_kit.py, tools/maps/debris.py가 놓음)
const WILD_LOGS := ["lg_split", "lg_sawn", "lg_hollow", "lg_drift"]
const WILD_TREES := ["tr_wind", "tr_bolt", "tr_char", "tr_pollard", "tr_hollow", "tr_twist", "tr_snap", "tr_copse"]
const FIELDSIDE := ["fh_bank", "fh_char", "fh_drown", "fh_drystone", "fh_plates", "fh_roots", "fh_rope", "fh_thorn", "wd_fern", "wd_fern_b", "wd_mossbed", "wd_sapling", "wd_rootwall", "wd_paving", "rg_stair", "rg_vault", "rg_floor", "cb_rut", "cb_dug", "cb_sunk", "cb_alloy", "lg_split", "lg_sawn", "lg_hollow", "lg_drift", "tr_wind", "tr_bolt", "tr_char", "tr_pollard", "tr_hollow", "tr_twist", "tr_snap", "tr_copse", "bo_split", "bo_scale", "bo_worn", "ht_pit", "ht_ash", "ht_den",
	"fn_wattle", "fn_bare", "fn_mended", "sp_axed", "sp_uprooted", "sp_rot", "sp_shoots", "sp_snapped", "field_dead", "garden_rows", "hay_rot", "stump", "fallen_log", "town_fence", "st_fence", "st_stakes", "boulder_big",
	"dead_tree_a", "dead_tree_b", "dead_tree_c", "dead_pine_a", "dead_pine_b", "dead_pine_c"]
const ASH := ["ash_lying_a", "ash_lying_b", "ash_kneel", "ash_crawl", "ash_huddle"]
const ASH_TWIN := {"ash_kneel": "ash_kneel_b", "ash_huddle": "ash_huddle_b"}
## 고대 룬 공학 유적·빛나는 자연(g1.3.59 판타지 배경 시범, tools/assets/runetech_kit.py — 아트 규칙 0-6·0-7).
## 성훈 님 12-16 18:02 「디아블로2에 중세 느낌만」 → 사람이 지은 중세 폐허 밑에서 고대 문명이 땅을 뚫고 나오고, 룬이 스며든 결정·버섯이 빛난다.
const RUNETECH_SUNK := ["rt_shard", "rt_ring_gate", "rt_ring_inner"]   # rt_ring_inner 소품 = 반쯤 묻힌 고리(g1.3.63)
## 세계 넓히기 조각(g1.3.61, tools/assets/world_kit.py) 중 땅속까지 지은 것: 원점 = 땅
const WORLD_SUNK := ["rift_crack", "vault_door", "mine_entrance", "ore_vein", "twist_spike", "twist_spike_b", "sunken_house"]
const TWIST := Color(0.72, 0.4, 0.66)   ## 뒤틀린 룬 빛(#9a5a86 계열 — 빛이라 조금 밝게)
const ABYSS_SHADER: Shader = preload("res://src/view/shaders/abyss_pit.gdshader")
const FLOOR_RUNES_SHADER: Shader = preload("res://src/view/shaders/floor_runes.gdshader")
const FIRE_SHADOW_SHADER: Shader = preload("res://src/view/shaders/fire_shadow.gdshader")
const RUNE_GOLD := Color(1.0, 0.74, 0.4)
const RUNE_TEAL := Color(0.3, 0.92, 0.84)   ## 자연 발광(청록) — 적 공격 적색과 겹치지 않음
var _spin: Array = []   ## [노드, 종류(0 고리 = 앞축 회전 · 1 떠 있는 핵 = 위아래 + 세로축 회전), 위상, 기본 높이]
var _spin_t := 0.0

## 소품(지도 데이터 props): 폐허 조각·석상·룬 비석·도관 파편·등불 기둥·통·상자.
## 키 큰 것은 따로 놓는 노드(그림자·가림 처리), 잔해 같은 낮은 것은 묶음.
func _build_props() -> void:
	_hand = true
	_build_props_all()
	_hand = false


func _build_props_all() -> void:
	for pr in map.props:
		var model := str(pr["m"])
		if model == "ab_none":
			continue   # 불만 있는 자리(HallView._build_fires)
		if behind and (model == "npc" or model == "animal"):
			_late.append(pr)
			continue
		if model == "npc":
			_npc(pr)
			continue
		if model == "blocker":   # 그리지 않고 막기만(묶인 노새 둘레)
			continue
		if model == "animal":
			_animal(pr)
			continue
		var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
		var yaw := deg_to_rad(float(pr.get("yaw", 45.0)))
		if model == "sl_sleep" and absi(hash(Vector2i(at * 10.0))) % 2 == 1:
			model = "sl_sleep_b"   # 봉인 앞에 누운 줄마다 다른 여섯 사람
		var w := float(pr.get("w", -1.0))
		if pr.has("pool"):
			var pa: Array = pr["pool"]   # 빛 웅덩이(g1.3.74 지하 기록 조각): [반지름, 세기(w — 100 이상 청록, 음수 자주)]
			_pools.append(Vector4(at.x, at.y, float(pa[0]), float(pa[1])))
		var fixed := not (pr.has("group") or pr.has("after") or pr.has("until"))   # 묶음으로 굽지 않고 따로 놓을 것(나타나고 사라지고 옮김)
		if model == "light_pool":
			continue   # 빛 웅덩이만(g1.3.190 던전 방 무더기 앞) — 모델 없음
		if fixed and model in ["rubble_a", "rubble_b", "ruin_beam", "curb_stones"]:
			var bb := kit.aabb(model)
			_place_batch(model, at, w if w > 0.0 else maxf(bb.size.x, bb.size.z), -1.0, yaw, -0.05)
			continue
		if fixed and model in FIELDSIDE and not pr.has("glow"):
			# 밭·숲을 채우는 것(큰 들판): 수가 많아 묶음으로만 그린다
			_place_batch(model, at, w, kit.aabb(model).size.y if w <= 0.0 else -1.0, yaw, 0.02 if model in ["field_dead", "garden_rows"] else (-0.12 if model in WILD_LOGS else -0.03))
			continue
		if fixed and model in ROADSIDE:
			# 길가 이야기 소품(g1.3.6): 묶음으로(같은 모델은 조각 칸마다 그리기 1번). 사당은 앞 촛불 밑 빛 웅덩이
			var shape := model
			if ASH_TWIN.has(model) and absi(hash(Vector2i(at * 10.0))) % 2 == 1:
				shape = str(ASH_TWIN[model])   # 굳은 사람이 나란히 있을 때 같은 몸이 되풀이되지 않게
			_place_batch(shape, at, -1.0, kit.aabb(shape).size.y, yaw, -0.02 - float(pr.get("sink", 0.0)))
			if model == "wayside_shrine":
				var front := at + Vector2(sin(yaw), cos(yaw)) * 0.55
				_pools.append(Vector4(front.x, front.y, 2.4, 0.85))
			elif model == "rune_fountain":
				_pools.append(Vector4(at.x, at.y, 3.0, 1.1))   # 샘 바닥에 남은 희미한 룬 빛(불빛 없이 웅덩이만)
			elif model == "ward_post":
				var face := at + Vector2(sin(yaw), cos(yaw)) * 0.35
				_pools.append(Vector4(face.x, face.y, 1.7, 0.6))   # 룬 말뚝 앞 희미한 빛(불빛 없이 웅덩이만)
			elif model == "cauldron":
				_pools.append(Vector4(at.x, at.y, 1.8, 0.75))   # 솥 밑 숯불 빛(불빛 수는 그대로)
			elif model in ASH:
				_pools.append(Vector4(at.x, at.y, 1.5, 0.4))   # 재 껍질 금 사이 꺼져 가는 불씨(불빛 없이 웅덩이만)
			continue
		var n := _model_node(model, at, w, -1.0 if w > 0.0 else kit.aabb(model).size.y, yaw, 0.0)
		if model in RUNETECH_SUNK or model in WORLD_SUNK or bool(pr.get("sunk", false)):
			# 땅속까지 지은 조각(룬 공학 유적 · g1.3.77 야영지 2판의 고대 석재 받침·묻힌 룬 핵): 모델 원점 = 땅
			n.position.y = terrain.height_at(at) if terrain else 0.0
		else:
			n.position.y += prop_ground(model, at, w, yaw)
		n.position.y -= float(pr.get("sink", 0.0))   # 사람이 앉은 의자를 앉은 키에 맞춰 묻는다(build_maps.settle_npcs)
		add_child(n)
		if model in ["fire_pit", "lv_torch"] or (model == "town_lamp" and pr.has("glow")):   # 제 불빛에 떨어지는 제 그림자: 화덕 돌, 횃불 쇠바구니(땅에 바퀴 무늬가 찍혔다)
			for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
				(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if model in SHADOW_PROXY:
			_shadow_proxy(n, model)
		if model in ENTERABLE:
			_register_house(n, model, at, yaw)
		if model in WIDE_FADE:
			_wide_fade(n, float(WIDE_FADE[model]))
		if pr.has("id"):
			lamps[str(pr["id"])] = n   # 귀환 등불(규칙의 표식 type "lamp"와 같은 id)
		if pr.has("until") or pr.has("after") or pr.has("group"):
			_hold_props.append([n, pr])
		if model == "rune_lamp" and bool(pr.get("lit", false)):
			_light_lamp(n, not bool(pr.get("glow_only", false)))
		elif model == "rune_lamp" and map.kind == "dungeon":
			_pools.append(Vector4(at.x, at.y, 2.2, 0.6))   # 던전 어둠 속 꺼진 등불: 바닥에 희미한 룬 빛만(찾을 수 있게, 불빛 수 그대로)
		if fixed:
			_prop_light(model, pr, at, yaw)
		if pr.has("blaze"):   # 태운 물건(사슬 장부): [불 높이, 굵기, 키]
			var bz: Array = pr["blaze"]
			var hold := Node3D.new()
			hold.scale = Vector3.ONE / n.scale   # 물건을 줄여 놓아도 불은 적은 크기 그대로
			hold.add_child(_flame(Vector3(0, float(bz[0]), 0), float(bz[1]), float(bz[2])))
			hold.add_child(_embers(Vector3(0, float(bz[0]) + 0.3, 0), float(bz[1]) * 0.6, 14, 2.4))
			n.add_child(hold)
		if pr.has("glow"):
			_hang_light(n, pr["glow"])
			if model == "lantern" and fixed:   # 불꽃 없이 둘레만 밝지 않게 유리 안에 심지 불(광산 등과 같은 자리)
				var fy := n.position.y + 0.15
				_candle_xfs.append(FireFx.candle_xf(AABB(Vector3(at.x - 0.012, fy, at.y - 0.012), Vector3(0.024, 0.06, 0.024))))


## 소품에 매단 등불(g1.3.201 거점 등불·상단 등): glow = [높이, 밝기, 범위(, 종류 "rune"·"ember"(, 앞으로 뺀 거리))]. 소품이 숨거나 옮겨지면 빛도 같이 간다.
func _hang_light(n: Node3D, g: Array) -> void:
	var l := OmniLight3D.new()
	l.position = Vector3(0, float(g[0]), float(g[4]) if g.size() > 4 else 0.0) / n.scale
	l.light_color = LAMP_LIGHT if g.size() < 4 or str(g[3]) == "rune" else FireFx.LIGHT[str(g[3])]
	l.light_energy = float(g[1])
	l.omni_range = float(g[2])
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.set_meta("flicker", float(g[1]))
	n.add_child(l)


## 소품 밑면 높이(g1.3.180, 성훈 님 지적 27번 「판잣집이 돌 기단째 땅 위에 떠 있다」): 높낮이 땅에서 발자국(5×5 점) 중
## 가장 낮은 땅에 밑면을 둔다 — 어디도 뜨지 않는다(비탈 위쪽은 땅에 박힘). 예전엔 땅 높이와 상관없이 0에 두어
## 꺼진 땅 위는 뜨고 둔덕 위는 통째로 묻혔다. float_audit도 같은 규칙으로 잰다.
func prop_ground(model: String, at: Vector2, w: float, yaw: float) -> float:
	if terrain == null:
		return 0.0
	var bb := kit.aabb(model)
	var s := w / maxf(bb.size.x, bb.size.z) if w > 0.0 else 1.0
	var hx := bb.size.x * s * 0.5
	var hz := bb.size.z * s * 0.5
	var lo := INF
	for a: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for b: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			lo = minf(lo, terrain.height_at(at + Vector2(a * hx, b * hz).rotated(-yaw)))
	return lo


## 야영지 사람 옷 색(g1.3.68): 지도 데이터에 tint가 없는 사람의 기본값 — MakeHuman 몸 세 벌을 아홉 명이 나눠 입으니
## 흙빛 모직에 사람마다 탁한 물색을 곱해 가른다(채도 낮게, 적 공격 적색과 멀게).
const NPC_CLOTH := {
	"npc_m2": [0.78, 0.64, 0.46], "npc_m3": [0.58, 0.64, 0.58], "npc_m4": [0.66, 0.58, 0.5],
	"npc_hood": [0.52, 0.55, 0.62], "npc_f": [0.52, 0.58, 0.7], "npc_f2": [0.64, 0.54, 0.45],
	"npc_f3": [0.72, 0.58, 0.54], "npc_f4": [0.6, 0.63, 0.5],
	# g1.3.87 새 몸: 외투 속 옷·목도리(외투 색은 지도 데이터 coat) · 앞치마 아래 옷 · 행상인 긴 옷(거의 검정) · 세라 잿빛 긴 옷
	"npc_coat_m": [0.6, 0.6, 0.58], "npc_coat_f": [0.66, 0.6, 0.55], "npc_dig": [0.55, 0.56, 0.6],
	"npc_smith": [0.62, 0.58, 0.54], "npc_merchant": [0.3, 0.28, 0.31], "npc_elder": [0.62, 0.62, 0.64],
}


## 야영지 짐승(g1.3.91): kind(mule·crow), at, yaw(앞 = 원본 +z), y(통 위 등 앉은 높이, 없으면 땅).
func _animal(pr: Dictionary) -> void:
	var an := CampAnimal.new()
	add_child(an)
	an.setup(str(pr.get("kind", "crow")), animals.size() * 7919 + 13)
	var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
	an.place(Vector3(at.x, float(pr.get("y", 0.0)), at.y), deg_to_rad(float(pr.get("yaw", 0.0))))
	animals.append(an)
	if pr.has("group"):
		_hold_props.append([an, pr])


## 야영지 사람(g1.3.3, 지도 데이터 props m="npc"): 주인공과 같은 뼈대의 몸 + 할 일 동작(반복) + 손에 든 것.
## 옷 색은 사람마다 조금씩(tint). 동작 시작점(phase)을 달리해 여럿이 똑같이 움직이지 않게.
static func dress(pr: Dictionary, parent: Node3D) -> CharacterModel:
	var cm := CharacterModel.new()
	parent.add_child(cm)
	var body := str(pr.get("body", "npc_m"))
	cm.setup(false, body)
	cm.position = Vector3(float(pr["at"][0]), 0.0, float(pr["at"][1]))
	cm.rotation.y = -deg_to_rad(float(pr.get("face", 0.0)))
	if pr.has("hold"):
		cm.hold(str(pr["hold"]))
	if pr.has("dressed"):
		cm.dress_as(str(pr["dressed"]))
	if pr.has("held"):   # 곧 적이 될 사람(이벤): 싸울 때와 같은 머리·무기·짐
		cm.add_held(str(pr["held"]))
	if pr.has("cap"):
		cm.add_headgear(str(pr["cap"]))
	if pr.has("relic"):
		cm.add_relic(str(pr["relic"]))
	var wear := str(pr.get("wear", "")).split(",")
	if "mask" in wear:
		cm.wear_mask()
	if "beads" in wear:
		cm.wear_beads()
	var who := str(pr.get("name", ""))
	var seed_ := absi(int(float(pr["at"][0]) * 13.0) + int(float(pr["at"][1]) * 7.0))
	if body in CharacterModel.CAMP_BODY:
		if VillagerLook.NAMED.has(who) or pr.has("talk"):
			cm.vary(absi(hash(who)), VillagerLook.NAMED.get(who, {"tall": 1.0}))
		else:
			cm.vary(seed_)
	if pr.has("tint") or NPC_CLOTH.has(body):
		var t: Array = pr.get("tint", NPC_CLOTH.get(body, [1.0, 1.0, 1.0]))
		var dye := Color(float(t[0]), float(t[1]), float(t[2]))
		if body in CharacterModel.CAMP_BODY:
			cm.tint_outfit(dye, seed_)
		else:
			cm.tint_cloth(dye)
	if pr.has("coat"):   # g1.3.87 방랑자 외투·행상인 덧옷 색(없으면 질감 그대로 — 기름 먹인 갈색 천)
		var k: Array = pr["coat"]
		cm.tint_coat(Color(float(k[0]), float(k[1]), float(k[2])))
	var anim_name := str(pr.get("anim", "idle"))
	# g1.3.86: 예전엔 앉은 사람의 그림자 그리기를 껐다(달그림자는 몸 밑에 숨는다고 봄) → 모닥불 곁에 앉은 사람이 불빛에
	# 그림자를 안 드리웠다(성훈 님 12-20 「모닥불 쐬는 인간을 보면 그림자도 없음」). 다시 켠다.
	if pr.has("look") and not VillagerLook.NAMED.has(who):
		var lk: Array = pr["look"]   # [피부 r,g,b, 머리카락 r,g,b(, 1 = 흰 머리 g1.3.87)]
		cm.tint_look(Color(float(lk[0]), float(lk[1]), float(lk[2])), Color(float(lk[3]), float(lk[4]), float(lk[5])),
			lk.size() > 6 and float(lk[6]) > 0.5)
	var child := body.begins_with("npc_child")
	cm.scale = Vector3.ONE * float(pr.get("size", 1.0)) * (CharacterModel.CHILD_SIZE if child else 1.0)
	cm.play(anim_name, 0.0)
	if cm.has_move(anim_name):
		cm.anim.seek(fmod(float(pr.get("phase", 0.0)), cm.move_of(anim_name).length), true)
	return cm


const LAID_UP := 0.2   ## 누워 자는 사람이 깔개(nm_w_bedding) 위에 뜨는 높이
const NEAR := 11.0   ## 이 안에 있는 사람끼리는 얼굴·머리 모양·바탕 동작이 겹치지 않게 고른다(m)


func _npc(pr: Dictionary) -> void:
	var cm := dress(pr, self)
	cm.position.y += float(pr.get("y", 0.0))   # 땅이 아니라 물건 위에 있는 사람(거상의 손 위)
	var anim_name := str(pr.get("anim", "idle"))
	if anim_name.begins_with("death"):   # 숨진 사람(광산의 셋): 쓰러진 끝 자세로 머물고, 둘레 사람의 반응·혼잣말에 끼지 않는다
		cm.play("knockback" if anim_name == "death_a" else anim_name, 0.0, 30.0)   # death_a의 끝은 두 팔을 머리 위로 치켜든 자세라 숨진 사람 같지 않다
		laid.append(cm)
		_hold_props.append([cm, pr])
		return
	if anim_name.begins_with("lie_"):   # 자리에 누워 자는 사람(숨을 재는 방): 깔개 두께만큼 띄우고, 모두 같은 숨을 쉰다
		cm.position.y += LAID_UP
		laid.append(cm)
		_hold_props.append([cm, pr])
		return
	var child := str(pr.get("body", "npc_m")).begins_with("npc_child")
	var routine := PackedStringArray([anim_name])
	for a: Variant in pr.get("routine", []):
		if cm.has_move(str(a)):
			routine.append(str(a))
	var here := Vector2(float(pr["at"][0]), float(pr["at"][1]))
	var near := {}
	var faces := {}
	for k in npcs.size():
		var o: Array = _npc_src[k]["at"]
		if here.distance_squared_to(Vector2(float(o[0]), float(o[1]))) < NEAR * NEAR:
			near[_npc_routine[k][0]] = true
			var l := npcs[k].look
			if not l.is_empty():
				faces[l["face"]] = true
				faces[str(l["face"]).left(1) + str(l["hair"])] = true
	cm.look_apart(faces)
	routine = LifeMoves.routine(pr, routine, near)
	if cm.current != routine[0]:
		cm.play(routine[0], 0.0)
		cm.anim.seek(fmod(float(LifeMoves.seed_of(pr)) * 0.37, cm.move_of(routine[0]).length), true)
	_npc_routine.append(routine)
	_npc_rng.seed = hash(str(pr["at"]))
	_npc_next.append(0.0)   # 처음 보일 때 정한다(tick_npcs)
	_npc_src.append(pr)
	_npc_on.append(not pr.has("after") and not pr.has("group"))
	_npc_name.append(str(pr.get("name", "")))
	_npc_talk.append(str(pr.get("talk", "")))
	var low := anim_name.begins_with("sit") or anim_name.begins_with("kneel")
	_npc_head.append((1.3 if low else 2.0) * float(pr.get("size", 1.0)) * (0.72 if child else 1.0))
	if pr.has("loop"):
		_loops[npcs.size()] = pr["loop"]
		var g := LifeMoves.gait(LifeMoves.kind(pr), LifeMoves.seed_of(pr) + _loops.size(), float((pr["loop"] as Array)[3]) / cm.scale.x, "")
		cm.play(g[0], 0.0, g[1])
		_npc_routine[npcs.size()] = PackedStringArray([g[0]])
	var said := PackedStringArray()
	for l: Variant in pr.get("lines", []):
		said.append(str(l))
	_npc_base.append(said)
	_npc_more.append(pr.get("more", {}) as Dictionary)
	_npc_lines.append(said)
	_npc_say_i.append(0)
	_npc_say_next.append(0.0)
	if pr.has("after") or pr.has("group"):
		cm.visible = false
		cm.anim.active = false
	npcs.append(cm)
	if pr.has("carry"):
		work.add(npcs.size() - 1, pr)
	if pr.has("rounds"):
		rounds.add(npcs.size() - 1, pr)
	if pr.has("water"):
		wells.add(npcs.size() - 1, pr)


var _loops: Dictionary = {}   ## 사람 번호 → [가운데 x, y, 반지름, 빠르기, 시작 각](둘레를 도는 아이, g1.3.202)

func _run_loop(i: int, t: float) -> void:
	var l: Array = _loops[i]
	var a := float(l[4]) + t * float(l[3]) / float(l[2])
	npcs[i].position = _v3(Vector2(float(l[0]), float(l[1])) + Vector2.from_angle(a) * float(l[2]))
	npcs[i].rotation.y = -(a + PI * 0.5)


## 말 걸 수 있는 사람의 모델(talk 키로, InteractView가 테두리·이름표를 붙인다). 없으면 null.
func npc_model(talk: String) -> CharacterModel:
	var i := _npc_talk.find(talk)
	return npcs[i] if i >= 0 else null


## 말 걸기 시작(NPC 상호작용 기준서 v1): 그 사람이 하던 일을 멈추고 주인공 쪽으로 몸을 돌려 이야기 동작.
## 혼잣말 풍선은 접는다(창에 인사말이 뜨므로 겹치지 않게).
func talk_begin(talk: String, hero_at: Vector3) -> void:
	var i := _npc_talk.find(talk)
	if i < 0:
		return
	if _talk_i >= 0 and _talk_i != i:
		talk_end()
	if _talk_i != i:
		_talk_yaw0 = react.release(i)
	_talk_i = i
	_talk_to = hero_at
	if _talk_back == i:
		_talk_back = -1
	if _say_who == i:
		_say_t = minf(_say_t, 0.3)
	var cm := npcs[i]
	var a: String = {"kneel": "l_kn_talk", "ground": LifeMoves.same_seat(cm.current, "talk"), "chair": "sit_talk", "crouch": "l_cower"}.get(LifeMoves.posture(cm.current), LifeMoves.TALK[i % 3])
	_talk_clip = a
	if cm.has_move(a):
		cm.play(a, 0.4)
	_npc_next[i] = _npc_clock + 9999.0   # 말하는 동안은 하던 일 돌려 가기를 멈춤


## 말 걸기 끝: 몸을 원래 방향으로 천천히 되돌리고, 하던 바탕 동작으로.
func talk_end() -> void:
	if _talk_i < 0:
		return
	var i := _talk_i
	_talk_i = -1
	_talk_back = i
	var base := _npc_routine[i][0]
	if npcs[i].has_move(base):
		npcs[i].play(base, 0.6)
	_npc_next[i] = 0.0


func talk_follow(hero_at: Vector3) -> void:
	_talk_to = hero_at


## 말하는 사람 몸 돌리기(매 프레임, tick_npcs가 부름) — 어깨부터 돌아보듯 빠르지 않게.
func _tick_talk_turn(dt: float) -> void:
	if _talk_i >= 0:
		var cm := npcs[_talk_i]
		var d := _talk_to - cm.position
		if Vector2(d.x, d.z).length_squared() > 0.01:
			var want := -atan2(d.z, d.x)   # 지도 face와 같은 셈(rotation.y = -face, face = atan2(dz, dx))
			_turn_npc(_talk_i, want, dt, _talk_clip)
	elif _talk_back >= 0:
		var cb := npcs[_talk_back]
		_turn_npc(_talk_back, _talk_yaw0, dt, _npc_routine[_talk_back][0])
		if absf(angle_difference(cb.rotation.y, _talk_yaw0)) < 0.01:
			_talk_back = -1


## 선 사람은 발을 옮기며 돌고 다 돌면 after 동작으로, 앉거나 꿇은 사람은 처음 자리에서 조금만 튼다.
func _turn_npc(i: int, want: float, dt: float, after: String) -> void:
	var cm := npcs[i]
	if _low(cm.current):
		var most := clampf(angle_difference(_talk_yaw0, want), -0.6, 0.6)
		cm.rotation.y = rotate_toward(cm.rotation.y, _talk_yaw0 + most, 1.2 * dt)
		return
	var stepped := CharacterModel.stride(cm.current) > 0.0
	if not LifeMoves.turn(cm, LifeMoves.kind(_npc_src[i]), LifeMoves.seed_of(_npc_src[i]), want, dt) and stepped and cm.has_move(after):
		cm.play(after, 0.3)


static func _low(clip: String) -> bool:
	return LifeMoves.posture(clip) != "stand"


# ------------------------------------------------------------------ 반응(NpcReact)이 묻는 것
var react := NpcReact.new(self)
var work := NpcWork.new(self)
var wells := NpcWell.new(self)
var rounds := NpcRounds.new(self)


func npc_src(i: int) -> Dictionary:
	return _npc_src[i]


func base_of(i: int) -> String:
	return _npc_routine[i][0]


## 자리를 뜨면 안 되는 사람: 말을 걸 수 있거나, 이야기로 움직이거나, 손에 든 것이 있거나, 걸터앉은 사람.
func pinned(i: int) -> bool:
	var pr := _npc_src[i]
	for key: String in ["talk", "after", "until", "group", "walks", "who", "set", "hold", "carry", "water"]:
		if str(pr.get(key, "")) != "":
			return true
	return LifeMoves.posture(base_of(i)) == "chair"


## 이야기나 놀이로 이미 움직이는 사람(반응하지 않는다).
func is_moved(i: int) -> bool:
	return _loops.has(i) or i == _talk_i or i == _talk_back or (_walks.has(i) and int(_walks[i]["leg"]) < int(_walks[i]["todo"]))


func strolling(i: int) -> bool:
	return rounds.walking(i) or (_strolls.has(i) and bool((_strolls[i] as Dictionary).get("going", false)))


func home_of(i: int) -> Vector2:
	var st: Dictionary = _strolls.get(i, {})
	return st["home"] if not st.is_empty() else Vector2(npcs[i].position.x, npcs[i].position.z)


func yaw_of(i: int) -> float:
	var st: Dictionary = _strolls.get(i, {})
	return float(st["yaw"]) if not st.is_empty() else npcs[i].rotation.y


func clock() -> float:
	return _npc_clock


func clear_of_people(i: int, from: Vector2, to: Vector2, but := -1) -> bool:
	for j in npcs.size():
		if j == i or j == but or not npcs[j].visible:
			continue
		var p := Vector2(npcs[j].position.x, npcs[j].position.z)
		if Geometry2D.get_closest_point_to_segment(p, from, to).distance_to(p) < 1.0:
			return false
	return true


## 반응이 끝나 제자리로 돌아왔다: 하던 일을 잇는다.
func resume(i: int) -> void:
	npcs[i].play(base_of(i), 0.4)
	npcs[i].pace(1.0)
	_npc_next[i] = _npc_clock + _npc_rng.randf_range(4.0, 10.0)
	var st: Dictionary = _strolls.get(i, {})
	if not st.is_empty():
		st["going"] = false
		st["out"] = false
		st["v"] = 0.0
		st["next"] = _npc_clock + _npc_rng.randf_range(8.0, 18.0)


## 거점 해방(g1.3.70): 되찾은 구역에 맞춰 풀려난 사람을 보이고(야영지), 약탈단 깃발을 치운다(거점).
func apply_holds(w: World) -> void:
	for i in npcs.size():
		_npc_on[i] = w.shown(_npc_src[i]) and not _walked_off(i)
		if _npc_src[i].has("group") and _npc_on[i]:
			npcs[i].position = _v3(MapDef.marker_pos(_npc_src[i]) + w.places.shift_of(str(_npc_src[i]["group"])))
		# 되찾은 거점 이야기를 먼저(g1.3.75): 새로 붙는 말이 있으면 처음부터 다시 — 다음에 다가가면 그 말부터 한다
		var fresh := PackedStringArray()
		for zid: Variant in _npc_more[i]:
			if w.happened(str(zid), map.id):
				for l: Variant in _npc_more[i][zid]:
					fresh.append(str(l))
		var now_lines := fresh + _npc_base[i]
		if now_lines != _npc_lines[i]:
			_npc_lines[i] = now_lines
			_npc_say_i[i] = 0
			_npc_say_next[i] = 0.0
	if seal_door != null:
		seal_door.set_open(w.flags.has("m19_open"))
	_sync_walks(w)
	for i in npcs.size():   # 이야기에서 이름을 얻은 사람(보리)
		_npc_name[i] = w.quests.called(_npc_talk[i], _npc_name[i])
	for it: Array in _hold_props:
		var pr: Dictionary = it[1]
		var n: Node3D = it[0]
		n.visible = w.shown(pr)
		if pr.has("group") and n.visible:
			var p := MapDef.marker_pos(pr) + w.places.shift_of(str(pr["group"]))
			n.position = Vector3(p.x, n.position.y, p.y)


const SEAL_DOOR := preload("res://src/view/seal_door.gd")
var seal_door: SEAL_DOOR           ## 봉인된 하강로의 누운 문(그 지도에만)
var _cond_fires: Dictionary = {}   ## 랜드마크 id → [불 묶음, 조건]
var _towers: Dictionary = {}       ## 거점 id → [불꽃, 불빛, 지금 반지름]
const TOWER_REACH := 1.55          ## 등탑 불빛 범위 = 안전한 반지름의 몇 배(가장자리까지 바닥이 읽히게)

## 거점 등불과 꺼진 화로를 규칙에 맞춘다(g1.3.202). 부탁이 풀려 빛이 넓어질 때는 2.6초에 걸쳐 번진다.
func sync_towers(w: World) -> void:
	for id: String in _cond_fires:
		var c: Array = _cond_fires[id]
		_show_fire(c[0], w.happened(str(c[1])), 1.0)
	for mk in map.markers_of("settle"):
		if not mk.has("top"):
			continue
		var id := str(mk["id"])
		var r := w.places.light_r(mk)
		if not _towers.has(id):
			var n := Node3D.new()
			var p := MapDef.marker_pos(mk)
			n.position = Vector3(p.x, float(mk["top"]), p.y)
			add_child(n)
			n.add_child(FireFx.flame(Vector3.ZERO, float(mk.get("fire_w", 0.35)), float(mk.get("fire_h", 1.1)), "rune", "campfire", true))
			var l := OmniLight3D.new()
			l.position = Vector3(0, 0.5, 0)
			l.light_color = FireFx.LIGHT["rune"]
			l.omni_attenuation = 0.9
			l.shadow_enabled = false
			l.set_meta("no_shadow", true)   # 등롱 살대 그림자가 광장에 굵은 바큇살로 깔려 바닥 무늬처럼 보였다
			n.add_child(l)
			_towers[id] = [n, l, 0.0]
		var t: Array = _towers[id]
		if is_equal_approx(float(t[2]), r):
			continue
		var grow := float(t[2]) > 0.0
		t[2] = r
		var lamp: OmniLight3D = t[1]
		var wide := r > float(mk.get("r", r))
		var e := float(mk.get("energy", 2.0)) * (1.8 if wide else 1.0) * Graphics.light_gain()
		lamp.set_meta("fp_gain", true)
		var k := 1.5 if wide else 1.0
		if grow:
			var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
			tw.tween_property(lamp, "omni_range", r * TOWER_REACH, 2.6)
			tw.tween_property(lamp, "light_energy", e, 2.6)
			tw.tween_property(t[0], "scale", Vector3.ONE * k, 2.6)
		else:
			lamp.omni_range = r * TOWER_REACH
			lamp.light_energy = e
			(t[0] as Node3D).scale = Vector3.ONE * k


## 불 묶음을 켜고 끈다. 막 켜질 때는 작은 불에서 자란다.
func _show_fire(n: Node3D, on: bool, size: float) -> void:
	if on and (not n.visible or n.scale.x < size - 0.01):
		if not n.visible:
			n.scale = Vector3.ONE * 0.1
		create_tween().tween_property(n, "scale", Vector3.ONE * size, 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	n.visible = on


## 불 지키기: 붙인 불은 다 살아날 때까지 작다. 실패하면 꺼진다.
func set_vigil(id: String, on: bool, flag := "-") -> void:
	for k: String in _cond_fires:   # 불 이름이 지키는 일의 이름과 같거나(거대 화로), 켜지는 조건이 같다(도관 셋)
		if k == id or str((_cond_fires[k] as Array)[1]) == flag:
			_show_fire((_cond_fires[k] as Array)[0], on, 0.38)


## 빛 웅덩이(g1.3.5): 모든 웅덩이를 판 하나(MultiMesh) — 그리기 호출 1번.
func _build_pools() -> void:
	if _pools.is_empty():
		return
	var fp := Graphics.is_forward_plus()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	mm.mesh = pm
	mm.instance_count = _pools.size()
	for i in _pools.size():
		var v := _pools[i]
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(v.z, 1, v.z)), Vector3(v.x, 0.05, v.y)))
		# 세기 w: 음수 = 뒤틀린 자주, 100 이상 = 청록(자연 발광, w - 100), 나머지 = 호박빛
		var kind := 1.0 if v.w < 0.0 else (2.0 if v.w >= 100.0 else 0.0)
		var gain := absf(v.w) if kind < 2.0 else v.w - 100.0
		if kind == 0.0 and fp:
			gain *= POOL_FP   # 호박빛만(진짜 불빛이 있다) — 청록·자줏빛 웅덩이는 빛 결정·균열의 얼굴이라 그대로
		mm.set_instance_custom_data(i, Color(_vr.randf(), gain, kind, 0))
	var mat := ShaderMaterial.new()
	mat.shader = POOL_SHADER
	# g1.3.81: 고급 그리기에선 진짜 불빛·그림자·간접광이 웅덩이를 만든다 → 그린 호박빛 웅덩이(더하기 주황)는 옅게만(위 gain).
	# 바탕색과 상관없이 더해지는 주황이 흙·돌·나무를 한 색으로 덮던 것(원인 기준서 ①②)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 사람들은 가까이(36m) 있을 때만 움직이고 그린다(멀면 동작 계산도 멈춤).
##
## 할 일 돌려 가며(g1.3.40, 성훈 님 「모션도 이상해」): 한 동작만 끝없이 되풀이하면 기계처럼 보인다 →
## 사람마다 바탕 동작(망치질·이야기·팔짱 …)을 하다가 몇 초마다 쉬기·끄덕임·두리번 같은 다른 동작으로 천천히 넘어갔다 돌아온다.
## 한 번짜리 동작(마시기 등)은 끝나면 바탕으로. 바꾸는 시각은 사람마다 달라 여럿이 한꺼번에 바뀌지 않는다.
var _npc_clock := 0.0   ## 사람들의 시계(초) — 진짜 시각을 쓰면 화면이 느릴 때 도는 아이들이 순간이동한다

func tick_npcs(focus: Vector3) -> void:
	_npc_clock += clampf(get_process_delta_time(), 0.0, 0.1)
	var now := _npc_clock
	_say_clock += clampf(get_process_delta_time(), 0.0, 0.1)
	if hush:
		_hush_end = _say_clock + 3.0   # 이야기가 막 끝난 자리에서 바로 혼잣말로 넘어가지 않는다(g1.3.303)
	_tick_walks(focus, clampf(get_process_delta_time(), 0.0, 0.05))
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var sight: Array[Plane] = cam.get_frustum() if cam != null else ([] as Array[Plane])
	react.see_hero(Vector2(focus.x, focus.z), clampf(get_process_delta_time(), 0.0, 0.1))
	for i in npcs.size():
		var cm := npcs[i]
		var near := _npc_on[i] and cm.position.distance_squared_to(focus) < 36.0 * 36.0 and not (away != "" and _npc_talk[i] == away)
		if near and _loops.has(i):
			_run_loop(i, now)
		if cm.visible != near:
			cm.visible = near
			cm.anim.active = near
		cm.wake(near)
		# 화면 밖이거나 멀리 있는 사람의 치마·몸 기울임은 셈하지 않는다(치마는 한 사람 0.03ms)
		cm.set_detail(near and cm.position.distance_squared_to(focus) < DRAPE_R * DRAPE_R and CharacterModel.in_sight(sight, cm.global_position + Vector3.UP, 3.0))
		if near and not hush and _say_clock >= _hush_end and not _leaving(i) and not marked.has(_npc_talk[i]) and _say_who < 0 and i != _talk_i and not react.scared(i) and not _npc_lines[i].is_empty() and _say_clock >= _npc_say_next[i]:
			var flat := Vector2(cm.position.x - focus.x, cm.position.z - focus.z)
			if flat.length_squared() < SAY_R * SAY_R:
				_start_say(i)
		var routine := _npc_routine[i]
		if near and react.tick(i, Vector2(focus.x, focus.z), now, clampf(get_process_delta_time(), 0.0, 0.05)):
			continue
		if not near or i == _talk_i or i == _talk_back or work.tick(i, clampf(get_process_delta_time(), 0.0, 0.05)) or wells.tick(i, clampf(get_process_delta_time(), 0.0, 0.05)) or rounds.tick(i, clampf(get_process_delta_time(), 0.0, 0.05)) or _stroll(i, clampf(get_process_delta_time(), 0.0, 0.05)) or routine.size() < 2:
			continue
		if _npc_next[i] <= 0.0:
			_npc_next[i] = now + _npc_rng.randf_range(4.0, 12.0)
		if now < _npc_next[i]:
			continue
		var base := routine[0]
		var pick := base
		if cm.current == base:
			pick = routine[1 + _npc_rng.randi() % (routine.size() - 1)]
			if LifeMoves.posture(pick) != LifeMoves.posture(base):   # 자세가 다른 일은 일어서는 동작을 거쳐서만
				if react.stand_for(i, pick):
					continue
				pick = base
		cm.play(pick, 0.6)
		var a := cm.move_of(pick)
		var hold := _npc_rng.randf_range(6.0, 12.0) if pick == base else _npc_rng.randf_range(3.5, 7.0)
		if a.loop_mode == Animation.LOOP_NONE:
			hold = a.length - 0.5   # 한 번짜리 동작은 끝나기 조금 전에 바탕으로
		_npc_next[i] = now + hold
	work.tick_boxes()
	wells.tick_pails()
	var adt := minf(get_process_delta_time(), 0.05)   # 까마귀가 날아가는 거리는 실제 프레임 시간으로
	for an: CampAnimal in animals:
		var near_a := an.position.distance_squared_to(focus) < 36.0 * 36.0
		if an.visible != near_a:
			an.visible = near_a
			an.anim.active = near_a
		if near_a:
			an.tick(adt, focus)
	for fs: Array in _fire_shadows:
		var l: OmniLight3D = fs[1]
		var who := int(fs[2])
		var st: Dictionary = _strolls.get(who, {})
		var fade := 1.0
		if not st.is_empty():   # 자리를 뜬 사람의 그림자 판은 자리에 남지 않는다(걸어 나간 만큼 옅어짐)
			var h: Vector2 = st["home"]
			fade = clampf(1.0 - h.distance_to(Vector2(npcs[who].position.x, npcs[who].position.z)) * 1.6, 0.0, 1.0)
			((fs[0] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("strength", float(fs[3]) * fade)
		elif react.busy(who):
			fade = clampf(1.0 - react.home(who).distance_to(Vector2(npcs[who].position.x, npcs[who].position.z)) * 1.6, 0.0, 1.0)
			((fs[0] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("strength", float(fs[3]) * fade)
		(fs[0] as Node3D).visible = npcs[who].visible and not l.shadow_enabled and fade > 0.0
	_tick_talk_turn(adt)
	_tick_say()


## 불빛 그림자 판(g1.3.86): 큰 불(범위 8.5m·세기 1.2 이상의 따뜻한 빛 — world_view가 그림자를 주는 불과 같은 기준) 곁의
## 사람마다 발밑에서 불 반대쪽으로 길게 눕는 그림자 판 하나. 길이 = 사람 키 × 불까지 거리 ÷ (불 높이 − 사람 키),
## 진하기는 불에서 멀수록 옅게. 앉은 사람은 키 1.0m·폭 0.6m, 선 사람 1.7m·0.45m.
func _build_fire_shadows() -> void:
	if npcs.is_empty():
		return
	var fires: Array[OmniLight3D] = []
	for n: Node in find_children("*", "OmniLight3D", true, false):
		var l := n as OmniLight3D
		var c := l.light_color
		if l.omni_range >= 8.5 and l.light_energy >= 1.2 and c.r > c.b + 0.3:
			fires.append(l)
	if fires.is_empty():
		return
	for i in npcs.size():
		var cm := npcs[i]
		var p := Vector2(cm.global_position.x, cm.global_position.z)
		var best: OmniLight3D = null
		var bd := INF
		for l in fires:
			var d := p.distance_to(Vector2(l.global_position.x, l.global_position.z))
			if d < bd:
				bd = d
				best = l
		if best == null or bd > best.omni_range * 0.75 or bd < 0.3:
			continue
		var low := _npc_head[i] < 1.5
		var h := (1.0 if low else 1.7) * cm.scale.y
		var hl := best.global_position.y
		var length := clampf(h * bd / maxf(hl - h, 0.35), 0.7, 3.2)
		var width := (0.6 if low else 0.45) * cm.scale.x
		var f := Vector2(best.global_position.x, best.global_position.z)
		var dir := (p - f).normalized()
		var pm := PlaneMesh.new()
		pm.size = Vector2(width, length)
		var mat := ShaderMaterial.new()
		mat.shader = FIRE_SHADOW_SHADER
		var strength := 0.7 * clampf(1.25 - bd / (best.omni_range * 0.6), 0.0, 1.0)
		mat.set_shader_parameter("strength", strength)
		mat.render_priority = -1
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var z := Vector3(dir.x, 0.0, dir.y)
		mi.transform = Transform3D(Basis(Vector3(dir.y, 0.0, -dir.x), Vector3.UP, z), Vector3(p.x, 0.035, p.y) + z * (length * 0.5 - 0.12))
		mi.visible = false
		add_child(mi)
		_fire_shadows.append([mi, best, i, strength])


func _start_say(i: int) -> void:
	var lines := _npc_lines[i]
	_say_text = lines[_npc_say_i[i] % lines.size()]
	_npc_say_i[i] = (_npc_say_i[i] + 1) % lines.size()
	_npc_say_next[i] = _say_clock + SAY_AGAIN
	_say_who = i
	_say_t = SAY_SHOW


func _tick_say() -> void:
	if _say_who < 0:
		return
	_say_t -= clampf(get_process_delta_time(), 0.0, 0.1)
	if _say_t <= 0.0 or hush or _leaving(_say_who) or not npcs[_say_who].visible or marked.has(_npc_talk[_say_who]):   # 이야기가 시작되면 하던 혼잣말을 거둔다
		_say_who = -1


## 지금 혼잣말하는 사람(말풍선 Speech가 그린다, g1.3.275). 없으면 빈 사전.
func saying() -> Dictionary:
	if _say_who < 0:
		return {}
	return {"text": _say_text, "name": _npc_name[_say_who], "talk": _npc_talk[_say_who], "head": _head_of(_say_who),
		"a": clampf(_say_t / 0.6, 0.0, 1.0) * clampf((SAY_SHOW - _say_t) / 0.25, 0.0, 1.0)}


func _head_of(i: int) -> Vector3:
	return npcs[i].position + Vector3(0, _npc_head[i], 0)


## 이야기 속 사람(who 키) 또는 말 거는 사람(talk 키)의 머리 자리. 없거나 안 보이면 Vector3.INF.
## 같은 사람이 두 자리에 있으면(문지기: 야영지 문 · 첫 초소, g1.3.353) near에서 가까운 쪽.
func speaker_head(who: String, near: Vector3) -> Vector3:
	var best := Vector3.INF
	for i in npcs.size():
		if (str(_npc_src[i].get("who", "")) == who or _npc_talk[i] == who) and _npc_on[i]:
			var at := _head_of(i)
			if best == Vector3.INF or at.distance_squared_to(near) < best.distance_squared_to(near):
				best = at
	return best


# ------------------------------------------------------------------ 걸어서 옮기는 사람(g1.3.275)

## 지도 데이터 walks = [{on 조건, path [[x, y] …], face, anim, gone}]: 조건이 켜지면 그 길을 걸어가 멈춘다(gone = 가서 사라짐).
## 화면 밖(20m 밖)이면 빨리 가서, 먼저 도착한 내 앞에 갑자기 나타나지 않는다. 지도를 처음 그릴 때와 저장을 불러올 때는 끝자리에 바로 선다.
const WALK_SPEED := 1.75
const WALK_UNSEEN := 9.0
var _hush_end := 0.0
var _walks: Dictionary = {}   ## 사람 번호 → {leg: 끝낸 길 수, todo: 켜진 길 수, pts, k}


func reset_walks() -> void:
	for i: int in _walks:
		var pr := _npc_src[i]
		npcs[i].position = _v3(MapDef.marker_pos(pr))
		npcs[i].rotation.y = -deg_to_rad(float(pr.get("face", 0.0)))
		_npc_routine[i] = PackedStringArray([str(pr.get("anim", "idle"))])
		npcs[i].play(_npc_routine[i][0], 0.0)
	_walks.clear()


func _sync_walks(w: World) -> void:
	for i in npcs.size():
		if not _npc_src[i].has("walks"):
			continue
		var legs: Array = _npc_src[i]["walks"]
		var on := 0
		while on < legs.size() and w.happened(str(legs[on]["on"]), map.id):
			on += 1
		if not _walks.has(i):
			_walks[i] = {"leg": on, "todo": on, "pts": PackedVector2Array(), "k": 0}
			if on > 0:
				_arrive(i, legs[on - 1])
		(_walks[i] as Dictionary)["todo"] = on
		var leg_i := int(_walks[i]["leg"])
		var stop: bool = on > 0 and legs[on - 1].has("halt") and w.happened(str(legs[on - 1]["halt"]), map.id)   # halt = 걷다가 멈추는 조건, still = 멈춘 뒤의 몸짓
		if stop and leg_i >= on and str(_npc_routine[i][0]) != str(legs[on - 1].get("still", "idle")):   # 벌써 다 와 있었다
			_arrive(i, {"path": [[npcs[i].position.x, npcs[i].position.z]], "face": -rad_to_deg(npcs[i].rotation.y), "anim": str(legs[on - 1].get("still", "idle"))})
		_walks[i]["halt"] = stop


## 마지막 길이 「가서 사라짐」이었나.
func _walked_off(i: int) -> bool:
	if not _walks.has(i) or int(_walks[i]["leg"]) == 0:
		return false
	return bool((_npc_src[i]["walks"] as Array)[int(_walks[i]["leg"]) - 1].get("gone", false))


## 떠나는 길에 오른 사람은 머물 때 하던 혼잣말을 하지 않는다(g1.3.292, 우리에서 나온 사람).
func _leaving(i: int) -> bool:
	if not _walks.has(i) or int(_walks[i]["todo"]) == 0:
		return false
	return bool((_npc_src[i]["walks"] as Array)[int(_walks[i]["todo"]) - 1].get("gone", false))


func _arrive(i: int, leg: Dictionary) -> void:
	var path: Array = leg["path"]
	var end: Array = path[path.size() - 1]
	npcs[i].position = _v3(Vector2(float(end[0]), float(end[1])))
	npcs[i].rotation.y = -deg_to_rad(float(leg.get("face", 0.0)))
	var a := str(leg.get("anim", "idle"))
	_npc_routine[i] = PackedStringArray([a])
	npcs[i].play(a, 0.3)
	_npc_head[i] = (1.3 if a.begins_with("sit") or a.begins_with("kneel") else 2.0) * float(_npc_src[i].get("size", 1.0))
	if bool(leg.get("gone", false)):
		_npc_on[i] = false


## 제자리를 떠나 조금 걷는 사람: 서 있는 사람 셋에 하나쯤은 가까운 빈자리까지 걸어갔다가 돌아온다(모두가 박힌 듯 서 있지 않게).
## 말을 걸 수 있는 사람·이야기로 움직이는 사람·불빛 그림자가 깔린 사람은 빼 둔다.
const DRAPE_R := 22.0          ## 이 안의 사람만 치마·외투 자락을 움직인다(m, 화면 끝까지 약 18m)
const STROLL_SHARE := 45       ## 백에 몇
const STROLL_OUT := 1.0        ## 제 몸이 선 칸은 길 격자에서 막혀 있어, 이만큼 나온 자리부터 길을 살핀다(m)
const STROLL_FAR := [6.5, 5.0, 3.6]   ## 이만큼(m) 떨어진 빈자리를 먼 것부터 찾는다
var _strolls: Dictionary = {}  ## 사람 번호 → {home, to, yaw, out, next, v}(빈 표 = 안 걷는 사람)


func _stroll_plan(i: int) -> Dictionary:
	var pr := _npc_src[i]
	var n := LifeMoves.seed_of(pr)
	if nav == null or n % 100 >= STROLL_SHARE or not str(pr.get("anim", "idle")) in ["idle", "look_around", "fold_arms", "talk", "tired"]:
		return {}
	for key: String in ["talk", "after", "until", "group", "loop", "walks", "who", "set", "hold", "carry", "rounds", "water"]:
		if str(pr.get(key, "")) != "":
			return {}
	var home := Vector2(npcs[i].position.x, npcs[i].position.z)
	for far: float in STROLL_FAR:
		for k in 8:
			var way := Vector2.from_angle(float((k * 3 + n) % 8) * PI * 0.25)
			var to := home + way * far
			if not nav.line_clear(home + way * STROLL_OUT, to):
				continue
			var free := true
			for j in npcs.size():
				if j != i and Geometry2D.get_closest_point_to_segment(Vector2(npcs[j].position.x, npcs[j].position.z), home, to).distance_to(
						Vector2(npcs[j].position.x, npcs[j].position.z)) < 1.1:
					free = false
					break
			for other: Dictionary in _strolls.values():   # 두 사람이 같은 자리로 가지 않게
				if not other.is_empty() and (other["to"] as Vector2).distance_to(to) < 1.4:
					free = false
			if free:
				return {"home": home, "to": to, "yaw": npcs[i].rotation.y, "out": false, "going": false, "v": 0.0,
					"next": _npc_clock + 2.0 + float(n % 90) * 0.1}
	return {}


## 걷는 중이면 true(하던 일 돌리기를 쉰다).
func _stroll(i: int, dt: float) -> bool:
	if not _strolls.has(i):
		_strolls[i] = _stroll_plan(i)
	var st: Dictionary = _strolls[i]
	if st.is_empty():
		return false
	var cm := npcs[i]
	var now := _npc_clock
	if not bool(st["going"]):
		if now < float(st["next"]) or _say_who == i:
			return false
		st["going"] = true
	var goal: Vector2 = st["home"] if bool(st["out"]) else st["to"]
	var at := Vector2(cm.position.x, cm.position.z)
	var left := at.distance_to(goal)
	var who := LifeMoves.kind(_npc_src[i])
	var top := float({"old": 0.62, "hurt": 0.6, "big": 0.95, "child": 1.4}.get(who, 1.1)) * (0.88 + 0.06 * float(LifeMoves.seed_of(_npc_src[i]) % 5))
	var there := left <= 0.06
	var yaw := float(st["yaw"]) if there else -(goal - at).angle()   # 제자리에 돌아오면 보던 쪽으로, 발을 옮기며 돈다
	var off := absf(angle_difference(cm.rotation.y, yaw))
	cm.rotation.y = rotate_toward(cm.rotation.y, yaw, dt * minf(3.0, 0.6 + off * 4.0))
	# 돌아서는 동안은 거의 제자리, 끝에 다가가면 늦춘다
	st["v"] = move_toward(float(st["v"]), minf(top * clampf(1.3 - off, 0.25, 1.0), maxf(left * 1.8, 0.3)), dt * 1.8)
	var v := float(st["v"])
	cm.position = _v3(at.move_toward(goal, v * dt))
	var g := LifeMoves.gait(who, LifeMoves.seed_of(_npc_src[i]), maxf(v, 0.3) / cm.scale.x, cm.current)
	cm.play_gait(g[0], 0.35, g[1], 0.0, CharacterModel.stride(cm.current) > 0.0)
	cm.pace(g[1])
	if there and (not bool(st["out"]) or off < 0.05):
		st["going"] = false
		st["out"] = not bool(st["out"])
		st["v"] = 0.0
		st["next"] = now + _npc_rng.randf_range(7.0, 18.0)
		var routine := _npc_routine[i]
		cm.play(routine[0], 0.4)
		_npc_next[i] = now + _npc_rng.randf_range(2.0, 6.0)
	return true


## 길을 나서기 전: wait초 기다렸다가, 앉거나 꿇은 사람은 일어서는 동작부터 한다(여럿이 한꺼번에 움직이지 않게).
func _risen(i: int, st: Dictionary, wait: float, focus: Vector3, dt: float) -> bool:
	if not st.has("rise"):
		st["rise"] = {"wait": wait, "up": "", "begun": false, "t": 0.0}
	var r: Dictionary = st["rise"]
	r["wait"] = float(r["wait"]) - dt
	if float(r["wait"]) > 0.0:
		return false
	if str(r["up"]) == "":
		var pose := LifeMoves.posture(npcs[i].current)
		if NpcReact.UP.has(pose) and npcs[i].position.distance_squared_to(focus) < 24.0 * 24.0:
			r["up"] = react.rise_of(i, pose)
		else:
			r["up"] = "-"
	if str(r["up"]) != "-" and not react.rise(i, r, dt):
		return false
	st.erase("rise")
	return true


func _tick_walks(focus: Vector3, dt: float) -> void:
	for i: int in _walks:
		var st: Dictionary = _walks[i]
		if int(st["leg"]) >= int(st["todo"]) or not _npc_on[i]:
			continue
		var leg: Dictionary = (_npc_src[i]["walks"] as Array)[st["leg"]]
		var cm := npcs[i]
		var pts: PackedVector2Array = st["pts"]
		if pts.is_empty():
			if not _risen(i, st, float(leg.get("wait", 0.0)), focus, dt):
				continue
			for q: Array in leg["path"]:
				pts.append(Vector2(float(q[0]), float(q[1])))
			st["pts"] = pts
			st["k"] = 0
			var g := LifeMoves.gait(LifeMoves.kind(_npc_src[i]), LifeMoves.seed_of(_npc_src[i]), WALK_SPEED / cm.scale.x, "")
			cm.play(g[0], 0.3, g[1])
			_npc_head[i] = 2.0 * float(_npc_src[i].get("size", 1.0))
			_npc_routine[i] = PackedStringArray([g[0]])
		var at := Vector2(cm.position.x, cm.position.z)
		if bool(st.get("halt", false)):   # 걷다가 그 자리에서 멈춘다(5막의 밤, 등의 매듭을 끊었을 때)
			st["pts"] = PackedVector2Array()
			st["leg"] = int(st["leg"]) + 1
			_arrive(i, {"path": [[at.x, at.y]], "face": -rad_to_deg(cm.rotation.y), "anim": str(leg.get("still", "idle"))})
			continue
		var goal := pts[int(st["k"])]
		var seen := cm.position.distance_squared_to(focus) < 20.0 * 20.0
		var move := (WALK_SPEED if seen else WALK_UNSEEN) * dt
		if at.distance_to(goal) <= move:
			cm.position = _v3(goal)
			st["k"] = int(st["k"]) + 1
			if int(st["k"]) >= pts.size():
				st["pts"] = PackedVector2Array()
				st["leg"] = int(st["leg"]) + 1
				_arrive(i, leg)
			continue
		var dir := (goal - at).normalized()
		cm.position = _v3(at + dir * move)
		cm.rotation.y = lerp_angle(cm.rotation.y, -dir.angle(), minf(dt * 7.0, 1.0))


## 들어갈 수 있는 집(g1.3.44, 성훈 님 12-16 「건물 안으로 들어가면 천장이 엄청 옅어지고 내부가 훤히 보이게」):
## 모델 → 집 안 발자국(모델 좌표 x, z — 문턱 조금 포함). 주인공이 안에 들면 이 집의 지붕 재질(roof_*)만 거의 다 지우고
## (가림 디더 반지름을 집 전체로) 벽의 가림 구멍도 넓힌다. 나오면 되돌린다. 재질은 집마다 사본(다른 집 지붕은 그대로).
## 새 셰이더 없음 — 원래 쓰던 가림 셰이더(occlude.gdshaderinc)의 값만 바꾼다.
const ENTERABLE := {"camp_lodge": Rect2(-4.25, -2.05, 8.5, 4.45), "archive_hut": Rect2(-2.25, -1.85, 4.5, 4.05)}
const ROOF_FADE_RADIUS := 30.0
const ROOF_FADE_STRENGTH := 1.0   ## 다 들어오면 지붕을 남김없이(점무늬가 남지 않게)
const WALL_FADE_RADIUS := 6.0   ## 집 안이면 카메라 쪽 벽을 넓게(점무늬 띠가 집 밖으로 밀려나게)
var _houses: Array[Dictionary] = []


## 뜰 한가운데 큰 탑(g1.3.200): 뒤로 돌아가면 싸움터 전체가 탑에 가렸다 — 이 모델만 플레이어 둘레를 넓게(m) 뚫는다. 대성당 문틀은 바로 안쪽에 사람들이 모인다.
const WIDE_FADE := {"ab_lamptower": 9.0, "hd_beacon": 9.0, "ms_fold_gate": 9.0}


func _wide_fade(n: Node3D, radius: float) -> void:
	var mine_of := {}
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var occ := kit.occ_variant(mi.get_active_material(i))
			if not occ is ShaderMaterial:
				continue
			var mine: ShaderMaterial = mine_of.get(occ)
			if mine == null:
				mine = (occ as ShaderMaterial).duplicate() as ShaderMaterial
				mine.set_shader_parameter("occ_radius", radius)
				mine.set_shader_parameter("occ_soft", radius * 0.35)
				mine.set_shader_parameter("occ_strength", 0.94)
				mine_of[occ] = mine
			mi.set_surface_override_material(i, mine)


func _register_house(n: Node3D, model: String, at: Vector2, yaw: float) -> void:
	var roof: Array[ShaderMaterial] = []
	var walls: Array[ShaderMaterial] = []
	var mine_of := {}
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null:
				continue
			var occ := kit.occ_variant(src)
			if not occ is ShaderMaterial:
				continue
			var mine: ShaderMaterial = mine_of.get(occ)
			if mine == null:
				mine = (occ as ShaderMaterial).duplicate() as ShaderMaterial
				mine_of[occ] = mine
				if src.resource_name.begins_with("roof_") or occ.resource_name.begins_with("roof_"):
					roof.append(mine)
				else:
					walls.append(mine)
			mi.set_surface_override_material(i, mine)
	# 집 안 촛불 빛(불빛 없이 바닥 빛 웅덩이만 — 지붕이 걷히면 안이 어둡지 않게)
	var inner: Rect2 = ENTERABLE[model]
	var ic := inner.get_center()
	var cw := at + Vector2(ic.x * cos(yaw) + ic.y * sin(yaw), -ic.x * sin(yaw) + ic.y * cos(yaw))
	_pools.append(Vector4(cw.x, cw.y, minf(inner.size.x, inner.size.y) * 0.9, 0.55))
	_houses.append({"at": at, "yaw": yaw, "rect": inner, "roof": roof, "walls": walls, "f": 0.0,
		"proxy": n.get_node_or_null("ShadowProxy")})


## 주인공이 어느 집 안에 있나 보고 지붕을 옅게 / 되돌린다(약 0.4초에 걸쳐).
func tick_houses(focus: Vector3, delta: float) -> void:
	var p := Vector2(focus.x, focus.z)
	for h: Dictionary in _houses:
		var d: Vector2 = p - (h["at"] as Vector2)
		var yaw := float(h["yaw"])
		var local := Vector2(d.x * cos(yaw) - d.y * sin(yaw), d.x * sin(yaw) + d.y * cos(yaw))
		var goal := 1.0 if (h["rect"] as Rect2).has_point(local) else 0.0
		var f0 := float(h["f"])
		var f := move_toward(f0, goal, delta * 2.5)
		if f == f0:
			continue
		h["f"] = f
		var k := smoothstep(0.0, 1.0, f)
		for m: ShaderMaterial in h["roof"]:
			m.set_shader_parameter(&"occ_radius", lerpf(1.9, ROOF_FADE_RADIUS, k))
			m.set_shader_parameter(&"occ_strength", lerpf(0.82, ROOF_FADE_STRENGTH, k))
			m.set_shader_parameter(&"occ_depth", 40.0 * k)   # 플레이어보다 뒤쪽 지붕(외쪽 지붕 낮은 쪽)도
		for m: ShaderMaterial in h["walls"]:
			m.set_shader_parameter(&"occ_radius", lerpf(1.9, WALL_FADE_RADIUS, k))
			m.set_shader_parameter(&"occ_strength", lerpf(0.82, 1.0, k))
		var proxy: Node3D = h["proxy"]
		if proxy != null:
			proxy.visible = f < 0.5   # 지붕이 걷히면 지붕 그림자(상자 대역)도 걷는다 — 집 안에 화톳불 빛이 든다


## 주인공이 집 안에 있나(시험·화면 확인용).
func house_fade() -> float:
	var best := 0.0
	for h: Dictionary in _houses:
		best = maxf(best, float(h["f"]))
	return best


## 그림자 대역: 건물(1만 삼각형 안팎)은 그림자 그리기에 상자 하나(12 삼각형)를 대신 쓴다.
## 해가 높아(62°) 그림자가 짧아서 모양 차이가 거의 안 보이고, 야영지 시작 화면 그리기 비용이 가장 컸던 그림자를 줄인다.
## 값 = 모델 상자 대비 (가로, 높이, 앞뒤) 비율 — 맞배지붕은 위가 좁아서 높이를 낮춘다.
const SHADOW_PROXY := {"camp_lodge": Vector3(0.96, 0.82, 0.92), "archive_hut": Vector3(0.94, 0.85, 0.92),
	"smithy": Vector3(0.96, 0.9, 0.9), "merchant_wagon": Vector3(0.9, 0.85, 0.85)}

func _shadow_proxy(n: Node3D, model: String) -> void:
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bb := kit.aabb(model)
	var k: Vector3 = SHADOW_PROXY[model]
	var box := MeshInstance3D.new()
	box.mesh = _box(bb.size * k)
	box.position = bb.get_center() - Vector3(0, bb.size.y * (1.0 - k.y) * 0.5, 0)
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	box.name = "ShadowProxy"
	n.add_child(box)


## 불을 품은 소품: 룬 횃불(야영지 한가운데 큰 불) · 모닥불 · 대장간 화덕. 불빛은 야영지 전체에 4개 이내로 둔다
## (호환 렌더러는 불빛 하나마다 닿는 물체를 한 번 더 그린다 — 창·등불 통로는 빛나는 재질만).
func _prop_light(model: String, pr: Dictionary, at: Vector2, yaw: float) -> void:
	var root := Node3D.new()
	root.position = _v3(at)
	root.rotation.y = yaw   # 아래 불빛·불·티끌 자리는 모델 기준(root가 이미 돈다). 웅덩이(_pools)만 지도 좌표라 돌려서 더한다
	if model == "camp_hearth" and bool(pr.get("fire", false)):
		# 잿불 화톳불(룬 횃불): 장작 원뿔 둘레로 큰 불 혀 + 위로 날리는 불티 + 옅은 연기. 빛은 어른 키 위(1.9m) —
		# 땅에 가까워 둘레(광장)는 밝고 담 쪽으로 갈수록 어두워진다(불빛 밖은 어둠)
		root.add_child(_flame(Vector3(0, 0.45, 0), 0.75, 2.7))   # 장작 원뿔(1.1m) 위로 솟게 — 불 밑은 재 위
		root.add_child(_embers(Vector3(0, 0.8, 0), 0.5, 36, 3.2))
		root.add_child(_smoke(Vector3(0, 2.3, 0), 0.5, 7))
		_light(root, Vector3(0, 1.9, 0), Color(1.0, 0.57, 0.27), 2.2, 13.0, true)
		root.get_child(root.get_child_count() - 1).set_meta("camp_hearth", true)   # 야영지 빛 단계가 넓히는 불빛(WorldView)
		# g1.3.77 룬 핵 화톳불: 받침 금빛 회로·갈퀴 조각 둘레에 떠오르는 금빛 티끌(불티와 다른 느린 빛)
		root.add_child(_motes(Vector3(0, 1.3, 0), 2.3, 9, RUNE_GOLD))
	elif model == "fire_pit" and bool(pr.get("fire", false)):
		root.add_child(_pit_bed(float(pr.get("w", 1.6)), 0.0))
		root.add_child(_flame(Vector3(0, 0.15, 0), 0.45, 1.3))
		root.add_child(_embers(Vector3(0, 0.35, 0), 0.25, 12, 1.8))
		_light(root, Vector3(0, 1.8, 0), Color(1.0, 0.58, 0.28), 1.6, 9.0, true)
	elif model == "lv_torch":
		# 징발군의 횃불: 제 등은 모두 꺼졌으므로 진영에서 빛나는 것은 이 불뿐이다
		root.add_child(_flame(Vector3(0, 1.72, 0), 0.24, 0.85))
		root.add_child(_embers(Vector3(0, 1.95, 0), 0.14, 8, 1.6))
		_light(root, Vector3(0, 2.3, 0), Color(1.0, 0.56, 0.26), 1.7, 10.5, true)
	elif model in ["wk_crush", "wk_engrave", "wk_rig", "wk_counter"]:
		# 파수병이 팔백 년째 갈아 끼우는 작업등: 일하는 자리만 밝다
		_light(root, Vector3(0, 3.0, 2.0), Color(1.0, 0.72, 0.42), 2.2, 10.0, false)
	elif model == "uv_shack":
		_light(root, Vector3(0.9, 1.75, 1.6), Color(1.0, 0.68, 0.36), 2.4, 10.5, true)   # 움집 처마에 건 등
	elif model == "wk_refine":
		# 룬 공방의 도가니: 태양 룬이 끊긴 지 팔백 년인데 속은 아직 식지 않았다
		root.add_child(_embers(Vector3(0, 3.0, 0), 0.5, 10, 1.2))
		_light(root, Vector3(0, 2.4, 2.4), Color(1.0, 0.55, 0.24), 1.9, 10.0, true)
	elif model == "ember_slab":
		# 바닥 화로(12-23, 그림 R03): 고대 검은 돌 고리 안 불씨. 빛이 낮아 둘레 돌바닥의 결과 틈에 긴 그늘이 진다
		root.add_child(_pit_bed(2.1, -0.16))
		root.add_child(_flame(Vector3(0, 0.2, 0), 0.42, 1.15))
		root.add_child(_embers(Vector3(0, 0.5, 0), 0.4, 8, 1.6))
		_light(root, Vector3(0, 1.7, 0), Color(1.0, 0.55, 0.24), 2.1, 11.5, true)
	elif model == "mono_hearth":
		# 기둥 발치의 불 돌(그림 R03): 통돌에 판 자리에 불씨. 낮은 빛이 기둥의 깨진 면을 아래에서 훑는다
		root.add_child(_pit_bed(1.15, 0.36))
		root.add_child(_flame(Vector3(0, 0.6, 0), 0.4, 1.15))
		root.add_child(_embers(Vector3(0, 0.95, 0), 0.3, 8, 1.6))
		_light(root, Vector3(0, 2.1, 0.3), Color(1.0, 0.55, 0.24), 1.9, 10.5, true)
	elif model == "smithy" and bool(pr.get("forge", false)):
		root.add_child(_flame(Vector3(-1.15, 0.88, -0.95), 0.2, 0.42, "forge", "campfire"))
		root.add_child(_embers(Vector3(-1.15, 1.1, -0.95), 0.18, 10, 1.4, "forge"))
		_light(root, Vector3(-1.15, 1.4, -0.2), Color(1.0, 0.45, 0.15), 1.5, 7.0, true)
		root.add_child(_smoke(Vector3(-1.15, 5.15, -1.0), 0.3, 5))   # g1.3.77 지붕 위로 높인 굴뚝
		var rs := Basis(Vector3.UP, yaw)
		var anvil := rs * Vector3(0.55, 0, 0.6)
		_pools.append(Vector4(at.x + anvil.x, at.y + anvil.z, 2.6, 0.8))   # 모루 둘레 쇳물빛
		var core_at := rs * Vector3(-1.95, 0, 2.25)
		_pools.append(Vector4(at.x + core_at.x, at.y + core_at.z, 1.4, 0.75))   # 받침 위 룬 핵 조각
	elif model == "camp_lodge":
		# 숙소 2판(g1.3.77): 처마 등 둘(빛나는 재질) 밑 빛 웅덩이 + 문 앞 불빛 하나 + 동쪽 굴뚝 연기
		var rl := Basis(Vector3.UP, yaw)
		for lx: float in [1.3, -3.4]:
			var q := rl * Vector3(lx, 0, 2.8)
			_pools.append(Vector4(at.x + q.x, at.y + q.z, 2.3, 0.75))
		# g1.3.90 창빛이 땅에 번짐(시안 b02): 앞 창 둘(x 2.5 · -2.1) + 동쪽 박공 창 — 불빛 수를 쓰지 않는 그린 웅덩이.
		# 창 밑엔 진짜 불빛이 없으니 고급 그리기의 웅덩이 낮춤(POOL_FP)을 되돌려 같은 세기로
		var wg := 0.5 / POOL_FP if Graphics.is_forward_plus() else 0.5
		for wq: Vector3 in [Vector3(2.5, 1.5, 3.2), Vector3(-2.12, 1.5, 3.2), Vector3(5.5, 1.4, 0.92)]:
			var q6 := rl * Vector3(wq.x, 0, wq.z)
			_pools.append(Vector4(at.x + q6.x, at.y + q6.z, wq.y, wg))
		_light(root, Vector3(1.3, 1.95, 3.0), Color(1.0, 0.6, 0.3), 0.8, 6.0, true)
		root.add_child(_smoke(Vector3(4.92, 5.3, -1.0), 0.3, 5))
	elif model == "archive_hut":
		# 기록실 2판: 비석 앞 삼발이의 청록 결정 렌즈(작은 빛) · 창턱 촛불 · 처마 등 밑 웅덩이
		var ra := Basis(Vector3.UP, yaw)
		_light(root, Vector3(1.2, 1.35, 3.55), RUNE_TEAL, 0.55, 4.5, false)
		root.add_child(_motes(Vector3(1.2, 1.3, 3.55), 0.5, 4, RUNE_TEAL))
		for pp: Vector4 in [Vector4(1.2, 3.6, 1.7, 100.6), Vector4(1.3, 2.9, 1.8, 0.6), Vector4(-1.05, 2.7, 2.0, 0.7)]:
			var q2 := ra * Vector3(pp.x, 0, pp.y)
			_pools.append(Vector4(at.x + q2.x, at.y + q2.z, pp.z, pp.w))
	elif model == "merchant_tent":
		# 가면 쓴 행상인의 천막(바이블 3-4 「기묘한 방울 소리, 심연에서 온 물건」): 앞 기둥 등불 + 판매대 병들의 청록·자줏빛
		var rm := Basis(Vector3.UP, yaw)
		_light(root, Vector3(1.8, 2.0, 1.45), Color(1.0, 0.6, 0.3), 1.0, 6.5, true)
		# 판매대 병빛이 덮개 밑 행상인의 뼈 가면을 아래에서 비춤(덮개 그늘에 가려 사람이 안 읽혔음, g1.3.77 캡처)
		_light(root, Vector3(0, 1.25, 0.3), Color(0.5, 0.85, 0.82), 0.5, 2.8, false)
		root.add_child(_motes(Vector3(0, 1.15, 0.55), 0.9, 4, TWIST))
		for pp2: Vector4 in [Vector4(0, 1.2, 2.6, 0.8), Vector4(0, 0.55, 1.4, 100.5), Vector4(1.8, 1.45, 1.6, 0.6)]:
			var q3 := rm * Vector3(pp2.x, 0, pp2.y)
			_pools.append(Vector4(at.x + q3.x, at.y + q3.z, pp2.z, pp2.w))
	elif model == "pilgrim_shrine":
		# 순례자의 문 제단: 초 무리 불빛(작게, 깜빡임) + 웅덩이
		var rp := Basis(Vector3.UP, yaw)
		_light(root, Vector3(0, 1.25, 0.5), Color(1.0, 0.68, 0.36), 0.7, 4.5, true)
		var q4 := rp * Vector3(0, 0, 0.6)
		_pools.append(Vector4(at.x + q4.x, at.y + q4.z, 2.0, 0.9))
	elif model == "fort_tower":
		var rt := Basis(Vector3.UP, yaw)
		var q5 := rt * Vector3(1.65, 0, 1.65)
		_pools.append(Vector4(at.x + q5.x, at.y + q5.z, 2.0, 0.6))   # 처마에 매단 등 밑
	elif model == "rt_ring_gate":
		# 룬 고리 문: 안쪽 합금 고리가 천천히 돌고(룬 글자 금빛), 가운데에 룬 핵이 떠서 돈다. 금빛 불빛 하나(그림자 없음)
		var inner := kit.instance("rt_ring_inner")
		inner.position = Vector3(0, 3.35, 0)
		root.add_child(inner)
		_spin.append([inner, 0, 0.0, 3.35])
		var core := kit.instance("rt_core")
		core.position = Vector3(0, 3.35, 0)
		core.scale = Vector3.ONE * 0.9
		root.add_child(core)
		_spin.append([core, 1, 0.7, 3.35])
		_light(root, Vector3(0, 3.35, 0.6), RUNE_GOLD, 1.5, 10.0, false)
		root.add_child(_motes(Vector3(0, 2.6, 0), 2.6, 10, RUNE_GOLD))
		_pools.append(Vector4(at.x, at.y, 4.5, 0.9))
	elif model == "rt_shard":
		_pools.append(Vector4(at.x, at.y, 3.6, 0.7))   # 밑동 회로 홈 빛이 흙에 번짐(불빛 없이)
	elif model in ["crystal_cluster_a", "crystal_cluster_b"]:
		var big := model == "crystal_cluster_a"
		_light(root, Vector3(0, 1.3 if big else 0.8, 0), RUNE_TEAL, 0.9 if big else 0.55, 6.5 if big else 4.5, false)
		root.add_child(_motes(Vector3(0, 1.0, 0), 1.6 if big else 1.0, 8 if big else 5, RUNE_TEAL))
	elif model in ["wd_crystal", "wd_crystal_cloth"]:
		var bare := model == "wd_crystal"   # 천을 덮은 결정은 밑으로만 빛이 샌다
		_light(root, Vector3(0, 1.3 if bare else 0.3, 0), RUNE_TEAL, 0.9 if bare else 0.35, 6.5 if bare else 3.0, false)
		root.add_child(_motes(Vector3(0, 1.0, 0), 1.4, 6 if bare else 2, RUNE_TEAL))
	elif model == "gl_biglamp":
		_light(root, Vector3(0, 3.0, 2.4), Color(1.0, 0.7, 0.38), 3.2, 26.0, true)
	elif model in ["gl_hut", "gl_stall"]:
		_light(root, Vector3(1.0, 1.5, 1.7), Color(1.0, 0.68, 0.36), 0.8, 7.0, true)   # 창과 상 위의 등
	elif model == "kp_last":
		_light(root, Vector3(0, 1.75, 0), Color(1.0, 0.66, 0.34), 1.5, 11.0, true)
	elif model == "kp_basin":
		_light(root, Vector3(0, 0.9, 0), Color(1.0, 0.45, 0.2), 0.7, 6.0, true)
	elif model in ["cg_tent", "tb_king"]:
		_light(root, Vector3(0.8, 0.8, 0.9), Color(1.0, 0.7, 0.36), 0.7, 6.5, true)   # 바닥에 내려놓은 등 하나
	elif model in ["em_house", "er_lit_a", "er_lit_b", "em_fire"]:
		_light(root, {"em_house": Vector3(0.95, 2.1, 1.0), "er_lit_a": Vector3(-1.35, 2.1, 1.3), "er_lit_b": Vector3(0.35, 2.2, 1.3)}.get(model, Vector3(0, 0.9, 0.3)), Color(1.0, 0.68, 0.36), 1.0, 9.0, true)   # 문 위에 켜진 등
	elif model == "em_window":
		_light(root, Vector3(0, 2.6, 2.4), Color(1.0, 0.74, 0.42), 1.3, 13.0, true)
	elif model == "em_swallow":
		_light(root, Vector3(0, 1.9, 0.6), Color(1.0, 0.5, 0.22), 0.9, 9.0, true)
	elif model in OWN_LIT:
		_light(root, OWN_LIT[model][0], Color(1.0, 0.68, 0.36), OWN_LIT[model][1], OWN_LIT[model][2], true)
	elif model == "sl_seal":
		_light(root, Vector3(0, 1.6, 0), Color(1.0, 0.72, 0.42), 0.8, 11.0, true)
		seal_door = SEAL_DOOR.new()
		root.add_child(seal_door)
		seal_door.setup(kit)
	elif model == "fy_furnace":
		_light(root, Vector3(0, 1.0, 3.2), Color(1.0, 0.46, 0.18), 1.0, 8.0, true)
	elif model == "gl_conduits":
		_light(root, Vector3(1.0, 2.8, 0.9), RUNE_GOLD, 0.8, 7.0, false)
	elif model == "gl_signal":
		_light(root, Vector3(0, 4.6, 1.2), Color(0.62, 0.95, 0.35), 0.9, 9.0, false)
	elif model == "wd_leak":
		_light(root, Vector3(0, 0.6, 0), RUNE_TEAL, 0.6, 5.5, false)   # 갈라진 땅 틈으로 도관의 빛이 샌다
		root.add_child(_motes(Vector3(0, 0.6, 0), 1.8, 5, RUNE_TEAL))
	elif model == "cave_pool":
		# 지하 샘(g1.3.126, 시안 c04·g02): 물 밑 청록 빛 + 물 위 떠도는 빛 홀씨. 웅덩이(바닥 청록)는 지도 데이터 pool
		_light(root, Vector3(0, 1.2, 0), RUNE_TEAL, 1.1, 13.0, false)
		root.add_child(_motes(Vector3(0, 0.8, 0), 5.0, 14, RUNE_TEAL))
	elif model in ["big_shroom_a", "big_shroom_b"]:
		# 큰 빛 버섯(시안 g01): 갓 아래 주름이 빛남(shroom.gdshader) — 둘레 바닥·뿌리를 청록으로 물들인다
		_light(root, Vector3(0, 2.4, 0), RUNE_TEAL, 0.8 if model == "big_shroom_a" else 0.55, 8.0, false)
		root.add_child(_motes(Vector3(0, 1.6, 0), 2.2, 8, RUNE_TEAL))
		_pools.append(Vector4(at.x, at.y, 4.0, 100.5))
	elif model == "scaffold":
		# 사람이 고대 벽에 덧댄 발판(지하 컨셉 기준서 2장 대표 장면): 위층 끝에 매단 등 — 사람 불(빛 넷 ④)
		_light(root, Vector3(-1.9, 4.2, 0.5), Color(1.0, 0.6, 0.3), 0.9, 7.5, true)
		var rsc := Basis(Vector3.UP, yaw) * Vector3(-1.9, 0, 0.9)
		_pools.append(Vector4(at.x + rsc.x, at.y + rsc.z, 2.2, 0.7))
	elif model == "great_conduit":
		# 고대 도관(기준서 2장 「도관 = 혈관처럼 맥동」): 등줄기 금빛 홈의 약한 빛
		_light(root, Vector3(0, 1.8, 0), RUNE_GOLD, 0.55, 7.0, false)
		root.add_child(_motes(Vector3(0, 1.4, 0), 2.6, 6, RUNE_GOLD))
	elif model == "rt_core" and map.theme == "under":
		_light(root, Vector3(0, 1.6, 0), RUNE_GOLD, 0.9, 8.0, false)
		root.add_child(_motes(Vector3(0, 1.4, 0), 1.6, 8, RUNE_GOLD))
		_pools.append(Vector4(at.x, at.y, 3.0, 0.8))
	elif model == "glow_shrooms":
		_light(root, Vector3(0, 0.7, 0), RUNE_TEAL, 0.45, 4.0, false)
		root.add_child(_motes(Vector3(0, 0.6, 0), 1.4, 7, RUNE_TEAL))
	elif model == "rift_crack":
		# 땅에 벌어진 작은 균열(g1.3.62): 아래에서 스며 오르는 자줏빛 + 떠오르는 빛 홀씨. 봉인됐으면 위에 금빛 룬 고리가 떠서 돈다
		_light(root, Vector3(0, 0.6, 0), TWIST, 1.3, 8.0, false)
		root.add_child(_motes(Vector3(0, 0.4, 0), 2.6, 14, TWIST))
		var cw := float(pr.get("w", -1.0))
		_rift_flames(root, 0.0, cw / kit.aabb("rift_crack").size.x if cw > 0.0 else 1.0)
		_pools.append(Vector4(at.x, at.y, 5.0, -1.2))
		if bool(pr.get("sealed", false)):
			_seal_ring(root, 2.3, 0.75)
	elif model in ["twist_spike", "twist_spike_b"]:
		_pools.append(Vector4(at.x, at.y, 2.2 if model == "twist_spike" else 1.5, -0.8))
	elif model == "ore_vein":
		_pools.append(Vector4(at.x, at.y, 2.2, 100.7))
	elif model == "vault_door":
		# 봉인 문(룬 공방 입구): 문 구멍(어둠)에 세로로 선 금빛 룬 고리가 천천히 돌며 막고 있다 — 검은 판으로만 읽히던 것(g1.3.62)
		# 문틀은 모델에서 뒤로 14° 기울었다(world_kit.make_vault_door) — 고리도 같은 기울기, 구멍 가운데(높이 약 2.25m) 바로 앞
		var seal := kit.instance("rt_ring_inner")
		seal.position = Vector3(0, 2.25, 0.05)
		seal.rotation = Vector3(-deg_to_rad(14.0), 0, 0)
		seal.scale = Vector3.ONE * 0.78
		root.add_child(seal)
		_spin.append([seal, 0, 0.0, 2.25])
		root.add_child(_motes(Vector3(0, 1.4, 1.0), 2.0, 10, RUNE_GOLD))
		_light(root, Vector3(0, 2.2, 1.6), RUNE_GOLD, 1.6, 9.0, false)
		var fw := Vector2(sin(yaw), cos(yaw))
		_pools.append(Vector4(at.x + fw.x * 2.4, at.y + fw.y * 2.4, 3.6, 0.9))
	elif model == "mine_entrance":
		# 무너진 광산 입구: 앞 버팀목 기둥 둘(모델 x ±1.45, 앞면 z 0.15 — world_kit.make_mine_entrance)에 박은 횃불 — 안쪽은 어둠.
		# (g1.3.77까지는 불 없는 빛만 허공에 있었음)
		for sx: float in [-1.0, 1.0]:
			_wall_torch(root, Vector3(sx * 1.45, 1.85, 0.27), sx * 0.25)
		_light(root, Vector3(0, 2.3, 1.1), Color(1.0, 0.6, 0.3), 1.4, 9.0, true)
		var fw2 := Vector2(sin(yaw), cos(yaw))
		_pools.append(Vector4(at.x + fw2.x * 3.4, at.y + fw2.y * 3.4, 3.4, 0.9))
	if root.get_child_count() > 0:
		add_child(root)
	else:
		root.free()


## 룬 공학 유적의 도는 고리·떠 있는 핵(g1.3.59). WorldView.render가 매 프레임 부른다.
func tick_props(delta: float) -> void:
	if _spin.is_empty():
		return
	_spin_t += delta
	for s: Array in _spin:
		var n := s[0] as Node3D
		if int(s[1]) == 0:
			n.rotation.z += delta * 0.22
		else:
			var ph := float(s[2])
			n.position.y = float(s[3]) + sin(_spin_t * 1.1 + ph) * 0.12
			n.rotation.y += delta * 0.6


## 떠다니는 빛 홀씨(룬이 스며든 자연 — 결정·버섯·고리 문 둘레): 천천히 떠오르며 흔들리는 작은 빛 점.
static var _mote_mats: Dictionary = {}

func _motes(at: Vector3, r: float, amount: int, col: Color) -> CPUParticles3D:
	var key := col.to_html()
	if not _mote_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _soft_dot()
		var q := QuadMesh.new()
		q.size = Vector2(0.09, 0.09)
		q.material = m
		var g := Gradient.new()
		g.set_color(0, Color(col.r, col.g, col.b, 0.0))
		g.set_color(1, Color(col.r, col.g, col.b, 0.0))
		g.add_point(0.25, Color(col.r, col.g, col.b, 0.9))
		g.add_point(0.75, Color(col.r, col.g, col.b, 0.6))
		_mote_mats[key] = [q, g]
	var pair: Array = _mote_mats[key]
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.randomness = 0.8
	p.lifetime_randomness = 0.4
	p.mesh = pair[0]
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.3
	p.gravity = Vector3(0, 0.05, 0)
	p.damping_min = 0.0
	p.damping_max = 0.1
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.color_ramp = pair[1]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-r - 1, -1, -r - 1), Vector3(r * 2 + 2, r + 4, r * 2 + 2))
	return p


## 귀환 등불 밝히기(규칙의 lamp_lit 소식 또는 지도를 다시 볼 때). 새로 만든 빛을 돌려준다(이미 켜졌으면 null).
## animate: 빛이 확 일었다가(1.8배) 1.2초에 걸쳐 제 밝기로 가라앉는다(WorldView가 "ignite"를 읽어 그림).
func light_lamp(lamp_id: String, animate: bool) -> OmniLight3D:
	var n: Node3D = lamps.get(lamp_id)
	if n == null or n.has_meta("lit"):
		return null
	var l := _light_lamp(n)
	if animate:
		l.set_meta("ignite", 0.0)
	return l


## 룬 등불 켜기: 결정 면을 빛나게 하고 둘레에 작은 빛 원(안전한 원, 아트 규칙 0-6).
func _light_lamp(n: Node3D, with_light := true) -> OmniLight3D:
	n.set_meta("lit", true)
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat != null and mat == kit.named("lamp_crystal"):
				mi.set_surface_override_material(i, kit.lamp_lit())
	if not with_light:
		return null
	var l := OmniLight3D.new()
	l.position = LANTERN_AT + Vector3(0, 0.15, 0)
	l.light_color = LAMP_LIGHT
	l.light_energy = 1.2
	l.omni_range = 8.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.set_meta("flicker", 1.5)
	n.add_child(l)
	return l


## 모델 하나를 따로 놓는다(그림자·불빛 잘라내기가 개체별로 되는 큰 것용).
func _model_node(model: String, p: Vector2, wid: float, hgt: float, yaw: float, sink: float) -> Node3D:
	var bb := kit.aabb(model)
	var base_w := maxf(bb.size.x, bb.size.z)
	var sx := wid / base_w if wid > 0.0 else hgt / bb.size.y
	var sy := hgt / bb.size.y if hgt > 0.0 else sx
	var n := kit.instance(model, bb.size.y * sy >= 1.6)
	n.scale = Vector3(sx, sy, sx)
	n.rotation.y = yaw
	n.position = Vector3(p.x, sink - bb.position.y * sy, p.y)
	return n


# ------------------------------------------------------------------ 랜드마크

const SHAFT_SHADER: Shader = preload("res://src/view/shaders/light_shaft.gdshader")
const SKY_GREY := Color(0.78, 0.8, 0.86)   ## 하늘 틈으로 드는 잿빛 하늘빛(해 없는 흐린 낮 — 아트 규칙 0-5)

## 하늘 틈 빛 기둥(g1.3.126, 지하 컨셉 기준서 v1 2장 빛 넷 ① · 시안 board_strata 「꺼진 틈에서 내려오는 빛」·g01):
## 지하 필드의 주 빛. 위에서 곧게 내리꽂는 스폿 빛(고급 그리기: 그림자 + 볼륨 안개에 빛줄기) + 원뿔 빛 기둥(덧그리기 —
## 웹에서도 보임) + 빛 속을 천천히 떠도는 먼지. 바닥에는 풀이 자란다(지도 look cavegrass).
func _sky_shaft(root: Node3D, at: Vector2, r: float, h: float) -> void:
	var fp := Graphics.is_forward_plus()
	var sp := SpotLight3D.new()
	sp.position = Vector3(0, h, 0)
	sp.rotation = Vector3(-PI * 0.5, 0, 0)
	sp.light_color = SKY_GREY
	sp.light_energy = (2.0 if fp else 1.2) * (r / 9.0 + 0.4)   # g1.3.402: 해가 없으니 틈으로 드는 빛도 흐리다(잿빛 원판처럼 보이던 것)
	sp.spot_range = h + 6.0
	sp.spot_angle = clampf(rad_to_deg(atan((r * 1.15) / h)), 6.0, 40.0)
	sp.spot_angle_attenuation = 0.55   # 값이 크면 가장자리까지 고르게 밝아 칼로 자른 원판이 된다(12-23)
	sp.spot_attenuation = 0.15
	sp.shadow_enabled = fp and r >= 4.0
	sp.light_volumetric_fog_energy = 0.8   # 첫 고급 그리기 캡처(1.6): 빛 기둥이 하얀 원기둥으로 화면을 덮었다 — 안개를 옅게 한 만큼 조금 되돌림
	root.add_child(sp)
	var cone := CylinderMesh.new()
	cone.top_radius = r * 0.45
	cone.bottom_radius = r * 1.05
	cone.height = h * 0.8
	cone.radial_segments = 20
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT_SHADER
	mat.set_shader_parameter("tint", SKY_GREY)
	mat.set_shader_parameter("strength", 0.07 if fp else 0.2)   # 고급 그리기는 볼륨 안개가 빛줄기를 만든다 — 원뿔은 거의 끔
	mat.set_shader_parameter("noise_rg", load("res://assets/textures/noise_rg.png") as Texture2D)
	var mi := _mesh(cone, mat, Vector3(0, h * 0.4, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	root.add_child(_motes(Vector3(0, 2.5, 0), r * 0.8, int(clampf(r * 2.0, 6.0, 18.0)), Color(0.85, 0.86, 0.9)))


## 꺼진 구멍(g1.3.126, 들판 → 지하 필드): 땅은 FieldTerrain이 파 두었다(구덩이). 가장자리에 무너진 흙더미 ·
## 사람이 걸어 둔 나무 발판·밧줄(내려가는 길) · 구멍 속 어둠 밑에서 희미한 불빛(아래 사람들의 불 — 「밑에 누가 산다」).
func _sinkhole(root: Node3D, at: Vector2, r: float) -> void:
	for k in 5:
		var a := TAU * float(k) / 5.0 + _vr.randf_range(-0.3, 0.3)
		var q := at + Vector2(cos(a), sin(a)) * (r + _vr.randf_range(0.4, 1.4))
		_place_batch("dirt_heap", q, _vr.randf_range(2.2, 3.4), -1.0, a, -0.15)
	# 발판: 구멍 가장자리(걷는 곳 쪽)에서 안으로 — 모델 앞(+z)이 구멍 가운데를 본다
	var src := _src_pos(at)
	var to_in := (at - src).normalized() if src.distance_to(at) > 0.1 else Vector2(-1, 0)
	var edge := at - to_in * (r * 0.75)
	var sc := _model_node("scaffold", Vector2.ZERO, -1.0, kit.aabb("scaffold").size.y, atan2(to_in.x, to_in.y), 0.0)
	sc.position = Vector3(edge.x - at.x, sc.position.y + (terrain.height_at(edge) if terrain else 0.0) - 2.6, edge.y - at.y)
	root.add_child(sc)
	var deep := terrain.height_at(at) if terrain else -6.0
	# 구멍 속 어둠: 깊이별로 검은 둥근 막 셋(가장자리 흐림) — 바닥이 달빛에 잿빛 접시처럼 떴다(Forward+ 캡처)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0.0, 0.0, 0.0, 0.75)
	shade.albedo_texture = _soft_dot()
	shade.disable_receive_shadows = true
	for k in 3:
		var t := float(k + 1) / 3.0
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * r * (2.3 - 0.5 * t)
		var disc := _mesh(pm, shade, Vector3(0, lerpf(-1.2, deep + 0.4, t), 0))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(disc)
	_light(root, Vector3(0, deep + 0.6, 0), Color(1.0, 0.55, 0.25), 0.9, r * 1.6, true)


func _build_landmarks() -> void:
	var stone := kit.wall("stone", Color(0.66, 0.64, 0.62))
	for lm in map.landmarks:
		var at := Vector2(float(lm["at"][0]), float(lm["at"][1]))
		var h := float(lm.get("h", 4.0))
		var root := Node3D.new()
		root.position = _v3(at)
		add_child(root)
		match str(lm.get("look", "")):
			"crypt_stair":
				# 내려온 계단(g1.3.14, crypt_kit.make_crypt_stair): 들판 입구를 내려와 도착한 자리. 계단이 뒤 위 어둠 속 문으로
				# 올라가고, 발치 양옆에 입구와 같은 쇠 등(켜짐) — 들어오자마자 "저 위에서 내려왔다"가 읽히게. 빛 하나(그림자 없음)
				var yaw_s := deg_to_rad(float(lm.get("yaw", 45.0)))
				var stair := _model_node("crypt_stair", Vector2.ZERO, -1.0, kit.aabb("crypt_stair").size.y, yaw_s, -0.02)
				root.add_child(stair)
				for c: Node in stair.find_children("*", "MeshInstance3D", true, false):
					var mi := c as MeshInstance3D
					for i in mi.mesh.get_surface_count():
						if mi.mesh.surface_get_material(i) == kit.named("lamp_crystal"):
							mi.set_surface_override_material(i, kit.lamp_lit())
				var rot_s := Basis(Vector3.UP, yaw_s)
				_light(root, rot_s * Vector3(0, 2.3, 2.6), Color(1.0, 0.6, 0.3), 1.5, 9.0, false)
				var fw := Vector2(sin(yaw_s), cos(yaw_s))
				_pools.append(Vector4(at.x + fw.x * 2.9, at.y + fw.y * 2.9, 3.0, 1.0))
			"rift_crack", "descent":
				# 더 아래로 내려가는 균열(g1.3.61, 보스방 안쪽): 벌어진 땅 + 자줏빛 + 떠오르는 빛 홀씨. 봉인(대심연 — 아직 못 감)이면
				# 위에 금빛 룬 고리가 떠서 돌고, 둘레에 봉인 말뚝 넷
				var crack := _model_node("rift_crack", Vector2.ZERO, -1.0, kit.aabb("rift_crack").size.y, deg_to_rad(_vr.randf_range(0, 180)), 0.0)
				crack.position.y = 0.0
				root.add_child(crack)
				_light(root, Vector3(0, 0.8, 0), TWIST, 1.6, 10.0, false)
				root.add_child(_motes(Vector3(0, 0.5, 0), 2.8, 16, TWIST))
				_rift_flames(root, crack.rotation.y, crack.scale.x)
				_pools.append(Vector4(at.x, at.y, 5.5, -1.3))
				if bool(lm.get("sealed", false)):
					_seal_ring(root, 2.4, 0.85)
					for k in 4:
						var a := TAU * (float(k) + 0.5) / 4.0
						var wp := _model_node("ward_post", Vector2.from_angle(a) * 4.2, -1.0, 1.9, -a + PI * 0.5, -0.02)
						root.add_child(wp)
			"causeway":
				_build_causeway(root, lm)
			"abyss_edge":
				_build_abyss(root, at, float(lm.get("r", 15.0)))
			"great_bell":   # 묘소 맨 아래의 큰 종(g1.3.336): 갱목 틀에 매달려 있다
				root.add_child(_model_node("mine_support", Vector2.ZERO, -1.0, h, deg_to_rad(45.0), 0.0))
				var big := CryptView.bell(1.25, 2.3, kit.named("copper_patch"))
				big.position.y = h * 0.36
				root.add_child(big)
			"bell_cast":    # 부어 놓고 매달지 못한 종(바닥에 엎어 둠)
				var cast := CryptView.bell(float(lm.get("r", 0.8)), h, kit.named("copper_patch"))
				cast.rotation = Vector3(0.0, deg_to_rad(float(lm.get("yaw", 0.0))), 0.06)
				root.add_child(cast)
			"sky_shaft":
				_sky_shaft(root, at, float(lm.get("r", 6.0)), h)
			"sinkhole":
				_sinkhole(root, at, float(lm.get("r", 4.0)))
			"giant_tree":
				# 이끼 낀 거목(g1.3.96, 시안 a02 — tree_kit.make_giant_tree): 판뿌리·땅 위로 기는 뿌리·쿠션 이끼, 줄기 20~25m.
				# 원점 = 줄기 가운데, 크기 그대로. 가림 목록(EnvKit.TALL)이라 뒤에 선 주인공 앞은 뚫린다.
				var gm := str(lm.get("model", "giant_tree_a"))
				var gt := _model_node(gm, Vector2.ZERO, -1.0, kit.aabb(gm).size.y, deg_to_rad(float(lm.get("yaw", 0.0))), -0.04)
				# 모델 z 0 = 땅(뿌리는 절반 묻히게 지음, 줄기 관 아래 끝 -0.5) — 바닥 맞춤(_model_node)을 쓰면 0.65m 떠 버린다
				gt.position.y = (terrain.height_at(at) if terrain else 0.0) - 0.03
				root.add_child(gt)
			"ore_cliff":
				# 광맥 절벽(g1.3.97, 시안 a08 — cliff_kit.make_ore_cliff): 기둥 밑은 -8m(솟은 땅 속), 원점 = 걷는 곳 높이 0.
				# 주황 광맥은 스스로 밝기만 — 앞 밑동 두 곳에 주황 빛(그림자 없음)을 둬 바위 면과 광산 마당 쪽이 물든다(시안: 광맥 빛이 벽을 적심)
				var oc := _model_node("ore_cliff", Vector2.ZERO, -1.0, kit.aabb("ore_cliff").size.y, deg_to_rad(float(lm.get("yaw", 0.0))), 0.0)
				oc.position.y = 0.0
				root.add_child(oc)
				for lp: Vector3 in [Vector3(6.6, 3.2, -4.0), Vector3(2.0, 3.0, 15.5)]:   # 북쪽 길 쪽 동쪽 면 · 서쪽 길 쪽 남쪽 면
					_light(root, lp, Color(1.0, 0.52, 0.2), 1.3, 9.0, false)
			"giant_keep":
				# 무너진 성 자리 = 무너진 나라의 등탑 보루(g1.3.262, fallen_kit.make_fallen_bastion). 95판 castle_kit 성(네모 탑·성가퀴·
				# 뾰족 아치)은 유럽 중세 성이라 뺐다(성훈 님 12-21 16:03 「중세 느낌 금지」, 시대 양식 기준서 2장).
				# 고대 검은 기단 위 두 단 고리 담(앞으로 볼록) · 흰빛 합금 늑골 · 문 위 잃은 해 원반 · 뒤 꺼진 등탑과 빈 일식 고리.
				# 모델 원점 = 발자국 가운데, 크기 그대로(1배). 카메라 반대쪽(북)이라 가림 처리 없음
				var keep := _model_node("fallen_bastion", Vector2.ZERO, -1.0, kit.aabb("fallen_bastion").size.y, deg_to_rad(float(lm.get("yaw", 0.0))), -0.36)
				root.add_child(keep)
			"tower":
				# 무너진 감시탑(속이 빈 원통 벽, 북동쪽이 크게 터짐 — ruins_kit.make_tower)
				var r := float(lm.get("r", 3.0))
				# g1.3.107 돌을 쌓은 탑: 둘레에 흩은 돌이 aabb를 넓히므로 탑 몸 지름(바깥 6.6 + 굽 = 7.0m) 기준으로 늘린다
				var tbb := kit.aabb("ruin_tower")
				var tw := _model_node("ruin_tower", Vector2.ZERO, r * 2.05 * maxf(tbb.size.x, tbb.size.z) / 7.0, -1.0,
					deg_to_rad(float(lm.get("yaw", 0.0))), 0.0)
				root.add_child(tw)
				for k in 3:
					var a := TAU * float(k) / 3.0 + 0.9
					_place_batch("rubble_a", at + Vector2(cos(a), sin(a)) * (r + 1.2), _vr.randf_range(2.2, 3.0), -1.0, a, -0.05)
			"ruin_house":
				# 지붕 없는 집(벽은 막힌 모양 "ruin"이 그림): 안쪽에 꺼져 가는 모닥불 — 누군가 머물다 간 자리
				var pit := _model_node("fire_pit", Vector2.ZERO, 1.5, -1.0, 0.0, 0.0)
				root.add_child(pit)
				root.add_child(_pit_bed(1.5, 0.0))
				root.add_child(_flame(Vector3(0, 0.12, 0), 0.22, 0.5, "ember", "campfire"))   # 꺼져 가는 불(작은 묶음)
				root.add_child(_embers(Vector3(0, 0.3, 0), 0.15, 4, 1.0))
				_light(root, Vector3(0, 1.8, 0), Color(1.0, 0.55, 0.25), 1.5, 9.0, true)
			"house":
				var sz: Array = lm["size"]
				var sx := float(sz[0])
				var sz2 := float(sz[1])
				root.add_child(_mesh(_box(Vector3(sx, h * 0.6, sz2)), stone, Vector3(0, h * 0.3, 0)))
			"gate":
				# 성문: 문 기둥 둘(두꺼운 벽 조각을 세움)만 남고 들보는 무너져 문 앞에 흩어짐
				var sz3: Array = lm["size"]
				var gw := float(sz3[0])
				var gd := float(sz3[1])
				for side: float in [-1.0, 1.0]:
					var pier := at + Vector2(side * (gw * 0.5 + 0.8), 0)
					_ruin_piece(pier, PI * 0.5, gd + 0.6, h * (1.0 if side < 0 else 0.82), 1.8, true, true)
				_place_batch("rubble_b", at + Vector2(-1.5, gd * 0.8), 4.0, -1.0, 0.2, -0.05)
				_place_batch("ruin_beam", at + Vector2(1.2, -gd * 0.9), 3.6, -1.0, 0.5, 0.0)
				# 성문을 지키는 횃불대 둘(g1.3.78): 불빛만 있고 불이 없던 자리
				for side2: float in [-1.0, 1.0]:
					_torch_stand(root, Vector3(side2 * (gw * 0.5 + 0.1), 0, gd * 0.5 + 0.9), 2.1)
				_light(root, Vector3(0, 3.0, 2.2), Color(1.0, 0.6, 0.3), 1.0, 9.0, true)
			"camp_gate":
				_build_camp(root, deg_to_rad(float(lm.get("yaw", 90.0))))
			"kiln":   # 도관 앞 불판(q_c03): 조건이 켜져야 타는 낮은 불만. 판은 소품이 그린다
				var pan := Node3D.new()
				root.add_child(pan)
				_cond_fires[str(lm["id"])] = [pan, str(lm["flag"])]
				pan.add_child(_flame(Vector3(0, h + 0.1, 0), 0.30, 0.75, "rune", "campfire"))
				pan.add_child(_embers(Vector3(0, h + 0.2, 0), 0.2, 8, 1.2, "rune"))
				_light(pan, Vector3(0, h + 0.9, 0.4), FireFx.LIGHT["rune"], 1.6, 7.0, true)
			"brazier":
				var r2 := float(lm.get("r", 2.0))
				root.add_child(_mesh(_cyl(r2 * 0.45, r2 * 0.6, h * 0.6), stone, Vector3(0, h * 0.3, 0)))
				# g1.3.120 두 단 돌 받침: 막힌 원(r) 끝까지 땅 위에 돌이 보이게 — 전에는 기둥(0.6r) 밖 1m 남짓이 맨땅인데 막혔다
				for st: Array in [[r2 * 0.98, 0.42], [r2 * 0.8, 0.8]]:
					var c8 := _cyl(float(st[0]) * 0.94, float(st[0]), float(st[1]))
					c8.radial_segments = 8
					root.add_child(_mesh(c8, stone, Vector3(0, float(st[1]) * 0.5, 0)))
				var pit := _model_node("fire_pit", Vector2.ZERO, r2 * 2.0, -1.0, 0.0, 0.0)
				pit.position.y += h * 0.6
				root.add_child(pit)
				# 꺼진 화로(g1.3.202): flag가 적힌 화로는 그 조건이 켜져야 탄다 — 불·불티·연기·빛을 한 묶음으로
				var fire := Node3D.new()
				root.add_child(fire)
				if str(lm.get("flag", "")) != "":
					_cond_fires[str(lm["id"])] = [fire, str(lm["flag"])]
				# 화로 불 색(g1.3.78): 룬 공방 = 룬 금빛 · 작은 심연 = 뒤틀린 자줏빛 · 그 밖(묘소·광산·지상) = 잿불
				var bp: String = {"vault": "rune", "rift": "twist"}.get(map.theme, "ember")
				fire.add_child(_pit_bed(r2 * 2.0, h * 0.6, bp))
				# 불 밑은 그릇 속(테 높이 ≈ 그릇 폭의 0.24 — stone_fire_pit 비율), 높이는 테 위로 솟게(g1.3.78 첫 캡처: 테에 가려 납작했음)
				fire.add_child(_flame(Vector3(0, h * 0.6 + r2 * 0.3, 0), r2 * 0.55, h * 1.15, bp, "bonfire"))
				fire.add_child(_embers(Vector3(0, h * 0.9, 0), r2 * 0.5, 30, h * 1.6, bp))
				fire.add_child(_smoke(Vector3(0, h * 1.6, 0), r2 * 0.4, 6))
				# 이야기로 켜는 화로(등탑·관문)는 둘레 길까지 밝힌다: 켠 보람이 땅에서 보이게
				var told := str(lm.get("flag", "")) != ""
				_light(fire, Vector3(0, h * (1.9 if told else 1.4), 0), FireFx.LIGHT[bp], 4.2 if told else 1.8, maxf(r2 * (7.0 if told else 6.0), 18.0 if told else 9.0), true)
				if map.kind == "dungeon":
					_pools.append(Vector4(at.x, at.y, r2 * 4.5, 1.2))
			"altar":
				# 심연 제단(g1.3.5): 팔각 세 단 + 가운데 큰 룬 선돌(뒤틀린 룬 — 탁한 자주 #9a5a86, 아트 규칙 0-4)
				# + 네 모서리 촛불 무리 + 제단 밑 자줏빛 번짐. 예전 둥근 판 + 보라 원판은 "현대 무대" 같았음
				var r3 := float(lm.get("r", 2.0))
				var stone_m := kit.wall("floor", Color(0.5, 0.49, 0.5))
				var steps := [[r3 * 1.1, 0.22], [r3 * 0.86, 0.22], [r3 * 0.6, 0.26]]   # 맨 아래 단 = 막힌 반지름(밟고 올라가 발이 묻히지 않게)
				var y0 := 0.0
				for st: Array in steps:
					var c := _cyl(float(st[0]) * 0.96, float(st[0]), float(st[1]))
					c.radial_segments = 8
					var m := _mesh(c, stone_m, Vector3(0, y0 + float(st[1]) * 0.5, 0))
					m.rotation.y = PI / 8.0
					root.add_child(m)
					y0 += float(st[1])
				var menhir := _model_node("rune_menhir", Vector2.ZERO, -1.0, 2.7, deg_to_rad(45.0), y0 - 0.05)
				root.add_child(menhir)
				var twisted := StandardMaterial3D.new()
				twisted.albedo_color = Color(0.2, 0.1, 0.16)
				twisted.emission_enabled = true
				twisted.emission = Color(0.62, 0.36, 0.55)
				twisted.emission_energy_multiplier = 1.3   # 탁한 자주(#9a5a86 계열)가 하얗게 뜨지 않게
				for c2: Node in menhir.find_children("*", "MeshInstance3D", true, false):
					var mi2 := c2 as MeshInstance3D
					for i in mi2.mesh.get_surface_count():
						if mi2.mesh.surface_get_material(i) == kit.named("rune_groove_glow"):   # g1.3.84: 선돌 A 룬 홈 재질
							mi2.set_surface_override_material(i, twisted)
				for k in 4:
					var a := TAU * (float(k) + 0.5) / 4.0
					var cp := at + Vector2(cos(a), sin(a)) * r3 * 1.6
					_place_batch("crypt_candles", cp, 0.0, 0.5, _vr.randf_range(0, TAU), -0.02)
					_pools.append(Vector4(cp.x, cp.y, 2.8, 1.0))
				_pools.append(Vector4(at.x, at.y, r3 * 2.6, -0.9))   # 음수 = 자줏빛 번짐(_build_pools)
				_light(root, Vector3(0, h + 1.2, 0), Color(0.62, 0.38, 0.56), 1.4, 12.0, false)


## 대심연 가장자리(g1.3.62, 세계관 v0.7 「태양이 떨어져 고대 왕국 대륙이 지층째 무너진 대심연 · 곧장 내려갈 수 없다」):
## 동쪽 끝 전망 자리 너머로 땅이 끝나고, 소용돌이치는 자줏빛 어둠으로 꺼지는 거대한 구덩이를 내려다본다.
## 구덩이 원판(abyss_pit 셰이더) + 가장자리를 따라 무너지는 바위·뒤틀린 결정 가시 + 허공에 뜬 고대 구조물 조각·바위(천천히 돎) +
## 아래에서 올라오는 자줏빛 빛 홀씨 + 끊어진 고대 다리(전망 자리 쪽). 디아블로4·라스트 에포크의 '갈 수 없는 곳을 보여 주는 전망'을
## 우리 세계관에 맞춰 — 다음 목표(대심연)를 지상에서 처음 눈으로 본다.
const ABYSS_VORTEX_Y := -15.0   ## g1.3.94: 구덩이 속 자줏빛 소용돌이 높이(벽 아래쪽 층이 그 위로 보이고, 그 밑은 끝없이)

func _build_abyss(root: Node3D, at: Vector2, r: float) -> void:
	# g1.3.94: 구덩이는 이제 땅을 판 진짜 낭떠러지(FieldTerrain._carve_pit, 깊이 46m) — 자주 소용돌이 원판은 바닥으로 내려
	# 끝없이 먼 밑바닥의 소용돌이가 된다(시안 b03 「끝없이 내려가는 낭떠러지」). 높낮이를 끈 비교용 지도에선 예전 자리(땅 위).
	var deep := terrain != null
	var bottom := ABYSS_VORTEX_Y if deep else 0.06
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(r * 2.0, r * 2.0) * (1.25 if deep else 1.0)   # 깊으면 구덩이 단면(들쭉날쭉한 벽)이 가장자리를 자른다
	disc.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = ABYSS_SHADER
	mat.set_shader_parameter("noise_tex", load("res://assets/fx/trail_noise.png") as Texture2D)
	if deep:
		mat.set_shader_parameter("rim_color", Color(0.05, 0.035, 0.05))
		mat.set_shader_parameter("glow", 0.95)   # 탁한 자주(아트 규칙 0-4 #9a5a86) — 더 세면 분홍빛으로 뜸
	disc.material_override = mat
	disc.position = Vector3(0, bottom, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	# 가장자리: 무너지는 바위 · 결정 가시(전망 자리 쪽은 낮은 것만) — 구덩이 테두리 바로 밖 땅 위
	var view_dir := Vector2(1, 1).normalized()   # 전망 자리(남동 = 카메라 쪽)
	var rim_lo := 1.0 if deep else 0.9
	for k in 26:
		var a := TAU * float(k) / 26.0 + _vr.randf_range(-0.08, 0.08)
		var d := Vector2.from_angle(a)
		var q := at + d * r * _vr.randf_range(rim_lo, rim_lo + 0.12)
		var facing := d.dot(view_dir) > 0.3
		if facing:
			_place_batch("rubble_a", q, _vr.randf_range(2.0, 3.0), -1.0, a, -0.1)
		elif k % 3 == 0:
			_place_sunk("twist_spike", q, _vr.randf_range(1.0, 1.8), _vr.randf() * TAU)
		else:
			_place_batch(ROCKS_BIG[_vr.randi() % ROCKS_BIG.size()], q, _vr.randf_range(2.6, 4.2), -1.0, _vr.randf() * TAU, -0.4)
	# 허공에 뜬 조각: 고대 구조물 파편 · 바위(가운데로 갈수록 낮게 — 빨려 드는 듯). 깊은 구덩이면 몇은 벼랑 속 깊이에도(층이 보이게)
	var floaters := 11 if deep else 7
	for k in floaters:
		var a2 := TAU * float(k) / float(floaters) + 0.4
		var rr := r * _vr.randf_range(0.3, 0.75)
		var hy := _vr.randf_range(-1.5, 2.5) + rr * 0.15
		if deep and k >= 7:
			hy = _vr.randf_range(ABYSS_VORTEX_Y + 3.0, -4.0)
			rr = r * _vr.randf_range(0.15, 0.45)
		var n: Node3D = kit.instance("rt_shard" if k % 3 == 0 else ROCKS_BIG[k % ROCKS_BIG.size()])
		n.position = Vector3(cos(a2) * rr, hy, sin(a2) * rr)
		n.rotation = Vector3(_vr.randf_range(-0.8, 0.8), _vr.randf() * TAU, _vr.randf_range(-0.8, 0.8))
		n.scale = Vector3.ONE * (_vr.randf_range(0.18, 0.28) if k % 3 == 0 else _vr.randf_range(0.5, 0.9))
		root.add_child(n)
		_spin.append([n, 1, _vr.randf() * TAU, hy])
	# 끊어진 고대 다리: 전망 자리 테두리에서 구덩이 쪽으로 뻗다 끊긴 돌 수로 조각 둘(끝 조각은 구덩이로 기울어 떨어지는 중)
	var b_yaw := atan2(view_dir.x, view_dir.y) + PI * 0.5
	_place_batch("conduit_frag", at + view_dir * (r + (1.0 if deep else -1.2)), 4.5, -1.0, b_yaw, -0.05)
	var tip: Node3D = kit.instance("conduit_frag")
	var tq := view_dir * (r - (2.6 if deep else 4.2))
	tip.position = Vector3(tq.x, -0.7, tq.y)
	tip.rotation = Vector3(0.0, b_yaw, 0.0)
	tip.rotate_object_local(Vector3.RIGHT, 0.35)
	tip.scale = Vector3.ONE * 1.4
	root.add_child(tip)
	# 대심연의 검은 불(g1.3.78): 구덩이 바닥에서 솟는 빛을 먹는 불기둥 몇 + 가장자리 바위 틈에서 새는 뒤틀린 자줏빛 불
	for k in 5:
		var a3 := TAU * float(k) / 5.0 + 1.1 + _vr.randf_range(-0.3, 0.3)
		var rr3 := r * (_vr.randf_range(0.1, 0.4) if deep else _vr.randf_range(0.25, 0.62))
		var pr3 := _vr.randf_range(0.8, 1.6) * (0.85 if deep else 1.0)
		var fy := ABYSS_VORTEX_Y + 0.2 if deep else -1.2
		root.add_child(_flame(Vector3(cos(a3) * rr3, fy, sin(a3) * rr3), pr3, pr3 * _vr.randf_range(4.0, 6.0), "abyss"))
	for k in 7:
		var a4 := TAU * float(k) / 7.0 + 0.2 + _vr.randf_range(-0.15, 0.15)
		var q4 := Vector2.from_angle(a4) * r * (_vr.randf_range(1.03, 1.1) if deep else _vr.randf_range(0.82, 0.92))
		if q4.normalized().dot(view_dir) > 0.5:
			continue   # 전망 자리(카메라 쪽)는 비움 — 다리 조각이 가리지 않게
		root.add_child(_flame(Vector3(q4.x, -0.1, q4.y), _vr.randf_range(0.25, 0.45), _vr.randf_range(1.0, 1.8), "twist", "bonfire"))
	if deep:
		_light(root, Vector3(0, ABYSS_VORTEX_Y + 2.0, 0), TWIST, 2.4, r * 1.6, false)   # 소용돌이에서 올라와 벽을 비추는 자줏빛
	else:
		_light(root, Vector3(0, -1.0, 0), TWIST, 2.4, r * 1.3, false)
	var up := _motes(Vector3(0, ABYSS_VORTEX_Y + 1.0 if deep else 0.0, 0), r * 0.7, 40, TWIST)
	up.initial_velocity_min = 0.4 if not deep else 1.2
	up.initial_velocity_max = 0.9 if not deep else 2.4
	root.add_child(up)


## 잿불 야영지 문(바이블 3-2: 폐허 자재로 지은 요새): 열린 나무 망루 문 + 양옆 횃불 + 들보에 매단 룬 등불.
## 야영지 안(룬 횃불·숙소·대장간 등)은 지도 데이터 props가 놓는다(build_maps.camp_props). yaw = 문 앞면이 보는 방향.
## 모델 좌표(Godot): 횃불 받침 (±1.45, 2.55, 0.85), 룬 등불 (0, 3.17, 0.55) — ruins_kit.make_camp_gate와 맞춘다.
func _build_camp(root: Node3D, yaw: float) -> void:
	var g := _model_node("camp_gate", Vector2.ZERO, -1.0, kit.aabb("camp_gate").size.y, yaw, 0.0)
	root.add_child(g)
	for c: Node in g.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(i) == kit.named("lamp_crystal"):
				mi.set_surface_override_material(i, kit.lamp_lit())
	var rot := Basis(Vector3.UP, yaw)
	for side: float in [-1.0, 1.0]:
		var t := rot * Vector3(side * 1.45, 2.62, 0.85)
		root.add_child(_flame(t, 0.08, 0.55, "ember", "torch"))
		root.add_child(_embers(t + Vector3(0, 0.15, 0), 0.05, 5, 1.2))
	_light(root, rot * Vector3(0, 2.8, 1.2), Color(1.0, 0.6, 0.3), 1.6, 11.0, true)


# ------------------------------------------------------------------ 어둠(담 밖 안개·밤짐승 눈)

## 담 밖·숲 속 어둠(g1.2.0, 아트 규칙 0-6): 걷는 곳 밖에 낮게 깔린 검은 안개,
## 숲 가장자리 어둠 속에 가끔 보였다 사라지는 밤짐승 눈. 불빛이 없는 곳만 — 빛 웅덩이와 대비.
## g1.3.83 「둘레 어둠」(바이블 3-1 「어둠이 사방에서 밀려오는 빛의 원」, 시안 p05·b01): 예전엔 야영지 북·서 판 두 장뿐이라
## 담 밖 남·동과 들판 가장자리가 달빛 받은 맨땅으로 보였다 → 걷는 곳 바깥 전부에 깐다. 짙기는 거리장(_dist, 2m 칸)을
## 그대로 작은 그림(R)으로 굽고 — 걷는 곳 가장자리에서 2m 밖부터 짙어져 7m에서 가득 —, 높이가 다른 판 두 장이 흐르는 무늬로 그린다.
## 주인공 둘레는 걷어 낸다(dark_mist.gdshader). 깊이 텍스처를 안 써서 웹(가벼운 그리기)에서도 같다.
## g1.3.92 「지상 잿빛 황혼」(성훈 님 12-20 「배경 컨셉과 아직 너무 부족」, 시안 a01·a05·a08, 아트 규칙 0-6·4-2):
## 83은 야영지의 「어둠 속 빛의 원」을 지상 전체에 깔아 들판이 검은 흙바닥(L* 11~19, 검정 13~36%)이 됐다.
## 시안 들판은 흐린 잿빛 황혼(L* 22~36) — 먼 곳이 잿빛 안개로 옅어지고, 땅 위에 안개가 낮게 깔린다.
## → 들판 안개는 잿빛(MIST_COLOR)으로, 걷는 곳에도 옅게(MIST_FLOOR) 흐르게. 야영지 둘레(꾸밈 방식 camp)만 어두운 안개(MIST_CAMP_COLOR).
const EYES_MAX := 26
const MIST_NEAR := 2.0    ## 걷는 곳에서 이 거리(m)부터 안개가 서기 시작
const MIST_FULL := 9.0    ## 이 거리에서 가득(g1.3.92: 7 → 9 — 걷는 곳 둘레 땅·나무가 안개 속 모양으로 보이게)
const MIST_FLOOR := 0.16  ## 들판 걷는 곳 위 옅은 땅안개(야영지 안은 0)
const MIST_LAYERS := [Vector3(0.35, 0.5, 1.0), Vector3(1.15, 0.32, -0.7)]   ## (높이 m, 짙기, 흐름 빠르기·방향) — g1.3.92: 0.78·0.5 → 0.5·0.32
const MIST_COLOR := Color(0.15, 0.16, 0.175)          ## 들판 잿빛 안개(sRGB)
const MIST_CAMP_COLOR := Color(0.012, 0.013, 0.016)   ## 야영지 둘레 어둠(바이블 3-1, 83 그대로)
const MIST_CAMP_DENSITY := 1.56   ## 야영지 둘레 짙기 배율(83의 0.78·0.5를 지킴)

## 룬 이끼 숲 안개(g1.3.85, 시안 a02 — 빛나는 이끼 위에 청록 김이 낮게 깔림): 발광 이끼 바닥(look "glowmoss") 하나마다
## 낮고 납작한 안개 덩이 하나. 볼륨 안개가 있는 고급 그리기에서만(웹은 볼륨 안개가 없어 안 보인다 — 땅 빛·웅덩이로 대신).
func _build_glow_mist() -> void:
	if not Graphics.is_forward_plus():
		return
	for a in map.areas:
		if a.look != "glowmoss" or a.pts.size() < 3:
			continue
		var lo := a.pts[0]
		var hi := a.pts[0]
		for q in a.pts:
			lo = lo.min(q)
			hi = hi.max(q)
		var fv := FogVolume.new()
		fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		fv.size = Vector3((hi.x - lo.x) * 1.1, 3.2, (hi.y - lo.y) * 1.1)
		fv.position = Vector3((lo.x + hi.x) * 0.5, 0.4, (lo.y + hi.y) * 0.5)
		var fm := FogMaterial.new()
		fm.density = 0.08
		fm.albedo = Color(0.55, 0.75, 0.72)
		fm.emission = Color(0.05, 0.16, 0.15)
		fm.height_falloff = 0.6
		fm.edge_fade = 0.6
		fv.material = fm
		add_child(fv)


func _build_dark() -> void:
	if map.kind != "field" or not darkness:
		return
	var noise_tex := load("res://assets/textures/noise_rg.png") as Texture2D
	var img := Image.create(_dist_w, _dist_h, false, Image.FORMAT_RG8)   # R = 짙기, G = 야영지 둘레
	var camp_code := STYLES.find("camp")
	var walled := map.landmarks.any(func(lm: Dictionary) -> bool: return str(lm.get("look", "")) == "flat")
	for y in _dist_h:
		for x in _dist_w:
			var i := y * _dist_w + x
			var d := minf(_dist[i], 99.0) - DIST_CELL * 0.5
			var camp := 1.0 if _style[i] == camp_code else 0.0
			var m := smoothstep(MIST_NEAR, MIST_FULL, d)
			if walled and _in_flat(_dist_origin + Vector2(x + 0.5, y + 0.5) * DIST_CELL):   # 성 담 안: 사람 사는 뜰에 안개를 깔지 않는다(g1.3.208)
				m = 0.0
				camp = 1.0
			# g1.3.93: 낭떠러지 위엔 땅안개를 두지 않는다 — 벼랑 테두리·바위 면이 보이고, 안개는 벼랑 아래(안개 바다 판)에
			var drop := smoothstep(-0.4, -2.5, terrain.hgt[i]) if terrain else 0.0
			img.set_pixel(x, y, Color(maxf(m, MIST_FLOOR * (1.0 - camp)) * (1.0 - drop), camp, 0))
	var mask := ImageTexture.create_from_image(img)
	var size := Vector2(_dist_w, _dist_h) * DIST_CELL
	for layer: Vector3 in MIST_LAYERS:
		var mist := ShaderMaterial.new()
		mist.shader = MIST_SHADER
		mist.render_priority = -2   # 다른 반투명(불·불티·빛 웅덩이·이펙트)보다 먼저 — 안개가 불을 덮지 않게
		mist.set_shader_parameter("noise_rg", noise_tex)
		mist.set_shader_parameter("mask", mask)
		mist.set_shader_parameter("mask_rect", Vector4(_dist_origin.x, _dist_origin.y, size.x, size.y))
		mist.set_shader_parameter("density", layer.y)
		mist.set_shader_parameter("flow", layer.z)
		mist.set_shader_parameter("color", MIST_COLOR)
		mist.set_shader_parameter("camp_color", MIST_CAMP_COLOR)
		mist.set_shader_parameter("camp_density", MIST_CAMP_DENSITY)
		var pm := PlaneMesh.new()
		pm.size = size
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = mist
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(_dist_origin.x + size.x * 0.5, layer.x, _dist_origin.y + size.y * 0.5)
		add_child(mi)
	if terrain and (terrain.deep_drops() or _abyss_pit().z > 0.0):   # g1.3.99: 들판엔 깊은 낭떠러지가 없어 안개 바다도 없음
		_build_fog_sea(noise_tex, size)
	# 밤짐승 눈: 숲·야영지 밖 어둠(걷는 곳에서 5~13m, 카메라 반대쪽), 서로 12m 넘게 떨어뜨림
	var eyes := ShaderMaterial.new()
	eyes.shader = EYES_SHADER
	eyes.render_priority = 1   # 안개(-2) 뒤에 그려 안개 속에서 빛나게
	var quad := QuadMesh.new()
	quad.size = Vector2(0.42, 0.16)
	var count := 0
	var box := map.bounds.grow(DIST_MAX)
	var tries := 0
	while count < EYES_MAX and tries < 4000:
		tries += 1
		var p := Vector2(_vr.randf_range(box.position.x, box.end.x), _vr.randf_range(box.position.y, box.end.y))
		var d := _dist_at(p)
		if d < MIST_FULL - 1.0 or d > 14.0:
			continue   # 안개가 가득한 곳(카메라에 보이는 둘레)
		if _in_flat(p):
			continue   # 성 담 안에는 밤짐승이 없다
		var st := _style_at(p)
		if not (st in ["forest", "camp", "wood"]) or _occludes(p, 14.0) or _near_light(p, 12.0):
			continue
		var gy: float = terrain.height_at(p) if terrain else 0.0
		if gy < -0.5:
			continue   # g1.3.93: 낭떠러지 위 허공엔 눈을 두지 않는다
		if not _claim("eyes", p, 12.0):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = eyes
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(p.x, gy + _vr.randf_range(0.45, 1.1), p.y)
		add_child(mi)
		count += 1


## g1.3.93 안개 바다(시안 b01 s202 — 절벽 끝 요새 아래 밝은 잿빛 안개 L* 42~47, a01·a05 낮게 깔린 안개): 낭떠러지 속에 판 두 장.
## 땅보다 낮아 걷는 곳·솟은 땅 밑에선 깊이 검사로 가려지고 벼랑 속에서만 보인다. 판 뒤 땅까지 두께만큼 짙어져(fog_sea.gdshader)
## 벼랑 윗단은 비치고 깊은 곳은 밑이 안 보인다. 위 판은 옅게·아래 판은 짙게, 서로 다른 쪽으로 흐른다.
const FOG_SEA_SHADER := preload("res://src/view/shaders/fog_sea.gdshader")
const FOG_SEA := [Vector3(-3.0, 0.07, 0.6), Vector3(-9.0, 0.16, -0.45)]   ## (높이 m, 두께 1m당 짙기, 흐름)
const FOG_SEA_GL := [0.45, 0.8]   ## 웹: 깊이 그림이 없어 판마다 고정 짙기

## 대심연 구덩이 속 자줏빛 김(g1.3.94): 잿빛 안개 바다는 구덩이에서 비우고, 구덩이 안만 깊이에 따라 탁한 자주 김 두 장.
const PIT_HAZE := []   ## (g1.3.94 시험: 깊은 김은 구덩이를 평평한 자주·검은 판으로 덮어 뺌 — 소용돌이가 깊이를 맡음)
const PIT_HAZE_GL := []
const PIT_HAZE_LIT := Color(0.12, 0.07, 0.11)
const PIT_HAZE_DEEP := Color(0.03, 0.02, 0.035)

func _build_fog_sea(noise_tex: Texture2D, size: Vector2) -> void:
	var pit := _abyss_pit()
	if pit.z > 0.0:
		for li in PIT_HAZE.size():
			var hz: Vector3 = PIT_HAZE[li]
			var hm := ShaderMaterial.new()
			hm.shader = FOG_SEA_SHADER
			hm.render_priority = -2
			hm.set_shader_parameter("noise_rg", noise_tex)
			hm.set_shader_parameter("density", hz.y)
			hm.set_shader_parameter("flow", hz.z)
			hm.set_shader_parameter("fallback_alpha", PIT_HAZE_GL[li])
			hm.set_shader_parameter("color_lit", PIT_HAZE_LIT)
			hm.set_shader_parameter("color_deep", PIT_HAZE_DEEP)
			hm.set_shader_parameter("hole", Vector4(pit.x, pit.y, pit.z, -1.0))
			var hp := PlaneMesh.new()
			hp.size = Vector2(pit.z, pit.z) * 2.6
			var hmi := MeshInstance3D.new()
			hmi.mesh = hp
			hmi.material_override = hm
			hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hmi.position = Vector3(pit.x, hz.x, pit.y)
			add_child(hmi)
	for li in FOG_SEA.size():
		var layer: Vector3 = FOG_SEA[li]
		var mat := ShaderMaterial.new()
		mat.shader = FOG_SEA_SHADER
		mat.render_priority = -2
		mat.set_shader_parameter("noise_rg", noise_tex)
		mat.set_shader_parameter("density", layer.y)
		mat.set_shader_parameter("flow", layer.z)
		mat.set_shader_parameter("fallback_alpha", FOG_SEA_GL[li])
		mat.set_shader_parameter("hole", Vector4(pit.x, pit.y, pit.z, 1.0))
		var pm := PlaneMesh.new()
		pm.size = size
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(_dist_origin.x + size.x * 0.5, layer.x, _dist_origin.y + size.y * 0.5)
		add_child(mi)


## p 둘레 r 안에 지도 불빛(횃불·모닥불·등불)이 있나.
func _near_light(p: Vector2, r: float) -> bool:
	for n in find_children("*", "OmniLight3D", true, false):
		var l := n as OmniLight3D
		var q := l.global_position if l.is_inside_tree() else (l.get_parent() as Node3D).position + l.position
		if Vector2(q.x, q.z).distance_to(p) < r:
			return true
	return false


# ------------------------------------------------------------------ 표식(입구·보상·쉼터)

func _build_markers() -> void:
	for mk in map.markers:
		var at := MapDef.marker_pos(mk)
		var root := Node3D.new()
		root.position = _v3(at)
		add_child(root)
		match str(mk["type"]):
			"exit" when str(mk.get("look", "")) != "":
				# 입구 모양이 따로 있는 출구(g1.3.61): 광산·룬 공방 입구는 소품(mine_entrance·vault_door)이, 지하의 균열은 랜드마크(descent)가,
				# 올라가는 계단은 랜드마크(crypt_stair)가 그린다. 여기서는 발밑 빛만
				match str(mk["look"]):
					"descent":
						_pools.append(Vector4(at.x, at.y, 3.0, -1.0))
					"stair":
						_pools.append(Vector4(at.x, at.y, 2.2, 0.8))
					"slope", "sinkhole":
						_pools.append(Vector4(at.x, at.y, 2.0, 0.55))   # 오르내리는 자리(발판·구멍 가장자리) 발밑 희미한 빛
			"exit":
				# 잊힌 지하 묘소 입구(g1.3.9, crypt_kit.make_crypt_entrance): 흙 언덕에 박힌 돌 문 + 어둠 속으로 내려가는
				# 계단 + 양옆 쇠 등(호박빛). 문이 카메라 쪽(지도 +1, +1)을 보고, 표식은 문턱 앞 — 문 앞에 서면 들어간다.
				# 예전 1단계 자리표시(파랗게 빛나는 고리 + 상자 문)는 아트 규칙(색은 빛에만, 룬 = 호박빛)과 어긋났음.
				var front := Vector2(1.0, 1.0).normalized()
				var yaw := atan2(front.x, front.y)
				# 모델 원점 = 문턱 앞(앞 디딤돌 끝 +0.8m) → 0.5m 뒤로 놓아 디딤돌이 표식 바로 앞. 언덕(3.5m 뒤)은 지도 build_maps가 막음
				var gate := _model_node("crypt_entrance", -front * 0.5, -1.0, kit.aabb("crypt_entrance").size.y, yaw, -0.02)
				root.add_child(gate)
				for c: Node in gate.find_children("*", "MeshInstance3D", true, false):
					var mi := c as MeshInstance3D
					for i in mi.mesh.get_surface_count():
						if mi.mesh.surface_get_material(i) == kit.named("lamp_crystal"):
							mi.set_surface_override_material(i, kit.lamp_lit())
				var rot := Basis(Vector3.UP, yaw)
				_light(root, rot * Vector3(0, 2.4, 0.3), Color(1.0, 0.6, 0.3), 1.7, 10.0, true)
				_pools.append(Vector4(at.x, at.y, 3.2, 1.0))
			"reward":
				# g1.3.126: 보상 표식마다 같은 보물상자를 두던 것(성훈 님 12-21 「냅다 같은 모양의 보물상자만 덕지덕지」)을 없앰.
				# 정예·보스 = 곳마다 다른 그릇, 룬 제단 = 제단 모양 — 둘 다 InteractView가 짓는다. 네임드 = 무리만.
				pass
			"rest":
				root.add_child(_model_node("fire_pit", Vector2.ZERO, 1.8, -1.0, 0.0, 0.0))
				root.add_child(_pit_bed(1.8, 0.0))
				root.add_child(_flame(Vector3(0, 0.15, 0), 0.5, 1.4))
				_light(root, Vector3(0, 1.9, 0), Color(1.0, 0.62, 0.32), 1.7, 9.0, true)


# ------------------------------------------------------------------ 도우미

func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func _plain(col: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	return mat


func _mesh(m: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	return mi


func _glow(mi: MeshInstance3D, col: Color, energy: float) -> void:
	var mat := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mi.material_override = mat


## 불(g1.3.78): FireFx(src/view/fx/fire_fx.gd)가 연소 시뮬레이션 묶음 판 여러 겹 + 빛무리로 짓는다.
## r = 불 밑 반지름, h = 보이는 불 높이, pal = 색(ember 잿불·forge 대장간·rune 룬 금빛·twist 뒤틀린 자줏빛·abyss 대심연 검은 불),
## motion = 묶음(비면 크기로: bonfire·campfire·torch). 촛불은 _build_candles가 지도 하나에 MultiMesh 하나로.
func _flame(at: Vector3, r: float, h: float, pal := "ember", motion := "") -> Node3D:
	return FireFx.flame(at, r, h, pal, motion)


## 횃불 한 자루(g1.3.78): 쇠 받침 + 나무 자루(앞으로 25° 기울임) + 기름 먹인 천 머리 + 횃불 묶음 불 + 불티.
## at = 받침이 붙는 벽 자리(부모 기준, 높이 포함), yaw = 횃불이 내다보는 쪽(모델 앞 +z). pal = 불 색.
func _wall_torch(parent: Node3D, at: Vector3, yaw: float, pal := "ember") -> Node3D:
	var t := Node3D.new()
	t.name = "Torch"
	t.position = at
	t.rotation.y = yaw
	var iron := kit.named("iron_dark") if pal != "rune" else kit.named("alloy_worn")
	t.add_child(_mesh(_box(Vector3(0.12, 0.22, 0.05)), iron, Vector3(0, 0, 0.0)))          # 벽 판
	t.add_child(_mesh(_box(Vector3(0.04, 0.04, 0.2)), iron, Vector3(0, -0.04, 0.1)))        # 팔
	var stick := Node3D.new()
	stick.position = Vector3(0, 0.0, 0.2)
	stick.rotation.x = deg_to_rad(25.0)
	t.add_child(stick)
	stick.add_child(_mesh(_cyl(0.028, 0.022, 0.55), kit.named("ruin_wood"), Vector3(0, 0.05, 0)))
	stick.add_child(_mesh(_cyl(0.045, 0.04, 0.13), kit.named("tent_inner") if pal != "rune" else kit.named("rt_alloy"), Vector3(0, 0.36, 0)))
	stick.add_child(_mesh(_cyl(0.05, 0.05, 0.025), iron, Vector3(0, 0.3, 0)))               # 머리를 죈 쇠 고리
	var head := Vector3(0, 0.4, 0)
	var fl := _flame(head, 0.07, 0.56, pal, "torch")   # 쿼터뷰 거리에서 점이 아니라 불로 읽히게(실제 횃불보다 조금 크게)
	fl.rotation.x = -deg_to_rad(25.0)   # 불은 늘 위로
	stick.add_child(fl)
	var e := _embers(head + Vector3(0, 0.1, 0), 0.04, 4, 1.0, pal)
	e.rotation.x = -deg_to_rad(25.0)
	stick.add_child(e)
	parent.add_child(t)
	return t


## 세워 두는 횃불대(지상 성문 앞 등): 쇠 기둥(높이 ht) + 위 불 그릇 + 작은 화톳불.
func _torch_stand(parent: Node3D, at: Vector3, ht: float, pal := "ember") -> void:
	var iron := kit.named("iron_dark")
	parent.add_child(_mesh(_cyl(0.035, 0.05, ht), iron, at + Vector3(0, ht * 0.5, 0)))
	parent.add_child(_mesh(_cyl(0.11, 0.16, 0.05), iron, at + Vector3(0, 0.025, 0)))
	parent.add_child(_mesh(_cyl(0.2, 0.08, 0.16), iron, at + Vector3(0, ht + 0.06, 0)))     # 불 그릇
	parent.add_child(_mesh(_sphere(0.17, 0.05), kit.named("ember_bed"), at + Vector3(0, ht + 0.12, 0)))
	parent.add_child(_flame(at + Vector3(0, ht + 0.12, 0), 0.2, 1.2, pal, "bonfire"))   # 쿼터뷰 거리에서 빨간 점이 아니라 불로 읽히게
	parent.add_child(_embers(at + Vector3(0, ht + 0.3, 0), 0.08, 6, 1.4, pal))


## 작은 심연 균열에서 새어 오르는 뒤틀린 자줏빛 불(g1.3.78): rift_crack 모델(x 방향 7m, 가운데가 넓게 벌어짐 — rift_kit.crack)의
## 틈을 따라 불 혀 넷. yaw·s = 균열 모델의 돌림·크기, at = 균열 자리(부모 기준).
func _rift_flames(parent: Node3D, yaw: float, s: float, at := Vector3.ZERO) -> void:
	var n := Node3D.new()
	n.name = "RiftFire"
	n.position = at
	n.rotation.y = yaw
	for t: float in [0.3, 0.45, 0.6, 0.76]:
		var x := (-3.5 + 7.0 * t) * s
		var z := -sin(t * 5.1 + 1.0) * 0.35 * s
		var w := (pow(sin(t * PI), 0.7) * 0.75 + 0.08) * s
		n.add_child(_flame(Vector3(x, 0.0, z), w * 0.4, (1.0 + 0.45 * sin(t * 11.0)) * 0.9 * s, "twist", "bonfire"))
	parent.add_child(n)


## 지하 벽 횃불(g1.3.78, 성훈 님 12-17 「횃불·지하에서도 불이 얼마나 중요한데」): 높은 벽(화면 위쪽 — 카메라 쪽 낮은 벽 말고)의
## 벽 면에 spacing 간격으로 횃불 — 묘소·광산 = 잿불, 룬 공방 = 합금 받침에 룬 금빛 불. 벽 면은 걷는 곳에서 바깥으로 걸어 나가 찾는다.
## 횃불마다 바닥 빛 웅덩이 + 일렁이는 불빛(가까운 것만 켜짐 — WorldView._budget_lights).
func _wall_torches(pal: String, spacing: float) -> void:
	for c: Array in _wall_cands(1.0):
		var p: Vector2 = c[0]
		var n_out: Vector2 = c[1]
		if n_out.dot(cam_dir) > -0.3:
			continue
		if _near_marker(p, 4.0) or _near_landmark(p, 3.0):
			continue
		var q := p
		var hit := false
		for k in 20:
			q += n_out * 0.1
			if not _in_areas(q):
				hit = true
				break
		if not hit:
			continue
		var w := q - n_out * 0.16
		if not _claim("wall_torch", w, spacing):
			continue
		_wall_torch(self, Vector3(w.x, 1.8, w.y), atan2(-n_out.x, -n_out.y), pal)
		var f := w - n_out * 1.1
		_pools.append(Vector4(f.x, f.y, 3.6, 1.0))
		var l := OmniLight3D.new()
		l.position = Vector3(w.x - n_out.x * 0.45, 2.05, w.y - n_out.y * 0.45)
		l.light_color = FireFx.LIGHT[pal]
		l.light_energy = 1.1
		l.omni_range = 7.0
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		l.set_meta("flicker", 1.1)
		add_child(l)


## 지도의 촛불을 한 번에(g1.3.78): 모델(crypt_candles·wayside_shrine·great_pillar·archive_hut·pilgrim_shrine) 속 빛나는 촛불 모양
## 자리마다 촛불 묶음 판 하나 — 묶음(MultiMesh) 자리는 _flush_batches가, 따로 놓은 모델은 여기서 모은다.
func _build_candles() -> void:
	for c: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var tips := FireFx.flame_tips(mi.mesh)
		if tips.is_empty():
			continue
		var xf := kit._local_xform(mi, self)
		for tip in tips:
			_candle_xfs.append(xf * FireFx.candle_xf(tip))
	if not _candle_xfs.is_empty():
		add_child(FireFx.candles(_candle_xfs))


## 불구덩이 속 숯불 바닥(fire_pit 모델 안쪽, g1.3.99 EmberBed): 재 둔덕 + 숯 조각 무더기 + 타 들어간 통나무 셋. wid = 구덩이 폭,
## pal = 불 색(화로가 룬 금빛·뒤틀린 자주면 숯 빛도 같이). 재 둔덕이 사진 질감의 흰 재(불빛에 하얗게 뜸)를 덮는다.
func _pit_bed(wid: float, base_y: float, pal := "ember") -> Node3D:
	_pit_n += 1
	var bed := EmberBed.build(kit, wid, pal, hash(map.id) + _pit_n * 7919)
	bed.position = Vector3(0, base_y + 0.185 * wid / EmberBed.UNIT, 0)
	return bed


## 불티: 불 위로 날아오르며 식는 작은 빛 점(더하기 섞기). 입자 수·크기가 작아 그리기 비용은 판 몇 장 수준.
## 재질·판은 모든 불이 같이 쓴다(셰이더 미리 그리기 조합 1개).
static var _ember_mat: StandardMaterial3D
static var _ember_quad: QuadMesh
static var _ember_ramps: Dictionary = {}   ## 불 색(FireFx.SPARK) → 식어 가는 색 띠

func _embers(at: Vector3, r: float, amount: int, rise: float, pal := "ember") -> CPUParticles3D:
	if _ember_mat == null:
		_ember_mat = StandardMaterial3D.new()
		_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_ember_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ember_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_ember_mat.vertex_color_use_as_albedo = true
		_ember_mat.no_depth_test = false
		_ember_mat.disable_receive_shadows = true
		_ember_mat.albedo_texture = _soft_dot()
		_ember_quad = QuadMesh.new()
		_ember_quad.size = Vector2(0.06, 0.06)   # g1.3.78: 0.12는 가까이서 흰 솜 덩이로 보였다(불티는 점)
		_ember_quad.material = _ember_mat
	if not _ember_ramps.has(pal):
		var sc: Array = FireFx.SPARK[pal]
		var gr := Gradient.new()
		gr.set_color(0, Color(sc[0], 1.0))
		gr.set_color(1, Color(sc[2], 0.0))
		gr.add_point(0.35, Color(sc[1], 1.0))
		_ember_ramps[pal] = gr
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = rise / 1.4
	p.preprocess = p.lifetime
	p.randomness = 0.6
	p.lifetime_randomness = 0.5
	p.mesh = _ember_quad
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r
	p.direction = Vector3.UP
	p.spread = 28.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, 0.35, 0)
	p.damping_min = 0.2
	p.damping_max = 0.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.color_ramp = _ember_ramps[pal]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, rise + 2.0, 4))
	return p


## 연기: 불 위로 천천히 오르며 퍼지는 어두운 안개 덩어리 몇 개(불빛 위 하늘을 살짝 가린다).
static var _smoke_mat: StandardMaterial3D
static var _smoke_quad: QuadMesh
static var _smoke_ramp: Gradient
static var _smoke_scale: Curve

func _smoke(at: Vector3, r: float, amount: int) -> CPUParticles3D:
	if _smoke_mat == null:
		_smoke_mat = StandardMaterial3D.new()
		_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_smoke_mat.vertex_color_use_as_albedo = true
		_smoke_mat.disable_receive_shadows = true
		_smoke_mat.albedo_texture = _soft_dot()
		_smoke_quad = QuadMesh.new()
		_smoke_quad.size = Vector2(1.6, 1.6)
		_smoke_quad.material = _smoke_mat
		_smoke_ramp = Gradient.new()
		_smoke_ramp.set_color(0, Color(0.16, 0.1, 0.07, 0.0))
		_smoke_ramp.set_color(1, Color(0.05, 0.05, 0.05, 0.0))
		_smoke_ramp.add_point(0.25, Color(0.14, 0.1, 0.08, 0.32))
		_smoke_ramp.add_point(0.7, Color(0.07, 0.065, 0.06, 0.18))
		_smoke_scale = Curve.new()
		_smoke_scale.add_point(Vector2(0, 0.5))
		_smoke_scale.add_point(Vector2(1, 1.6))
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.randomness = 0.5
	p.mesh = _smoke_quad
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r
	p.direction = Vector3(0.15, 1, -0.1)
	p.spread = 12.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0.05, 0.05, -0.03)
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -12.0
	p.angular_velocity_max = 12.0
	p.scale_amount_curve = _smoke_scale
	p.color_ramp = _smoke_ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-3, -0.5, -3), Vector3(6, 7, 6))
	return p


## 가운데가 밝고 가장자리로 흐려지는 동그란 점 질감(불티·연기 공용).
static var _dot_tex: GradientTexture2D

static func _soft_dot() -> GradientTexture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		_dot_tex = GradientTexture2D.new()
		_dot_tex.gradient = g
		_dot_tex.fill = GradientTexture2D.FILL_RADIAL
		_dot_tex.fill_from = Vector2(0.5, 0.5)
		_dot_tex.fill_to = Vector2(1.0, 0.5)
		_dot_tex.width = 64
		_dot_tex.height = 64
	return _dot_tex


func _light(parent: Node3D, at: Vector3, col: Color, energy: float, rng: float, flicker: bool) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	if flicker:
		l.set_meta("flicker", energy)
	parent.add_child(l)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 14
	return c


func _cone(r: float, h: float) -> CylinderMesh:
	return _cyl(0.0, r, h)


## 납작한 반구(숯 더미 등): 반지름 r, 높이 h.
func _sphere(r: float, h: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h * 2.0
	m.is_hemisphere = true
	m.radial_segments = 12
	m.rings = 4
	return m
