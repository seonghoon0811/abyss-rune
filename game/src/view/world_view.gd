class_name WorldView
extends Node3D
## 규칙 세계(World)를 3D 장면으로 그린다. 규칙을 바꾸지 않고 읽기만 한다.
## 지도가 바뀌면(map_loaded 소식) 지도 그림을 다시 만든다.

var world: World
var map_view: MapView                  ## 지금 지도의 그림
var _views: Dictionary = {}            ## 지도 id → MapView (불러오는 화면에서 전부 미리 짓는다)
var warm_count := 0                    ## 마지막으로 미리 그린 셰이더 조합 수(측정용)
var _warm_seen: Dictionary = {}        ## 그래픽 단계 → 이미 미리 그린 조합 키(ShaderWarmup.seen)
var player_view: ActorView
var _target_marker: MeshInstance3D
var _env: Environment
var _sky_light: DirectionalLight3D
var _vignette: ShaderMaterial
var _zone_k := -1.0   ## g1.3.92 야영지 빛 구역 섞기(0 = 들판 잿빛 황혼, 1 = 야영지 빛의 원). -1 = 다음 그림에 바로 맞춤
var _built_map := ""
var _travel: TravelMarks          ## 다른 지도로 가는 곳 표시(g1.3.132)
var graphics := Graphics.new()
var _lights: Array[OmniLight3D] = []   ## 지도 불빛(등불 제외)
var _lantern: OmniLight3D
var _lantern_top: OmniLight3D   ## 지하: 키 큰 물건의 윗면을 비추는 옅은 빛
var _lantern_self: OmniLight3D   ## 등불이 주인공 제 몸을 비추는 빛(g1.3.196)
var _shadows: ContactShadows     ## 발밑 그림자(주인공·몬스터·사람·짐승)
var _lantern_base := 0.0   ## 지도 빛 범위(불씨가 있으면 그만큼 넓어짐 — 파수꾼 불씨 = 빛 반경, g1.3.115)
var _light_check: float = 0.0
var _flicker: Array[OmniLight3D] = []
var _time := 0.0
var fx: CombatFx
var reach_fx: ReachFx                 ## 하늘에서·땅속으로·밀려오는 벽·늦게 터짐(g1.3.235)
var toss: TossFx                      ## 적이 던지고 굴리는 물건(g1.3.212)
var skill_fx: SkillFx                  ## 스킬·자동 스킬 이펙트(g1.3.53)
var breath_fx: BreathFx               ## 숨등: 날아와 담기는 빛·붓는 순간(g1.3.274)
var _pour_seen := 0
var law_view: DeepLawView             ## 깊은 던전 넷의 규칙 그림
var vfx: VfxKit                       ## 타격 번쩍·불티 줄·잔상 띠·빛(g1.3.130)
var class_fx: ClassFx                  ## 길잡이·점등사 화살·탄·바닥 빛·표식·등불막(g1.3.114)
var glyph_fx: RuneGlyphFx              ## 룬 문자 쓰기·새겨짐·남음(g1.3.125, 기준서 v3)
var form_fx: FormFx                    ## 「다른 기술」이 된 변화의 모습(회오리를 떼어 보냄·하늘 칼·화살비…)
var staff_fx: StaffFx                  ## 점등사 기술의 모습(얼음 파도·어둠·태양의 창·등불·도약·탑)
var path_fx: PathFx                    ## 전직 기술의 모습(제단·겁화·양단·샛별·시위·볕비)
var evo_fx: EvoFx                      ## 기술 변화 셋째 묶음의 모습(돌기둥·봉화·바람길·별자리…)
var axe_fx: AxeFx                      ## 양손도끼 기술의 모습(쪼개지는 땅·솟는 바위·룬 도끼날)
var turn_fx: GlyphFx                   ## 점등사 기술의 바뀐 모습 열두 갈래
var twin_fx: TwinFx                    ## 쌍도끼 기술의 모습(어스름 그림자·벌어지는 상처)
var late_fx: LateFx                    ## 새 무기 마지막 단계가 남기는 것(바위 폭풍·남은 팔·꽃밭…)
var shield_fx: ShieldFx                ## 검과 방패 기술의 모습(판·성문·성벽)
var art_fx: ArtFx                      ## 바탕 기술의 모습(화살·봉화·덫·번개살·서리 각인·검풍)
var bolt_fx: BoltFx
var rune_fx: RuneFx                    ## 룬과 엮은 기술 이펙트: 연쇄 번개·폭발 불덩이·타는 땅
var mod_fx: ModFx                      ## 기술 진화·룬 변화 이펙트·적 상태(g1.3.202)
var morc: MorcView                     ## 모르크 싸움의 물건(사슬 채찍·투구, g1.3.243)
var keeper: KeeperView                 ## 오르엔 싸움의 물건(등불·등 틀·뜰의 등, g1.3.247)
var root_boss: RootView                ## 뿌리의 어미 짐승 싸움의 물건(뿌리 기둥과 새끼)
var predator: PredatorView             ## 결정 포식자 싸움의 물건(기둥과 껍질, g1.3.246)
var rift: RiftView                     ## 균열의 어미 싸움의 물건(목소리와 검은 웅덩이, g1.3.245)
var lord: FortLordView                 ## 얼굴 없는 영주 싸움의 물건(짐 아홉·던지는 창, g1.3.669)
var eater: EaterView                   ## 수로의 포식자 싸움의 물건(빛 도관 다섯, g1.3.670)
var priest: PriestView                 ## 교단 사제장 싸움의 물건(성소의 등 넷과 그림자, g1.3.671)
var carrier: CarryView                 ## 깨어난 거상 마흔하나 싸움의 물건(부품 셋과 쇳물 도랑, g1.3.673)
var mourner: BargonView               ## 묘지의 군주 싸움의 관 여섯(g1.3.681)
var mender: IceLordView               ## 얼음 군주 싸움의 바닥(얼음과 금, g1.3.676)
var swarmer: SwarmView                ## 군체의 어미 싸움의 것(떼·봉인·떨군 빛, g1.3.706)
var roper: KinanView                   ## 줄을 쥔 키난 싸움의 것(큰 두 손·실뜨기 말뚝·울타리, g1.3.749)
var keeper_99: WardenView             ## 마지막 수문장 싸움의 것(창걸이 다섯과 빛나는 창, g1.3.748)
var ember: EmberView                  ## 잿불을 삼킨 것 싸움의 물건(빈 집 셋과 떨어진 창, g1.3.705)
var gulper: LampEaterView              ## 등불을 삼키는 자 싸움의 물건(큰 등 셋과 게운 등, g1.3.672)
var plinth: RingKeeperView             ## 기단의 수호자 싸움의 물건(고리 셋·바닥 여섯 칸, g1.3.661)
var _roe: RoeView = null
var _wet: WetView = null                ## 마딘이 적신 땅(FoeRules wet)
var _ice_floor: IceFloorView = null     ## 서리 등이 얼린 고리와 얼음 낚는 자의 구멍(FoeRules, g1.3.695)
var _case: CaseView = null              ## 문서 지키는 파수장의 문서함(FoeRules case)
var _doors: DoorsView = null            ## 오슬란을 둘러싼 문 넷(FoeRules doors)
var _bales: BalesView = null            ## 깨다 만 거상 둘레의 등짐 셋(FoeRules, g1.3.694)
var _grave: Node3D                     ## 할베르가 지키는 무덤(FoeRules, g1.3.691)
var colossus: ColossusView             ## 거상 싸움의 물건(다음 할 일 판, g1.3.244)
var gatekeeper: GatekeeperView         ## 묘역의 문지기 싸움의 물건(사슬·묘문·문, g1.3.241)
var boss_fx: BossFx                    ## 보스 기술마다 다른 이펙트(g1.3.178: 뼈 창·넋 기둥·사슬·낙석·폭약·룬 빛줄기·촉수·결정)
var body_fx: BodyFx                    ## 공격이 몸에서 나오는 모습: 모으기·지나간 자국·줄기·번쩍(g1.3.373)
var shades: ShadeView                  ## 차례로 내닫는 분신(g1.3.355)
var loot_view: LootView                ## 바닥에 떨어진 장비(g1.3.186)
var hovered_loot := -1                 ## 커서 아래 바닥 장비 id(main이 명령에 넣는다)
var _enemy_views: Dictionary = {}      ## 적 id → EnemyView
var arena: ArenaView                   ## 담·교대 자리·무너지는 옥탑·세워 둔 문짝·굳은 촛농(g1.3.231)
var enemy_shots: EnemyShots            ## 적 투사체 그림(g1.3.129)
var _shot_looks: Dictionary = {}       ## 적 종류 → 쏘는 것의 모양(EnemyShots)
var _pending_says: Dictionary = {}     ## 적 id → 그림이 생기기 전에 온 말(BossRules)
var _pending_barks: Dictionary = {}    ## 적 id → 그림이 생기기 전에 온 대사 소식(g1.3.71)
var hide_player := false               ## 캐릭터 고르는 동안: 규칙 쪽 주인공은 있지만 그리지 않는다(HearthStage)
var extra_feet: Array[CharacterModel] = []   ## 발밑 그림자를 함께 드리울 몸(HearthStage의 인물)
var hovered_id := -1                   ## 커서 아래 적(main이 명령에 넣는다)
var hovered_use := -1                  ## 커서 아래 상호작용 항목(g1.3.126, main이 명령에 넣는다)
var camera: Camera3D                   ## 체력 막대 방향·적 집기에 쓴다(main이 넘김)
var _shake_req := 0.0                  ## 카메라 흔들기 요청(main이 꺼내 CameraRig에 준다)
var _warm_ghoul: EnemyView


var quest_marks := QuestMarks.new()   ## 할 말이 있는 사람 머리 위 느낌표·물음표(g1.3.275)
var crew_view := CrewView.new()   ## 프롤로그 길동무(g1.3.366)
var moss_steps := MossSteps.new()    ## 빛 결정 숲: 밟은 이끼가 늦게 켜진다
var light_trail := LightTrail.new()   ## 할 일 자리 쪽으로 흐르는 바닥 빛길(g1.3.275)


func setup(w: World) -> void:
	crew_view.view = self
	add_child(crew_view)
	add_child(quest_marks)
	add_child(light_trail)
	moss_steps.mossy = func(p: Vector2) -> bool: return map_view != null and map_view.look_at_point(p) == "wood"
	moss_steps.ground_at = func(p: Vector2) -> float: return map_view.terrain.height_at(p) if map_view != null and map_view.terrain != null else 0.0
	add_child(moss_steps)
	world = w
	CameraRig.tune(w.data.section("camera"))
	_build_environment()
	_make_player_view()
	fx = CombatFx.new()
	add_child(fx)
	player_view.fx = fx
	toss = TossFx.new()
	add_child(toss)
	toss.setup(EnvKit.new())
	skill_fx = SkillFx.new()
	add_child(skill_fx)
	skill_fx.setup(world, player_view, fx)
	enemy_shots = EnemyShots.new()   # g1.3.129 적 투사체(원거리 역할)
	add_child(enemy_shots)
	for k: String in world.data.section("enemies"):
		var c: Variant = world.data.section("enemies")[k]
		if c is Dictionary and (c as Dictionary).has("shot"):
			_shot_looks[k] = str(((c as Dictionary)["shot"] as Dictionary).get("look", "quarrel"))
	vfx = VfxKit.new()
	add_child(vfx)
	arena = ArenaView.new()
	add_child(arena)
	class_fx = ClassFx.new()
	add_child(class_fx)
	class_fx.setup(world, player_view, skill_fx, fx)
	class_fx.vfx = vfx
	class_fx.enemy_at = func(id: int) -> Vector3:   # 표식은 규칙 자리가 아니라 그려진 몸을 따라간다
		var ev: EnemyView = _enemy_views.get(id)
		return ev.position if ev != null else Vector3.INF
	skill_fx.vfx = vfx
	breath_fx = BreathFx.new()
	add_child(breath_fx)
	breath_fx.setup(vfx, player_view)
	glyph_fx = RuneGlyphFx.new()
	add_child(glyph_fx)
	glyph_fx.setup(world, player_view)
	mod_fx = ModFx.new()
	add_child(mod_fx)
	mod_fx.setup(world, player_view, skill_fx, fx, vfx)
	rune_fx = RuneFx.new()
	add_child(rune_fx)
	rune_fx.setup(world, player_view, skill_fx, vfx)
	rune_fx.enemy_at = class_fx.enemy_at
	rune_fx.enemy_model = func(id: int) -> CharacterModel:   # 몸에 붙는 불
		var ev: EnemyView = _enemy_views.get(id)
		return ev.model if ev != null else null
	skill_fx.rune_fx = rune_fx
	form_fx = FormFx.new()
	add_child(form_fx)
	form_fx.setup(world, player_view, rune_fx)
	staff_fx = StaffFx.new()
	add_child(staff_fx)
	staff_fx.setup(world, player_view, rune_fx, form_fx)
	class_fx.staff_fx = staff_fx
	path_fx = PathFx.new()
	add_child(path_fx)
	path_fx.setup(world, player_view, rune_fx, form_fx, staff_fx)
	fx.split = path_fx.split
	evo_fx = EvoFx.new()
	add_child(evo_fx)
	evo_fx.setup(world, player_view, rune_fx, form_fx, staff_fx, path_fx)
	art_fx = ArtFx.new()
	add_child(art_fx)
	art_fx.setup(world, player_view, evo_fx, class_fx)
	class_fx.art_fx = art_fx
	bolt_fx = BoltFx.new()
	add_child(bolt_fx)
	bolt_fx.setup(world, player_view, evo_fx)
	class_fx.bolt_fx = bolt_fx
	art_fx.bolt_fx = bolt_fx
	shield_fx = ShieldFx.new()
	add_child(shield_fx)
	shield_fx.setup(world, player_view, rune_fx, path_fx)
	rune_fx.sign_fx = RuneSign.new(shield_fx)
	rune_fx.lantern_fx = LanternFx.new(shield_fx)
	class_fx.shield_fx = shield_fx
	art_fx.shield = shield_fx
	axe_fx = AxeFx.new()
	add_child(axe_fx)
	axe_fx.setup(world, player_view, shield_fx)
	class_fx.axe_fx = axe_fx
	twin_fx = TwinFx.new()
	add_child(twin_fx)
	twin_fx.setup(world, player_view, shield_fx)
	class_fx.twin_fx = twin_fx
	late_fx = LateFx.new()
	add_child(late_fx)
	late_fx.setup(world, player_view, axe_fx, twin_fx)
	skill_fx.late_fx = late_fx
	turn_fx = GlyphFx.new()
	add_child(turn_fx)
	turn_fx.setup(world, player_view, shield_fx, staff_fx)
	law_view = DeepLawView.new()
	law_view.fx = fx
	law_view.vfx = vfx
	law_view.rune_fx = rune_fx
	law_view.views = _enemy_views
	law_view.clips = ActorView.COMBO_CLIPS
	add_child(law_view)
	boss_fx = BossFx.new()
	boss_fx.combat = fx
	boss_fx.impact = fx.impact
	add_child(boss_fx)
	body_fx = BodyFx.new()
	add_child(body_fx)
	body_fx.fx = fx
	body_fx.boss = boss_fx
	body_fx.vfx = vfx
	toss.vfx = vfx
	body_fx.setup(_enemy_views)
	shades = ShadeView.new()
	shades.fx = fx
	add_child(shades)
	reach_fx = ReachFx.new()
	reach_fx.boss = boss_fx
	reach_fx.leaf = toss.meshes("bw_leaf")
	add_child(reach_fx)
	loot_view = LootView.new()
	add_child(loot_view)
	loot_view.setup(world)
	_shadows = ContactShadows.new()
	add_child(_shadows)
	loot_view.vfx = vfx
	_build_target_marker()
	_build_vignette()
	apply_graphics()


## 주인공 그림(직업 무기: 파수꾼 대검 · 길잡이 활 · 점등사 등불 지팡이, g1.3.114).
func _make_player_view() -> void:
	player_view = ActorView.new()
	add_child(player_view)
	player_view.setup_character(world.player, true, weapon_kind(world.player.weapon))
	var socket := player_view.model.add_belt_lantern()
	player_view.model.set_layers(CharacterModel.HERO_LAYER)
	_add_lantern(socket if socket != null else player_view)


## 규칙의 무기 이름(balance classes.*.weapon · kits.*.kind) → 그림 무기 종류.
## 새 무기는 제 모델·동작이 생기면(KitView DATA) 그 종류를 그대로 — 그 전엔 직업 무기를 빌림(wip라 받는 판엔 안 나옴).
## kit = false: 모닥불가 앉기처럼 새 무기 동작이 없는 장면(직업 무기로 앉힘).
static func weapon_kind(w: String, kit := true) -> String:
	if kit and KitView.ready(w):
		return w
	match w:
		"bow", "dual_crossbow", "heavy_crossbow":   # 쌍석궁·대쇠뇌(12-23)는 모델 전이라 장궁을 빌려 그림(연출 전)
			return "bow"
		"staff":
			return "lamp_staff"
	return "greatsword"


## 직업을 바꾼 뒤(World.set_class): 주인공 몸을 새 무기로 다시 짓는다.
func rebuild_player() -> void:
	var old := player_view
	if _lantern != null and is_instance_valid(_lantern):
		_lantern.queue_free()
		_lantern = null
		_lantern_self.queue_free()
		_lantern_top.queue_free()
		_lantern_self = null
	_make_player_view()
	player_view.fx = fx
	player_view.position = old.position
	player_view.rotation = old.rotation
	skill_fx.player_view = player_view
	class_fx.player_view = player_view
	glyph_fx.player_view = player_view
	mod_fx.player_view = player_view
	rune_fx.player_view = player_view
	form_fx.player_view = player_view
	staff_fx.player_view = player_view
	path_fx.player_view = player_view
	evo_fx.player_view = player_view
	art_fx.player_view = player_view
	bolt_fx.player_view = player_view
	shield_fx.player_view = player_view
	axe_fx.player_view = player_view
	twin_fx.player_view = player_view
	late_fx.player_view = player_view
	turn_fx.player_view = player_view
	fx.tele.clear_all()
	law_view.clear_all()
	reach_fx.clear_all()
	body_fx.clear()
	skill_fx.clear_all()
	class_fx.clear_all()
	mod_fx.clear_all()
	rune_fx.clear_all()
	form_fx.clear_all()
	staff_fx.clear_all()
	path_fx.clear_all()
	evo_fx.clear_all()
	art_fx.clear_all()
	bolt_fx.clear_all()
	twin_fx.clear_all()
	late_fx.clear_all()
	turn_fx.clear_all()
	axe_fx.clear_all()
	shield_fx.clear_all()
	breath_fx.actor = player_view
	breath_fx.clear_all()
	old.queue_free()


## 불러오는 화면: 시작 지도의 3D 그림 + 모든 지도의 미니맵 그림을 짓는다. progress(0~1).
## g1.1.10: 던전은 처음 들어갈 때 짓는다(불러오기 시간을 시작 지도만큼으로 — 디아블로·POE도 던전 입구에서 불러오기 화면).
func prepare_maps(ids: Array, minimap: Minimap, progress: Callable) -> void:
	progress.call(0.0)
	await get_tree().process_frame
	var mv := _start_map(world.map.id)
	if mv != null:
		# 큰 들판은 몇 초가 걸린다 → 토막마다 한 프레임씩 그려 불러오는 막대가 얼어붙지 않게(g1.3.361)
		var m := world.data.map(world.map.id)
		var steps := mv.build_steps(m, _nav_of(m))
		get_viewport().disable_3d = true   # 가려진 3D까지 그리느라 토막마다 늦어지지 않게
		for i in steps.size():
			steps[i].call()
			progress.call(0.95 * float(i + 1) / float(steps.size()))
			await get_tree().process_frame
		get_viewport().disable_3d = false
		_views[world.map.id] = mv
	for id: Variant in ids:
		if str(id) == world.map.id or world.data.map(str(id)).markers_of("walk").is_empty():   # 이어진 큰 장은 다가갈 때(look_ahead)
			minimap.prebuild(world.data.map(str(id)))
	progress.call(1.0)
	_rebuild_map()


## 아직 짓지 않은 지도면 3D 그림을 짓는다(보이지 않게). 이미 있으면 아무것도 안 한다.
func build_map(id: String) -> void:
	if _views.has(id):
		return
	if ahead.id == id:   # 짓는 중이던 장을 벌써 넘었다: 불러오는 화면 뒤에서 마저 짓는다
		_views[id] = ahead.finish(world.data, self, _ahead_map)
		return
	var mv := _start_map(id)
	var m := world.data.map(id)
	mv.build(m, _nav_of(m))
	_views[id] = mv


func _nav_of(m: MapDef) -> NavGrid:
	return NavGrid.for_map(m, world.data.num("world.nav_cell"), world.data.num("world.clearance"))


## 지을 빈 화면을 세운다(이미 지은 지도면 null).
func _start_map(id: String) -> MapView:
	if _views.has(id):
		return null
	var m := world.data.map(id)
	var mv := _new_map_view()
	mv.visible = false
	add_child(mv)
	if m.theme == "tower":
		var low := m.id.get_slice("_", 0) + "_01"
		if (world.data.balance["world"]["maps"] as Array).has(low):
			mv.below = world.data.map(low)   # 내려다보이는 아래 지도(없으면 안개만 — 외성 보루 안쪽은 아직 지도가 없다)
	return mv


func has_map(id: String) -> bool:
	return _views.has(id)


## 들판 다음 장을 걷는 동안 지어 둔다(프레임마다, main이 부름).
func look_ahead(minimap: Minimap) -> void:
	_ahead_map = minimap
	if ahead.busy():
		var nid := ahead.id
		var mv := ahead.tick(world.data, self, minimap)
		if mv != null:
			_views[nid] = mv
			_ready_ahead[nid] = true
		return
	if OS.has_feature("web"):   # 웹판은 실이 없다 → 넘을 때 불러오는 화면
		return
	_ahead_t -= _dt
	if _ahead_t > 0.0:
		return
	_ahead_t = 0.5
	var nid2 := SheetAhead.want(world, _views)
	if nid2 != "":
		_drop_far_sheets()
		var mv2 := _new_map_view()
		mv2.kit.share_from(map_view.kit)
		ahead.start(world.data, nid2, mv2, minimap)


## 지도를 막 넘어왔을 때: 이웃한 장 짓기를 기다리지 않고 바로 시작하게.
func hurry_ahead() -> void:
	_ahead_t = 0.0


## 이어진 장은 지금 장과 가장 가까운 것 몇 장만 남긴다.
func _drop_far_sheets() -> void:
	var sheets: Array[String] = []
	for id: String in _views:
		if id != world.map.id and not (_views[id] as MapView).map.markers_of("walk").is_empty():
			sheets.append(id)
	while sheets.size() > SheetAhead.KEEP - 2:
		var far := ""
		var far_d := -1.0
		for id in sheets:
			var b := (_views[id] as MapView).map.bounds
			var d := world.player.pos.distance_to(world.player.pos.clamp(b.position, b.end))
			if d > far_d:
				far_d = d
				far = id
		sheets.erase(far)
		(_views[far] as MapView).queue_free()
		_views.erase(far)
		_ready_ahead.erase(far)


var ahead := SheetAhead.new()
var _ahead_t := 0.0
var _ahead_map: Minimap
var _ready_ahead: Dictionary = {}   ## 걸어서 넘을 장 → true(같은 들판 재료라 따로 훑지 않는다)


func _exit_tree() -> void:
	ahead.drop()


static var prewarm := true   ## 시험 도구만 끈다(소프트웨어 그리기에선 미리 그리기만 4분)


## 불러오는 화면: 게임에 나오는 셰이더 조합을 미리 그려 컴파일해 둔다(걷다가·들어가다가 멈춤 없음).
## 그래픽 단계마다 이미 그린 조합을 기억한다 → 던전을 새로 지은 뒤 부르면 새 조합만 그린다.
func warmup(progress: Callable) -> void:
	if not prewarm:
		return
	var w := ShaderWarmup.new()
	add_child(w)
	if not _warm_seen.has(graphics.level):
		_warm_seen[graphics.level] = {}
	w.seen = _warm_seen[graphics.level]
	var roots: Array[Node] = []
	for v: MapView in _views.values():
		roots.append(v)
	# 전투 연출 견본 + 감염자 한 명(뼈대 메시·덧그리기·재 셰이더)을 주인공 옆에 잠깐 세워 같이 그린다
	var stage := _warm_stage()
	roots.append(stage)
	roots.append(fx)
	roots.append(skill_fx)
	roots.append(class_fx)
	roots.append(rune_fx)
	roots.append(vfx)
	roots.append(glyph_fx)
	var n := w.collect(roots)
	warm_count = n
	var lights: Array[Light3D] = [_lantern]
	for l in _lights:
		lights.append(l)
	await w.run(player_view.position, lights, func(f: float) -> void:
		progress.call(f))
	await _warm_skinned()
	fx.hide_warm()
	skill_fx.hide_warm()
	stage.queue_free()
	w.queue_free()


var _rehearsed: Dictionary = {}   ## "그래픽 단계|직업" → true

func _rehearsal_key() -> String:
	return "%d|%s" % [graphics.level, world.player.class_id]


func needs_rehearsal() -> bool:
	return prewarm and not _rehearsed.has(_rehearsal_key())


## 예행 연습(g1.3.178): 셰이더는 '처음 그리는 순간' 그래픽 장치가 준비하느라 화면이 멈춘다. ShaderWarmup은 재질을 하나씩 세워
## 그리지만, 싸울 때만 생기는 조합(몸 덧그리기·재로 굳음·불티·궤적·예고·날아가는 것)이 빠져 있어 첫 싸움마다 뚝뚝 끊겼다
## (tests/hitch.gd로 셈). → 연습용 규칙 세계를 하나 만들어 이 직업의 평타·기술·대시와 모든 적 종류를 불러오는 화면 뒤에서
## 실제로 한 번 싸우게 한다. 기술·적을 새로 더해도 따로 적어 둘 것이 없다. 진짜 세계(경험치·적·저장)는 건드리지 않는다.
## foes = 모든 적 종류와 쓰러짐까지(직업이 달라도 같으므로 한 번이면 된다).
func rehearse(progress: Callable, foes := true) -> void:
	_rehearsed[_rehearsal_key()] = true
	var real := world
	var spawn_was := World.spawn_default
	World.spawn_default = false
	var rw := World.new(real.data, real.seed_value, real.map.id)
	World.spawn_default = spawn_was
	rw.safe_spots = [] as Array[Vector2]
	rw.entry_spots = [] as Array[Vector2]
	rw.player.place(real.player.pos)
	rw.player.facing = real.player.facing
	rw.player.growth.set_open_all(true)
	rw.player.refresh_stats(true)
	_swap_world(rw)
	if foes:
		_stage_enemies(rw)
	rw.events.drain()
	var cmd := PlayerCmd.new()
	var script: Array[StringName] = [&"", &"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult", &"dash"]
	for n in script.size():
		progress.call(float(n) / float(script.size() + 1))
		for t in REHEARSE_FRAMES:
			var pl := rw.player
			pl.hp = pl.hp_max
			pl.rune = pl.rune_max
			cmd.cursor = pl.pos + Vector2.from_angle(pl.facing) * 3.0
			cmd.attack_held = script[n] == &""
			cmd.attack_pressed = cmd.attack_held and t == 0
			if t == 0 and script[n] != &"":
				if pl.skill_cd.has(script[n]):
					pl.skill_cd[script[n]] = 0.0
				cmd.presses[script[n]] = true
			for _k in REHEARSE_STEPS:
				rw.step(cmd)
				cmd.clear_presses()
			on_events(rw.events.drain())
			await get_tree().process_frame
	if foes:
		await _rehearse_deaths()
	progress.call(1.0)
	_swap_world(real)
	_clear_enemy_views()
	skill_fx.clear_all()
	class_fx.clear_all()
	glyph_fx.clear_all()
	mod_fx.clear_all()
	rune_fx.clear_all()
	form_fx.clear_all()
	staff_fx.clear_all()
	path_fx.clear_all()
	evo_fx.clear_all()
	art_fx.clear_all()
	bolt_fx.clear_all()
	twin_fx.clear_all()
	late_fx.clear_all()
	turn_fx.clear_all()
	axe_fx.clear_all()
	shield_fx.clear_all()
	breath_fx.clear_all()
	law_view.clear_all()
	enemy_shots.clear_all()
	fx.clear_all()
	_shake_req = 0.0
	skill_fx.take_shake()
	player_view.model.reset_cloak()
	await get_tree().process_frame


const REHEARSE_FRAMES := 26   ## 기술 하나에 그리는 프레임 수
const REHEARSE_STEPS := 4     ## 한 프레임에 돌리는 규칙 칸(4칸 = 0.067초 → 기술 하나에 1.7초)


## 지도 훑기(g1.3.178): 카메라를 지도 곳곳으로 옮겨 한 프레임씩 그린다. 그림자 켠 불·뒤집힌 모형·사람처럼 재질 하나씩 세워 그려선
## 안 나오는 조합까지, 걸어가다 처음 화면에 들어올 때가 아니라 불러오는 화면 뒤에서 준비되게.
func sweep(progress: Callable) -> void:
	var key := "지도|%d|%s" % [graphics.level, world.map.id]
	if _rehearsed.has(key) or camera == null or not prewarm:
		return
	_rehearsed[key] = true
	var spots: Array[Vector3] = []
	var b := world.map.bounds
	var y := b.position.y + SWEEP_STEP * 0.5
	while y < b.end.y:
		var x := b.position.x + SWEEP_STEP * 0.5
		while x < b.end.x:
			var p := world.nav.nearest_walkable(Vector2(x, y), SWEEP_STEP * 0.5)
			if p != Vector2.INF:
				spots.append(Vector3(p.x, 0.0, p.y))
			x += SWEEP_STEP
		y += SWEEP_STEP
	var cam_at := camera.global_position
	for i in spots.size():
		_light_focus = spots[i]
		_budget_lights()
		camera.global_position = cam_at + spots[i] - player_view.position
		if i % 4 == 0:
			progress.call(float(i) / float(spots.size()))
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_light_focus = Vector3.INF
	camera.global_position = cam_at
	_budget_lights()


## 이 그래픽 단계에서 훑어 둔 지도인가(아니면 처음 들어갈 때 불러오는 화면 뒤에서 훑는다).
func is_swept(id: String) -> bool:
	return OS.has_feature("web") or _ready_ahead.has(id) or _rehearsed.has("지도|%d|%s" % [graphics.level, id])


const SWEEP_STEP := 22.0
var _light_focus := Vector3.INF   ## 지도 훑는 동안 불빛을 고르는 가운데(보통은 주인공)


func _swap_world(w: World) -> void:
	world = w
	player_view.entity = w.player
	skill_fx.world = w
	class_fx.world = w
	glyph_fx.world = w
	mod_fx.world = w
	rune_fx.world = w
	form_fx.world = w
	staff_fx.world = w
	path_fx.world = w
	evo_fx.world = w
	art_fx.world = w
	bolt_fx.world = w
	shield_fx.world = w
	axe_fx.world = w
	twin_fx.world = w
	late_fx.world = w
	turn_fx.world = w


## 연습 상대: 모든 적 종류 하나씩 + 정예·네임드·보스(기술 예고 모양까지). 주인공 앞 둘레에 세운다.
func _stage_enemies(rw: World) -> void:
	var kinds: Array = []
	var cfg := rw.data.section("enemies")
	for k: String in cfg:
		if cfg[k] is Dictionary and (cfg[k] as Dictionary).has("radius"):
			kinds.append([k, ""])
	for r: Array in [["brute", "elite"], ["warden", "named"], ["slaver", "named"], ["brute", "boss"]]:
		if cfg.has(r[0]):
			kinds.append(r)
	for i in kinds.size():
		var a := rw.player.facing + (float(i % 6) - 2.5) * 0.45
		var at := rw.player.pos + Vector2.from_angle(a) * (2.4 + 1.5 * float(i / 6))
		var e := rw.add_enemy(str(kinds[i][0]), at)
		e.apply_rank(str(kinds[i][1]), rw.data.section("spawn"), "")
		rw.give_moves(e)
		e.home = rw.player.pos
		e.hp = maxf(e.hp, 1e6)
		e.hp_max = e.hp
		e.wake()


## 맞은 번쩍·커서 빛 → 재로 굳어 부서짐: 살아 있는 몸 그림 전부에 한 번씩.
func _rehearse_deaths() -> void:
	player_view.model.hurt(Vector2.RIGHT, 1.0)
	for v: EnemyView in _enemy_views.values():
		v.on_hit(true, false)
		v.hovered = true
	for _i in 3:
		await get_tree().process_frame
	for v: EnemyView in _enemy_views.values():
		v.model.petrify(v.global_position.y - 0.1, v.global_position.y + 2.0)
		v.model.crumble(0.3, 0.5)
		fx.ash_burst(v.global_position, 1.6, 1.0)
	for _i in 3:
		await get_tree().process_frame


func _new_map_view() -> MapView:
	var mv := MapView.new()
	var yaw := deg_to_rad(world.data.num("camera.yaw"))
	mv.cam_dir = Vector2(sin(yaw), cos(yaw))
	return mv


func apply_graphics() -> void:
	graphics.apply(get_viewport(), _sky_light, _env)
	if skill_fx != null:
		skill_fx.quality = graphics.fx_quality()
	if class_fx != null:
		class_fx.quality = graphics.fx_quality()
		vfx.quality = graphics.fx_quality()
	if mod_fx != null:
		mod_fx.quality = graphics.fx_quality()
	if rune_fx != null:
		rune_fx.quality = graphics.fx_quality()
		form_fx.quality = graphics.fx_quality()
		staff_fx.quality = graphics.fx_quality()
		path_fx.quality = graphics.fx_quality()
		evo_fx.quality = graphics.fx_quality()
		art_fx.quality = graphics.fx_quality()
		bolt_fx.quality = graphics.fx_quality()
		shield_fx.quality = graphics.fx_quality()
		axe_fx.quality = graphics.fx_quality()
		twin_fx.quality = graphics.fx_quality()
		late_fx.quality = graphics.fx_quality()
		turn_fx.quality = graphics.fx_quality()
	_light_check = 0.0


## 창 크기가 바뀌면 3D 해상도 비율만 다시 맞춘다(화소 상한, Graphics.render_scale).
func fit_render_scale() -> void:
	get_viewport().scaling_3d_scale = graphics.render_scale(DisplayServer.window_get_size())


func cycle_graphics() -> String:
	graphics.cycle()
	apply_graphics()
	return graphics.label()


func set_graphics(l: int) -> String:
	graphics.set_level(l)
	apply_graphics()
	return graphics.label()


func lower_graphics() -> String:
	graphics.lower()
	apply_graphics()
	return graphics.label()


func on_events(list: Array[Dictionary]) -> void:
	for e in list:
		if e["kind"] == &"skill_strike":
			rune_fx.sigil(e)
		if bolt_fx.on_event(e):   # 쇠뇌를 든 길잡이의 것은 여기서 다 그린다
			e["form_drawn"] = true
			e["art_drawn"] = true
			e["rune_drawn"] = true
		elif late_fx.on_event(e) or shield_fx.on_event(e) or axe_fx.on_event(e) or twin_fx.on_event(e) or turn_fx.on_event(e):
			e["form_drawn"] = true
			e["rune_drawn"] = true
		elif evo_fx.on_event(e):
			e["form_drawn"] = true
			e["rune_drawn"] = true
		elif form_fx.on_event(e):
			e["form_drawn"] = true   # 기술이 통째로 바뀌었으니 바탕 기술의 모습은 그리지 않는다
			e["rune_drawn"] = true
		elif path_fx.on_event(e):
			e["form_drawn"] = true
			e["rune_drawn"] = true
		elif staff_fx.on_event(e):
			e["form_drawn"] = true
			e["rune_drawn"] = true
		elif rune_fx.on_event(e):
			e["rune_drawn"] = true   # 룬 모습으로 그렸으니 옛 고리·금빛 호는 그리지 않는다
		elif art_fx.on_event(e):
			e["art_drawn"] = true
			e["rune_drawn"] = true
		if e["kind"] == &"skill_strike" and e.has("rune_drawn") and not e.has("form_drawn") and not e.has("art_drawn") and art_fx.on_event(e):
			e["art_drawn"] = true   # 룬이 얹힌 때에도 바탕의 칼빛은 새 그림으로
		class_fx.on_event(e)
		arena.on_event(e)
		if is_instance_valid(gatekeeper):
			gatekeeper.on_event(e)
		if is_instance_valid(morc):
			morc.on_event(e)
		if is_instance_valid(colossus):
			colossus.on_event(e)
		if is_instance_valid(plinth):
			plinth.on_event(e)
		if is_instance_valid(lord):
			lord.on_event(e)
		if is_instance_valid(eater):
			eater.on_event(e)
		if is_instance_valid(priest):
			priest.on_event(e)
		if is_instance_valid(gulper):
			gulper.on_event(e)
		if is_instance_valid(ember):
			ember.on_event(e)
		if is_instance_valid(swarmer):
			swarmer.on_event(e)
		if is_instance_valid(keeper_99):
			keeper_99.on_event(e)
		if is_instance_valid(roper):
			roper.on_event(e)
		if is_instance_valid(carrier):
			carrier.on_event(e)
		if is_instance_valid(mender):
			mender.on_event(e)
		if is_instance_valid(mourner):
			mourner.on_event(e)
		if is_instance_valid(rift):
			rift.on_event(e)
		if is_instance_valid(predator):
			predator.on_event(e)
		if is_instance_valid(root_boss):
			root_boss.on_event(e)
		if is_instance_valid(keeper):
			keeper.on_event(e)
		mod_fx.on_event(e)
		crew_view.on_event(e)
		loot_view.on_event(e)
		match e["kind"]:
			&"map_loaded":
				_rebuild_map()
				light_trail.stop()
				map_view.reset_walks()   # 저장을 불러왔으면 이야기 속 사람도 그때 자리에(g1.3.275)
				_sync_places()
				_clear_enemy_views()
				enemy_shots.clear_all()
				fx.tele.clear_all()
				skill_fx.clear_all()
				class_fx.clear_all()
				glyph_fx.clear_all()
				mod_fx.clear_all()
				rune_fx.clear_all()
				form_fx.clear_all()
				staff_fx.clear_all()
				path_fx.clear_all()
				evo_fx.clear_all()
				art_fx.clear_all()
				bolt_fx.clear_all()
				twin_fx.clear_all()
				late_fx.clear_all()
				turn_fx.clear_all()
				axe_fx.clear_all()
				shield_fx.clear_all()
				loot_view.terrain_h = Callable(map_view.terrain, "height_at") if map_view != null and map_view.terrain != null else Callable()
			&"recall_done", &"portal_used":
				_on_recall_arrive()
			&"door_opened":
				if map_view.doors != null:
					map_view.doors.open_door(str(e["id"]), true)
			&"flag_set":
				if map_view.halls != null:
					map_view.halls.sync_fires(world, true)   # 큰 등불(g1.3.178)
				_sync_places()
			&"places_changed":
				_sync_places()
			&"vigil_started":
				if map_view != null:
					map_view.set_vigil(str(e["id"]), true, str(e.get("flag", "-")))
			&"vigil_failed":
				if map_view != null:
					map_view.set_vigil(str(e["id"]), false, str(e.get("flag", "-")))
			&"light_trail":
				light_trail.flow(e["path"], float(e["time"]), map_view.terrain if map_view != null else null)
			&"lamp_lit":
				if map_view != null:
					_add_lamp_light(map_view.light_lamp(str(e["id"]), true))
			&"hold_freed":
				if map_view != null:
					map_view.apply_holds(world)
			&"interact_done":
				if map_view != null and map_view.inter_view != null:
					map_view.inter_view.on_done(str(e["id"]))
			&"interact_hit":
				if map_view != null and map_view.inter_view != null:
					map_view.inter_view.on_hit(str(e["id"]))
				_shake_req = maxf(_shake_req, 0.06)
			&"interact_broken":
				if map_view != null and map_view.inter_view != null:
					map_view.inter_view.on_broken(str(e["id"]), world.inter)
				if map_view != null and str(e["what"]) == "cage":
					map_view.apply_holds(world)   # 갇힌 사람이 사라지고 야영지에 나타남
				_shake_req = maxf(_shake_req, 0.18)
			&"npc_talk":
				if map_view != null:
					map_view.talk_begin(str(e["who"]), player_view.position)
			&"npc_talk_end":
				if map_view != null:
					map_view.talk_end()
			&"embers_offered":
				_camp_light(true)
			&"enemy_bark":
				var bv: EnemyView = _enemy_views.get(int(e["id"]))
				if bv != null:
					_say_bark(bv, e)
				else:
					_pending_barks[int(e["id"])] = e   # 같은 칸에 막 생긴 적: 그림이 생기면 그때 띄움
			&"thrall_loose":
				var lv: EnemyView = _enemy_views.get(int(e["id"]))
				if lv != null:
					lv.bark(Barks.loosed(int(e["id"])), Barks.color("raiders"), false)
			&"rune_break":
				_on_rune_break(e)
			&"law_knock", &"law_burst", &"law_beam_warn", &"law_beam", &"law_shadow_kept", &"law_pour", &"law_red_warn", &"law_red":
				_shake_req = maxf(_shake_req, law_view.on_event(e))
			&"horde_wave":
				_on_horde_wave(e)
			&"enemy_rise":
				var rp: Vector2 = e["pos"]
				var ra := Vector3(rp.x, 0.0, rp.y)
				fx.ash_burst(ra, 0.7, 1.0)
				if fx.impact != null:
					fx.impact.dust(ra, 4, 0.5, 2.0, 1.2, 0.5, Vector3.UP, 0.4)
			&"horde_hush":
				_hush_t = float(e["time"])
				_shake_req = maxf(_shake_req, 0.12)
			&"horde_end":
				if bool(e["won"]):
					var hc := player_view.position
					vfx.star(hc + Vector3(0, 1.3, 0), RUNE_GOLD, 3.0, 0.3, 5.0)
					vfx.ring_burst(hc, RUNE_GOLD, 40, 9.0)
					fx.shock(hc, 7.0, 0.8, RUNE_GOLD)
			&"kindle_step":
				if int(e["step"]) > 0:
					var kc := player_view.position
					vfx.ring_burst(kc, RUNE_GOLD, 16 * int(e["step"]), 4.0 + float(e["step"]))
					fx.shock(kc, 2.0 + float(e["step"]), 0.6, RUNE_GOLD)
			&"kindle_banked":
				var bc := player_view.position
				for mk in world.map.markers_of("lamp"):
					var ml := MapDef.marker_pos(mk)
					if ml.distance_to(world.player.pos) < 5.0:
						vfx.arc(bc + Vector3(0, 1.0, 0), Vector3(ml.x, 2.0, ml.y), Color(RUNE_GOLD, 2.0), 0.22, 0.7, 0.8)
			&"hit":
				_on_hit(e)
			&"swing":
				_on_swing(e)
			&"skill_strike":
				if not class_fx.active() and not e.has("form_drawn") and not e.has("art_drawn"):
					skill_fx.on_skill_strike(e)
			&"delayed_strike":
				if str(e["sub"]) == "late_shadow":
					law_view.on_event(e)
				elif not e.has("rune_drawn"):
					skill_fx.on_delayed_strike(e)
			&"auto_afterimage":
				if not e.has("ranged"):
					skill_fx.on_afterimage(e, ActorView.COMBO_CLIPS[ActorView.COMBO_CLIPS.size() - 1])
			&"auto_wave":
				if not e.has("style"):
					skill_fx.on_wave(e)
			&"enemy_tele":
				var o: Dictionary = e["o"]
				if str(o.get("tell", "")) == "body":   # 짐승(g1.3.232): 바닥에 그리지 않고 눈빛·몸짓으로 알린다
					var tv: EnemyView = _enemy_views.get(int(e["id"]))
					if tv != null:
						tv.tell(float(o["delay"]))
					continue
				fx.telegraph_order(int(e["id"]), o, float(o["delay"]))
				var by := world.enemy_by_id(int(e["id"]))
				var gone := toss.launch(int(e["id"]), o, _toss_tail(o, BodyFx.look(by)["col"] if by != null and by.grand() else null))
				if str((o.get("toss", {}) as Dictionary).get("how", "")) == "leash" and _enemy_views.has(int(e["id"])):
					var span := TossFx.leash_span(o)
					(_enemy_views[int(e["id"])] as EnemyView).hide_gate(span.x, span.y)
				elif gone > 0.0 and _enemy_views.has(int(e["id"])):
					(_enemy_views[int(e["id"])] as EnemyView).hide_relic(gone)
				boss_fx.pre(o, float(o["delay"]))
				body_fx.pre(_enemy_views.get(int(e["id"])), o, float(o["delay"]))
				reach_fx.pre(int(e["id"]), o, float(o["delay"]))
				if str(o["fx"]) == "splash" and str(o["shape"]) == "line":   # 바닥을 타고 밀려가는 물마루
					var crest := WaveCrest.new()
					add_child(crest)
					crest.setup(world.enemy_by_id(int(e["id"])), o, float(o["delay"]))
				if o.has("shade"):
					var sb := world.enemy_by_id(int(e["id"]))
					if sb != null:
						var other := str((o["shade"] as Dictionary).get("foe", ""))   # 제 분신이 아니라 부리는 짐승이 달려 나온다(이벤)
						shades.raise(sb, _shade_cfg(sb, o["shade"]) if other == "" else world.data.section("enemies")[other], o, float(o["delay"]))
			&"enemy_blink":   # 보스 순간이동(g1.3.129): 떠난 자리·나타난 자리에 검은 충격
				var bf: Vector2 = e["from"]
				var bt: Vector2 = e["to"]
				if is_instance_valid(rift) and rift.owns(int(e["id"])):   # 어미는 소리 없이 솟는다(RiftView)
					continue
				fx.shock(Vector3(bf.x, 0.1, bf.y), 2.2, 0.35, Color(0.55, 0.35, 0.9))
				fx.shock(Vector3(bt.x, 0.1, bt.y), 2.6, 0.45, Color(0.6, 0.4, 1.0))
				_shake_req = maxf(_shake_req, 0.12)
			&"horde_rise":   # 재 떼가 바닥에서 일어남(g1.3.211)
				var hp: Vector2 = e["pos"]
				vfx.sparks(Vector3(hp.x, 0.15, hp.y), Vector3.UP, Color(0.62, 0.6, 0.58), 7, 3.0, 60.0, 0.5, 0.35, 5.0)
			&"coffin_open":   # 묘소: 관 뚜껑이 밀린다(g1.3.336)
				var co: Vector2 = e["pos"]
				vfx.sparks(Vector3(co.x, 0.15, co.y), Vector3.UP, Color(0.6, 0.6, 0.62), 5, 2.4, 60.0, 0.5, 0.35, 5.0)
				if map_view.crypt_view != null:
					map_view.crypt_view.on_open(str(e["room"]), int(e["i"]))
			&"bell_big":
				_shake_req = maxf(_shake_req, 0.18)
			&"bell_small":
				var bp: Vector2 = e["pos"]
				fx.shock(Vector3(bp.x, 0.1, bp.y), 4.5, 0.6, Color(0.62, 0.78, 1.0))
			&"watch_horn":
				_shake_req = maxf(_shake_req, 0.15)
				if bool(e["by_hand"]):
					var wp: Vector2 = e["pos"]
					fx.shock(Vector3(wp.x, 0.1, wp.y), 6.0, 0.7, Color(0.95, 0.82, 0.55))
			&"feud_hit":   # 수비대와 약탈단이 서로 때린다
				var ft: Vector2 = e["pos"]
				vfx.sparks(Vector3(ft.x, 1.1, ft.y), Vector3.UP, Color(0.75, 0.7, 0.62), 4, 2.6, 60.0, 0.35, 0.3, 5.0)
			&"horde_start", &"horde_wave":
				_shake_req = maxf(_shake_req, 0.2)
			&"boss_away":
				_on_boss_away(e)
			&"enemy_summoned" when e.get("runs", false):   # 산 것은 제 발로 달려온다: 솟는 자리가 없다
				pass
			&"enemy_summoned":   # 부르기: 졸개가 땅에서 솟는 자리
				var sp: Vector2 = e["pos"]
				var se := world.enemy_by_id(int(e["id"]))
				if se != null:
					boss_fx.summon_at(Vector3(sp.x, 0.0, sp.y), se.kind)
				else:
					fx.shock(Vector3(sp.x, 0.1, sp.y), 1.6, 0.5, Color(0.9, 0.5, 0.3))
			&"foe_cue":
				var cv: EnemyView = _enemy_views.get(int(e["id"]))
				if cv != null:
					cv.cue(str(e["cue"]), float(e["t"]))
			&"troop_horn":   # 조장이 나팔을 든다(g1.3.434): 끊을 수 있다는 것이 보여야 한다
				var hv: EnemyView = _enemy_views.get(int(e["id"]))
				if hv != null:
					hv.note("지원을 부른다", Color(1.0, 0.84, 0.5))
			&"troop_horn_cut":
				var kv: EnemyView = _enemy_views.get(int(e["id"]))
				if kv != null:
					kv.note("나팔이 끊겼다", Color(1.0, 0.84, 0.5))
			&"troop_called":
				var tp: Vector2 = e["pos"]
				fx.shock(Vector3(tp.x, 0.1, tp.y), 5.0, 0.7, Color(0.95, 0.82, 0.55))
			&"troop_raised":
				var rp: Vector2 = e["pos"]
				fx.shock(Vector3(rp.x, 0.1, rp.y), 1.5, 0.5, Color(0.7, 0.85, 0.95))
				vfx.sparks(Vector3(rp.x, 0.3, rp.y), Vector3.UP, Color(0.7, 0.85, 0.95), 10, 3.0, 50.0, 0.6, 0.35, 5.0)
			&"player_snared":
				toss.snare(player_view, world.player)
			&"enemy_tele_cancel":
				fx.cancel_telegraph(int(e["id"]))
				toss.cancel(int(e["id"]))
				reach_fx.cancel(int(e["id"]))
				body_fx.cancel(int(e["id"]))
				shades.cancel(int(e["id"]))
			&"hound_named", &"hound_called":   # 부른 이름(FoeRules): 부르는 글자와 목줄이 같은 빛깔
				var dog: EnemyView = _enemy_views.get(int(e["id"]))
				var tag: Array = (world.data.section("named")["rules"]["chain_gas"]["names"]["list"] as Array)[int(e["n"])]
				var tc := Color(float(tag[1][0]), float(tag[1][1]), float(tag[1][2]))
				if dog != null:
					for o: EnemyView in _enemy_views.values():
						if e["kind"] == &"hound_called" and o != dog and world.foe_rules.name_of(o.enemy) >= 0:
							var oc: Array = (world.data.section("named")["rules"]["chain_gas"]["names"]["list"] as Array)[world.foe_rules.name_of(o.enemy)][1]
							FoeRuleView.collar(o, Color(float(oc[0]), float(oc[1]), float(oc[2])))
					FoeRuleView.collar(dog, tc, e["kind"] == &"hound_called")
					if e["kind"] == &"hound_called":
						dog.note(str(tag[0]), tc)
				var by: EnemyView = _enemy_views.get(int(e.get("by", -1)))
				if by != null:
					by.bark(str(e["text"]), tc, false)
			&"debt_line":
				var gv: EnemyView = _enemy_views.get(int(e["id"]))
				if gv != null:
					FoeRuleView.debt(gv, int(e["n"]))
					var say: String = {"full": "빚 다섯 줄", "torn": "장부 한 줄 찢음", "clear": "빚 두 줄 지움"}.get(str(e["how"]), "")
					if say != "":
						gv.note(say, FoeRuleView.OWED)
			&"roe_burst", &"roe_full":   # 녹물 어미의 물알: 터지고 다시 찬다
				if is_instance_valid(_roe) and _roe.owns(int(e["id"])):
					if e["kind"] == &"roe_burst":
						_roe.pop(int(e["i"]))
					else:
						_roe.fill()
			&"bales_set", &"bales_lit", &"bale_spared":   # 깨다 만 거상의 등짐
				if is_instance_valid(_bales) and _bales.owns(int(e["id"])):
					match e["kind"]:
						&"bales_set":
							_bales.reset()
						&"bales_lit":
							_bales.light(true)
						_:
							_bales.spend(int(e["i"]))
							var hv: EnemyView = _enemy_views.get(int(e["id"]))
							if hv != null:
								hv.note("짐을 피해 비틀거림", BalesView.WARM)
			&"ear_listen", &"ear_miss", &"ear_fooled":   # 벽에 귀를 댄 톨
				var ev: EnemyView = _enemy_views.get(int(e["id"]))
				if ev != null:
					if e["kind"] == &"ear_miss":
						ev.note("발소리를 놓침", Color(0.93, 0.80, 0.58))
					else:
						ev.bark(str(e["text"]), Color(0.93, 0.84, 0.70), false)
			&"ticket_given", &"ticket_call":   # 제7호의 대기 번호
				var nv: EnemyView = _enemy_views.get(int(e["id"]))
				if nv != null:
					nv.bark(str(e["text"]), Color(0.80, 0.90, 1.0), false)
				if e["kind"] == &"ticket_call":
					var tk := TicketView.new()
					add_child(tk)
					tk.setup(e["pts"], int(e["n"]), float(e["t"]), vfx, fx)
			&"case_set", &"case_touched", &"case_fell":   # 문서 지키는 파수장의 문서함
				if is_instance_valid(_case) and _case.owns(int(e["id"])):
					match e["kind"]:
						&"case_set":
							_case.stand()
						&"case_touched":
							_case.rattle()
							var cv: EnemyView = _enemy_views.get(int(e["id"]))
							if cv != null:
								cv.bark(str(e["text"]), Color(0.92, 0.86, 0.76), false)
						_:
							_case.fall()
			&"king_door_go", &"king_door_shut", &"king_doors":   # 오슬란의 문 넷
				if is_instance_valid(_doors) and _doors.owns(int(e["id"])):
					match e["kind"]:
						&"king_door_go":
							_doors.call_to(int(e["i"]))
							var gv: EnemyView = _enemy_views.get(int(e["id"]))
							if gv != null:
								gv.bark(str(e["text"]), Color(0.92, 0.86, 0.76), false)
						&"king_door_shut":
							_doors.shut(int(e["i"]))
							var kv: EnemyView = _enemy_views.get(int(e["id"]))
							if kv != null:
								kv.note("문을 닫는 동안 등이 빔", DoorsView.WARM)
						_:
							_doors.reset(bool(e["done"]))
			&"rime_set", &"rime_gone", &"foe_slipped", &"hole_open", &"hole_shut", &"hole_bite":
				if is_instance_valid(_ice_floor):
					_ice_event(e)
			&"wet_set", &"wet_gone", &"log_doused":   # 불 끄는 마딘의 젖은 땅
				if is_instance_valid(_wet):
					match e["kind"]:
						&"wet_set":
							_wet.soak(int(e["n"]), e["pos"], float(e["r"]), float(e["life"]))
						&"wet_gone":
							_wet.dry(int(e["n"]))
						_:
							_wet.hiss(e["pos"])
							toss.cancel(int(e["id"]))
							var mv: EnemyView = _enemy_views.get(int(e["id"]))
							if mv != null:
								mv.bark(str(e["text"]), Color(0.86, 0.90, 0.95), false)
			&"rope_lost":   # 승강로 파수병이 줄을 놓쳤다: 쥐고 있던 추가 제 머리 위로 떨어진다
				toss.cancel(int(e["id"]))
				var rp: Vector2 = e["pos"]
				fx.shock(Vector3(rp.x, 0.1, rp.y), 2.4, 0.45, Color(0.72, 0.66, 0.56))
				vfx.sparks(Vector3(rp.x, 1.6, rp.y), Vector3.UP, Color(1.0, 0.74, 0.4), 26, 5.0, 70.0, 0.6, 0.5, 9.0)
				var rv: EnemyView = _enemy_views.get(int(e["id"]))
				if rv != null:
					rv.note("줄 놓침", Color(1.0, 0.76, 0.42))
			&"order_wait":   # 기관이 다음 명령을 기다린다
				var ov: EnemyView = _enemy_views.get(int(e["id"]))
				if ov != null:
					ov.bark(str(e["text"]), Color(0.72, 0.86, 1.0), false)
			&"foe_stuck":   # 기름칠하는 기계가 담에 박혔다
				var kp: Vector2 = e["pos"]
				var kd: Vector2 = e["dir"]
				fx.shock(Vector3(kp.x, 0.1, kp.y), 2.2, 0.4, Color(0.8, 0.72, 0.6))
				vfx.sparks(Vector3(kp.x, 0.9, kp.y), Vector3(-kd.x, 0.5, -kd.y).normalized(), Color(1.0, 0.72, 0.35), 24, 5.5, 60.0, 0.6, 0.5, 9.0)
				var kv: EnemyView = _enemy_views.get(int(e["id"]))
				if kv != null:
					kv.note("벽에 박힘", Color(1.0, 0.72, 0.35))
			&"off_broken", &"off_back":   # 할베르의 방패: 깨지면 손에서 사라지고, 물러났다 오면 도로 든다
				var sv: EnemyView = _enemy_views.get(int(e["id"]))
				if sv != null and sv.model.off_held != null:
					sv.model.off_held.visible = e["kind"] == &"off_back"
				if e["kind"] == &"off_broken":
					var bp: Vector2 = e["pos"]
					fx.shock(Vector3(bp.x, 0.1, bp.y), 3.0, 0.5, Color(0.92, 0.9, 0.8))
					vfx.sparks(Vector3(bp.x, 1.2, bp.y), Vector3.UP, Color(0.95, 0.85, 0.6), 26, 6.0, 80.0, 0.7, 0.5, 9.0)
			&"shield_laid":
				if is_instance_valid(_grave):
					(_grave.get_node(^"Door") as Node3D).visible = true
			&"foe_signal":
				var sg: EnemyView = _enemy_views.get(int(e["id"]))
				if sg != null:
					sg.signal_fires(int(e["n"]), float(e["time"]))
			&"beast_dusk":
				_dusk_t = float(e["time"])
			&"beast_eyes":
				_light_eyes(e)
			&"beast_growl":
				var gw: EnemyView = _enemy_views.get(int(e["id"]))
				if gw != null:
					gw.tell(1.1, 2.2)
					fx.shock(gw.position + Vector3(0, 0.1, 0), 2.4, 0.5, Color(0.42, 0.4, 0.44))
			&"beast_gorge":
				var gp: Vector2 = e["pos"]
				vfx.sparks(Vector3(gp.x, 0.4, gp.y), Vector3.UP, Color(0.62, 0.6, 0.58), 8, 2.4, 50.0, 0.4, 0.3, 5.0)
			&"boss_strike":
				_on_boss_strike(e)
			&"boss_groggy":
				var gv: EnemyView = _enemy_views.get(int(e["id"]))
				if gv != null:
					match str(e.get("why", "")):
						"wedge":
							gv.note("문짝이 박혔다", Color(1.0, 0.84, 0.5))
						"crash":
							gv.note("껍질이 벗겨졌다", Color(1.0, 0.84, 0.5))
						"jam":
							gv.note("일감이 빠졌다", Color(1.0, 0.84, 0.5))
						"relay":
							gv.note("문짝을 내렸다", ArenaView.SIGNAL)   # 말은 relay_bell이 한다
						_:
							gv.note("무력화!", Color(1.0, 0.84, 0.5))
					fx.shock(gv.position + Vector3(0, 0.1, 0), 3.0, 0.5, Color(1.0, 0.8, 0.45))
				_shake_req = maxf(_shake_req, 0.25)
			&"enemy_say", &"relay_bell":   # 그 싸움에서만 하는 말(BossRules)
				var sv: EnemyView = _enemy_views.get(int(e["id"]))
				if sv != null and str(e["text"]) != "":
					sv.bark(str(e["text"]), Color(0.93, 0.9, 0.82), false)
				elif sv == null:
					_pending_says[int(e["id"])] = str(e["text"])
			&"boss_phase":
				var bv2: EnemyView = _enemy_views.get(int(e["id"]))
				if bv2 != null:
					bv2.on_phase(int(e["phase"]))
				_shake_req = maxf(_shake_req, 0.3)
			&"arena_reset":
				for v: EnemyView in _enemy_views.values():
					v.on_phase(1)
			&"player_hurt":
				var from: Vector2 = e["from"]
				var at := player_view.position
				fx.number(at + Vector3(0, 2.1, 0), float(e["dmg"]), false, true)
				var push := (Vector2(at.x, at.z) - from).normalized()
				fx.spark(at + Vector3(0, 1.2, 0), push, false)
				# 맞은 반응(g1.3.142): 체력 대비 피해 세기로 몸 꺾임·밀림·붉은 번쩍, 흔들림도 세기만큼
				var hk := clampf(float(e["dmg"]) / maxf(world.player.hp_max, 1.0) * 6.0, 0.0, 1.0)
				player_view.model.hurt(push, hk)
				fx.spark(at + Vector3(0, 1.0, 0), push, hk > 0.6)
				_shake_req = maxf(_shake_req, 0.22 + 0.2 * hk)
			&"enemy_blast":
				# 자폭(g1.3.129): 붉은 충격 고리 + 불꽃 — 적 공격 색(아트 규칙 2장)
				var bp: Vector2 = e["pos"]
				var at := Vector3(bp.x, 0.08, bp.y)
				fx.shock(at, float(e["r"]) * 1.1, 0.45, Color(0.85, 0.2, 0.3))
				fx.spark(at + Vector3(0, 0.8, 0), Vector2.RIGHT, true)
				_shake_req = maxf(_shake_req, 0.14)
			&"shot_end":
				enemy_shots.ended(int(e["id"]), str(e["why"]))
				if str(e["why"]) != "fade":
					var sp: Vector2 = e["pos"]
					fx.spark(Vector3(sp.x, 1.15, sp.y), Vector2.RIGHT, false)
			&"pro_cue":
				if str(e["what"]) == "rocks":
					_shake_req = maxf(_shake_req, 0.6)
				elif str(e["what"]) == "wake":
					player_view.model.reset_cloak()
			&"player_down":
				_shake_req = maxf(_shake_req, 0.4)
			&"player_revived":
				player_view.model.reset_cloak()
			&"light_gain":
				breath_fx.gain(e["pos"], str(e["rank"]))
			&"level_up":
				# 레벨업 순간: 발밑에서 금빛 고리 두 겹이 퍼짐(자리 표시 — 스킬·이펙트 다시 만들 때 빛기둥으로)
				var lp := player_view.position + Vector3(0, 0.05, 0)
				fx.shock(lp, 2.4, 0.55, Color(1.0, 0.84, 0.5))
				fx.shock(lp, 4.2, 0.8, Color(1.0, 0.76, 0.4), 0.14)


## 칼이 적에게 닿음: 맞은 적 번쩍·움찔 + 불꽃 + 숫자 + 주인공 동작 잠깐 멈춤(손맛).
func _on_hit(e: Dictionary) -> void:
	var id := int(e["id"])
	var pos: Vector2 = e["pos"]
	var dir: Vector2 = e["dir"]
	var crit := bool(e["crit"])
	var died := bool(e["died"])
	var ev: EnemyView = _enemy_views.get(id)
	var h := 1.2
	if ev != null:
		ev.on_hit(crit, died, dir)
		h = minf(ev.enemy.height * ev.scale_k * 0.62, 2.0)   # 거인도 칼이 닿는 높이에서 튄다(g1.3.241)
	var at := Vector3(pos.x, h, pos.y)
	var auto := str(e.get("src", "")) == "auto"
	var big := not auto and (crit or died or int(e.get("combo", 0)) >= 2 or str(e.get("src", "")) == "skill")
	if bool(e.get("block", false)):
		# 막힘(방패병·드랄 문짝): 쇠 불꽃만 크게 + 흰 충격 고리, 손맛 멈춤 없이 튕겨 나감(숫자는 작게 든 피해)
		fx.spark(at - Vector3(dir.x, 0, dir.y) * 0.45, -dir, true)
		fx.shock(at - Vector3(dir.x, 0, dir.y) * 0.45, 0.9, 0.18, Color(0.9, 0.9, 0.85))
		fx.number(at + Vector3(0, h * 0.5 + 0.2, 0), float(e["dmg"]), false, false, true, id)
		if ev != null:
			ev.bark("막음", Color(0.85, 0.85, 0.8), false)
		return
	fx.spark(at - Vector3(dir.x, 0, dir.y) * 0.25, dir, big)
	# g1.3.130 타격 묶음(VfxKit): 네 갈래 번쩍 + 속도 방향 불티 줄 + 그 자리를 밝히는 빛 — 직업 빛 색으로
	vfx.impact(at - Vector3(dir.x, 0, dir.y) * 0.2, Vector3(dir.x, 0, dir.y), _hit_color(e), big)
	# g1.3.168(지적 13): 머리 위 이름·체력 막대·대사와 겹치지 않게 몸 가운데 높이에서 옆으로 튄다
	fx.number(at + Vector3(0, h * 0.5 + 0.2, 0), float(e["dmg"]), crit, false, auto, id)
	if auto:
		return   # 자동 스킬은 주인공 손을 멈추지 않는다(손맛 멈춤은 내 손으로 벤 것만)
	if world.player.class_id != "berserker":
		return   # 활·지팡이는 멀리서 맞힌다 — 손을 멈추면 쏘는 몸이 끊겨 보인다(손맛은 화살 끝의 빛·숫자로)
	if str((world.player.skills.get(e.get("skill", &""), {}) as Dictionary).get("shape", "")) == "spin":
		return   # 회오리(g1.3.109): 0.2초마다 맞힐 때마다 몸이 멈추면 박자 맞춰 끊겨 '붕쯔붕쯔'(성훈 님 12-21) — 도는 몸은 멈추지 않는다
	player_view.model.hitstop(0.08 if crit or died else 0.05)
	if crit or died:
		_shake_req = maxf(_shake_req, 0.12)


## 직업·기술마다 타격 빛 색(아트 0-4: 붉은색은 적 공격 전용).
func _hit_color(e: Dictionary) -> Color:
	var k := str(e.get("skill", ""))
	if rune_fx != null and k != "" and float(rune_fx.look(StringName(k))["bolt"]) > 0.0:   # 번개를 건 기술은 푸른 불꽃
		return RuneFx.BOLT_L
	match world.player.class_id:
		"hunter":
			return Color(1.0, 0.82, 0.45)
		"mage":
			match str((world.player.skills.get(StringName(k), {}) as Dictionary).get("id", "")):
				"byeorak":
					return RuneFx.BOLT_L
				"sareoreum", "doenseori":
					return StaffFx.ICE_L
				"geuneul":
					return Color(0.6, 0.5, 0.9)
				"haetgwi", "bandi", "deungdae":
					return StaffFx.SUN_L
			return Color(0.6, 0.85, 1.0) if k == "skill_q" or k == "skill_r" else Color(1.0, 0.6, 0.25)
	return Color(1.0, 0.55, 0.22)


## 고유 이펙트마다 화면 흔들림(가까울 때 최대).
const BOSS_FX_SHAKE := {"net": 0.05, "bone": 0.25, "soul": 0.2, "bell": 0.35, "grave": 0.3, "chain": 0.1, "cart": 0.3,
	"rock": 0.3, "blast": 0.45, "rune_beam": 0.2, "rune_cross": 0.3, "rune_burst": 0.42, "rune_ring": 0.28, "lamp_beam": 0.12, "cold_beam": 0.12, "flash": 0.0,
	"void": 0.15, "tendril": 0.22, "gaze": 0.45, "void_burst": 0.4, "brood": 0.25, "void_slash": 0.15, "creep": 0.16, "flood": 0.35, "vent": 0.25, "flare": 0.3,
	"crystal": 0.25, "shard": 0.12, "burrow": 0.45, "prison": 0.3, "shatter": 0.4}


## 보스·네임드 기술이 땅에 떨어짐(g1.3.110): 모양·연출 이름(fx)에 맞게 땅 충격·먼지·돌·흔들림(가까울수록 세게).
func _on_boss_strike(e: Dictionary) -> void:
	var o: Dictionary = e["o"]
	var c: Vector2 = o["center"]
	var dir: Vector2 = o["dir"]
	var at := Vector3(c.x, 0.0, c.y)
	var near := clampf(1.0 - Vector2(player_view.position.x, player_view.position.z).distance_to(c) / 16.0, 0.0, 1.0)
	var impact := fx.impact
	if boss_fx.impact == null:
		boss_fx.impact = impact
	if str(o.get("tell", "")) == "body":   # 이빨과 발: 땅이 갈라지지 않는다. 문 자리의 침·흙과 발톱 자국만
		_beast_strike(o, bool(e["landed"]), near)
		return
	var striker: EnemyView = _enemy_views.get(int(e["id"]))
	boss_fx.tone = BodyFx.tone_of(striker)
	_shake_req = maxf(_shake_req, body_fx.strike(striker, o) * near)
	if float(o.get("linger", 0.0)) > 0.0 and not bool(o.get("lingering", false)) and float((o.get("toss", {}) as Dictionary).get("glow", 0.0)) > 0.0:
		boss_fx.burn(at, float(o.get("r", 1.0)), float(o["linger"]))
	if reach_fx.strike(int(e["id"]), o) or boss_fx.strike(o):   # 기술마다 고유 이펙트(g1.3.178)
		if not bool(o.get("lingering", false)):
			_shake_req = maxf(_shake_req, BOSS_FX_SHAKE.get(str(o.get("fx", "")), 0.2) * near)
		return
	if o.has("ground") and TelegraphFx.matter_of(str(o.get("fx", ""))) == "earth":   # 제 것이 이미 튀었다(BodyFx → SplatFx)
		_shake_req = maxf(_shake_req, 0.3 * near)
		return
	match str(o.get("fx", "slam")):
		"slam":
			if impact != null:
				if str((o.get("toss", {}) as Dictionary).get("mesh", "")) in [TossFx.ARROW, TossFx.SHAFT]:   # 꽂힌 살은 땅을 가르지 않는다
					impact.dust(at, 3, 0.25, 1.8, 0.8, 0.5, Vector3.UP, 0.2)
					_shake_req = maxf(_shake_req, 0.1 * near)
					return
				impact.slam(at, dir, float(o.get("r", 2.5)) * (1.0 if str(o["shape"]) != "cone" else 0.6), body_fx.burns(_enemy_views.get(int(e["id"]))))
			_shake_req = maxf(_shake_req, 0.38 * near)
		"ring":
			var r0 := float(o.get("r0", 0.0))
			var r1 := float(o.get("r", 3.0))
			fx.shock(at + Vector3(0, 0.08, 0), r1, 0.35, Color(0.8, 0.42, 0.28))
			if impact != null:
				for i in 14:
					var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 14.0)
					impact.dust(at + d * lerpf(r0, r1, 0.6), 1, 0.3, 2.5, 1.4, 0.5, d)
			_shake_req = maxf(_shake_req, 0.3 * near)
		"erupt":
			var thrown: Dictionary = o.get("toss", {})
			if bool(o.get("lingering", false)):
				if impact != null:
					impact.dust(at, 2, 0.5, 1.6, 0.9, 0.3, Vector3.UP, 0.2)
				return
			if thrown.has("crumb") and impact != null:   # 던진 흙덩이가 부서지며 이는 먼지
				impact.dust(at, 4, float(o.get("r", 1.2)) * 0.5, 2.4, 1.5, 0.5)
			if float(thrown.get("glow", 0.0)) > 0.0:   # 조각과 흙은 BodyFx가 이미 튀겼다. 달궈진 돌: 불티가 낮게 흩어진다
				vfx.sparks(at + Vector3(0, 0.15, 0), Vector3.UP, Color(0.9, 0.34, 0.12), 12, 3.4, 60.0, 0.35, 0.5, 9.0)
			_shake_req = maxf(_shake_req, 0.2 * near)
		"splash":   # 끼얹은 물: 물줄기가 자리 위로 부채처럼 뿌려지고 뿌연 물안개가 남는다
			var wet := Color(0.62, 0.74, 0.80)
			if bool(o.get("lingering", false)):
				vfx.sparks(at + Vector3(0, 0.1, 0), Vector3.UP, wet, 8, 2.0, 60.0, 0.3, 0.35, 8.0)
			elif str(o["shape"]) == "cone":
				var span := deg_to_rad(float(o["angle"])) * 0.5
				for i in 7:
					var a := dir.rotated(lerpf(-span, span, (float(i) + 0.5) / 7.0))
					var out := Vector3(a.x, 0.0, a.y)
					vfx.sparks(at + out * 0.7 + Vector3(0, 1.0, 0), (out + Vector3(0, 0.35, 0)).normalized(), wet, 9, float(o["length"]) * 2.0, 13.0, 0.75, 0.5, 9.0)
					if impact != null:
						impact.dust(at + out * float(o["length"]) * 0.6, 1, 0.5, 1.8, 1.2, 0.35, out)
			elif str(o["shape"]) == "circle":
				vfx.sparks(at + Vector3(0, 0.15, 0), Vector3.UP, wet, 26, 4.2, 55.0, 0.5, 0.5, 9.0)
			else:   # 줄과 띠: 물은 부은 자리를 따라 튄다(g1.3.912, 전에는 가운데에서만 솟았다)
				for p: Vector3 in _strike_spots(o, 9):
					vfx.sparks(p + Vector3(0, 0.12, 0), Vector3.UP, wet, 7, 3.0, 55.0, 0.5, 0.45, 9.0)
			_shake_req = maxf(_shake_req, 0.12 * near)
		"ice", "ice_wipe":   # 얼음 바닥: 흙먼지 대신 흰 얼음 조각과 서리 김(자리 모양을 따라)
			if bool(o.get("lingering", false)):
				vfx.sparks(at + Vector3(0, 0.1, 0), Vector3.UP, IceLordView.COLD, 6, 1.6, 60.0, 0.3, 0.4, 6.0)
			else:
				for p: Vector3 in _strike_spots(o, 10):
					vfx.sparks(p + Vector3(0, 0.1, 0), Vector3.UP, IceLordView.COLD, 7, 4.6, 42.0, 0.6, 0.5, 11.0)
					if impact != null:
						impact.dust(p, 1, 0.3, 1.9, 1.3, 0.5, Vector3.UP, 0.3)
			_shake_req = maxf(_shake_req, 0.28 * near)
		"rush", "thrust":
			if impact != null:
				var fwd := Vector3(dir.x, 0, dir.y)
				for i in 8:
					impact.dust(at + fwd * float(o["length"]) * (float(i) + 0.5) / 8.0, 1, 0.3, 1.6, 1.2, 0.45, fwd)
			_shake_req = maxf(_shake_req, 0.22 * near)
		"roar", "dusk":
			_shake_req = maxf(_shake_req, 0.45 * near)
		_:   # swipe
			if impact != null:
				impact.scuff(at, dir, float(o.get("length", 3.0)) * 0.8)
			_shake_req = maxf(_shake_req, 0.12 * near)


## 공격 자리 안에 고르게 놓은 점들(튀는 조각이 돋는 곳).
func _strike_spots(o: Dictionary, n: int) -> Array[Vector3]:
	var c: Vector2 = o["center"]
	var d: Vector2 = o["dir"]
	var out: Array[Vector3] = []
	for i in n:
		var u := (float(i) + 0.5) / float(n)
		var p := c
		match str(o["shape"]):
			"line":
				p = c + d * float(o["length"]) * u
			"cone":
				p = c + d.rotated(deg_to_rad(float(o["angle"])) * (fposmod(u * 3.0, 1.0) - 0.5)) * float(o["length"]) * lerpf(0.45, 0.95, u)
			_:
				p = c + Vector2.RIGHT.rotated(TAU * u * 3.0) * lerpf(float(o.get("r0", 0.0)), float(o["r"]), 0.35 + 0.6 * u)
		out.append(Vector3(p.x, 0.0, p.y))
	return out


## 짐승의 물기·덮치기가 닿는 순간(g1.3.232).
func _beast_strike(o: Dictionary, landed: bool, near: float) -> void:
	var c: Vector2 = o["center"]
	var d: Vector2 = o["dir"]
	var fwd := Vector3(d.x, 0.0, d.y)
	var at := Vector3(c.x, 0.0, c.y)
	match str(o.get("fx", "bite")):
		"pounce":
			if fx.impact != null:
				for i in 7:
					var a := fwd.rotated(Vector3.UP, TAU * float(i) / 7.0)
					fx.impact.dust(at + a * 0.35, 1, 0.2, 2.6, 0.8, 0.45, a)
			_shake_req = maxf(_shake_req, 0.2 * near)
		"rush":
			if fx.impact != null:
				for i in 6:
					fx.impact.dust(at + fwd * float(o["length"]) * float(i) / 6.0, 1, 0.2, 1.8, 0.7, 0.4, -fwd)
			_shake_req = maxf(_shake_req, 0.12 * near)
		_:
			vfx.sparks(at + Vector3(0, 0.7, 0), fwd, Color(0.86, 0.84, 0.8), 5, 3.0, 40.0, 0.2, 0.22, 6.0)
	if landed:
		vfx.star(at + Vector3(0, 0.9, 0), Color(1.0, 0.82, 0.7), 0.9, 0.1, 2.5)
		_shake_req = maxf(_shake_req, 0.22)


var _dusk_lit := 0.0
var _dusk_t := 0.0                    ## 울음에 빛이 흔들리는 남은 시간
var _dusk := 0.0                      ## 0 평소 ~ 1 가장 어두움
var _dusk_lantern := 0.0              ## 흔들리기 전 내 등불 세기
var _eyes: Array[Dictionary] = []     ## 어둠 속에서 답하는 눈빛


## 어둠 속 눈빛: 둘레에서 한 쌍씩 차례로 켜졌다가 꺼진다.
func _light_eyes(e: Dictionary) -> void:
	var to: Vector2 = e["to"]
	var i := 0
	for p: Vector2 in e["at"]:
		var pair := CharacterModel.eye_pair()
		add_child(pair)
		pair.position = Vector3(p.x, 0.55 + 0.12 * float(i % 3), p.y)
		pair.look_at(Vector3(to.x, 0.7, to.y), Vector3.UP)
		pair.scale = Vector3.ZERO
		_eyes.append({"n": pair, "t": -0.28 * float(i), "life": float(e["time"])})
		i += 1


## 큰 보스 곁에서는 그 몸에 가려진 주인공을 실루엣으로 보인다(g1.3.311, 균열의 어미 뒤에서 내 자리를 잃었다).
const BEHIND_MIN_R := 0.8   ## 이보다 작은 몸은 주인공을 다 가리지 않는다
const BEHIND_NEAR := 5.0    ## 몸 가장자리에서 이 거리 안(m)
var _behind_k := 0.0


func _see_behind() -> void:
	var near := world.active.any(func(e: Enemy) -> bool:
		return e.alive and e.radius >= BEHIND_MIN_R and (e.rank == "boss" or e.tier == "mid") and e.pos.distance_to(world.player.pos) < e.radius + BEHIND_NEAR)
	_behind_k = move_toward(_behind_k, 1.0 if near else 0.0, 4.0 * _dt)
	player_view.model.see_through(_behind_k)


func _tick_beasts() -> void:
	for i in range(_eyes.size() - 1, -1, -1):
		var y: Dictionary = _eyes[i]
		y["t"] = float(y["t"]) + _dt
		var t := float(y["t"])
		var life := float(y["life"])
		var blink := 0.12 if absf(t - life * 0.55) < 0.06 else 1.0
		(y["n"] as Node3D).scale = Vector3(1.0, blink, 1.0) * maxf(smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(life - 0.25, life, t)), 0.001)
		if t >= life:
			(y["n"] as Node3D).queue_free()
			_eyes.remove_at(i)
	if _dusk_t <= 0.0 and _dusk <= 0.0:
		return
	_dusk_t = maxf(_dusk_t - _dt, 0.0)
	if _dusk <= 0.0 and _lantern != null:
		_dusk_lantern = _lantern.light_energy
	_dusk = move_toward(_dusk, 1.0 if _dusk_t > 0.0 else 0.0, _dt * (2.2 if _dusk_t > 0.0 else 0.9))
	if _lantern != null:   # 내 등불은 꺼지지 않는다: 떨리다가 되살아난다
		var gust := 0.5 + 0.5 * sin(_time * 23.0) * sin(_time * 7.3)
		_lantern.light_energy = _dusk_lantern * lerpf(1.0, 0.62 + 0.3 * gust, _dusk)


## 한 번 휘두름(맞힘 여부와 상관없이): 칼 궤적. 마지막 타는 땅 충격 고리 + 흔들림.
func _on_swing(e: Dictionary) -> void:
	if e.has("ranged"):
		return   # 화살·룬 탄은 ClassFx가 그린다(칼 궤적 없음)
	var combo := int(e["combo"])
	var hits: Array = world.player.combo_hits
	var h: Dictionary = hits[clampi(combo, 0, hits.size() - 1)]
	var at := player_view.position
	# g1.3.60: 평타 바닥 초승달은 옅은 바람 결만(칼 궤적 4겹이 주인공 — 기준서 §3-6, 캡처에서 납작한 띠로 보였음)
	var kit := KitView.of(player_view.model.weapon_kind) if player_view.model != null else {}
	if kit.is_empty():   # 새 무기는 날이 그린 자국만(대검 길이로 뜬 흰 초승달이 무기와 따로 놀았음, 12-24)
		fx.slash(at, e["dir"], combo, float(h["range"]) + world.player.radius, float(h["arc"]), Color(0, 0, 0, 0), 1.9, 0.2)
	if combo >= hits.size() - 1:
		skill_fx.swing_kick(at, e["dir"], float(h["range"]) + world.player.radius, int(e["hits"]) > 0)   # g1.3.60: 납작한 고리 대신 긁힌 호 + 흙먼지
		# g1.3.111: 마지막 타 = 두 손 뛰어 내려찍기 → 칼이 박힌 앞 땅이 갈라지고 충격이 퍼진다
		if not kit.is_empty() and not bool(kit.get("slam", false)):   # 찌르기·가위 베기로 끝나는 무기는 땅을 가르지 않는다
			_shake_req = maxf(_shake_req, 0.14 if int(e["hits"]) > 0 else 0.06)
			return
		var d: Vector2 = e["dir"]
		var fwd := Vector3(d.x, 0, d.y)
		if kit.is_empty():
			fx.fissure(at + fwd * 0.7, at + fwd * (float(h["range"]) + 0.3), 0.55)
		else:   # 도끼날이 박힌 자리에서 꺾이고 갈라져 나간 금(곧은 빛줄 대신)
			var bite := at + fwd * 1.5
			for a: float in [-0.7, 0.05, 0.8]:
				path_fx.crack(bite, fwd.rotated(Vector3.UP, a), float(h["range"]) * (0.55 if a == 0.05 else 0.38), 0.09, 0.9)
		fx.shock(at + fwd * 1.4, 2.0, 0.35)
		_shake_req = maxf(_shake_req, 0.2 if int(e["hits"]) > 0 else 0.12)


## 카메라 흔들기 요청을 꺼낸다(한 번 꺼내면 0).
func take_shake() -> float:
	var s := maxf(maxf(_shake_req, skill_fx.take_shake()), arena.shake)
	arena.shake = 0.0
	_shake_req = 0.0
	return s


## 말하는 사람의 머리 자리(말풍선 자리). hero = 주인공. 이 지도에 없으면 Vector3.INF.
func speaker_head(who: String) -> Vector3:
	if who == "hero" or who == "-":
		return player_view.position + Vector3(0, 2.05, 0)
	if crew_view != null and crew_view.has(who):
		return crew_view.head(who)
	for g in world.tale.guards:   # 수레 지키는 병사
		if who == g.kind and g.alive:
			return Vector3(g.pos.x, g.height + 0.4, g.pos.y)
	var at := map_view.speaker_head(who, player_view.position) if map_view != null else Vector3.INF
	if at == Vector3.INF:   # 이름 있는 적이 멀리서 하는 말(대본 q_m03 목책 밖)
		for en in world.enemies:
			if en.named_id == who:
				return Vector3(en.pos.x, en.height + 0.4, en.pos.y)
	return at


## 말하는 몸이 이 지도에 없는 장면의 말풍선 자리: 그 자리에 선 보스의 머리, 없으면 장면이 벌어지는 자리. 없으면 Vector3.INF.
func scene_head(id: String) -> Vector3:
	var sc: Dictionary = (world.data.quests.get("scenes", {}) as Dictionary).get(id, {})
	if sc.is_empty() or str(sc.get("map", "")) != world.map.id:
		return Vector3.INF
	var at := world.quests.spot(str(sc["at"]))
	if at == Vector2.INF:
		return Vector3.INF
	for en in world.enemies:
		if en.alive and en.rank == "boss" and en.pos.distance_to(at) < 20.0:
			return Vector3(en.pos.x, en.height + 0.4, en.pos.y)
	return Vector3(at.x, 2.2, at.y)


## 화면 좌표 아래의 상호작용 항목 번호(없으면 -1, g1.3.126).
func pick_loot(screen_pos: Vector2) -> int:
	return loot_view.pick(camera, screen_pos)


func pick_interact(screen_pos: Vector2) -> int:
	if map_view == null or map_view.inter_view == null:
		return -1
	return map_view.inter_view.pick(camera, screen_pos, world.inter)


## 화면 좌표 아래의 적 id(없으면 -1): 발→머리 선분을 화면에 투영해 커서와의 거리로 고른다(몸 두께 여유 포함).
## 여럿이면 카메라에 가까운 쪽. 죽은·돌아가는 적은 집지 않는다.
func pick_enemy(screen_pos: Vector2) -> int:
	if camera == null:
		return -1
	var best := -1
	var best_depth := INF
	for id: int in _enemy_views:
		var v: EnemyView = _enemy_views[id]
		if not v.visible or not v.enemy.targetable():
			continue
		var feet := v.global_position
		if camera.is_position_behind(feet):
			continue
		var head := feet + Vector3(0, v.enemy.height * v.scale_k, 0)
		var a := camera.unproject_position(feet)
		var b := camera.unproject_position(head)
		var side := camera.unproject_position(feet + camera.global_basis.x * (v.enemy.radius * v.scale_k + 0.25))
		var r := maxf(a.distance_to(side), 14.0)
		var d := Geometry2D.get_closest_point_to_segment(screen_pos, a, b).distance_to(screen_pos)
		if d > r:
			continue
		var depth := camera.global_position.distance_to(feet)
		if depth < best_depth:
			best_depth = depth
			best = id
	return best


## 이번 화면 프레임의 길이(초). g1.3.194: 예전엔 불빛·등불·사물 움직임이 늘 1/60초씩 가서, fps가 떨어지면 느려지고 높으면 빨라졌다.
var _dt := 1.0 / 60.0


## 던진 무기(방패·도끼)가 아직 날아다니나 — 그동안 손의 무기를 숨긴다(새 무기 KitView thrown).
func _weapon_flying() -> bool:
	var map: Dictionary = KitView.of(world.player.weapon).get("thrown", {})
	if map.is_empty():
		return false
	for pr: Dictionary in world.combat.projectiles:
		if str(pr["src"]) == "skill" and str(pr["style"]) == "spin_blade" and float(pr.get("age", 0.0)) < 1.6 \
				and map.has(str((world.player.skills.get(pr["key"], {}) as Dictionary).get("id", ""))):
			return true
	for z: Dictionary in world.combat.zones:   # 쌍익 투척: 만난 두 도끼가 앞에서 돌다 손으로 돌아올 때까지
		if str(z["kind"]) == "wing_vortex" and map.has(str((world.player.skills.get(z["key"], {}) as Dictionary).get("id", ""))):
			return true
	return false


func render(alpha: float) -> void:
	breath_fx.actor = player_view
	if world.player.pour_n > _pour_seen:
		breath_fx.pour(world.player.pour_amount)
	_pour_seen = world.player.pour_n
	_dt = clampf(get_process_delta_time(), 0.0, 0.1)
	_place_self_light()
	player_view.recall_on = world.recall_t >= 0.0
	player_view.thrown_out = _weapon_flying()
	player_view.render(alpha)
	if hide_player:
		player_view.visible = false
	var te := Time.get_ticks_usec()
	_render_enemies(alpha)
	body_fx.tick(_dt, camera)
	toss.wade(world.player, player_view.position, _dt, fx)
	enemy_shots.render(world, alpha, _shot_looks)
	HitchLog.add(&"적", te)
	te = Time.get_ticks_usec()
	skill_fx.render(alpha)
	class_fx.render(alpha)
	glyph_fx.render(alpha)
	mod_fx.render(alpha)
	rune_fx.render(_dt)
	form_fx.render(_dt)
	staff_fx.render(_dt)
	path_fx.render(_dt)
	evo_fx.render(_dt)
	art_fx.render(_dt)
	bolt_fx.render(_dt)
	axe_fx.render(_dt)
	twin_fx.render(_dt)
	late_fx.render(_dt)
	turn_fx.render(_dt)
	shield_fx.render(_dt)
	HitchLog.add(&"이펙트", te)
	te = Time.get_ticks_usec()
	loot_view.hovered = hovered_loot
	var ldt := get_process_delta_time()   # 화면 시간(옛 판은 1/60 고정이라 30fps면 떨어지는 데 두 배, 144fps면 절반이 걸렸다)
	loot_view.tick(ldt if ldt > 0.0 else 1.0 / 60.0)
	if map_view != null and not map_view.npcs.is_empty():
		_tell_npcs()
		map_view.tick_npcs(player_view.position)
	crew_view.tick(_dt)
	law_view.tick(_dt, world)
	light_trail.tick(_dt)
	if map_view != null:
		moss_steps.tick(player_view.position, _dt)
	if map_view != null:
		map_view.marked = quest_marks.bright
	if map_view != null:
		map_view.tick_houses(player_view.position, _dt)
		if map_view.halls != null:
			_hall_k = map_view.halls.tick(player_view.position, _dt)
		map_view.tick_props(_dt)
		if _travel != null:
			_travel.tick(player_view.position, _dt)
		if map_view.inter_view != null:
			map_view.inter_view.set_hover(hovered_use)
			map_view.inter_view.tick(player_view.position, _dt)
			if map_view.crypt_view != null:
				map_view.crypt_view.tick(_dt, world.bells)
			quest_marks.tick(world, player_view.position, map_view.inter_view.speaking, _dt)
		if world.talking != "":
			map_view.talk_follow(player_view.position)
	HitchLog.add(&"지도", te)
	# 가림 처리 기준점(가슴 높이): 벽·건물·나무 셰이더가 이 둘레를 디더로 옅게 한다(occlude.gdshaderinc)
	RenderingServer.global_shader_parameter_set(&"player_pos", player_view.position + Vector3(0, 1.0, 0))
	_see_behind()
	_zone_light()
	_tick_beasts()
	_render_shadows()
	if _lantern != null and _lantern_base > 0.0:
		_tick_kindle(_dt)
		var want := (_lantern_base + 0.5 * float(world.player.embers) + float(world.kindle.step)) * (1.0 - 0.55 * _hush_k)
		want *= crew_view.lamp_k()
		want *= 1.0 - 0.5 * world.thr.weight   # 레벨 문턱(g1.3.240): 내 빛보다 깊은 곳에서는 등불이 줄어든다
		_lantern.omni_range = move_toward(_lantern.omni_range, want, 3.0 * _dt)
	_time += _dt
	for l in _flicker:
		if l.visible:
			var base := float(l.get_meta("flicker"))
			if l.has_meta("ignite"):
				# 귀환 등불이 막 켜짐: 확 일었다가(0.25초에 1.8배) 1.2초에 제 밝기로
				var it := float(l.get_meta("ignite")) + _dt
				base *= 1.8 * smoothstep(0.0, 0.25, it) - 0.8 * smoothstep(0.25, 1.2, it) if it < 1.2 else 1.0
				if it >= 1.2:
					l.remove_meta("ignite")
				else:
					l.set_meta("ignite", it)
			# 불빛 일렁임(g1.3.78): 맞물리지 않는 빠르기 넷을 겹쳐 고르게 도는 사인 대신 불처럼 들쭉날쭉 + 가끔 잦아듦,
			# 빛 자리도 몇 cm 흔들려 그림자·밝은 면이 같이 떤다(불이 살아 있게)
			var ph := float(l.get_instance_id() % 97)
			var n1 := sin(_time * 7.3 + ph) * 0.5 + sin(_time * 12.9 + ph * 1.7) * 0.3 + sin(_time * 21.1 + ph * 0.6) * 0.2
			var dip := clampf(sin(_time * 1.9 + ph * 2.3) * 1.6 - 1.0, 0.0, 0.6)
			l.light_energy = base * (1.0 - 0.7 * _hush_k) * (1.0 + 0.1 * n1 - 0.12 * dip)
			if not l.has_meta("flick_at"):
				l.set_meta("flick_at", l.position)
			var at0: Vector3 = l.get_meta("flick_at")
			# 그림자를 드리우는 불은 자리를 흔들지 않는다 — 기둥 곁 몇 cm 흔들림이 그림자 폭을 크게 넓혔다 좁혔다 했다(지적 15)
			var jit := 0.0 if l.shadow_enabled else 1.0
			l.position = at0 + Vector3(sin(_time * 5.3 + ph) * 0.05, sin(_time * 8.7 + ph * 1.3) * 0.035, sin(_time * 6.1 + ph * 0.7) * 0.05) * jit
	_light_check -= _dt
	if _light_check <= 0.0:
		_light_check = 0.2
		te = Time.get_ticks_usec()
		_budget_lights()
		HitchLog.add(&"불빛 고르기", te)
	_tick_recall_fx(_dt)
	var pl := world.player
	_cast_cue(pl)
	_target_marker.visible = pl.has_target
	if pl.has_target:
		var t := pl.move_target
		_target_marker.position = Vector3(t.x, 0.06, t.y)


## 스킬을 쓰는 순간의 신호(QA 12-21 #5 「내가 스킬을 썼다는 걸 더 알 수 있게」): 발밑 빛 고리 + 가슴 빛 번쩍 + 둘레를 밝히는 순간 광원.
## 색은 스킬마다 다르다(CAST_TINT) — 평타와 한눈에 갈리고, 스킬끼리도 갈린다. 궁극기는 고리 둘 + 흔들림.
const CAST_TINT := {
	"berserker": {&"hoeri": Color(1.0, 0.62, 0.25), &"gareum": Color(1.0, 0.36, 0.16), &"jat": Color(0.86, 0.82, 0.74),
		&"salbyeol": Color(1.0, 0.5, 0.18), &"sareum": Color(1.0, 0.86, 0.55)},
	"hunter": {&"bitsal": Color(1.0, 0.84, 0.42), &"hwae": Color(1.0, 0.95, 0.75), &"matbaram": Color(0.62, 0.95, 0.82),
		&"sal": Color(1.0, 0.78, 0.35), &"gatbalgi": Color(1.0, 0.7, 0.55)},
	"mage": {&"doenseori": Color(0.55, 0.82, 1.0), &"ingeol": Color(1.0, 0.52, 0.2), &"chorong": Color(1.0, 0.8, 0.45),
		&"daenggim": Color(0.82, 0.72, 1.0), &"haeneomi": Color(1.0, 0.45, 0.28)},
}
var _cast_act := -1
var _cast_t := 0.0


## 마을 사람들에게 둘레의 싸움을 알린다: 깨어난 적의 자리와 주인공이 무기를 휘두르는지(NpcReact).
func _tell_npcs() -> void:
	var near := PackedVector2Array()
	for e in world.enemies:
		if e.state != Enemy.State.IDLE and e.state != Enemy.State.DEAD and e.state != Enemy.State.RETURN and e.pos.distance_squared_to(world.player.pos) < 24.0 * 24.0:
			near.append(e.pos)
	map_view.react.foes = near
	map_view.react.swinging = world.player.act == Player.Act.ATTACK or world.player.act == Player.Act.SKILL



func _cast_cue(pl: Player) -> void:
	var act := int(pl.act)
	var fresh := act == Player.Act.SKILL and (_cast_act != act or pl.act_t < _cast_t)
	_cast_act = act
	_cast_t = pl.act_t
	if not fresh or vfx == null:
		return
	var tint: Color = (CAST_TINT.get(pl.class_id, CAST_TINT["berserker"]) as Dictionary).get(pl.skill_id, Color(1.0, 0.7, 0.4))
	var ult := pl.skill_key == &"ult"
	var at := player_view.position
	fx.shock(at, 2.4 if ult else 1.5, 0.34, tint)
	if ult:
		fx.shock(at, 4.2, 0.5, tint, 0.08)
		_shake_req = maxf(_shake_req, 0.22)
	vfx.light(at + Vector3(0, 1.2, 0), tint, 9.0 if ult else 5.0, 7.0 if ult else 5.0, 0.4 if ult else 0.28)
	vfx.star(at + Vector3(0, 1.15, 0), tint, 1.6 if ult else 0.9, 0.12, 3.5)
	vfx.sparks(at + Vector3(0, 0.15, 0), Vector3.UP, tint, 14 if ult else 7, 4.0, 80.0, 0.3, 0.3, 4.0)


const RUNE_GOLD := Color(1.0, 0.8, 0.46)   ## 켜진 룬·타오름의 빛(적 공격의 붉은색과 갈라 둔다)
var _hush_t := 0.0           ## 큰 무리 앞의 고요가 남은 시간(둘레 불빛이 낮아진다)
var _hush_k := 0.0
var _ember_t := 0.0


## 빛 끊기(g1.3.226): 끊긴 자리에서 빛이 터지고, 이웃에게 빛줄기가 건너간다.
func _on_rune_break(e: Dictionary) -> void:
	var p: Vector2 = e["pos"]
	var big := bool(e["big"])
	var at := Vector3(p.x, 1.1, p.y)
	vfx.star(at, RUNE_GOLD, 3.0 if big else 2.1, 0.2, 5.0)
	vfx.sparks(at, Vector3.UP, RUNE_GOLD, 26 if big else 16, 8.0, 85.0, 0.6, 0.4)
	vfx.light(at, RUNE_GOLD, 4.0 if big else 2.6, 7.0 if big else 5.0, 0.25)
	fx.shock(Vector3(p.x, 0.05, p.y), 5.0 if big else 2.6, 0.4, RUNE_GOLD)
	for q: Vector2 in e["to"]:
		vfx.arc(at, Vector3(q.x, 1.0, q.y), Color(RUNE_GOLD, 3.0), 0.42 if big else 0.3, 0.55, 0.45)
		vfx.star(Vector3(q.x, 1.0, q.y), RUNE_GOLD, 1.3, 0.24, 3.5)
	_shake_req = maxf(_shake_req, 0.16 if big else 0.08)


## 큰 무리의 다음 물결: 일어날 자리마다 금빛 금이 먼저 간다.
func _on_horde_wave(e: Dictionary) -> void:
	if not e.has("spots"):
		return   # 지도에 서 있는 무리(Hordes)의 물결은 자리 없이 온다. 그 알림은 화면 글이 맡는다
	for s: Vector2 in e["spots"]:
		var at := Vector3(s.x, 0.05, s.y)
		fx.shock(at, 1.1, float(e["warn"]), RUNE_GOLD)
		vfx.sparks(at, Vector3.UP, RUNE_GOLD, 6, 3.0, 40.0, 0.4, 0.7)
	_shake_req = maxf(_shake_req, 0.3)


## 타오름(g1.3.227): 단마다 등불이 1m씩 넓어지고 발밑에 불티가 진다. 2단부터 칼에 불빛이 남는다. 고요에는 둘레 불빛이 낮아진다.
func _tick_kindle(delta: float) -> void:
	var step := world.kindle.step
	_hush_t = maxf(_hush_t - delta, 0.0)
	_hush_k = move_toward(_hush_k, 1.0 if _hush_t > 0.0 else 0.0, delta * 2.0)
	if step <= 0:
		return
	_ember_t -= delta
	if _ember_t <= 0.0:
		_ember_t = 0.5 / float(step)
		vfx.sparks(player_view.position + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)), Vector3.UP, RUNE_GOLD, 2 + step, 1.6, 35.0, 0.16, 0.8, -0.6)
	if step >= 2 and player_view.model != null:
		player_view.model.glow_req = maxf(player_view.model.glow_req, 0.45)


## 네임드·보스 대사 한 줄(g1.3.71)을 그 적 머리 위에.
func _say_bark(v: EnemyView, e: Dictionary) -> void:
	var fac := str(e.get("faction", ""))
	var line := Barks.pick(fac, str(e["when"]), int(e["id"]))
	if str(e.get("named", "")) != "":
		line = Barks.own(world.data.section("named")["foes"][str(e["named"])], str(e["when"]))
	v.bark(line, Barks.color(fac), Barks.whisper(fac))


const BUILD_DIST := 56.0   ## 이 안에 들어오면 몸을 짓기 시작(보이는 거리 42m보다 먼저)
const BUILD_NEAR := 26.0   ## 이 안이면 몇 마리든 바로(화면 안)
var _fill_views := true    ## 지도를 막 바꿈: 둘레 적을 한꺼번에(불러오는 화면 뒤)


## 규칙 세계의 적 목록과 그림을 맞춘다(새로 생긴 적 → 그림 만들기, 사라진 적 → 지우기) + 그리기.
func _render_enemies(alpha: float) -> void:
	EnemyView.world_time = world.time - (1.0 - alpha) * world.dt
	var delta := get_process_delta_time()
	var seen := {}
	var focus := player_view.position
	var here := Vector2(focus.x, focus.z)
	var made := 0
	var cam_basis := camera.global_basis if camera != null else Basis()
	var sight: Array[Plane] = camera.get_frustum() if camera != null and camera.is_inside_tree() else ([] as Array[Plane])
	for e: Enemy in world.enemies:
		seen[e.id] = true
		var v: EnemyView = _enemy_views.get(e.id)
		var dist := e.pos.distance_to(here)
		if v == null:
			# g1.3.178: 몸은 가까워질 때 짓는다. 지도 전체 적(들판 146마리)의 몸을 한 프레임에 다 짓던 것이 지도로 돌아올 때 멈춤이었다.
			# 아직 화면 밖(BUILD_NEAR 밖)이면 한 프레임에 하나씩만.
			if dist > BUILD_DIST or (dist > BUILD_NEAR and made > 0 and not _fill_views):
				continue
			made += 1
			var t0 := Time.get_ticks_usec()
			v = EnemyView.new()
			add_child(v)
			v.setup(e, _body_cfg(e), fx, not _roofed())
			_enemy_views[e.id] = v
			if e.named_id != "":
				_named_props(e, v)
			if e.kind == "gatekeeper" and e.rank == "boss":
				if is_instance_valid(gatekeeper):
					gatekeeper.queue_free()
				gatekeeper = GatekeeperView.new()
				add_child(gatekeeper)
				gatekeeper.setup(v, world, fx)
			elif e.kind == "morc" and e.rank == "boss":
				if is_instance_valid(morc):
					morc.queue_free()
				morc = MorcView.new()
				add_child(morc)
				morc.setup(v, world, toss._kit)
			elif e.kind == "crystal_predator" and e.rank == "boss":
				if is_instance_valid(predator):
					predator.queue_free()
				predator = PredatorView.new()
				add_child(predator)
				predator.setup(v, world, fx, vfx)
			elif e.kind == "root_mother" and e.rank == "boss":
				if is_instance_valid(root_boss):
					root_boss.queue_free()
				root_boss = RootView.new()
				add_child(root_boss)
				root_boss.setup(v, world, fx, vfx, toss._kit)
			elif e.kind == "lampkeeper" and e.rank == "boss":
				if is_instance_valid(keeper):
					keeper.queue_free()
				keeper = KeeperView.new()
				add_child(keeper)
				keeper.setup(v, world, map_view.halls, fx, vfx)
			elif e.kind == "rift_mother" and e.rank == "boss":
				if is_instance_valid(rift):
					rift.queue_free()
				rift = RiftView.new()
				add_child(rift)
				rift.setup(v)
			elif e.kind == "cathedral_guardian" and e.rank == "boss":
				if is_instance_valid(plinth):
					plinth.queue_free()
				plinth = RingKeeperView.new()
				add_child(plinth)
				plinth.setup(v, world)
			elif e.kind == "fort_lord" and e.rank == "boss":
				if is_instance_valid(lord):
					lord.queue_free()
				lord = FortLordView.new()
				add_child(lord)
				lord.setup(v, world)
			elif e.kind == "aque_eater" and e.rank == "boss":
				if is_instance_valid(eater):
					eater.queue_free()
				eater = EaterView.new()
				add_child(eater)
				eater.setup(v, world, vfx)
			elif e.kind == "shrine_priest" and e.rank == "boss":
				if is_instance_valid(priest):
					priest.queue_free()
				priest = PriestView.new()
				add_child(priest)
				priest.setup(v, world, vfx)
			elif e.kind == "swarm_mother" and e.rank == "boss":
				if is_instance_valid(swarmer):
					swarmer.queue_free()
				swarmer = SwarmView.new()
				add_child(swarmer)
				swarmer.setup(v, world, vfx)
			elif e.kind == "kinan_rope" and e.rank == "boss":
				if is_instance_valid(roper):
					roper.queue_free()
				roper = KinanView.new()
				add_child(roper)
				roper.setup(v, world, vfx)
			elif e.kind == "gate_warden" and e.rank == "boss":
				if is_instance_valid(keeper_99):
					keeper_99.queue_free()
				keeper_99 = WardenView.new()
				add_child(keeper_99)
				keeper_99.setup(v, world, vfx)
			elif e.kind == "ember_eater" and e.rank == "boss":
				if is_instance_valid(ember):
					ember.queue_free()
				ember = EmberView.new()
				add_child(ember)
				ember.setup(v, world, vfx)
			elif e.kind == "lamp_eater" and e.rank == "boss":
				if is_instance_valid(gulper):
					gulper.queue_free()
				gulper = LampEaterView.new()
				add_child(gulper)
				gulper.setup(v, world, vfx)
			elif e.kind == "colossus_41" and e.rank == "boss":
				if is_instance_valid(carrier):
					carrier.queue_free()
				carrier = CarryView.new()
				add_child(carrier)
				carrier.setup(v, world, vfx)
			elif e.kind == "bargon" and e.rank == "boss":
				if is_instance_valid(mourner):
					mourner.queue_free()
				mourner = BargonView.new()
				add_child(mourner)
				mourner.setup(v, world, vfx)
			elif e.kind == "ice_lord" and e.rank == "boss":
				if is_instance_valid(mender):
					mender.queue_free()
				mender = IceLordView.new()
				add_child(mender)
				mender.setup(v, world, vfx)
			elif e.kind == "colossus" and e.rank == "boss":
				if is_instance_valid(colossus):
					colossus.queue_free()
				colossus = ColossusView.new()
				add_child(colossus)
				colossus.setup(v)
			HitchLog.add(&"적 새로", t0)
			HitchLog.count(&"새 적")
			if _pending_barks.has(e.id):
				_say_bark(v, _pending_barks[e.id])
				_pending_barks.erase(e.id)
			if _pending_says.has(e.id):
				v.bark(_pending_says[e.id], Color(0.93, 0.9, 0.82), false)
				_pending_says.erase(e.id)
		if not v.visible and dist > EnemyView.SHOW_DIST:
			continue
		v.hovered = e.id == hovered_id
		v.render(alpha, delta, dist, cam_basis)
		v.model.set_detail(v.visible and CharacterModel.in_sight(sight, v.position + Vector3(0.0, e.height * 0.5, 0.0), e.height * 0.5 + 2.5))
	_fill_views = false
	if _enemy_views.is_empty():
		return
	for id: int in _enemy_views.keys():
		if not seen.has(id):
			(_enemy_views[id] as EnemyView).queue_free()
			_enemy_views.erase(id)


## 발밑 그림자(g1.3.196): 화면에 있는 몸을 모두 같은 규칙으로. 눕는 쪽은 달과 가까운 불에서 정한다(ContactShadows).
func _render_shadows() -> void:
	var fwd := -_sky_light.global_basis.z
	var flat := Vector2(fwd.x, fwd.z)
	var moon := flat.normalized() * clampf(_sky_light.light_energy * 1.2, 0.0, 0.75) if flat.length_squared() > 1e-6 else Vector2.ZERO
	_shadows.begin(moon, _lights + crew_view.fires(), _dt)
	var pm := player_view.model
	if player_view.visible:
		_shadows.add(-1, pm.foot(), 0.0, world.player.radius * 1.35)
	for cm in extra_feet:
		_shadows.add(-cm.get_instance_id(), cm.foot(), 0.0, 0.42)
	for v: EnemyView in _enemy_views.values():
		if v.visible:
			_shadows.add(v.enemy.id, v.model.foot(), 0.0, v.enemy.radius * (1.9 if v.enemy.rank == "boss" else 1.3), v.shadow_fade() * ENEMY_SHADOW, v.shadow_along())
		elif v.enemy.gone:
			_render_gone(v.enemy)
	if map_view != null:
		for cm: CharacterModel in map_view.npcs:
			if cm.is_visible_in_tree():
				_shadows.add(-cm.get_instance_id(), cm.foot(), cm.global_position.y, 0.42)
		for an: CampAnimal in map_view.animals:
			if an.is_visible_in_tree() and an.kind != "crow":
				var f := Vector2(an.global_basis.z.x, an.global_basis.z.z).normalized() * 0.5   # 앞 = 몸의 +z(g1.3.285: 옆으로 깔려 발밑에 검은 얼룩으로 보였다)
				_shadows.add(-an.get_instance_id(), an.global_position, an.global_position.y, 0.5, 1.0, f)
	for cm: CharacterModel in (map_view.laid if map_view != null else []):
		if cm.is_visible_in_tree():
			CrewView.shade_lying(_shadows, cm)
	crew_view.shade(_shadows)
	_shadows.finish()


## 이 적의 몸 자료: 종류 칸 위에 이름 있는 적의 제 칸을 얹는다.
func _shade_cfg(e: Enemy, shade: Dictionary) -> Dictionary:
	return (world.data.section("enemies") as Dictionary)[shade["as"]] if shade.has("as") else _body_cfg(e)


## 하늘이 없는 곳인가. 등탑 위(tower)는 하늘 아래다.
func _roofed() -> bool:
	return (world.map.kind == "dungeon" or world.map.theme == "under") and world.map.theme != "tower"


func _body_cfg(e: Enemy) -> Dictionary:
	var c: Dictionary = (world.data.section("enemies") as Dictionary).get(e.kind, {})
	if e.named_id != "":
		c = c.duplicate()
		c.merge(world.data.section("named")["foes"][e.named_id], true)
	return c


var _gone_at: Dictionary = {}          ## 땅속으로 움직이는 적 → 마지막으로 흙이 솟은 자리
const TRAIL_STEP := 0.8                ## 흙이 솟는 간격(m)


## 자리를 비운 적이 지금 어디 있는지 땅에서 읽힌다(g1.3.353): 하늘 위 = 따라오는 짙은 그림자, 땅속 = 들썩이는 흙.
func _render_gone(e: Enemy) -> void:
	var at := Vector3(e.pos.x, 0.0, e.pos.y)
	if e.air > 0.0:
		_shadows.add(e.id, at, 0.0, e.radius * 2.6, 1.0)
		return
	if (_gone_at.get(e.id, Vector2.INF) as Vector2).distance_to(e.pos) < TRAIL_STEP:
		return
	_gone_at[e.id] = e.pos
	vfx.sparks(at + Vector3(0, 0.1, 0), Vector3.UP, Color(0.42, 0.36, 0.3), 6, 3.2, 45.0, 0.4, 0.4, 9.0)
	if fx.impact != null:
		fx.impact.dust(at, 3, e.radius * 0.6, 1.2, 1.1, 0.6, Vector3.UP, 0.0)


## 던진 것 뒤에 남는 띠의 빛: 불씨는 주황, 흙과 돌은 옅은 먼지(흰 띠는 던지는 몸 앞에 흰 고깔로 보였다).
## 보스가 던진 것 가운데 스스로 빛나는 것만 그 보스의 빛깔을 옅게 끈다. 알과 돌까지 온전한 빛을 끌어 흰 초승달이 떠다녔다(g1.3.939).
const LIT_TOSS := ["lk_lantern", "ae_glob", "cp_shard", "co_slug"]


static func _toss_tail(o: Dictionary, grand: Variant) -> Color:
	var ts: Dictionary = o.get("toss", {})
	if ts.has("glow"):
		return Color(1.0, 0.5, 0.2, 0.4)
	if grand != null and str(ts.get("mesh", "")) in LIT_TOSS:
		return Color(grand as Color, 0.30)
	return Color(0.52, 0.46, 0.38, 0.26)


func _on_boss_away(e: Dictionary) -> void:
	var p: Vector2 = e["pos"]
	var at := Vector3(p.x, 0.0, p.y)
	_gone_at.erase(int(e["id"]))
	if is_instance_valid(_roe) and _roe.owns(int(e["id"])):   # 흙이 아니라 녹물에서 드나든다
		_roe.dip(at)
		return
	if str(e["by"]) == "ground" or not bool(e["back"]):   # 박차고 오른 자리·흙을 헤친 자리
		if fx.impact != null:
			fx.impact.dust(at, 9, 1.0, 2.6, 1.6, 0.6, Vector3.UP, 0.0)
		_shake_req = maxf(_shake_req, 0.14)


func _clear_enemy_views() -> void:
	_gone_at.clear()
	shades.clear()
	for v: EnemyView in _enemy_views.values():
		v.queue_free()
	_enemy_views.clear()
	_pending_barks.clear()
	_fill_views = true


## 미리 그리기 무대: 전투 연출 견본 + 감염자 한 명(주인공 옆, 미리 그리기 층이 아닌 보통 층 — 뼈대 메시는
## ShaderWarmup이 따로 모으지 않고 마지막 전체 그리기에서 컴파일된다).
func _warm_stage() -> Node3D:
	var stage := Node3D.new()
	add_child(stage)
	for n in fx.warm_nodes():
		var n3 := n as Node3D
		n3.position = player_view.position + Vector3(1.5, 1.0, 1.5)
	skill_fx.warm_nodes()
	rune_fx.warm(player_view.position + Vector3(1.5, 0.5, 1.5))
	for n in breath_fx.warm_nodes():
		stage.add_child(n.duplicate())
	for n in body_fx.blow.warm_nodes():   # 보스가 몸으로 치는 궤적·돌조각(g1.3.473)
		var copy := n.duplicate() as Node3D
		copy.visible = true
		stage.add_child(copy)
	for n in boss_fx.warm_nodes():   # 보스 기술 조각 재질(g1.3.178) — 무대와 같이 지워짐
		n.reparent(stage, false)
		(n as Node3D).position = player_view.position + Vector3(-1.5, 1.0, 1.5)
	for m: Mesh in [TossFx._strand_mesh("wick"), EnemyShots.stone_mesh(), TossFx.gob(true), TossFx.gob(false)]:   # 꼰 줄·깨진 룬돌(g1.3.874), 진액 덩이(884)
		var bit := MeshInstance3D.new()
		bit.mesh = m
		bit.position = player_view.position + Vector3(-1.5, 1.0, 1.2)
		stage.add_child(bit)
	if is_instance_valid(colossus):   # 거상의 할 일 판(g1.3.897)
		var plate := ColossusView.plate(0)
		plate.position = player_view.position + Vector3(-1.5, 1.0, 1.0)
		stage.add_child(plate)
	vfx.star(player_view.position + Vector3(1.5, 1.0, 1.5), Color.BLACK, 0.01, 0.05, 0.0)   # 번쩍·불티 줄 셰이더 미리 그리기
	vfx.sparks(player_view.position + Vector3(1.5, 1.0, 1.5), Vector3.UP, Color.BLACK, 1, 0.1)
	var dummy := Enemy.new()
	dummy.setup("husk", world.data.section("enemies").get("husk", {"radius": 0.4, "height": 1.8, "hp": 10}),
		Vector2(player_view.position.x + 1.2, player_view.position.z + 1.2))
	dummy.rank = "named"   # 왕관 결정·발밑 오라 셰이더(g1.3.25)까지 같이 미리 그림
	_warm_ghoul = EnemyView.new()
	stage.add_child(_warm_ghoul)
	_warm_ghoul.setup(dummy, {}, fx)
	_warm_ghoul.position = player_view.position + Vector3(1.2, 0, 1.2)
	# 밤짐승(g1.3.27): 여우 뼈대 몸·잿빛 털·눈·등 가시 재질도 같이 미리 그림
	var dummy_b := Enemy.new()
	dummy_b.setup("beast", world.data.section("enemies").get("beast", {"radius": 0.4, "height": 0.8, "hp": 10}),
		Vector2(player_view.position.x - 1.2, player_view.position.z + 1.2))
	var bv := EnemyView.new()
	stage.add_child(bv)
	bv.setup(dummy_b, world.data.section("enemies").get("beast", {}), fx)
	bv.position = player_view.position + Vector3(-1.2, 0, 1.2)
	return stage


## 얼음 갇힌 저수조의 규칙이 바닥에 남기는 것.
func _ice_event(e: Dictionary) -> void:
	var say := ""
	match e["kind"]:
		&"rime_set":
			_ice_floor.freeze(e["pos"], float(e["r0"]), float(e["r"]))
		&"rime_gone":
			_ice_floor.thaw()
		&"hole_open":
			_ice_floor.dig(int(e["n"]), e["pos"])
		&"hole_shut":
			_ice_floor.shut(int(e["n"]))
		&"foe_slipped":
			_ice_floor.crash(e["pos"])
			say = "제 얼음에 미끄러짐"
		&"hole_bite":
			_ice_floor.bite(e["pos"])
			say = "헛입질"
	if say != "":
		var v: EnemyView = _enemy_views.get(int(e["id"]))
		if v != null:
			v.note(say, IceFloorView.COLD)


## 이름 있는 적의 규칙이 몸과 땅에 두는 것: 깃대 그림자, 빈 옆자리, 물알 넷, 지키는 무덤.
func _named_props(e: Enemy, v: EnemyView) -> void:
	var rule: Dictionary = (world.data.section("named").get("rules", {}) as Dictionary).get(e.named_id, {})
	if rule.has("shade"):
		var poles := ShadePoles.new()
		v.add_child(poles)
		poles.setup(v, rule["shade"])
	if rule.has("beside"):
		var place := SidePlace.new()
		v.add_child(place)
		place.setup(v, world, rule["beside"])
	if rule.has("roe"):
		_roe = RoeView.new()
		v.add_child(_roe)
		_roe.setup(v, vfx, fx)
	if rule.has("rime") or rule.has("holes"):
		if is_instance_valid(_ice_floor):
			_ice_floor.queue_free()
		_ice_floor = IceFloorView.new()
		add_child(_ice_floor)
		_ice_floor.setup(vfx, fx)
	if rule.has("wet"):
		if is_instance_valid(_wet):
			_wet.queue_free()
		_wet = WetView.new()
		add_child(_wet)
		_wet.setup(vfx, fx)
	if rule.has("bales"):
		if is_instance_valid(_bales):
			_bales.queue_free()
		_bales = BalesView.new()
		add_child(_bales)
		_bales.setup(e, rule, vfx, fx)
	if rule.has("case"):
		if is_instance_valid(_case):
			_case.queue_free()
		_case = CaseView.new()
		add_child(_case)
		_case.setup(e, rule, vfx, fx)
	if rule.has("doors"):
		if is_instance_valid(_doors):
			_doors.queue_free()
		_doors = DoorsView.new()
		add_child(_doors)
		_doors.setup(e, rule, vfx, fx)
	if rule.has("grave"):
		if is_instance_valid(_grave):
			_grave.queue_free()
		var at := FoeRules.grave_of(e, rule)
		_grave = FoeRuleView.grave(EnvKit.new(), Vector3(at.x, 0.0, at.y))
		add_child(_grave)


## 뼈대 메시(감염자)의 덧그리기·재 셰이더 조합: 켠 상태로 한 프레임씩 그려 컴파일해 둔다.
func _warm_skinned() -> void:
	if _warm_ghoul == null:
		return
	var m := _warm_ghoul.model
	m.set_overlay(0.5, 0.5)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	m.petrify(0.0, 2.0)
	m.crumble(0.3, 0.5)
	skill_fx.warm_ghost_on(player_view.position + Vector3(-1.2, 0, -1.2))   # 잔영(뼈대 메시 + 잔상 셰이더)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_warm_ghoul = null


## 보간된 플레이어 위치(카메라가 따라감).
## 카메라가 따라갈 점: 주인공 + 큰 적 맞춤(g1.3.202). 깨어난 보스나 키 3m 넘는 적이 18m 안에 있으면 주인공과 그 머리
## 사이 쪽으로 화면을 천천히 옮긴다 — 주인공 위쪽(화면 위)에 선 거상·문지기·드랄 머리가 화면 밖으로 나갔다(게임 안 캡처).
## 평소(큰 적 없음)엔 지금처럼 주인공이 화면 가운데(Q2 1-10). 카메라 뒤따름(CameraRig.follow_rate)은 그대로 위에 얹힌다.
func focus_point() -> Vector3:
	var now := Time.get_ticks_msec() * 0.001
	var dt := 0.0 if _frame_t < 0.0 else clampf(now - _frame_t, 0.0, 0.1)
	_frame_t = now
	_frame_lead = _frame_lead.lerp(_big_foe_lead(), 1.0 - exp(-dt * FRAME_RATE))
	return player_view.position + _frame_lead


const FRAME_RANGE := 18.0   ## 이 안의 깨어난 큰 적만 맞춤
const FRAME_K := 0.42       ## 주인공 → 큰 적 머리 쪽으로 옮기는 몫
const FRAME_MAX := 5.0      ## 최대 옮김(m)
const FRAME_RATE := 2.2     ## 옮겨 가는 빠르기(약 0.45초 시정수 — 화면이 툭 움직이지 않게)
var _frame_lead := Vector3.ZERO
var _frame_t := -1.0


func _big_foe_lead() -> Vector3:
	if world == null or world.player == null:
		return Vector3.ZERO
	var pp := world.player.pos
	var best: Enemy = null
	var bd := FRAME_RANGE
	for e: Enemy in world.enemies:
		if e.state == Enemy.State.IDLE or e.state == Enemy.State.DEAD or e.state == Enemy.State.RETURN:
			continue
		if e.rank != "boss" and e.height < 3.0:
			continue
		var d := e.pos.distance_to(pp)
		if d < bd:
			bd = d
			best = e
	if best == null:
		return Vector3.ZERO
	var top := best.height * 1.25 + best.fly   # 그린 모델은 판정 키보다 크다(뿔·등불 장대·고리)
	return (Vector3(best.pos.x - pp.x, top - 1.0, best.pos.y - pp.y) * FRAME_K).limit_length(FRAME_MAX)


func _add_lamp_light(l: OmniLight3D) -> void:
	if l == null:
		return
	_fp_gain(l)
	soften_fire(l, world.map.kind != "dungeon")
	_lights.append(l)
	_flicker.append(l)
	_light_check = 0.0


## 야영지 빛 단계(잿불 바치기, Growth.camp_light): 룬 횃불 불빛이 단계마다 CAMP_LIGHT_RANGE씩 넓어진다
## (바이블 1-5 「잿불을 바치면 빛의 원이 넓어진다」). flare = 방금 바침 → 귀환 등불처럼 확 일었다 가라앉음.
func _camp_light(flare: bool) -> void:
	if map_view == null or world.player.growth == null:
		return
	var stage := world.player.growth.camp_light()
	for l in _lights:
		if not l.has_meta("camp_hearth"):
			continue
		if not l.has_meta("range0"):
			l.set_meta("range0", l.omni_range)
		l.omni_range = float(l.get_meta("range0")) * (1.0 + CAMP_LIGHT_RANGE * stage)
		if flare and l.has_meta("flicker"):
			l.set_meta("ignite", 0.0)


## 지도 불빛 하나에 Forward+ 세기 보정을 한 번만(Graphics.light_gain). 깜박이는 불은 기준 세기도 같이.
func _fp_gain(l: OmniLight3D) -> void:
	var g := Graphics.light_gain()
	if g == 1.0 or l.has_meta("fp_gain"):
		return
	l.set_meta("fp_gain", true)
	l.light_energy *= g
	if l.has_meta("flicker"):
		l.set_meta("flicker", float(l.get_meta("flicker")) * g)


## 거점의 조건·상단·떠돌이가 바뀌었다(g1.3.201): 사람·소품·상호작용 그림을 규칙에 맞춘다.
func _sync_places() -> void:
	if map_view == null:
		return
	world.inter.refresh_people(world)   # 규칙 한 칸 뒤(같은 칸에 켜진 조건도 바로)
	map_view.apply_holds(world)
	map_view.sync_towers(world)
	if map_view.inter_view != null:
		map_view.inter_view.sync(world.inter)
		if map_view.crypt_view != null:
			map_view.crypt_view.sync(world.bells)
	_light_check = 0.0


func _rebuild_map() -> void:
	if _built_map == world.map.id:
		return
	_built_map = world.map.id
	build_map(world.map.id)   # 보통은 main이 불러오는 화면 뒤에서 먼저 지어 둔다(없으면 그 자리에서)
	for id: String in _views:
		(_views[id] as MapView).visible = id == world.map.id
	map_view = _views[world.map.id]
	arena.build(world, map_view, fx, vfx)
	if _travel == null:
		_travel = TravelMarks.new()
		add_child(_travel)
	_travel.build(world, map_view.terrain)   # 다른 지도로 가는 곳 위 갈매기·이름(g1.3.132)
	for mk in world.map.markers_of("lamp"):   # 이 지도에서 이미 밝힌 귀환 등불은 켠 채로
		if world.is_lamp_lit(str(mk["id"])):
			map_view.light_lamp(str(mk["id"]), false)
	_hall_k = 0.0
	if map_view.doors != null:
		map_view.doors.sync_doors(world)   # 이미 연 문(g1.3.178)
	map_view.apply_holds(world)   # 되찾은 거점(g1.3.70)
	map_view.sync_towers(world)
	if map_view.inter_view != null:
		map_view.inter_view.sync(world.inter)   # 열어 본 그릇·부순 잔해(g1.3.126)
		if map_view.crypt_view != null:
			map_view.crypt_view.sync(world.bells)
	_lights.clear()
	_flicker.clear()
	for l in _lights_all():
		l.visible = false
	# g1.3.126 지하 필드(theme under): 들판처럼 넓지만 하늘이 없다 — 공기·바탕빛·하늘빛은 지하 것(빛은 하늘 틈 빛 기둥·불)
	var dungeon := _roofed()
	for n in map_view.find_children("*", "OmniLight3D", true, false):
		_fp_gain(n as OmniLight3D)
		soften_fire(n as OmniLight3D, not dungeon)
		_lights.append(n as OmniLight3D)
		if n.has_meta("flicker"):
			_flicker.append(n as OmniLight3D)
	_light_check = 0.0
	_camp_light(false)
	# 필드: 해 없는 하늘의 흐린 잿빛 / 던전: 거의 어둠(불빛·랜턴이 주 광원)
	# g1.2.0: 필드도 더 어둡게(아트 규칙 0-6 「불빛 밖은 어둠」) — 횃불·등불·내 등불 둘레가 밝은 웅덩이가 되게
	# g1.3.81: 어둠은 바탕색이 아니라 빛으로(원인 기준서) — 바탕빛을 거의 끄고, 들판은 낮은 달빛이 긴 그림자로 모양을 세운다.
	# 예전 0.42·0.5는 화면 90%를 고르게 덮어(빛만 본 화면 sRGB 160~190) 불빛 웅덩이·그림자가 서지 않았다.
	# g1.3.83: 시안 대조(그래픽-컨셉-대조표-v1) — 단단한 달그림자는 '달밤'으로 읽혀 흐리고 옅게, 대신 잿빛 공기(볼륨 안개)가 깊이를 준다.
	var fp := Graphics.is_forward_plus()
	_env.ambient_light_energy = (AMBIENT_FIELD if fp else AMBIENT_FIELD_GL) if not dungeon else (AMBIENT_DUNGEON if fp else AMBIENT_DUNGEON_GL)
	_env.fog_light_color = FOG_FIELD if not dungeon else Color(0.015, 0.015, 0.02)
	_env.fog_density = FOG_FIELD_DENSITY if not dungeon else 0.012
	if not dungeon and not fp:
		# g1.3.83 웹(가벼운 그리기)엔 볼륨 안개가 없다 → 거리 안개를 잿빛으로 조금 짙게 해서 같은 '잿빛 공기'를 흉내 낸다(g83c 캡처)
		_env.fog_light_color = FOG_GL_FIELD
		_env.fog_density = 0.02
	# 지하 성격별 공기(g1.3.61): 광산 = 흙먼지 낀 따뜻한 어둠 · 룬 공방 = 차가운 청록 어둠 · 작은 심연 = 탁한 자줏빛(뒤틀린 룬 #9a5a86)
	var amb := Color(0.52, 0.54, 0.6)
	var vol := Color(1, 1, 1)
	match world.map.theme:
		"mine":
			_env.fog_light_color = Color(0.03, 0.02, 0.012)
			amb = Color(0.6, 0.52, 0.44)
			vol = Color(1.0, 0.86, 0.7)
		"vault":
			_env.fog_light_color = Color(0.01, 0.022, 0.026)
			amb = Color(0.44, 0.54, 0.58)
			vol = Color(0.75, 0.95, 1.0)
		"minster":   # 룬 대성당: 은빛 돌이 식은 등빛을 되비추는 서늘한 공기
			_env.fog_light_color = Color(0.02, 0.022, 0.028)
			amb = Color(0.52, 0.55, 0.62)
			vol = Color(0.86, 0.92, 1.0)
		"fort":   # 외곽 요새: 쇳가루 섞인 마른 공기
			_env.fog_light_color = Color(0.022, 0.022, 0.024)
			amb = Color(0.54, 0.54, 0.56)
			vol = Color(0.96, 0.92, 0.86)
		"aqueduct":   # 잠긴 수로: 찬 물김
			_env.fog_light_color = Color(0.012, 0.024, 0.026)
			amb = Color(0.46, 0.56, 0.57)
			vol = Color(0.76, 0.94, 0.96)
		"shrine":   # 교단 성소: 심지 탄 그을음
			_env.fog_light_color = Color(0.02, 0.015, 0.014)
			amb = Color(0.54, 0.49, 0.5)
			vol = Color(1.0, 0.86, 0.76)
		"ember":   # 잿불 삼킨 균열: 등불 빛이 밴 재
			_env.fog_light_color = Color(0.03, 0.02, 0.016)
			amb = Color(0.56, 0.49, 0.45)
			vol = Color(1.0, 0.86, 0.74)
		"echo":   # 울리는 균열: 갉힌 룬 가루
			_env.fog_light_color = Color(0.024, 0.018, 0.026)
			amb = Color(0.54, 0.49, 0.55)
			vol = Color(0.96, 0.88, 1.0)
		"seal":   # 봉인된 하강로: 가라앉은 재
			_env.fog_light_color = Color(0.02, 0.021, 0.025)
			amb = Color(0.54, 0.55, 0.59)
			vol = Color(0.95, 0.96, 1.0)
		"foundry":   # 거상 공장: 식은 쇳물과 그을음
			_env.fog_light_color = Color(0.026, 0.018, 0.012)
			amb = Color(0.58, 0.52, 0.47)
			vol = Color(1.0, 0.86, 0.72)
		"cistern":   # 얼음 갇힌 저수조: 얼음이 되비추는 찬 김
			_env.fog_light_color = Color(0.02, 0.028, 0.034)
			amb = Color(0.5, 0.57, 0.63)
			vol = Color(0.82, 0.95, 1.0)
		"tomb":   # 왕실 묘역: 마른 흙먼지
			_env.fog_light_color = Color(0.024, 0.02, 0.016)
			amb = Color(0.57, 0.53, 0.48)
			vol = Color(1.0, 0.92, 0.8)
		"under":
			# 젖은 흙·이끼 냄새 나는 서늘한 어둠(시안 c01·g01): 바탕빛은 흙 회갈, 볼륨 안개는 하늘 틈 빛줄기가 서게 조금 짙게
			_env.fog_light_color = Color(0.018, 0.02, 0.02)
			_env.fog_density = 0.01
			amb = Color(0.54, 0.55, 0.52)
			vol = Color(0.92, 0.95, 1.0)
		"rift":
			_env.fog_light_color = Color(0.03, 0.01, 0.03)
			_env.fog_density = 0.016
			amb = Color(0.56, 0.44, 0.6)
			vol = Color(0.95, 0.7, 1.0)
	_env.ambient_light_color = amb
	_env.volumetric_fog_albedo = vol
	Graphics.map_env(_env, dungeon, world.map.theme == "under")
	graphics.apply(get_tree().root, _sky_light, _env)
	# 높이 안개(g1.3.128 지하 필드, 웹만): 키 큰 지층 벽 윗단이 어둠 속으로 사라진다 — 위에서 내려다보는 카메라에 벽 윗면(평평한 흙)이
	# 밝게 드러나 '책상 위 블록'처럼 읽혔다(첫 캡처). 음수 = 높이 오를수록 짙어짐. 다른 지도는 끈다
	_env.fog_height = 3.0
	_env.fog_height_density = 0.0
	if world.map.theme == "tower":   # 등탑 위: 아래로 갈수록 짙은 안개(지붕들이 잠겨 보인다)
		_env.fog_height = -2.0
		_env.fog_height_density = 0.07
	if world.map.theme == "hold":   # 성채(g1.3.208): 등을 켜고 사는 곳이라 잿빛 막을 걷는다(첫 캡처에서 뜰과 성문이 뿌옇게 묻혔다)
		_env.fog_density *= 0.4
	_env.fog_density /= CameraRig.text_k   # 카메라가 멀어진 만큼 주인공 앞에 낀 안개가 두꺼워지지 않게(g1.3.365)
	if world.map.theme == "under":
		# 높이 안개는 웹(가벼운 그리기)만: 고급 그리기(Forward+)에선 높이 안개가 잿빛으로 칠해져 솟은 바위가 잿빛 판이 됐다
		# (같은 자리 켬·끔 캡처 비교). 고급 그리기는 하늘빛을 끈 것만으로 벽 윗단이 어둠에 묻힌다
		if not fp:
			_env.fog_height_density = -0.45
	_sky_light.light_energy = (MOON_FIELD if fp else MOON_FIELD_GL) if not dungeon else MOON_DUNGEON
	_sky_light.light_volumetric_fog_energy = SKY_FOG_FIELD if not dungeon else Graphics.SKY_FOG_ENERGY
	if world.map.theme == "under":
		# 지하 필드엔 하늘이 없다 — 하늘빛(방향광)이 솟은 바위 윗면·볼륨 안개를 고르게 비춰 잿빛 판·잿빛 막이 떴다(Forward+ 캡처).
		# 빛은 하늘 틈 빛 기둥(스폿)·불·자연 발광만
		_sky_light.light_energy = 0.0
		_sky_light.light_volumetric_fog_energy = 0.0
		_env.ambient_light_energy *= UNDER_AMBIENT_K
	# 지하 벽과 물건의 앞면(12-24): 바탕빛만으론 내 등불 밖이 화면의 45%까지 검정이었다. 바닥은 그대로 두고 선 것의 앞면만, 그곳 공기 빛깔로 살린다
	var hall := dungeon or world.map.theme == "under"
	_edge_light.light_color = vol if hall else EDGE_COLOR
	_edge_light.light_energy = EDGE_HALL if hall else EDGE_FIELD
	_body_light.light_energy = BODY_UNDER if fp else BODY_UNDER_GL   # 지상은 아래 _zone_light가 야영지와 들판 사이를 섞는다
	_body_light.light_color = BODY_COLOR_OUT if fp else BODY_COLOR
	# 내 등불: 들판만 키운다. 지하는 예전 세기·범위(바탕색이 밝아진 만큼 이미 더 밝다 — 3배면 방 전체가 베이지로 떴다)
	# g1.3.83: 등불이 허리(결정 높이 약 0.8m)로 내려와 가까운 바닥이 세게 밝아진다 → 세기는 낮추고, 들판 범위는 '내 둘레 작은 빛무리'로
	_lantern.light_energy = 2.4 * Graphics.light_gain() * LANTERN_DUNGEON_K if dungeon else \
		1.6 * Graphics.light_gain() * (LANTERN_FP_GAIN if fp else LANTERN_GL_GAIN)
	_lantern.omni_range = LANTERN_RANGE if dungeon else LANTERN_FIELD_RANGE
	_lantern_base = _lantern.omni_range
	_lantern_top.visible = dungeon or world.map.theme == "under"
	_lantern_top.light_energy = LANTERN_TOP
	if _vignette:
		_vignette.set_shader_parameter("strength", VIGNETTE_DUNGEON if dungeon else VIGNETTE_FIELD)
	_zone_k = -1.0
	_zone_light()


## g1.3.92 야영지 빛 구역(map_view.camp_light_weight): 들판(잿빛 황혼) ↔ 야영지(어둠 속 빛의 원) 하늘빛·바탕빛·가장자리 어둠을
## 주인공 자리로 섞는다 — 담 밖으로 나가 14m 사이에 서서히 바뀐다(디아블로4 마을·지역 조명처럼). 지하는 건드리지 않는다.
func _zone_light() -> void:
	if map_view == null or world.map.kind == "dungeon" or world.map.theme == "under":
		return
	var want := map_view.camp_light_weight(Vector2(player_view.position.x, player_view.position.z))
	var k := want if _zone_k < 0.0 else move_toward(_zone_k, want, 1.5 * _dt)
	var moving := _blend_air(_zone_k < 0.0)
	var shade := _shade_at(world.player.pos)
	_shade = shade if _zone_k < 0.0 else move_toward(_shade, shade, 0.7 * _dt)
	if not moving and absf(k - _zone_k) < 0.0005 and absf(_hall_k - _hall_lit) < 0.0005 and absf(_dusk - _dusk_lit) < 0.0005 and _gloom_lit == _gloom() and absf(_shade - _shade_lit) < 0.0005:
		return
	_shade_lit = _shade
	_gloom_lit = _gloom()
	_dusk_lit = _dusk
	_zone_k = k
	_hall_lit = _hall_k
	var fp := Graphics.is_forward_plus()
	_sky_light.light_energy = lerpf((MOON_FIELD if fp else MOON_FIELD_GL) * _air_sky, MOON_CAMP if fp else MOON_CAMP_GL, k)
	_env.ambient_light_energy = lerpf((AMBIENT_FIELD if fp else AMBIENT_FIELD_GL) * _air_amb, AMBIENT_CAMP if fp else AMBIENT_CAMP_GL, k)
	_edge_light.light_energy = lerpf(EDGE_FIELD, EDGE_CAMP, k) * lerpf(1.0, 0.3, _hall_k) * lerpf(1.0, 0.45, _dusk) * lerpf(1.0, 0.3, _gloom_lit)
	_sky_light.light_color = _air_col.lerp(MOON_COLOR, k)
	_body_light.light_energy = lerpf(BODY_FIELD, BODY_CAMP, k) if fp else BODY_CAMP
	_body_light.light_color = BODY_COLOR_OUT.lerp(BODY_COLOR, k) if fp else BODY_COLOR
	_env.fog_light_color = _air_fog.lerp(FOG_FIELD if fp else FOG_GL_FIELD, k) * FOG_LIFT
	if _vignette:
		_vignette.set_shader_parameter("strength", lerpf(lerpf(VIGNETTE_FIELD, VIGNETTE_CAMP, k), VIGNETTE_HALL, _hall_k))
	_env.ambient_light_energy *= lerpf(1.0, 1.7, _hall_k)   # 어둠 하한: 불에서 먼 방 구석도 벽과 물건이 읽히게
	_env.ambient_light_energy *= lerpf(1.0, 0.55, _dusk)
	_sky_light.light_energy *= lerpf(1.0, 0.45, _dusk)
	_env.ambient_light_energy *= lerpf(1.0, SHADE_AMB, _shade)   # 결정을 덮은 자리
	_sky_light.light_energy *= lerpf(1.0, SHADE_SKY, _shade)
	_env.ambient_light_energy *= lerpf(1.0, 0.5, _gloom_lit)   # 화살비: 화살 떼가 하늘을 가린 동안
	_sky_light.light_energy *= lerpf(1.0, 0.3, _gloom_lit)
	_sky_light.light_energy *= lerpf(1.0, 0.7 if fp else 0.5, _hall_k)   # 지붕 밑(g1.3.178): 하늘빛은 그림자가 막고, 그림자 없는 웹은 세기로


var _gloom_lit := 0.0
const SHADE_AMB := 0.55
const SHADE_SKY := 0.4
var _shade := 0.0       ## 빛 결정을 덮어 어두워진 자리(표식 type "shade" {at, r, after}): 0 그대로 ~ 1 가장 어두움
var _shade_lit := 0.0


## 그 자리 한가운데에서 1, 반지름의 끝에서 0.
func _shade_at(p: Vector2) -> float:
	var k := 0.0
	for mk in world.map.markers_of("shade"):
		if world.shown(mk):
			var r := float(mk["r"])
			k = maxf(k, 1.0 - smoothstep(r * 0.55, r, p.distance_to(MapDef.marker_pos(mk))))
	return k


func _gloom() -> float:
	return rune_fx.gloom if rune_fx != null else 0.0


## 구역 공기(성훈 님 12-22 「이름과 맵배경이 너무 안 어울리는걸?」): 지도 구역의 air 이름마다 하늘빛·바탕빛 배율과 색, 안개 색.
## 이웃 구역이 바닥만 다른 같은 잿빛으로 보이지 않게, 등탑 빛이 닿는 밭은 금빛, 솔숲은 청록 그늘, 불 놓은 밭은 붉은 재로 갈린다.
## 이름이 없는 구역과 옛 지도는 "" = 예전 잿빛 황혼 그대로.
## g1.3.362(성훈 님 12-23 「왜 어두웠다가 나오니까 바로 밝아져? … 태양이 없는데 왜 이렇게 밝아?」): 배율이 1.3~1.8이라 문밖 바탕빛이 야영지의 여섯 배였다 →
## 구역은 밝기가 아니라 색으로만 가른다(1.25배를 넘지 않는다, test_field_light). 따뜻한 빛은 하늘이 아니라 등불에서만.
const AIRS := {
	"": [1.0, 1.0, MOON_COLOR, FOG_FIELD],
	"forest": [1.22, 1.23, Color(0.64, 0.84, 0.88), Color(0.022, 0.045, 0.045)],
	# 빛 결정 숲: 잎 천장 아래 옅은 청록 새벽. 새는 데(woodglow)는 땅에서 푸른 김, 마을은 숨결처럼 부드럽게, 막사는 흙먼지, 결정뿐인 숲은 희부옇게
	"wood": [1.22, 1.23, Color(0.62, 0.82, 0.84), Color(0.020, 0.044, 0.040)],
	"woodglow": [1.22, 1.23, Color(0.56, 0.84, 0.86), Color(0.018, 0.056, 0.054)],
	"woodblue": [1.22, 1.23, Color(0.64, 0.80, 0.90), Color(0.024, 0.048, 0.058)],
	"wooddusk": [1.22, 1.22, Color(0.76, 0.82, 0.78), Color(0.044, 0.050, 0.038)],
	"woodpale": [1.22, 1.23, Color(0.76, 0.86, 0.90), Color(0.050, 0.064, 0.068)],
	# 사슬 황무지: 떠다니는 붉은 먼지. 광맥 곁은 김이 주황으로 물들고, 고개는 먼지가 씻겨 차갑고, 소금 못은 희뿌옇다
	"chain": [1.20, 1.20, Color(0.90, 0.80, 0.76), Color(0.074, 0.046, 0.034)],
	"chainvein": [1.20, 1.20, Color(0.90, 0.77, 0.70), Color(0.092, 0.050, 0.028)],
	"chainwind": [1.18, 1.18, Color(0.78, 0.80, 0.90), Color(0.060, 0.050, 0.052)],
	"chainsalt": [1.20, 1.20, Color(0.92, 0.82, 0.82), Color(0.090, 0.062, 0.058)],
	# 무너진 나라의 터: 흰 돌이 하늘빛을 되비춰 식은 흰빛. 사람이 숨어 사는 데는 조금 누렇고, 대성당 가까이는 은빛
	"hama": [1.20, 1.20, Color(0.80, 0.83, 0.90), Color(0.066, 0.070, 0.078)],
	"hamawarm": [1.18, 1.20, Color(0.90, 0.86, 0.80), Color(0.078, 0.068, 0.054)],
	"hamadusk": [1.18, 1.18, Color(0.84, 0.82, 0.88), Color(0.068, 0.062, 0.064)],
	"hamacold": [1.20, 1.20, Color(0.74, 0.84, 0.92), Color(0.054, 0.070, 0.084)],
	"hamabell": [1.20, 1.20, Color(0.82, 0.84, 0.94), Color(0.074, 0.076, 0.090)],
	"gold": [1.23, 1.20, Color(0.90, 0.87, 0.82), Color(0.090, 0.072, 0.043)],
	"stubble": [1.14, 1.15, Color(0.88, 0.89, 0.90), Color(0.072, 0.067, 0.054)],
	"mill": [1.14, 1.15, Color(0.80, 0.88, 0.90), Color(0.054, 0.065, 0.054)],
	"hamlet": [1.14, 1.15, Color(0.88, 0.88, 0.90), Color(0.072, 0.063, 0.054)],
	"pine": [1.22, 1.23, Color(0.69, 0.83, 0.90), Color(0.025, 0.047, 0.047)],
	"orchard": [1.15, 1.15, Color(0.90, 0.87, 0.86), Color(0.076, 0.061, 0.047)],
	"river": [1.12, 1.15, Color(0.71, 0.80, 0.90), Color(0.054, 0.065, 0.072)],
	"war": [1.15, 1.15, Color(0.84, 0.84, 0.90), Color(0.061, 0.050, 0.047)],
	"beacon": [1.15, 1.15, Color(0.74, 0.79, 0.90), Color(0.050, 0.058, 0.072)],
	"burnt": [1.09, 1.12, Color(0.87, 0.86, 0.90), Color(0.059, 0.050, 0.045)],
	"pasture": [1.15, 1.16, Color(0.83, 0.89, 0.90), Color(0.061, 0.067, 0.054)],
	"pilgrim": [1.15, 1.15, Color(0.90, 0.89, 0.89), Color(0.072, 0.065, 0.052)],
	"crow": [1.09, 1.12, Color(0.74, 0.78, 0.90), Color(0.049, 0.049, 0.063)],
	"reed": [1.09, 1.15, Color(0.77, 0.88, 0.90), Color(0.040, 0.059, 0.050)],
	"caravan": [1.14, 1.15, Color(0.90, 0.87, 0.87), Color(0.072, 0.059, 0.047)],
	"fort": [1.14, 1.12, Color(0.78, 0.82, 0.90), Color(0.061, 0.061, 0.065)],
}
const AIR_TIME := 4.0   ## 구역을 넘을 때 공기가 바뀌는 시간(초)
var _air_sky := 1.0
var _air_amb := 1.0
var _air_col := MOON_COLOR
var _air_fog := FOG_FIELD
var _air_last := ""


## 지금 선 구역의 공기로 조금씩 옮긴다. now = 바로 맞춤. 아직 옮기는 중이면 true.
func _blend_air(now: bool) -> bool:
	var z := world.map.zone_at(Vector2(player_view.position.x, player_view.position.z))
	if not z.is_empty():   # 구역 사이 틈에서는 앞 구역 공기를 그대로
		_air_last = str(z.get("air", ""))
	elif now:
		_air_last = ""
	var a: Array = AIRS.get(_air_last, AIRS[""])
	var col: Color = a[2]
	var fog: Color = a[3]
	if fog == FOG_FIELD and not Graphics.is_forward_plus():
		fog = FOG_GL_FIELD
	if is_equal_approx(_air_sky, float(a[0])) and _air_col.is_equal_approx(col) and _air_fog.is_equal_approx(fog):
		return false
	var t := 1.0 if now else 1.0 - exp(-3.0 * _dt / AIR_TIME)
	if absf(_air_sky - float(a[0])) < 0.004 and absf(_air_col.g - col.g) < 0.004 and absf(_air_col.b - col.b) < 0.004:
		t = 1.0
	_air_sky = lerpf(_air_sky, float(a[0]), t)
	_air_amb = lerpf(_air_amb, float(a[1]), t)
	_air_col = _air_col.lerp(col, t)
	_air_fog = _air_fog.lerp(fog, t)
	return true


## g1.3.81 빛 구조(원인 기준서 4장): 바탕빛 거의 0 · 화면 왼쪽에서 비스듬히 드는 약한 잿빛 달빛(해·파란 하늘 없음 — 아트 규칙 0-5) ·
## 불빛이 주 광원(아트 규칙 0-6 「불빛 밖은 어둠」) — 고급 그리기(Forward+)에선 큰 불이 넓고 세게 비추고 그림자를 드리운다.
## 후보 8개를 같은 다섯 자리에서 찍어 고름(tests/_exp.gd --set, 기준서 7장 표): 밝기 폭 25 → 53(POE2 46·라스트 에포크 50·드래곤킨 58),
## 국소 대비 2.4 → 5.0. 웹(가벼운 그리기)은 그림자·간접광이 없어 바탕빛을 조금 더 두고, 불빛은 범위 대신 세기만 키운다(_GL).
## 지하는 성격별 공기 색(광산 흙먼지·공방 청록·균열 자주)을 바탕빛이 실어 나르므로 예전 0.5의 절반(바탕색이 약 2배 밝아져 어두운 곳 밝기는 비슷)
## — 들판처럼 거의 끄면 공기 색이 사라지고 내 등불만 남는다(지하 캡처로 확인).
## g1.3.92 「지상 잿빛 황혼」(성훈 님 12-20 19:23 「배경 컨셉과 아직 너무 부족」, 시안 a01·a05·a08, 아트 규칙 0-6·4-2):
## 83이 야영지의 「어둠 속 빛의 원」(바이블 3-1)을 지상 전체에 깔아 들판이 L* 11~19·검정 13~36%였다(시안 들판 L* 22~36, 검정 0~9%).
## 남은 하늘빛을 흐린 잿빛 황혼으로 되돌림 — 달 0.24 → 0.6, 바탕빛 0.04 → 0.14, 거리 안개는 검정 대신 잿빛(먼 곳이 옅어짐),
## 화면 가장자리 어둠은 들판만 0.68 → 0.3(옆 가장자리가 66% 어두워져 빛 밖 밝기가 하한 45% 아래였다). 지하·작은 심연은 그대로.
## 후보 6개를 같은 다섯 자리에서 찍어 고름(tests/_exp.gd, /tmp/e92): 들판 L* 15 → 23~26, 빛 밖 39~62% → 57~76%, 검정 0%.
const CAMP_LIGHT_RANGE := 0.12   ## 야영지 빛 단계 하나에 룬 횃불 불빛 반경 +12%(g1.3.176)
## g1.3.362: 해가 없는 땅 — 하늘에 남은 것은 재 구름 너머 식은 빛 한 겹뿐이고, 환한 곳은 등불·불·룬 둘레와 내 숨등 둘레다.
## 92의 황혼(달 0.6·바탕빛 0.14)을 야영지 안과 거의 같은 세기로 내렸다(가장 낮은 단계 들판 L* 31 → 15, 거의 검정 3%). 적·길은 숨등이 넓어져 읽힌다.
const UNDER_AMBIENT_K := 2.1   ## 지하 들판의 바탕빛 배율: 볼륨 안개를 걷자(g1.3.485) 불에서 먼 집과 바위가 새까만 덩어리로 남았다
const LANTERN_TOP := 0.55
const AMBIENT_FIELD := 0.065
const AMBIENT_FIELD_GL := 0.08   ## g1.3.92: 0.08 → 0.14(웹 캡처 L* 11 → 25, 고급 그리기와 같은 자리 ±1)
const AMBIENT_DUNGEON := 0.15     ## g1.3.83: 0.25 → 0.15 — 방 전체가 고르게 떠 시안 b03(어둠 속 횃불 웅덩이, L* 중앙 6.5)보다 훨씬 밝았다(지하 입구 L* 27)
const AMBIENT_DUNGEON_GL := 0.2
const LANTERN_RANGE := 12.0
const MOON_FIELD := 0.24      ## g1.3.92: 0.24 → 0.6 — 흐린 잿빛 황혼(시안 a01·a05). 83의 0.24는 밤 시안(b01·b02)에 맞춘 값이었다
const MOON_FIELD_GL := 0.16  ## 웹(가벼운 그리기): 그림자가 흐려지지 않고 볼륨 안개도 없어 같은 세기면 바닥이 더 밝다 → 고급 그리기 0.6의 약 0.6배(g1.3.92, 0.14 → 0.35)
const FOG_GL_FIELD := Color(0.05, 0.054, 0.062)   ## g1.3.92: 웹도 같은 잿빛 거리 안개(0.07 → 0.16, 짙기 0.02 — 볼륨 안개 대신)
const FOG_FIELD := Color(0.05, 0.054, 0.062)   ## g1.3.92: 들판 거리 안개 = 잿빛(예전 0.03 검정 — 먼 곳이 어두워졌다). 시안은 먼 곳이 옅어진다
const FOG_FIELD_DENSITY := 0.012   ## 12-24: 0.016에 어두운 안개색이면 먼 바닥에 검은 막이 끼었다 → 옅게, 안개색은 FOG_LIFT만큼 밝게(먼 곳이 희미하게 뜬다)
const FOG_LIFT := 1.5
const VIGNETTE_FIELD := 0.12     ## 화면 가장자리 어둠 세기(지상). 12-24: 0.42 → 0.12 — 등불 밖 바닥과 적이 화면 끝까지 읽히게(하늘빛은 그대로)
const VIGNETTE_DUNGEON := 0.68  ## 지하·작은 심연(시안 b03 — 어둠 속 횃불 웅덩이)은 그대로
## 야영지 빛 구역(_zone_light): 담 안은 시안 b01 s202(L* 24)·바이블 3-1 「어둠 속 빛의 원」 — 83~91 값 그대로(캡처 L* 23, 빛 밖 69%로
## 시안·아트 규칙 0-6 안이었다 — 들판과 같이 밝히면 L* 33으로 불빛 원이 묻혔다). 가장자리 어둠만 0.68 → 0.5(화면 네 귀가 검정).
const MOON_CAMP := 0.24
const MOON_CAMP_GL := 0.14
const AMBIENT_CAMP := 0.04
const AMBIENT_CAMP_GL := 0.08
const VIGNETTE_CAMP := 0.5
const VIGNETTE_HALL := 0.38   ## 건물 안(g1.3.178)
var _hall_k := 0.0           ## 건물 안에 있는 정도(HallView.tick)
var _hall_lit := 0.0
const MOON_SHADOW_OPACITY := 0.8   ## g1.3.196: 0.6 → 0.8(몸·담 그림자가 화면에서 10단계도 안 어두워 안 보였다). g1.3.83: 흐린 하늘빛 = 흐릿하고 옅은 그림자(시안 b01·p05엔 달그림자 같은 단단한 그림자가 없다)
const MOON_SHADOW_BLUR := 2.5
const SKY_FOG_FIELD := 1.0   ## g1.3.83: 들판 하늘빛이 볼륨 안개를 비추는 세기(0.15 → 1.0) — 시안 b01·b01_s101의 잿빛 공기
const MOON_DUNGEON := 0.1
## 몸 빛(성훈 님 12-23 「몬스터가 다 검정으로 진하게 블러 처리 되어있잖아」): 지하엔 하늘빛이 없고 들판은 어두워, 내 등불 밖의 적은
## 받는 빛이 하나도 없는 새까만 덩어리였다. 땅과 벽은 그대로 어둡게 두고 적과 사람의 몸(ACTOR_LAYER)만 비추는 그림자 없는 빛.
## 카메라 왼쪽 위에서 와 보이는 면의 색을 살리고 오른쪽은 그늘로 남긴다(정면에서 비추면 납작해진다).
const BODY_ROT := Vector3(-38.0, 5.0, 0.0)
const BODY_COLOR := Color(0.86, 0.88, 0.92)
const BODY_UNDER_GL := 1.8   ## 지하 들판·던전·균열
const BODY_CAMP := 1.9       ## 야영지(와 가벼운 그리기의 지상)
## 고급 그리기(Forward+)의 들판·지하(g1.3.608): 위 세기로는 갈색 멧돼지가 회색, 검은 까마귀가 하늘색, 들개가 흰 석고로 보였다.
## 끄면 다시 새까만 덩어리라, 몸 제 색이 남으면서 땅보다 한 단계 밝은 값(네 단계 견줌)과 덜 찬 빛깔.
const BODY_FIELD := 0.9
const BODY_UNDER := 1.3
const BODY_COLOR_OUT := Color(0.92, 0.89, 0.84)
var _body_light: DirectionalLight3D
## 지평선 빛(12-24): 해가 떨어진 동쪽 지평선에 남은 옅은 빛. 하늘빛은 화면 왼쪽 뒤에서 와, 우리 쪽을 보는 담과 나무의 면은 받는 빛이 없어
## 새까만 그림자로 바닥에 묻혔다. 땅에 거의 눕혀(7도) 비추므로 바닥은 조금만 밝아지고 서 있는 것의 옆면만 드러난다. 그림자는 없다.
## 야영지 안과 지붕 밑에서는 줄고(담이 가린다) 지하에서는 꺼진다.
const EDGE_ROT := Vector3(-7.0, 90.0, 0.0)
const EDGE_COLOR := Color(0.95, 0.84, 0.75)
const EDGE_FIELD := 0.95
const EDGE_CAMP := 0.35
const EDGE_HALL := 0.4   ## 지하(대성당 본당에서 잰 값): 검정 44% → 20%, 빛 밖 L* 4.7 → 10. 불빛 웅덩이는 그대로 선다
var _edge_light: DirectionalLight3D
const MOON_COLOR := Color(0.72, 0.78, 0.88)   ## 남은 하늘빛 = 흐린 잿빛(파란 달빛 아님, 아트 규칙 0-5·0-6) — g1.3.83
const MOON_ROT := Vector3(-35.0, 315.0, 0.0)   # 카메라(지도 +x+z 쪽 45°)에서 보아 왼쪽 뒤 → 그림자가 오른쪽으로 길게 보인다
const FIRE_WHITE := Color(1.0, 0.84, 0.66)
const FIRE_DESAT := 0.2   ## g1.3.83: 0.55 → 0.2 — 불빛이 흰 베이지 조명이 아니라 잿불 주황(아트 규칙 5장 #e8843a)으로 색을 준다
const FIRE_FP_GAIN := 1.25    ## 고급 그리기 따뜻한 불빛 세기 배율(Graphics.light_gain 1.9 위에) — 3.0은 볼륨 안개가 불빛을 받아 화면이 뿌옇게 떴다
const ENEMY_SHADOW := 0.75     ## 몬스터 발밑 그림자 진하기(주인공 1) — 무리가 겹치면 곱해져 새까매지지 않게
const LANTERN_SELF := 4.0      ## 제 몸을 비추는 세기: 바닥보다 한 단계 밝게
const LANTERN_SELF_COLOR := Color(0.94, 0.97, 1.0)   ## 등불빛을 받는 바닥과 빛깔이 갈리게 흰빛으로: 옷과 살의 제 색이 남는다
const LANTERN_FP_GAIN := 0.6  ## g1.3.196: 0.45 → 0.3(발밑이 가장 밝아 그림자를 지우고 둥근 조명처럼 보였다). 고급 그리기 들판 내 등불 세기 배율(g1.3.81의 3.0 = 세기 9.1·17m → 행상 자리처럼 이유 없이 밝은 원, g1.3.83)
const LANTERN_GL_GAIN := 0.7  ## 가벼운 그리기(웹) 들판 내 등불 세기 배율
const LANTERN_FIELD_RANGE := 12.0   ## 들판 내 등불 범위(시안 p05 「빛 반경 — 바닥 원」: 내 둘레 작은 원)
const LANTERN_COLOR := Color(1.0, 0.76, 0.52)   ## g1.3.83: 호박 결정이 내는 빛(결정 유리보다 옅게 — 지하에선 이 빛이 주 광원이라 진하면 방 전체가 주황)
const LANTERN_DUNGEON_K := 0.5     ## 지하 내 등불 세기 배율(허리 높이로 내려와 발밑이 타지 않게)
const FIRE_DESAT_DUNGEON := 0.35   ## 지하 횃불 색: 들판보다 조금 덜 진하게(방 전체를 비추는 주 광원이라)
const FIRE_DUNGEON_RANGE := 0.75   ## 지하 횃불 범위 배율(g1.3.83)
const FIRE_FOG_ENERGY := 0.4   ## g1.3.83: 들판 불빛이 볼륨 안개를 비추는 세기(1 → 0.4) — 안개를 짙게 한 만큼 불 둘레가 주황 김으로 뜨지 않게(시안 공기는 잿빛)
const FIRE_FP_RANGE := 1.15   ## 고급 그리기 따뜻한 불빛 범위 배율(g1.3.83: 1.45 → 1.15 — 불빛이 화면을 고르게 덮지 않고 원으로 서게)
const FIRE_GL_GAIN := 1.8     ## 가벼운 그리기(웹) 따뜻한 불빛 세기 배율(범위는 그대로 — 화소 비용)


## 따뜻한 불빛(주황 계열)만: 색에서 주황을 덜어 내고(웅덩이가 온통 주황이면 흙·돌·나무가 한 색 = 찰흙),
## 들판(field)에선 세기·범위를 키운다(어둠은 바탕색이 아니라 빛으로). 청록·자줏빛 불은 그대로.
static func soften_fire(l: OmniLight3D, field := true) -> void:
	if l.has_meta("softened"):
		return
	l.set_meta("softened", true)
	var c := l.light_color
	if not (c.r > c.g and c.g > c.b):
		return
	l.light_color = c.lerp(FIRE_WHITE, FIRE_DESAT if field else FIRE_DESAT_DUNGEON)
	var fp := Graphics.is_forward_plus()
	if fp:
		l.light_volumetric_fog_energy = FIRE_FOG_ENERGY   # 지하도 — 주황 불빛이 방 공기 전체를 주황 김으로 채우지 않게(we83 캡처)
	if not field:
		# 지하는 횃불이 주 광원 — 방 바닥 전체를 덮으면 방이 통째로 주황(wd83 입구 색 화소 31%, g1.3.81 7%) →
		# 시안 b03처럼 어둠 속 '웅덩이'로 범위를 줄인다
		l.omni_range *= FIRE_DUNGEON_RANGE
		return
	var k := FIRE_FP_GAIN if fp else FIRE_GL_GAIN
	l.light_energy *= k
	if fp:
		l.omni_range *= FIRE_FP_RANGE
	if l.has_meta("flicker"):
		l.set_meta("flicker", float(l.get_meta("flicker")) * k)


func _lights_all() -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for v: MapView in _views.values():
		for n in v.find_children("*", "OmniLight3D", true, false):
			out.append(n as OmniLight3D)
	return out


## 불빛 예산: 웹 그리기 방식은 불빛 하나마다 닿는 물체를 한 번 더 그린다 →
## 카메라 근처 가까운 불빛 몇 개만 켠다(등불은 항상 켬). 0.2초마다 다시 고른다.
func _budget_lights() -> void:
	# g1.3.167(성훈 님 지적 15·18 「등불 곁 그림자가 넓어졌다 좁아졌다」): 0.2초마다 가까운 순서로 다시 골라서, 걷는 동안
	# 켜짐·그림자가 이 불 저 불로 옮겨 다녔다 → 지금 켜진 불·그림자 불에 덤(m)을 줘 거리가 확실히 바뀔 때만 바꾼다.
	var focus := player_view.position if _light_focus == Vector3.INF else _light_focus
	var near: Array[OmniLight3D] = []
	for l in _lights:
		if not (l.get_parent() as Node3D).is_visible_in_tree():
			continue   # 숨은 소품(아직 없는 등불·다른 곳에 간 상단)의 빛은 예산에 넣지 않는다
		var d := l.global_position.distance_to(focus)
		var keep_bonus := LIGHT_KEEP_M if l.visible else 0.0
		l.set_meta("d", d - keep_bonus)
		if d < 34.0 + l.omni_range:
			near.append(l)
		else:
			l.visible = false
			l.shadow_enabled = false
	near.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return float(a.get_meta("d")) < float(b.get_meta("d")))
	var keep := graphics.light_budget() - 1
	for i in near.size():
		near[i].visible = i < keep
	# 그림자: 가까운 큰 불(화톳불·화로·모닥불·켜진 등불 — 범위 8.5m 이상) 몇 개만, 이미 그림자인 불은 SHADOW_KEEP_M 덤
	var big: Array[OmniLight3D] = []
	for l in near:
		# g1.3.174(QA 3): 크기는 떨리기 전 기준 밝기로 — 떨리는 밝기(±20%)로 재면 1.2 언저리 불이 0.2초마다 그림자를 켰다 껐다 했다
		var base_e := float(l.get_meta("flicker")) if l.has_meta("flicker") else l.light_energy
		if l.visible and l.omni_range >= 8.5 and base_e >= 1.2 and not l.has_meta("no_shadow"):
			l.set_meta("sd", l.global_position.distance_to(focus) - (SHADOW_KEEP_M if l.shadow_enabled else 0.0))
			big.append(l)
		else:
			l.shadow_enabled = false
	big.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return float(a.get_meta("sd")) < float(b.get_meta("sd")))
	var shadows := graphics.fire_shadows()
	for i in big.size():
		var on := i < shadows
		if on and not big[i].shadow_enabled:
			_shadow_ready(big[i])
		big[i].shadow_enabled = on


const LIGHT_KEEP_M := 4.0
const SHADOW_KEEP_M := 8.0


## 그림자를 켜는 불 하나를 다듬는다(한 번만): 불을 감싼 등불 틀·화덕 돌이 제 불빛에 부채꼴 줄무늬 그림자를 바닥에 드리우지
## 않게 그 모형은 그림자를 안 드리우고, 얕은 각도 점무늬(그림자 여드름)를 줄이게 법선 밀어내기를 키운다(지적 18).
func _shadow_ready(l: OmniLight3D) -> void:
	if l.has_meta("shadow_ready"):
		return
	l.set_meta("shadow_ready", true)
	l.shadow_bias = 0.12
	l.shadow_normal_bias = 2.0
	l.shadow_blur = 1.5
	l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	var host := l.get_parent() as Node3D
	if host == null or host == map_view:
		return
	for c: Node in host.find_children("*", "GeometryInstance3D", true, false):
		var gi := c as GeometryInstance3D
		var bb := gi.get_aabb()
		if bb.size.length() * gi.global_transform.basis.get_scale().x < 4.0:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 설정 「밝기」(g1.3.131): 노출만 바꾼다 — 빛·바탕색 값은 그대로라 컨셉 명도 서열은 같고 화면 전체만 밝아지거나 어두워짐.
func apply_brightness() -> void:
	if _env != null:
		_env.tonemap_exposure = float(Settings.BRIGHTNESS_EXPOSURE[clampi(Settings.brightness, 0, 2)])


func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.02, 0.02, 0.025)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.52, 0.54, 0.6)
	_env.ambient_light_energy = AMBIENT_FIELD
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC   # g1.3.81: AgX는 자줏빛 균열·청록 결정·스킬 이펙트 색을 흐리게 바꿔 그대로 둠(지하 캡처)
	_env.tonemap_exposure = 1.0   # g1.3.81: 1.1 → 1.0(바탕색이 밝아진 만큼). 설정 밝기는 apply_brightness가 곱한다
	apply_brightness()
	_env.glow_intensity = 0.6
	_env.glow_bloom = 0.05
	_env.glow_hdr_threshold = 1.2
	_env.fog_enabled = true
	_env.fog_density = 0.006
	_env.fog_light_color = Color(0.08, 0.08, 0.1)
	Graphics.setup_env(_env)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sky_light = DirectionalLight3D.new()
	_sky_light.rotation_degrees = MOON_ROT
	_sky_light.light_energy = MOON_FIELD
	_sky_light.light_color = MOON_COLOR
	_sky_light.light_volumetric_fog_energy = Graphics.SKY_FOG_ENERGY
	_sky_light.shadow_opacity = MOON_SHADOW_OPACITY
	_sky_light.shadow_blur = MOON_SHADOW_BLUR
	add_child(_sky_light)

	_body_light = DirectionalLight3D.new()
	_body_light.rotation_degrees = BODY_ROT
	_body_light.light_color = BODY_COLOR
	_body_light.light_cull_mask = CharacterModel.ACTOR_LAYER | CharacterModel.HERO_LAYER
	_body_light.light_specular = 0.25
	_body_light.light_volumetric_fog_energy = 0.0
	_body_light.shadow_enabled = false
	_body_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_body_light)

	_edge_light = DirectionalLight3D.new()
	_edge_light.rotation_degrees = EDGE_ROT
	_edge_light.light_color = EDGE_COLOR
	_edge_light.light_specular = 0.3
	_edge_light.light_volumetric_fog_energy = 0.0
	_edge_light.shadow_enabled = false
	_edge_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_edge_light)


## 화면 가장자리 어둠(덮개 한 장). HUD(층 1)보다 밑, 3D 화면보다 위.
func _build_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/view/shaders/vignette.gdshader")
	rect.material = mat
	_vignette = mat
	layer.add_child(rect)
	add_child(layer)


## 룬 방랑자의 등불: 어둠 속에서 내 둘레가 가장 잘 보이게(아트 규칙: 불빛 밖은 어둠).
## g1.3.83: 빛은 허리에 찬 보이는 등불(CharacterModel.add_belt_lantern)의 결정 자리에서 나온다(예전 머리 위 2.6m의 안 보이는 빛 →
## 행상 자리처럼 '이유 없이 밝은 곳'). 등불 빛은 주인공 몸(HERO_LAYER)은 비추지 않는다 — 0.1m 옆이라 다리·허리가 하얗게 탄다.
## 빛 색(LANTERN_COLOR)은 호박 결정(시안 o01) 쪽 따뜻한 빛 — 예전 흰 베이지(1, 0.82, 0.6)·센 세기는 발밑에 손전등 같은 흰 원을 그렸고,
## 진한 호박(1, 0.72, 0.44)은 지하 방 전체를 주황으로 물들였다(we83 캡처) → 그 사이.
func _add_lantern(parent: Node3D) -> void:
	var l := OmniLight3D.new()
	_lantern = l
	l.position = Vector3.ZERO if parent != player_view else Vector3(0.0, 0.9, 0.0)
	l.light_cull_mask = 0xFFFFF & ~CharacterModel.HERO_LAYER
	l.light_color = LANTERN_COLOR
	l.light_energy = 1.6
	l.omni_range = LANTERN_RANGE
	l.omni_attenuation = 0.9
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = Graphics.LANTERN_FOG_ENERGY
	parent.add_child(l)
	# 지하에서만: 등불이 허리 높이라 키보다 큰 바위·지붕의 윗면이 늘 새까맸다. 머리 위에서 옅게 되비치는 빛(반짝임·안개 없음)
	_lantern_top = OmniLight3D.new()
	_lantern_top.light_cull_mask = l.light_cull_mask
	_lantern_top.light_color = LANTERN_COLOR
	_lantern_top.omni_range = 11.0
	_lantern_top.omni_attenuation = 0.7
	_lantern_top.shadow_enabled = false
	_lantern_top.light_specular = 0.0
	_lantern_top.light_volumetric_fog_energy = 0.0
	_lantern_top.position = Vector3(0.0, 5.6, 0.0)
	_lantern_top.visible = false
	player_view.add_child(_lantern_top)
	# 땅만 환하고 몸은 새까매 '까닭 없는 동그란 빛'으로 읽혔다(성훈 님 12-22) → 같은 색 약한 빛을 등불 쪽 한 걸음 앞에 두어 제 몸도 등불을 받는다
	var me := OmniLight3D.new()
	_lantern_self = me
	me.light_cull_mask = CharacterModel.HERO_LAYER
	me.light_color = LANTERN_SELF_COLOR
	me.light_energy = LANTERN_SELF
	me.omni_range = 5.0
	me.omni_attenuation = 0.6
	me.shadow_enabled = false
	me.light_specular = 0.25
	me.light_volumetric_fog_energy = 0.0
	me.top_level = true
	player_view.add_child(me)


## 제 몸을 비추는 빛을 늘 카메라 쪽 어깨 위에 둔다. 허리 앞에 두면 카메라가 보는 머리·어깨·등이 어둠으로 남아 돌바닥에 묻혔다.
## 빛을 하나 더 달지 않고 옮긴 까닭: 가벼운 그리기는 물건 하나가 받는 빛 수에 끝이 있어, 바닥이 받던 지도 불빛이 밀려 꺼졌다.
func _place_self_light() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _lantern_self == null:
		return
	var back := cam.global_basis.z
	_lantern_self.global_position = player_view.global_position + Vector3(back.x, 0.0, back.z).normalized() * 1.6 + Vector3(0.0, 2.8, 0.0)


func _build_target_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.22
	ring.outer_radius = 0.3
	ring.rings = 24
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.72, 0.42)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_marker = MeshInstance3D.new()
	_target_marker.mesh = ring
	_target_marker.material_override = mat
	_target_marker.scale = Vector3(1.0, 0.15, 1.0)
	_target_marker.visible = false
	add_child(_target_marker)


# ------------------------------------------------------------------ 귀환(g1.3.102)

var _portal: Node3D            ## 야영지의 룬 귀환문(g1.3.114): 검은 룬 선돌 둘 + 사이에 뜬 R02 룬 문양 + 땅의 룬 원
var _portal_light: OmniLight3D
var _portal_sigil: ShaderMaterial
var _portal_seal: ShaderMaterial
var _portal_t := 0.0             ## 문이 선 뒤 지난 시간(처음 1.2초는 문양이 그려지며 열린다)
var _recall_disc: MeshInstance3D ## 귀환을 모으는 동안 발밑에 새겨지는 숨등의 룬 자국(rune_seal, reveal = 모은 양)
var _recall_sigil: MeshInstance3D
var _recall_motes: CPUParticles3D
var _recall_light: OmniLight3D
var _arrive_flash := -1.0        ## 귀환·문 통과 직후 도착 자리 빛(초)

const SIGIL_SHADER: Shader = preload("res://src/view/shaders/rune_sigil.gdshader")
const SEAL_SHADER: Shader = preload("res://src/view/shaders/rune_seal.gdshader")
const RUNE_EMBER := Color(1.0, 0.62, 0.28)


## 귀환 모으는 동안: 발밑에 잿불 룬 원이 둘레를 따라 새겨지고(3초 = 한 바퀴), 머리 위에 R02 룬 문양이 획 순서대로
## 그려지며, 룬 불티가 원에서 솟는다. 다 모이면 빛기둥(도착 자리에서 한 번 더). 야영지에 돌아가는 문이 있으면 세운다.
## 예전(g1.3.102) = 금빛 고리 파동 + 세로 토러스 둘 → 성훈 님 12-21 「귀환 포털 느낌이 아닌 룬 느낌으로 컨셉 맞춰서」.
func _tick_recall_fx(dt: float) -> void:
	if world.recall_t >= 0.0:
		if _recall_disc == null:
			_build_recall_fx()
		var k := clampf(world.recall_t / maxf(world.recall_time(), 0.01), 0.0, 1.0)
		var at := player_view.position
		_recall_disc.visible = true
		_recall_disc.position = at + Vector3(0, 0.05, 0)
		var dm := _recall_disc.material_override as ShaderMaterial
		dm.set_shader_parameter("reveal", minf(k * 1.08, 1.0))
		dm.set_shader_parameter("heat", lerpf(0.35, 1.0, k * k))
		dm.set_shader_parameter("fade", minf(k * 6.0, 1.0))
		_recall_sigil.visible = true
		_recall_sigil.position = at + Vector3(0, 2.55 + 0.1 * sin(_time * 2.0), 0)
		var sm := _recall_sigil.material_override as ShaderMaterial
		sm.set_shader_parameter("reveal", k)
		sm.set_shader_parameter("glow", 0.6 + 0.9 * k)
		_recall_motes.position = at
		_recall_motes.emitting = true
		_recall_light.visible = true
		_recall_light.position = at + Vector3(0, 1.2, 0)
		_recall_light.light_energy = 0.4 + 1.6 * k
	elif _recall_disc != null and _recall_disc.visible and _arrive_flash < 0.0:
		# 끊기면 원이 식어 꺼진다(짧게)
		var dm2 := _recall_disc.material_override as ShaderMaterial
		var f := float(dm2.get_shader_parameter("fade")) - dt * 3.0
		dm2.set_shader_parameter("fade", f)
		dm2.set_shader_parameter("heat", 0.2)
		_recall_sigil.visible = false
		_recall_light.visible = false
		_recall_motes.emitting = false
		if f <= 0.0:
			_recall_disc.visible = false
	if _arrive_flash >= 0.0:
		# 도착: 발밑에 다 새겨진 룬 원이 흰빛으로 한 번 타오르고 0.9초에 식으며 퍼진다 + 룬 빛 파동
		if _recall_disc == null:
			_build_recall_fx()
		_arrive_flash += dt
		var p := player_view.position
		var k2 := clampf(_arrive_flash / 0.9, 0.0, 1.0)
		if _arrive_flash < dt * 1.5:
			fx.shock(p + Vector3(0, 0.06, 0), 2.6, 0.55, RUNE_EMBER)
			_recall_motes.position = p
			_recall_motes.emitting = true
		_recall_disc.visible = true
		_recall_disc.position = p + Vector3(0, 0.05, 0)
		_recall_disc.scale = Vector3.ONE * (1.0 + 0.35 * k2)
		var am := _recall_disc.material_override as ShaderMaterial
		am.set_shader_parameter("reveal", 1.0)
		am.set_shader_parameter("heat", 1.0 - k2 * 0.8)
		am.set_shader_parameter("fade", 1.0 - k2 * k2)
		_recall_sigil.visible = k2 < 0.6
		_recall_sigil.position = p + Vector3(0, 2.4 + k2 * 0.8, 0)
		var sm2 := _recall_sigil.material_override as ShaderMaterial
		sm2.set_shader_parameter("reveal", 1.0)
		sm2.set_shader_parameter("glow", 1.6 * (1.0 - k2 / 0.6))
		_recall_light.visible = true
		_recall_light.position = p + Vector3(0, 1.4, 0)
		_recall_light.light_energy = 3.0 * (1.0 - k2)
		if k2 >= 1.0:
			_arrive_flash = -1.0
			_recall_disc.visible = false
			_recall_disc.scale = Vector3.ONE
			_recall_sigil.visible = false
			_recall_light.visible = false
			_recall_motes.emitting = false
	var show := world.portal_here()
	if show and _portal == null:
		_portal = _make_portal()   # 안에서 add_child(불티가 나무에 들어간 뒤 켜져야 함)
	if _portal != null:
		if show and not _portal.visible:
			_portal_t = 0.0
		_portal.visible = show
		if show:
			_portal_t += dt
			var at2: Vector2 = world.portal["at"]
			_portal.position = Vector3(at2.x, 0.0, at2.y)
			var open := clampf(_portal_t / 1.2, 0.0, 1.0)
			_portal_sigil.set_shader_parameter("reveal", open)
			_portal_sigil.set_shader_parameter("glow", 0.72 + 0.12 * sin(_time * 1.9))
			_portal_seal.set_shader_parameter("reveal", open)
			_portal_seal.set_shader_parameter("heat", 0.45 + 0.08 * sin(_time * 1.3))
			(_portal.get_node("seal") as Node3D).rotation.y = _time * 0.08
			(_portal.get_node("sigil") as Node3D).position.y = 1.55 + 0.06 * sin(_time * 1.4)
			_portal_light.light_energy = (1.3 + 0.2 * sin(_time * 3.1)) * open


func _on_recall_arrive() -> void:
	_arrive_flash = 0.0


func _build_recall_fx() -> void:
	_recall_disc = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.0, 3.0)
	_recall_disc.mesh = pm
	var dm := ShaderMaterial.new()
	dm.shader = SEAL_SHADER
	dm.set_shader_parameter("press", SkillFx.TEX_RUNE)
	dm.set_shader_parameter("cell", Vector2(3, 1))   # 귀환 = 숨등의 룬
	dm.set_shader_parameter("seed", 0.37)
	dm.set_shader_parameter("scorch", 0.55)
	_recall_disc.material_override = dm
	_recall_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_recall_disc)
	_recall_sigil = _sigil_quad(1.15)
	add_child(_recall_sigil)
	_recall_motes = _rune_motes(1.3, 28)
	add_child(_recall_motes)   # emitting은 나무에 들어간 뒤(_tick에서) 켠다
	_recall_light = OmniLight3D.new()
	_recall_light.light_color = RUNE_EMBER
	_recall_light.omni_range = 5.0
	_recall_light.shadow_enabled = false
	add_child(_recall_light)


## 카메라를 마주 보는 R02 룬 문양 판.
func _sigil_quad(size: float) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = SIGIL_SHADER
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.extra_cull_margin = 2.0
	return q


## 룬 원에서 솟는 잿불 불티(작은 사각 빛 조각 — 룬 획 부스러기).
func _rune_motes(radius: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius
	p.emission_ring_inner_radius = radius * 0.6
	p.emission_ring_height = 0.05
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.35, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.1
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.2))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.09)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mm.albedo_color = Color(1.0, 0.7, 0.35)
	mm.vertex_color_use_as_albedo = true
	qm.material = mm
	p.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.9, 0.7, 1.0))
	g.set_color(1, Color(1.0, 0.45, 0.12, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p


## 룬 귀환문: 낮은 팔각 검은 돌 단 + 단에 새긴 잿불 룬 원(천천히 돎) + 양옆 검은 룬 선돌 둘(안으로 살짝 기욺, 룬 홈이 빛남)
## + 사이 허공에 R02 룬 문양(열릴 때 획 순서대로 그려짐) + 문양 밑 옅은 빛 막 + 솟는 룬 불티 + 호박빛 하나.
## 세계관: 야영지는 고대 룬 고리 위 요새 — 귀환은 '룬이 길을 접어 주는 것'이지 마법 문(포털)이 아니다.
func _make_portal() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var face := deg_to_rad(45.0)   # 화면 가로로 두 선돌이 서게(카메라 yaw 45°)
	# 단
	var dais := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 1.55
	cy.bottom_radius = 1.7
	cy.height = 0.16
	cy.radial_segments = 8
	dais.mesh = cy
	dais.position.y = 0.06
	dais.rotation.y = PI / 8.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.11, 0.105, 0.1)
	dark.roughness = 0.92
	if map_view != null:
		var wm := map_view.kit.wall("floor", Color(0.32, 0.31, 0.31))
		if wm != null:
			dais.material_override = wm
		else:
			dais.material_override = dark
	else:
		dais.material_override = dark
	root.add_child(dais)
	# 땅 룬 원
	var seal := MeshInstance3D.new()
	seal.name = "seal"
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.0, 3.0)
	seal.mesh = pm
	_portal_seal = ShaderMaterial.new()
	_portal_seal.shader = SEAL_SHADER
	_portal_seal.set_shader_parameter("press", SkillFx.TEX_RUNE)
	_portal_seal.set_shader_parameter("cell", Vector2(3, 1))
	_portal_seal.set_shader_parameter("seed", 0.61)
	_portal_seal.set_shader_parameter("scorch", 0.4)
	_portal_seal.set_shader_parameter("heat", 0.45)
	seal.material_override = _portal_seal
	seal.position.y = 0.15
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(seal)
	# 선돌 둘
	if map_view != null:
		for k: int in [-1, 1]:
			var side := Vector2(cos(face), -sin(face)) * 1.12 * float(k)
			var m := map_view._model_node("rune_menhir", side, -1.0, 2.25, face + (PI if k > 0 else 0.0), 0.02)
			m.rotation.z = deg_to_rad(6.0) * float(k)   # 안으로 기욺
			m.rotation.x = 0.0
			root.add_child(m)
	# 문양
	var sigil := _sigil_quad(1.25)
	sigil.name = "sigil"
	sigil.position.y = 1.55
	_portal_sigil = sigil.material_override as ShaderMaterial
	_portal_sigil.set_shader_parameter("spin", 0.06)
	root.add_child(sigil)
	# 빛 막: 선돌 사이 옅은 세로 빛(아래가 진하고 위로 사라짐)
	var veil := MeshInstance3D.new()
	var vq := QuadMesh.new()
	vq.size = Vector2(1.7, 2.6)
	veil.mesh = vq
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	vm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	vm.albedo_texture = _veil_tex()
	vm.albedo_color = Color(0.5, 0.28, 0.1)
	vm.disable_receive_shadows = true
	veil.material_override = vm
	veil.position.y = 1.3
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(veil)
	var motes := _rune_motes(0.9, 18)
	motes.position.y = 0.16
	root.add_child(motes)
	motes.emitting = true
	_portal_light = OmniLight3D.new()
	_portal_light.light_color = RUNE_EMBER
	_portal_light.omni_range = 6.5
	_portal_light.light_energy = 1.3
	_portal_light.shadow_enabled = false
	_portal_light.position = Vector3(0, 1.5, 0.4)
	root.add_child(_portal_light)
	return root


## 빛 막 그림: 가운데 세로로 진하고 양옆·위로 사라지는 64×128 그림(한 번 만듦).
static var _veil: Texture2D
func _veil_tex() -> Texture2D:
	if _veil != null:
		return _veil
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		var v := float(y) / 127.0          # 0 위 → 1 아래
		var vy := pow(v, 1.6) * (1.0 - smoothstep(0.92, 1.0, v))
		for x in 64:
			var u := absf(float(x) / 63.0 - 0.5) * 2.0
			var a := pow(1.0 - u, 2.2) * vy
			img.set_pixel(x, y, Color(a, a, a, 1.0))   # 더하기 섞기는 알파를 안 보므로 밝기에 미리 곱함
	_veil = ImageTexture.create_from_image(img)
	return _veil
