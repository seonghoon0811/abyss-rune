class_name BossRules
extends RefCounted
## 그 싸움에만 있는 규칙(기획서 18 보스별 설계서 6장, 시트 05 「보스_고유규칙」). 수치 = balance boss.rules.
##  드랄(gatebearer): 담 셋(표식 cover) — 문짝을 앞세워 달리다 담에 닿으면 박힌다. 담은 두 번 받으면 무너진다.
##    교대 나팔 — 40초마다 울리고, 3초 전에 계단 앞 룬(표식 relay)이 켜진다. 울릴 때 그 룬에 서 있으면 문짝을 내린다.
##    옥탑 가장자리(표식 edge) — 절반 아래에서 바깥 고리가 무너져 걷는 곳이 좁아진다. 떨어져 죽는 일은 없다: 안쪽으로 옮긴다.
##  모르크(morc): 따라 하는 벽(cfg.echo) — 방 안의 광맥 기둥 넷에 일꾼이 둘씩 묶여 있다. 그가 크게 내리치면(기술 acts의 do = echo) 1.2초 뒤
##    그와 가까운 벽의 일꾼들이 같은 모양을 짧게 따라 한다. 일꾼을 쓰러뜨린 벽은 조용하다. 셋째 단계에는 아무도 따라 하지 않는다.
##  거상(colossus): 다음 할 일(cfg.queue) — 한 바퀴 네 칸을 미리 정해 머리 위 원판에 무늬로 보여 준다(Enemy.plan). 등 뒤를 hits번 치면
##    다음 칸이 빠져 헛돈다. 한 바퀴에 하나, 한 싸움에 max개.
##  균열의 어미(rift_mother): 조용한 쪽(cfg.voices) — 바닥 밑으로 꺼진 뒤 사람 목소리가 한쪽(2단계부터 두 쪽)에서 나고,
##    어미는 목소리가 나지 않은 쪽에서 솟는다.
##  결정 포식자(crystal_predator): 씹어 먹은 껍질(cfg.eat) — 방에 선 결정 기둥을 먹으면 껍질이 한 겹 늘어 덜 아프고,
##    돌진이 기둥에 부딪히면 기둥이 깨지며 껍질이 벗겨지고 휘청인다.
##  뿌리의 어미 짐승(root_mother): 새끼가 우는 자리(cfg.brood) — 뿌리 기둥 넷과 그 뒤에 숨은 새끼 셋. 새끼 가까이 가면 그 새끼가 울고, 어미는
##    하던 차례를 접고 그리로 달려든다. 사이에 선 기둥을 받으면 주저앉는다. 기둥은 두 번 받으면 부러진다. 새끼는 맞지도 다치지도 않는다.
##  오르엔(lampkeeper): 등지기의 순번(cfg.rounds) — 뜰의 등(소품 snuff)을 문 쪽부터 시계 방향으로 하나씩 끄러 다닌다. 끌 때마다 거둔 빛이
##    등 틀에 쌓여 「거둔 빛 쏟기」의 겹이 는다. 켜진 등(과 셋째 단계에 내려놓은 틀) 곁에서는 더 아프게 맞는다. 끈 등 곁에 서 있으면 다시 켜지고,
##    그러면 그는 순번이 어긋난 것을 못 견뎌 그 등부터 다시 끄러 돌아간다.
##  빚 받는 네드(ned): 부른 액수의 끝자리만큼 화살이 온다. 촛농 사제(wax): 촛농이 굳으면 밟아도 되고 적의 탄을 막는다.
##  기단의 수호자(cathedral_guardian): 벽화의 차례(cfg.plinth) — 바닥은 여섯 칸이고 칸은 정해진 쪽으로 차례로 터진다. 막 터진 칸으로
##    need번 잇달아 따라 들어가면(다음 칸이 터질 때 그 앞 칸에 서 있으면) 고리 하나가 어긋나 내려앉고 수호자가 무릎을 꿇는다.
##    여러 칸 기술과 겹겹이 꺼지는 기술은 늘 싸움 자리의 한가운데(표식 plinth_arena, 없으면 제자리)를 축으로 한다.
##  얼굴 없는 영주(fort_lord): 셈이 틀리면(cfg.loads) — 안마당에 덮개 씌운 짐 아홉이 둘러 있다. 그는 공격이 떨어질 때마다 하나씩 세고
##    여덟을 세면 다음은 반드시 「아홉」(땅이 짐이 놓인 쪽으로 갈라진다)이다. 짐을 치거나 몸으로 밀면 셈이 멎고, 그 짐을 노려보다 하나부터
##    다시 센다. 민 짐 쪽으로는 땅이 갈라지지 않지만, 둘째 단계에서 그 덮개가 열려 빛을 쏟는다.
##  등불을 삼키는 자(lamp_eater): 등으로 꾀기(cfg.bait) — 큰 등 셋이 꺼진 채 서 있다. 곁에 time초 머물면 켜지고, 그는 켜진 등을 보면
##    하던 차례를 제치고 그리로 가 통째로 삼킨다(lg_gulp). 삼키면 show초 동안 목이 비쳐 더 아프게 맞고(hurt배), 줄로 내닫는 공격의 예고가
##    lead초 먼저 뜬다. full개째에 사레가 들려 daze초 주저앉고, 먹힌 등은 again초 뒤에야 다시 켤 수 있다.
##  교단 사제장(shrine_priest): 등 하나에 그림자 하나(cfg.shade) — 성소의 등 넷. 그의 그림자는 가장 가까운 켜진 등의 반대쪽으로 눕고,
##    그의 공격은 그림자 위에서만 제 세기다(빛 쪽 hit_lit배). 빛 쪽에서 치면 hurt_lit배, 그림자 위에서 치면 hurt_dark배. 꺼진 등은 곁에
##    time초 머물면 켜진다. 다 꺼지면 온 바닥이 그림자다. 마지막 단계에는 등을 삼켜 제 가슴이 등이 된다: 그림자는 늘 그의 등 뒤.
##  수로의 포식자(aque_eater): 도관을 문다(cfg.pipes) — 싸움 자리에 빛이 흐르는 도관 다섯이 서 있다. 그는 차례가 오면 하나에 매달려 빛을
##    빨아먹는다. 다 빨면 그 도관은 꺼지고(그만큼 어두워진다) 그는 hot만큼 세진다. 매달린 동안 배가 비어 hurt배로 아프고, 최대 생명의
##    cut만큼 때리면 게워 내며 멈추고 꺼졌던 도관 하나가 돌아온다.
##    세운 문짝 — 셋째 단계에서 문짝을 바닥에 세운다(판정 tag plant). 앞이 열리는 대신, 평생 지킨 문짝 쪽으로는 빗장을 휘두르지 않는다
##    (판정 away = "leaf"). 여태 칼을 막던 것이 이제 피할 자리가 된다.
## 지도에 표식이 없으면 그 부분은 조용히 쉰다(같은 보스를 다른 곳에 세워도 싸움은 된다).

var boss: Enemy = null
var cfg: Dictionary = {}
var covers: Array[Dictionary] = []   ## {id, pos, yaw, l, w, left, up, outer}
var relay := Vector2.INF
var relay_r := 1.2
var center := Vector2.INF
var edge_r := 0.0                    ## 무너진 뒤 남는 반지름
var outer_r := 0.0
var fallen := false
var fight_t := 0.0
var leaf_dir := Vector2.RIGHT
var leaf := Vector2.INF              ## 세워 둔 문짝 자리
var bells := 0                       ## 지금까지 울린 나팔
var taken := 0                       ## 교대가 된 횟수
var lit := false
var wax: Array[Dictionary] = []      ## 굳은 촛농 {pos, r, left}
var veins: Array[Vector2] = []       ## 광맥 기둥 자리(모르크)
var _echo_i := 0
const VEINS := 6                     ## 방 안에 세울 수 있는 기둥 수
var vein_up: Array[bool] = []        ## 아직 서 있나(결정 포식자가 먹거나 들이받으면 false)
var vein_left: Array[int] = []       ## 몇 번 더 받으면 부러지나(어미의 뿌리 기둥)
var cubs: Array[Vector2] = []        ## 새끼가 웅크린 자리
var cry := -1                        ## 지금 우는 새끼(-1 = 없음). 어미가 달려들기 시작하면 그친다
var _cry_cd := 0.0
var _jam_at := -1                    ## 이번 바퀴에 이미 한 칸을 뺐나(그 바퀴 번호)
var _jam_n := 0
var quiet := Vector2.INF             ## 어미가 솟을 자리(목소리의 반대쪽)
var warm: Array[Vector2] = []        ## 지금 켜진 등 자리(「큰 등 곁만 남기기」에서 안전한 곳)
var lamps: Array[Vector2] = []       ## 뜰의 등(순번대로)
var lamp_on: Array[bool] = []
var lamp_next := 0                   ## 다음에 끌 등
var light := 0                       ## 등 틀에 거둔 빛
var frame_at := Vector2.INF          ## 내려놓은 등 틀
var _relight := 0.0
var _relight_i := -1
var _fix_n := 0
var hub := Vector2.INF               ## 싸움 자리의 한가운데(기단의 수호자)
var panel := -1                      ## 막 터진 칸(-1 = 차례가 돌고 있지 않다)
var panel_n := 0                     ## 잇달아 따라 들어간 횟수
var rings_down := 0                  ## 이 싸움에서 고리를 내려앉힌 횟수
var loads: Array[Vector2] = []       ## 덮개 씌운 짐 자리(얼굴 없는 영주)
var load_off: Array[bool] = []       ## 제자리에서 밀려났나(더는 세지 않는다)
var load_open: Array[bool] = []      ## 덮개가 벗겨져 빛을 쏟나
var tally := 0                       ## 지금까지 센 수
var pushes := 0                      ## 셈을 끊은 횟수
var _tally_t := -1.0
var _push_cd := 0.0
var _press_t := 0.0
var _press_i := -1
var _glare := Vector2.INF            ## 셈이 틀렸을 때 노려보는 짐
const LOADS := 9
var pipes: Array[Vector2] = []       ## 빛 도관 자리(수로의 포식자)
var pipe_on: Array[bool] = []        ## 빛이 흐르나
var pipe_i := -1                     ## 지금 물고 있는 도관
var gulped := 0                      ## 삼키고 있는 도관 수
var _drink_hp := 0.0                 ## 물기 시작할 때의 생명
const PIPES := 5
var altar: Array[Vector2] = []       ## 성소의 등(사제장)
var altar_on: Array[bool] = []
var shade_a := 0.0                   ## 그림자가 누운 각
var swallowed := false               ## 마지막 등을 삼켰다
var _light_i := -1                   ## 켜는 중인 등과 그동안 머문 시간
var _light_t := 0.0
var _doused := -1
const ALTARS := 4
var altar_wait: Array[float] = []    ## 다시 켤 수 있을 때까지 남은 초(삼켜진 등)
var fed := 0                         ## 사레들리기까지 삼킨 등
var glow_t := 0.0                    ## 삼킨 등이 비치는 남은 초
## 깨어난 거상 마흔하나(cfg.carry): 손에 올려놓을 것. 바닥에 덜 만든 부품 셋과 식은 도랑 넷이 있다.
##  내려오는 손바닥 자리에 부품이 있으면 그것을 집어 gaze초 동안 들여다보고(가슴문이 열려 hurt배로 맞는다), 부품은 하나씩 없어진다.
##  둘째 단계에 도랑이 쇳물로 찬다. 밟으면 타고, 그가 짐 나르는 걸음(haul)으로 밟으면 다리가 식어 set초 굳는다.
var parts: Array[Vector2] = []
var part_on: Array[bool] = []
var pools: Array[Vector2] = []
var pool_wait: Array[float] = []     ## 다시 찰 때까지 남은 초(0 = 쇳물이 차 있다, INF = 아직 비었다)
var _part_cd := 0.0
var _burn_t := 0.0
## 저수조의 얼음 군주(cfg.crack): 메우는 손. 싸움 자리 한가운데에 금이 있다.
##  내 기술(평타 말고)이 금을 때리면 금이 한 칸 벌어지고, 그는 하던 짓을 멈추고 달려가 메운다(그동안 hurt배로 맞는다).
##  그 값으로 바닥 가장자리가 lose만큼 떨어져 나가 찬물이 된다. 밟으면 조금 아프고 걸음이 무겁다.
var crack_n := 0
var rim := 0.0                       ## 아직 디딜 수 있는 얼음의 반지름(m)
var mending := false
var _crack_cd := 0.0
var _cold_t := 0.0
## 잿불을 삼킨 것(cfg.homes): 창에 불빛 돌려놓기 — 싸움 자리에 불 꺼진 빈 집 셋이 섰다. 생명이 step만큼 줄 때마다 그의 몸에서 불 켜진 창 한 장이
##  떨어진다. 밟으면 들게 되고, hold초 안에 빈 집 문 앞까지 가면 그 집 창에 불이 켜진다. 그는 하던 공격을 마치고 켜진 창을 넋 놓고 바라본다
##  (gaze초, hurt배로 맞는다). 켜진 집 앞 safe m는 그의 불(기술의 safe 칸)이 닿지 않는 자리로 남는다. 주워 가지 않은 불빛은 도로 삼켜져 생명이 back만큼 찬다.
var homes: Array[Vector2] = []
var home_lit: Array[bool] = []
var spark := Vector2.INF             ## 떨어져 있거나 들고 있는 불빛(없으면 INF)
var spark_held := false
var _spark_t := 0.0
var _spark_mark := 1.0               ## 이 아래로 step만큼 더 줄면 다음 불빛이 떨어진다
var _spark_cd := 0.0
var _home_gaze := -1
const HOMES := 3
## 탐식 군체의 어미(cfg.seal): every초마다(한 싸움 max번) 가운데 봉인으로 날아가 갈고리를 박고 stay초 동안 빛을 빤다(기술 move).
##  그 사이 생명을 tear만큼 깎으면 뜯겨 나간다: torn초 늘어지고, 삼켰던 빛을 떨구고(밟으면 숨등에 light번 부을 만큼 담긴다), 일어나자마자 spit을 뿜는다.
##  다 빨면 봉인의 금이 한 칸 자라고(cracks까지) 떼가 지나는 줄(기술의 lanes 칸)이 하나 는다. 생명은 차지 않는다.
var seal_lv := 0                     ## 자란 금
var sips := 0                        ## 매달린 횟수
var drop := Vector2.INF              ## 떨군 빛(없으면 INF)
var _sip_want := false
var _spit_want := false
var _sip_hp := -1.0                  ## 매달린 순간의 생명(아직이면 -1, 다 빨았으면 -2)
var _seal_cd := 0.0
## 마지막 수문장(cfg.racks): 창 아흔아홉 — 먼저 간 동료들의 창이 걸이 다섯에 서 있다. every초마다(한 싸움 max번) 걸이 하나에서 빛나는 창을 빌려
##  큰 기술(moves 차례로)을 쓰고, 그 걸이로 걸어가 창을 돌려놓는다(기술 back). 그동안 등을 보이고 hurt배로 맞는다. 돌아선 순간 near m 안에 사람이 있으면
##  방패부터 닫는다(shut). quiet 단계부터는 방패가 없고, 빌린 창을 돌려놓지 않는다.
var racks: Array[Vector2] = []
var rack_full: Array[bool] = []      ## 빛나는 창이 제자리에 있나
var held := -1                       ## 빌려 쓴 창의 걸이(돌려놓을 때까지)
var lent := 0                        ## 빌린 횟수
var _lend_cd := 0.0
var _backing := false                ## 걸이 앞에서 돌려놓는 중
var _shut_want := false
const RACKS := 5
## 줄을 쥔 키난(cfg.pegs): 실뜨기 — 둘레의 말뚝 여덟 사이에 every초마다 줄을 하나씩 건다. 줄은 밟아도 아프지 않지만, 큰 기술(cords 칸)이 걸린 줄을 모두
##  한꺼번에 당긴다. 말뚝 곁(r m)에 time초 서 있으면 그 말뚝에 걸린 줄이 모두 벗겨지고, 한 번에 yank가닥 넘게 벗겨지면 손목이 딸려 가 멍해진다.
##  줄이 적을 때 벗기면 편히 싸우고, 모일 때까지 두면 크게 넘어뜨린다. 자는 사람들 쪽에는 그가 둘러친 울타리가 있다(fence).
var pegs: Array[Vector2] = []
var cords: Array[Vector2i] = []      ## 걸린 줄(말뚝 번호 둘)
var fence: Array[Vector2] = []       ## 울타리 기둥 자리
var peg_i := -1                      ## 사람이 벗기는 중인 말뚝과 그동안 머문 시간
var peg_t := 0.0
var _weave_cd := 0.0
var _yank_cd := 0.0
const FENCE := 6
## 묘지의 군주(cfg.coffins): 관 여섯. 열린 관 곁에 time초 머물면 뚜껑이 밀려 닫힌다(least개는 늘 열려 있다).
##  닫힌 신하의 이름은 「이름 부르기」에서 빠지고(떨어지는 돌이 하나 준다), 그 관의 뚜껑도 더는 넘어오지 않는다.
##  왕은 하던 공격을 마친 뒤 닫힌 관을 돌아보고 고개를 숙인다(gaze초 동안 hurt배로 맞는다). 셋째 단계에 닫힌 관 back개가 다시 열린다.
var coffins: Array[Vector2] = []
var coffin_open: Array[bool] = []
var shut_n := 0                      ## 이 싸움에서 닫은 횟수
var bed := -1                        ## 왕이 누운(곧 일어날) 관
var _rung := false                   ## 셋째 단계에 관이 다시 열렸나(한 번뿐)
var king_shut := false               ## 끝난 뒤 왕의 관을 닫아 주었나
var _gaze := -1                      ## 돌아볼 관
var _gaze_at := Vector2.ZERO
var _bury_t := 0.0
var _shut_i := -1
var _shut_t := 0.0
const COFFINS := 6
var _w: World
var _said_phase := 1
var _done := false


## 지도에 들어올 때: 표식을 읽고 길 격자를 처음 모습으로(격자는 지도마다 하나를 나눠 쓴다).
func load_map(w: World) -> void:
	_w = w
	boss = null
	cfg = {}
	wax.clear()
	covers.clear()
	relay = Vector2.INF
	center = Vector2.INF
	_done = false
	for mk in w.map.markers_of("relay"):
		relay = MapDef.marker_pos(mk)
		relay_r = float(mk.get("r", 1.2))
	for mk in w.map.markers_of("edge"):
		center = MapDef.marker_pos(mk)
		edge_r = float(mk["r0"])
		outer_r = float(mk["r"])
	for mk in w.map.markers_of("cover"):
		covers.append({"id": str(mk["id"]), "pos": MapDef.marker_pos(mk), "yaw": deg_to_rad(float(mk.get("yaw", 0.0))),
			"l": float(mk.get("l", 3.2)), "w": float(mk.get("w", 0.9)), "hits": int(mk.get("hits", 2)), "left": 0, "up": false})
	_find_lamps()
	hub = Vector2.INF
	for mk in w.map.markers_of("spot"):
		if str(mk.get("id", "")) == "plinth_arena":
			hub = MapDef.marker_pos(mk)
	veins.clear()
	cubs.clear()
	for i in VEINS:
		w.nav.set_gate("vein_%d" % i, _leaf_shape(Vector2.ZERO), false)
	loads.clear()
	for i in LOADS:
		w.nav.set_gate("load_%d" % i, _leaf_shape(Vector2.ZERO), false)
	pipes.clear()
	for i in PIPES:
		w.nav.set_gate("pipe_%d" % i, _leaf_shape(Vector2.ZERO), false)
	altar.clear()
	for i in ALTARS:
		w.nav.set_gate("altar_%d" % i, _leaf_shape(Vector2.ZERO), false)
	pegs.clear()
	cords.clear()
	fence.clear()
	peg_i = -1
	peg_t = 0.0
	for i in FENCE:
		w.nav.set_gate("peg_fence_%d" % i, _leaf_shape(Vector2.ZERO), false)
	racks.clear()
	for i in RACKS:
		w.nav.set_gate("rack_%d" % i, _leaf_shape(Vector2.ZERO), false)
	homes.clear()
	for i in HOMES:
		w.nav.set_gate("home_%d" % i, _leaf_shape(Vector2.ZERO), false)
	coffins.clear()
	for i in COFFINS:
		w.nav.set_gate("coffin_%d" % i, _leaf_shape(Vector2.ZERO), false)
	_reset()
	for e: Enemy in w.enemies.duplicate():
		post_crew(e)


## 싸움을 처음으로: 담을 세우고 바닥을 되돌린다(져서 다시 왔을 때 · 보스가 제자리로 돌아갔을 때).
func _reset() -> void:
	fight_t = 0.0
	_said_phase = 1
	bells = 0
	taken = 0
	lit = false
	fallen = false
	if boss != null and boss.manner != null and leaf != Vector2.INF and boss.manner.post == leaf:
		boss.manner.post = Vector2.INF
	leaf = Vector2.INF
	_jam_at = -1
	_jam_n = 0
	cry = -1
	_cry_cd = 0.0
	_reset_lamps()
	panel = -1
	panel_n = 0
	rings_down = 0
	tally = 0
	pushes = 0
	_push_cd = 0.0
	pipe_i = -1
	gulped = 0
	held = -1
	lent = 0
	_backing = false
	_shut_want = false
	swallowed = false
	fed = 0
	glow_t = 0.0
	_light_i = -1
	_doused = -1
	_glare = Vector2.INF
	_w.nav.set_gate("leaf", _leaf_shape(Vector2.ZERO), false)
	if center != Vector2.INF:
		_w.nav.set_gate("top_edge", _edge_shape(), false)
	for c in covers:
		c["left"] = c["hits"]
		c["up"] = true
		_w.nav.set_gate("cover_" + str(c["id"]), _cover_shape(c), true)
	_w.events.push(&"arena_reset", {})


## 광맥 기둥 넷과 거기 묶인 일꾼을 세운다(쓰러진 일꾼 자리만 다시 채운다). 일꾼은 기둥의 안쪽에 서서 캔다.
func post_crew(e: Enemy) -> void:
	var rules: Dictionary = (_w.data.section("boss").get("rules", {}) as Dictionary).get(e.kind, {})
	var c: Dictionary = rules.get("echo", {})
	if e.rank != "boss":
		return
	if rules.has("eat"):
		_raise_veins(e, rules["eat"])
	if rules.has("loads"):
		_set_loads(e, rules["loads"])
	if rules.has("pipes"):
		_set_pipes(e, rules["pipes"])
	if rules.has("shade"):
		_set_altar(e, rules["shade"], ALTARS, true)
	if rules.has("crack"):
		_set_ice(e, rules["crack"])
	if rules.has("carry"):
		_set_floor(e, rules["carry"])
	if rules.has("coffins"):
		_set_coffins(e, rules["coffins"])
	if rules.has("homes"):
		_set_homes(e, rules["homes"])
	if rules.has("seal"):
		_set_seal(e, rules["seal"])
	if rules.has("racks"):
		_set_racks(e, rules["racks"])
	if rules.has("pegs"):
		_set_pegs(e, rules["pegs"])
	if rules.has("bait"):
		_set_altar(e, rules["bait"], int(rules["bait"]["lamps"]), false)
	if rules.has("brood"):
		_raise_veins(e, rules["brood"])
		_post_cubs(e, rules["brood"])
	if c.is_empty():
		return
	var vr := float(c["vein_r"])
	_raise_veins(e, c)
	var have := {}
	for o in crew_of():
		have[o.home.snapped(Vector2.ONE * 0.1)] = true
	for side in veins.size():
		var into := (e.home - veins[side]).normalized()
		for i in int(c["n"]):
			var at := veins[side] + into * (vr + 0.75) + into.orthogonal() * (i - (int(c["n"]) - 1) * 0.5) * 1.7
			if have.has(at.snapped(Vector2.ONE * 0.1)) or not _w.nav.walkable(at):
				continue
			var m := _w.add_enemy(str(c["kind"]), at)
			m.crew = side
			m.crew_dir = into
			m.summoner = e.id
			m.faction = e.faction
			m.facing = (-into).angle()
			m.prev_facing = m.facing
			_w.level_enemy(m, 0.0)
			m.dmg = e.dmg   # 따라 하는 공격의 피해 = 감독의 절반(echo.strike.dmg)


## 기둥들을 세운다: walls = 문 쪽에서 잰 각, at = 가운데서 거리 후보(앞에서부터 맞는 자리). 이미 있으면 다시 일으킨다.
func _raise_veins(e: Enemy, c: Dictionary) -> void:
	var vr := float(c["vein_r"])
	if veins.is_empty():
		var door := Vector2.LEFT
		for mk in _w.map.markers:
			if str(mk.get("id", "")) == "boss_gate":
				door = (MapDef.marker_pos(mk) - e.home).normalized()
		for a: float in c["walls"]:
			for r: float in c["at"]:
				var p := e.home + door.rotated(deg_to_rad(a)) * r
				if _w.nav.walkable(p) and _w.nav.walkable(p - (p - e.home).normalized() * (vr + 1.0)):
					veins.append(p)
					break
	vein_up.resize(veins.size())
	vein_left.resize(veins.size())
	vein_left.fill(int(c.get("hits", 1)))
	for i in veins.size():
		vein_up[i] = true
		_w.nav.set_gate("vein_%d" % i, MapShape.make_circle(veins[i], vr, "vein", 3.0), true)


## 새끼가 숨을 자리: 기둥 바깥, 벽 쪽(cubs = 기둥과 같은 각, cub_at = 가운데서 거리 후보).
func _post_cubs(e: Enemy, c: Dictionary) -> void:
	if not cubs.is_empty():
		return
	for a: float in c["cubs"]:
		for r: float in c["cub_at"]:
			var p := e.home + Vector2.LEFT.rotated(deg_to_rad(a)) * r
			if _w.nav.walkable(p):
				cubs.append(p)
				break


## 새끼 곁에 다가서면 운다 → 어미가 다음 틈에 그리로 달려든다.
func _tick_brood(c: Dictionary, dt: float) -> void:
	_cry_cd = maxf(_cry_cd - dt, 0.0)
	if cry < 0 and _cry_cd <= 0.0 and _w.player.alive:
		for i in cubs.size():
			if _w.player.pos.distance_to(cubs[i]) < float(c["cub_r"]):
				cry = i
				_w.events.push(&"cub_cry", {"i": i, "pos": cubs[i], "id": boss.id})
				break
	if cry >= 0 and boss.state == Enemy.State.CHASE and boss.manner.pending.is_empty() and boss.manner.rouse <= 0.0:
		boss._start_move(boss._move_def(str(c["move"])), _w)
		cry = -1
		_cry_cd = float(c["cd"])


func _drop_vein(i: int, why: String) -> void:
	vein_up[i] = false
	_w.nav.set_gate("vein_%d" % i, _leaf_shape(Vector2.ZERO), false)
	_w.events.push(&"vein_down", {"i": i, "pos": veins[i], "why": why, "who": boss.kind if boss != null else ""})


func _near_vein(p: Vector2) -> int:
	var best := -1
	for i in veins.size():
		if vein_up[i] and (best < 0 or p.distance_to(veins[i]) < p.distance_to(veins[best])):
			best = i
	return best


## 기둥을 먹으러 간다. 돌려줌 = 지금 시작할 기술(빈 사전 = 걸어가는 중). 먹을 기둥이 없으면 씹던 것을 뱉는다.
func go_eat(e: Enemy, m: Dictionary) -> Dictionary:
	var c: Dictionary = cfg.get("eat", {})
	var i := _near_vein(e.pos)
	if c.is_empty() or i < 0 or vein_up.count(true) <= int(c["keep"]):
		return e._move_def(str(m.get("else", "cp_spit")))
	if e.manner.post == veins[i] and e.pos.distance_to(veins[i]) < float(e.manner.cfg.get("open_at", 2.4)) + 1.2:
		return m
	e.manner.post = veins[i]
	e.manner.open(m)
	return {}


func eat(e: Enemy) -> void:
	var c: Dictionary = cfg.get("eat", {})
	var i := _near_vein(e.pos)
	if e.manner != null:
		e.manner.post = Vector2.INF
	if c.is_empty() or i < 0 or e.pos.distance_to(veins[i]) > 6.0:
		return
	_drop_vein(i, "eat")
	_shell(e, mini(e.shell + 1, int(c["max"])))


func unshell(e: Enemy) -> void:
	_shell(e, 0)


func _shell(e: Enemy, n: int) -> void:
	e.shell_k = 1.0 - float((cfg.get("eat", {}) as Dictionary).get("layer", 0.0)) * n
	_w.events.push(&"boss_shell", {"id": e.id, "n": n, "was": e.shell})
	e.shell = n


## 돌진하던 몸이 기둥에 부딪혔나.
func try_crash(e: Enemy) -> bool:
	if not e.move.has("crash") or not (cfg.has("eat") or cfg.has("brood")):
		return false
	var c: Dictionary = cfg["eat"] if cfg.has("eat") else cfg["brood"]
	var reach := float(c["vein_r"]) + e.radius + 0.3
	for i in veins.size():
		var to := veins[i] - e.pos
		if vein_up[i] and to.length() < reach and to.dot(e.attack_dir) > 0.0:
			vein_left[i] -= 1
			if vein_left[i] > 0:
				_w.events.push(&"vein_hit", {"i": i, "pos": veins[i], "dir": e.attack_dir})
			else:
				_drop_vein(i, "crash")
			if cfg.has("eat"):
				_shell(e, maxi(e.shell - int(c["strip"]), 0))
			e.daze("crash", float(e.move["crash"]))
			return true
	return false


# ------------------------------------------------------------------ 등지기의 순번

## 뜰의 등: 소품 가운데 snuff 번호가 있는 것. 0번(문 쪽)부터 시계 방향.
func _find_lamps() -> void:
	lamps.clear()
	var first := Vector2.INF
	for pr in _w.map.props:
		if pr.has("snuff"):
			lamps.append(MapDef.marker_pos(pr))
			if int(pr["snuff"]) == 0:
				first = lamps[-1]
	if lamps.is_empty() or first == Vector2.INF:
		return
	var mid := Vector2.ZERO
	for p in lamps:
		mid += p / lamps.size()
	var a0 := (first - mid).angle()
	lamps.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return fposmod((a - mid).angle() - a0 + 0.01, TAU) < fposmod((b - mid).angle() - a0 + 0.01, TAU))


func _reset_lamps() -> void:
	lamp_on.resize(lamps.size())
	lamp_on.fill(true)
	lamp_next = 0
	light = 0
	_mark_warm()
	frame_at = Vector2.INF
	_relight = 0.0
	_relight_i = -1
	_fix_n = 0


## 켜진 등 자리를 다시 적는다. 굳힌 판정(safe)이 이 목록을 그대로 들고 있어, 예고 중에 켠 등도 바로 안전해진다.
func _mark_warm() -> void:
	warm.clear()
	for i in lamps.size():
		if lamp_on[i]:
			warm.append(lamps[i])


func _set_lamp(i: int, on: bool, why: String) -> void:
	lamp_on[i] = on
	_mark_warm()
	_w.events.push(&"lamp_set", {"i": i, "pos": lamps[i], "on": on, "why": why, "light": light, "next": lamp_next})


## 다음 순번의 등으로 간다. 돌려줌 = 지금 시작할 기술(빈 사전 = 걸어가는 중).
func go_snuff(e: Enemy, m: Dictionary) -> Dictionary:
	if not cfg.has("rounds") or lamp_on.count(true) == 0:
		return e._move_def(str(m.get("else", "lk_plant")))
	while not lamp_on[lamp_next]:
		lamp_next = (lamp_next + 1) % lamps.size()
	var at := lamps[lamp_next]
	if e.manner.post == at and e.pos.distance_to(at) < float(e.manner.cfg.get("open_at", 2.4)) + 1.0:
		return m
	e.manner.post = at
	e.manner.open(m)
	return {}


func snuff(e: Enemy) -> void:
	if not cfg.has("rounds") or lamps.is_empty() or not lamp_on[lamp_next] or e.pos.distance_to(lamps[lamp_next]) > 5.0:
		return
	light = mini(light + 1, int(cfg["rounds"]["max"]))
	var i := lamp_next
	lamp_next = (i + 1) % lamps.size()
	if e.manner != null:
		e.manner.post = Vector2.INF
	_set_lamp(i, false, "snuff")


func _tick_rounds(c: Dictionary, dt: float) -> void:
	var near := frame_at != Vector2.INF and boss.pos.distance_to(frame_at) < float(c["near"])
	var by := -1
	for i in lamps.size():
		if lamp_on[i]:
			near = near or boss.pos.distance_to(lamps[i]) < float(c["near"])
		elif _w.player.alive and _w.player.pos.distance_to(lamps[i]) < float(c["reach"]):
			by = i
	boss.shell_k = float(c["hurt"]) if near else 1.0
	if by < 0 or by != _relight_i:
		if _relight_i >= 0 and _relight > 0.0:
			_w.events.push(&"lamp_warm", {"pos": lamps[_relight_i], "k": 0.0})
		_relight_i = by
		_relight = 0.0
		if by < 0:
			return
		_w.events.push(&"lamp_warm", {"pos": lamps[by], "k": 1.0, "time": float(c["time"])})
	_relight += dt
	if _relight < float(c["time"]):
		return
	_relight = 0.0
	_relight_i = -1
	# 켜진 등이 순번에서 앞이면 그는 거기서부터 다시 돈다
	lamp_next = by
	light = maxi(light - 1, 0)
	_set_lamp(by, true, "relight")
	if boss.phase < int(c["quiet"]) and _fix_n < int(c["fix"]) and boss.state == Enemy.State.CHASE and boss.manner.pending.is_empty():
		_fix_n += 1
		_say("fix")
		boss._start_move(boss._move_def("lk_snuff"), _w)


# ------------------------------------------------------------------ 벽화의 차례

## 한가운데로 간다. 돌려줌 = 지금 시작할 기술(빈 사전 = 걸어가는 중).
func go_hub(e: Enemy, m: Dictionary) -> Dictionary:
	if not cfg.has("plinth") and not cfg.has("loads") and not cfg.has("crack") and not cfg.has("coffins"):
		return m
	if hub == Vector2.INF:
		hub = e.home
	if e.pos.distance_to(hub) < float(e.manner.cfg.get("open_at", 2.4)) + 1.0:
		e.manner.post = Vector2.INF
		return m
	e.manner.post = hub
	e.manner.open(m)
	return {}


## 그 자리가 몇째 칸인가(0번 = 지도의 +x에서 시계 쪽으로 한 칸).
func panel_at(p: Vector2) -> int:
	var n := int((cfg.get("plinth", {}) as Dictionary).get("n", 6))
	return int(fposmod((p - hub).angle(), TAU) / TAU * n) % n


## 칸 차례 하나를 지금 사람이 선 칸에서부터 편다: panels = {way: +1 시계 쪽 · -1 반대, t0, each, lead, dmg}.
func _panels(e: Enemy, m: Dictionary) -> Dictionary:
	var c: Dictionary = cfg["plinth"]
	var n := int(c["n"])
	var p: Dictionary = m["panels"]
	var way := int(p["way"])
	var step := 360.0 / n
	var first := panel_at(_w.player.pos)
	var out := m.duplicate(true)
	var rows: Array = []
	for i in n:
		var k := posmod(first + way * i, n)
		rows.append({"t": float(p["t0"]) + float(p["each"]) * i, "lead": float(p["lead"]), "shape": "cone", "length": float(c["r"]),
			"angle": step, "deg": step * (k + 0.5), "hub": hub, "dmg": float(p["dmg"]), "fx": "ring", "tag": "panel:%d" % k})
	out["strikes"] = rows
	out["look_at"] = deg_to_rad(step * (first + 0.5) - step * way)   # 몸은 첫 칸을 칠 때 한 칸만큼 돌아 그 칸을 본다
	panel = -1
	panel_n = 0
	_w.events.push(&"panel_start", {"id": e.id, "first": first, "way": way, "t0": float(p["t0"]) * e.tempo, "each": float(p["each"]) * e.tempo})
	return out


## 칸 하나가 터졌다. 그때 사람이 바로 앞에 터진 칸에 서 있으면 한 번 따라 들어간 것이다.
func _panel_hit(e: Enemy, k: int) -> void:
	var c: Dictionary = cfg["plinth"]
	var pl := _w.player
	if panel >= 0 and pl.alive and pl.pos.distance_to(hub) <= float(c["r"]) and panel_at(pl.pos) == panel:
		panel_n += 1
		if rings_down < int(c["max"]):
			_w.events.push(&"panel_step", {"id": e.id, "n": panel_n, "need": int(c["need"]), "panel": panel, "pos": pl.pos})
	else:
		panel_n = 0
	panel = k
	if panel_n < int(c["need"]) or rings_down >= int(c["max"]):
		return
	rings_down += 1
	panel = -1
	panel_n = 0
	_w._drop_enemy_pending(e.id)
	e.daze("order", float(c["daze"]))
	_w.events.push(&"ring_down", {"id": e.id, "n": rings_down, "time": float(c["daze"]), "pos": e.pos})


# ------------------------------------------------------------------ 짐 아홉

## 짐 아홉을 보스 자리 둘레에 둥글게 놓는다(막힌 자리는 안쪽으로 당겨 놓는다). 이미 있으면 처음 자리로 되돌린다.
func _set_loads(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	loads.clear()
	load_off.clear()
	load_open.clear()
	for i in LOADS:
		var d := Vector2.from_angle(TAU * (i + 0.5) / LOADS)
		var at := hub + d * float(c["at"])
		for back in 5:
			if _w.nav.walkable(at) and _w.nav.walkable(at + d * float(c["r"])):
				break
			at -= d * 0.8
		loads.append(at)
		load_off.append(false)
		load_open.append(false)
		_gate_load(i, c)
	_w.events.push(&"loads_set", {"id": e.id})


func _gate_load(i: int, c: Dictionary) -> void:
	_w.nav.set_gate("load_%d" % i, _leaf_shape(Vector2.ZERO), false)
	_w.nav.set_gate("load_%d" % i, MapShape.make_circle(loads[i], float(c["r"]), "load", 1.5), true)


## 몸으로 민다: 짐에 붙어 그쪽으로 걷는 채로 press초. 회피로 들이받으면 바로.
func _tick_loads(c: Dictionary, dt: float) -> void:
	_push_cd = maxf(_push_cd - dt, 0.0)
	if boss.state == Enemy.State.GROGGY and boss.daze_why == "recount" and _glare != Vector2.INF:
		boss.facing = rotate_toward(boss.facing, (_glare - boss.pos).angle(), 9.0 * dt)
	var pl := _w.player
	var by := -1
	if pl.alive:
		for i in loads.size():
			var to := loads[i] - pl.pos
			if not load_off[i] and to.length() < float(c["r"]) + pl.radius + 0.55 and pl.vel.dot(to) > 0.0:
				by = i
	if by < 0 or by != _press_i:
		_press_i = by
		_press_t = 0.0
	if by < 0:
		return
	_press_t += dt * (4.0 if pl.vel.length() > pl.speed * 1.4 else 1.0)
	if _press_t >= float(c["press"]):
		_push_load(by, (loads[by] - pl.pos).normalized())


## 주인공의 타격이 이 둘레에 떨어졌다(DeepLaws.struck과 같은 때).
func struck(center: Vector2, reach: float, key: StringName = &"") -> void:
	if cfg.has("crack") and key != &"combo":
		_hit_crack(cfg["crack"], center, reach)
	if not cfg.has("loads") or boss == null or not boss.alive or fight_t <= 0.0:
		return
	for i in loads.size():
		if not load_off[i] and loads[i].distance_to(center) <= reach + float(cfg["loads"]["r"]) * 0.6:
			_push_load(i, (loads[i] - _w.player.pos).normalized())
			return   # 한 번에 하나


func _push_load(i: int, dir: Vector2) -> void:
	var c: Dictionary = cfg["loads"]
	var from := loads[i]
	_press_i = -1
	_press_t = 0.0
	load_off[i] = true
	_w.nav.set_gate("load_%d" % i, _leaf_shape(Vector2.ZERO), false)
	for k: float in [1.0, 0.6, 0.3]:
		if _w.nav.walkable(from + dir * float(c["slide"]) * k):
			loads[i] = from + dir * float(c["slide"]) * k
			break
	_gate_load(i, c)
	_w.events.push(&"load_push", {"i": i, "from": from, "pos": loads[i], "dir": dir})
	if boss.phase >= 2:
		_open_load(i)
	if tally <= 0 or _push_cd > 0.0 or pushes >= int(c["max"]) or boss.state not in [Enemy.State.MOVE, Enemy.State.CHASE] or boss.gone:
		return
	pushes += 1
	tally = 0
	_push_cd = float(c["again"])
	_glare = loads[i]
	boss.tempo *= float(c["faster"])
	_w._drop_enemy_pending(boss.id)
	boss.daze("recount", float(c["daze"]))
	_w.events.push(&"load_count", {"id": boss.id, "pos": boss.pos, "n": 0, "why": "push"})
	_say("recount")


func _open_load(i: int) -> void:
	if load_open[i]:
		return
	load_open[i] = true
	_w.events.push(&"load_open", {"i": i, "pos": loads[i]})


## 공격이 한 번 떨어질 때마다 하나를 센다. 「아홉」이 떨어지면 처음부터.
func _count(e: Enemy, tag: String) -> void:
	if tag == "nine":
		tally = 0
		_w.events.push(&"load_count", {"id": e.id, "pos": e.pos, "n": LOADS, "why": "nine"})
		_say("n9")
		return
	if e.move.has("nine") or fight_t - _tally_t < 0.15 or tally >= LOADS - 1:
		return
	_tally_t = fight_t
	tally += 1
	_w.events.push(&"load_count", {"id": e.id, "pos": e.pos, "n": tally, "why": "hit"})
	_say("n%d" % tally)


## 여덟을 셌으면 무엇을 고르려 했든 「아홉」이다. 아직이면 「아홉」 대신 다른 것을 한다.
func count_move(e: Enemy, m: Dictionary) -> Dictionary:
	if not cfg.has("loads") or e != boss or str(m["id"]) == e._seq_open():
		return m
	if tally >= LOADS - 1 and not m.has("nine"):
		return e._move_def("lord_nine")
	if m.has("nine") and tally < LOADS - 1:
		return e._move_def(str(m["else"]))
	return m


## 아홉: 한가운데가 먼저 무너지고, 아직 제자리에 있는 짐마다 그쪽으로 땅이 갈라진다.
func _nine(e: Enemy, m: Dictionary) -> Dictionary:
	var c: Dictionary = m["nine"]
	var out := m.duplicate(true)
	var rows: Array = [{"t": float(c["t0"]), "lead": float(c["lead0"]), "shape": "circle", "r": float(c["r"]), "hub": hub, "dmg": float(c["dmg"]), "fx": "slam", "tag": "nine"}]
	for i in loads.size():
		if not load_off[i]:
			rows.append({"t": float(c["t1"]), "lead": float(c["lead1"]), "shape": "line", "length": float(c["length"]), "width": float(c["width"]), "hub": hub,
				"deg": rad_to_deg((loads[i] - hub).angle()), "dmg": float(c["dmg"]), "fx": "crack"})
	out["strikes"] = rows
	_w.events.push(&"load_nine", {"id": e.id, "t": float(c["t1"]) * e.tempo})
	return out


## 덮개가 새다: 이미 밀어 둔 짐이 먼저 열리고, 모자라면 성한 짐의 덮개도 들린다. 빛은 짐에서 나와 지금 사람이 선 쪽을 지나간다.
func _leak(m: Dictionary) -> Dictionary:
	var c: Dictionary = m["leak"]
	var from: Array[int] = []
	for i in loads.size():
		if load_open[i] or load_off[i]:
			from.append(i)
	while from.size() > int(c["most"]):
		from.remove_at(_w.rng.range_i(0, from.size() - 1))
	while from.size() < int(c["least"]):
		var k := _w.rng.range_i(0, loads.size() - 1)
		if not from.has(k):
			from.append(k)
	var out := m.duplicate(true)
	var rows: Array = []
	for n in from.size():
		var at := loads[from[n]]
		_open_load(from[n])
		var to := (_w.player.pos if n == 0 else hub) - at
		rows.append({"t": float(c["t0"]) + float(c["each"]) * n, "lead": float(c["lead"]), "shape": "line", "length": float(c["length"]), "width": float(c["width"]), "hub": at,
			"deg": rad_to_deg(to.angle()), "dmg": float(c["dmg"]), "fx": "rune_cross"})
	out["strikes"] = rows
	return out


# ------------------------------------------------------------------ 등 하나에 그림자 하나

func _set_altar(e: Enemy, c: Dictionary, n: int, lit: bool) -> void:
	hub = e.home
	altar.clear()
	altar_on.clear()
	altar_wait.clear()
	for i in n:
		var d := Vector2.from_angle(TAU * (i + 0.5) / n)
		var at := hub + d * float(c["at"])
		for back in 8:
			if _w.nav.walkable(at) and _w.nav.walkable(at + d * 1.2):
				break
			at -= d * 0.8
		altar.append(at)
		altar_on.append(lit)
		altar_wait.append(0.0)
		_w.nav.set_gate("altar_%d" % i, MapShape.make_circle(at, float(c["r"]), "altar", 2.4), true)
	shade_a = e.facing + PI
	_w.events.push(&"altar_set", {"id": e.id})


func _set_lamp_of(i: int, on: bool, why: String) -> void:
	altar_on[i] = on
	_w.events.push(&"altar_lamp", {"i": i, "pos": altar[i], "on": on, "why": why})


## 그 자리에 가장 가까운 켜진(on) 또는 꺼진 등.
func altar_near(p: Vector2, on: bool) -> int:
	var best := -1
	for i in altar.size():
		if altar_on[i] == on and (best < 0 or p.distance_squared_to(altar[i]) < p.distance_squared_to(altar[best])):
			best = i
	return best


func all_dark() -> bool:
	return not swallowed and not altar_on.has(true)


## 그 자리가 사제장의 그림자 위인가.
func in_shade(p: Vector2) -> bool:
	if all_dark():
		return true
	var d := p - boss.pos
	return d.length_squared() > 0.01 and absf(angle_difference(shade_a, d.angle())) < deg_to_rad(float(cfg["shade"]["half"]))


## 이 보스의 공격이 지금 사람에게 들어가는 배(World._resolve_order).
func blow_k(e: Enemy) -> float:
	if e == null or e != boss or not cfg.has("shade"):
		return 1.0
	return 1.0 if in_shade(_w.player.pos) else float(cfg["shade"]["hit_lit"])


## 끌 등으로 간다. 돌려줌 = 지금 시작할 기술(빈 사전 = 걸어가는 중).
func go_douse(e: Enemy, m: Dictionary) -> Dictionary:
	if altar.is_empty():
		return m
	var c: Dictionary = cfg.get("shade", cfg.get("bait", {}))
	var i := altar.find(e.manner.post)
	if i < 0 or not altar_on[i]:
		i = altar_near(e.pos, true)
	if i < 0 or swallowed:
		return e._move_def(str(m["else"]))
	if e.manner.post == altar[i] and e.pos.distance_to(altar[i]) < float(c["reach"]) + 1.0:
		return m
	e.manner.post = altar[i]
	e.manner.open(m)
	return {}


func _tick_shade(c: Dictionary, dt: float) -> void:
	var goal := boss.facing + PI
	if not swallowed:
		var i := altar_near(boss.pos, true)
		goal = (boss.pos - altar[i]).angle() if i >= 0 else shade_a
	shade_a = rotate_toward(shade_a, goal, float(c["swing"]) * dt)
	boss.shell_k = float(c["hurt_dark"]) if in_shade(_w.player.pos) else float(c["hurt_lit"])
	var m := boss.move
	if boss.state == Enemy.State.MOVE and m.has("douse") and _doused != boss.move_n and boss.state_t >= float(m["douse"]) * boss.tempo:
		_doused = boss.move_n
		_douse(c, bool(m.get("all", false)), bool(m.get("swallow", false)))
	_relight_altar(c, dt)


## 등을 끈다. 모두 끌 때도 사람이 곁에서 지키는 등 하나는 남는다. 삼킬 때는 남김없이.
func _douse(c: Dictionary, all: bool, swallow: bool) -> void:
	if not all:
		var i := altar.find(boss.manner.post)
		boss.manner.post = Vector2.INF
		if i >= 0 and altar_on[i]:
			_set_lamp_of(i, false, "snuff")
		return
	swallowed = swallow
	for i in altar.size():
		if altar_on[i] and (swallow or _w.player.pos.distance_to(altar[i]) > float(c["guard"])):
			_set_lamp_of(i, false, "swallow" if swallow else "night")


## 꺼진 등 곁에 time초 머물면 켜진다.
func _relight_altar(c: Dictionary, dt: float) -> void:
	var by := -1
	if not swallowed and _w.player.alive:
		var i := altar_near(_w.player.pos, false)
		if i >= 0 and altar_wait[i] <= 0.0 and _w.player.pos.distance_to(altar[i]) < float(c["guard"]):
			by = i
	if by != _light_i:
		_light_i = by
		_light_t = 0.0
		_w.events.push(&"altar_warm", {"i": by, "pos": altar[by], "time": float(c["time"])})
	if by < 0:
		return
	_light_t += dt
	if _light_t >= float(c["time"]):
		_light_i = -1
		_set_lamp_of(by, true, "relight")


## 켜진 등이 있으면 차례를 제치고 그리로 간다(Enemy._pick_seq). 빈 사전 = 켜진 등이 없다.
func lure(e: Enemy) -> Dictionary:
	if e == boss and mending:   # 금이 벌어졌다: 차례를 제치고 메우러 간다
		return e._move_def(str(cfg["crack"]["move"]))
	if e == boss and cfg.has("seal"):
		if _spit_want:
			_spit_want = false
			return e._move_def(str(cfg["seal"]["spit"]))
		return e._move_def(str(cfg["seal"]["move"])) if _sip_want else {}
	if e == boss and cfg.has("racks"):
		return _rack_next(e, cfg["racks"])
	if e != boss or not cfg.has("bait") or not altar_on.has(true):
		return {}
	return e._move_def(str(cfg["bait"]["move"]))


func _tick_bait(c: Dictionary, dt: float) -> void:
	for i in altar_wait.size():
		altar_wait[i] = maxf(altar_wait[i] - dt, 0.0)
	_relight_altar(c, dt)
	glow_t = maxf(glow_t - dt, 0.0)
	boss.shell_k = float(c["hurt"]) if glow_t > 0.0 else 1.0
	var m := boss.move
	if boss.state != Enemy.State.MOVE or not m.has("douse") or _doused == boss.move_n or boss.state_t < float(m["douse"]) * boss.tempo:
		return
	_doused = boss.move_n
	var i := altar.find(boss.manner.post)
	boss.manner.post = Vector2.INF
	if i < 0 or not altar_on[i]:
		return
	_set_lamp_of(i, false, "gulp")
	altar_wait[i] = float(c["again"])
	glow_t = float(c["show"])
	fed += 1
	_w.events.push(&"bait_fed", {"id": boss.id, "pos": boss.pos, "n": fed})
	if fed >= int(c["full"]):
		fed = 0
		boss.daze("choke", float(c["daze"]))
		_w.events.push(&"bait_choke", {"id": boss.id, "pos": boss.pos})


## 목이 비치는 동안에는 줄로 내닫는 공격의 예고가 먼저 뜬다.
func _seen_through(m: Dictionary) -> Dictionary:
	if glow_t <= 0.0:
		return m
	var out := m.duplicate(true)
	for st: Dictionary in out["strikes"]:
		if str(st["shape"]) == "line":
			st["lead"] = minf(float(st["lead"]) + float(cfg["bait"]["lead"]), float(st["t"]))
	return out


## 등 뱉기: 삼킨 등 셋을 사람 둘레에 던져 놓고, 떨어진 차례대로 터진다(먼저 터진 자리가 살 길).
func _cages(e: Enemy, m: Dictionary) -> Dictionary:
	var c: Dictionary = m["cages"]
	var out := m.duplicate(true)
	var a0 := (_w.player.pos - e.pos).angle()
	var spots: Array[Vector2] = []
	for i in 3:
		var at := _w.nav.nearest_walkable(_w.player.pos + Vector2.from_angle(a0 + TAU * (i + 0.5) / 3.0) * float(c["off"]), 4.0)
		if at != Vector2.INF:
			spots.append(at)
	for i in spots.size():
		var t := float(c["t0"]) + float(c["each"]) * i
		(out["strikes"] as Array).append({"t": t, "lead": float(c["lead0"]), "shape": "circle", "r": float(c["r0"]), "hub": spots[i], "dmg": float(c["dmg0"]), "fx": "slam", "tag": "cage", "toss": c["toss"]})
		(out["strikes"] as Array).append({"t": float(c["t1"]) + float(c["gap"]) * i, "lead": float(c["lead1"]), "shape": "circle", "r": float(c["r1"]), "hub": spots[i], "dmg": float(c["dmg1"]), "fx": "blast"})
	(out["strikes"] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	_w.events.push(&"cages_set", {"id": e.id, "spots": spots, "t0": float(c["t0"]) * e.tempo, "each": float(c["each"]) * e.tempo, "t1": float(c["t1"]) * e.tempo, "gap": float(c["gap"]) * e.tempo})
	return out


func _set_ice(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	crack_n = 0
	rim = float(c["floor"])
	mending = false
	_crack_cd = 0.0
	_w.events.push(&"ice_set", {"id": e.id})


## 내 기술이 금을 때렸다.
func _hit_crack(c: Dictionary, center: Vector2, reach: float) -> void:
	if boss == null or not boss.alive or fight_t <= 0.0 or boss.gone or mending or _crack_cd > 0.0 or crack_n >= int(c["max"]):
		return
	if boss.state not in [Enemy.State.MOVE, Enemy.State.CHASE] or center.distance_to(hub) > reach + float(c["r"]):
		return
	crack_n += 1
	rim = float(c["floor"]) * sqrt(1.0 - float(c["lose"]) * crack_n)
	_crack_cd = float(c["again"])
	mending = true
	if boss.state == Enemy.State.MOVE:
		_w._drop_enemy_pending(boss.id)
		boss.pass_slot()
	boss.daze("startle", float(c["startle"]))
	_w.events.push(&"crack_open", {"id": boss.id, "pos": hub, "n": crack_n, "rim": rim})


func _tick_crack(c: Dictionary, dt: float) -> void:
	_crack_cd = maxf(_crack_cd - dt, 0.0)
	_cold_t = maxf(_cold_t - dt, 0.0)
	var at_work := boss.state == Enemy.State.MOVE and str(boss.move.get("id", "")) == str(c["move"])
	boss.shell_k = float(c["hurt"]) if at_work else 1.0
	if mending and at_work:
		mending = false
		_w.events.push(&"crack_mend", {"id": boss.id, "pos": hub})
	var pl := _w.player
	var d := pl.pos.distance_to(hub)
	if pl.alive and _cold_t <= 0.0 and d > rim + 0.3 and d < float(c["floor"]):
		_cold_t = float(c["tick"])
		_w._resolve_order(boss.id, {"shape": "circle", "center": pl.pos, "r": 0.5, "dmg": boss.dmg * float(c["cold"]), "fx": "none", "lingering": true, "slow": float(c["slow"]), "tick": float(c["tick"]), "dir": Vector2.RIGHT, "from": pl.pos})


## 거상의 바닥: 부품 셋과 식은 도랑 넷을 둘러놓는다.
func _set_floor(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	parts.clear()
	part_on.clear()
	pools.clear()
	pool_wait.clear()
	_part_cd = 0.0
	for i in int(c["parts"]):
		parts.append(_w.nav.nearest_walkable(hub + Vector2.from_angle(TAU * i / int(c["parts"]) - PI * 0.5) * float(c["at"]), 3.0))
		part_on.append(true)
	for i in int(c["pools"]):
		pools.append(hub + Vector2.from_angle(TAU * (i + 0.5) / int(c["pools"])) * float(c["pool_at"]))
		pool_wait.append(INF)
	_w.events.push(&"floor_set", {"id": e.id})


## 손바닥이 떨어졌다: 부품이 깔렸으면 집어 든다. 쇳물 막음을 깬 주먹이면 도랑이 찬다.
func _palm(e: Enemy, o: Dictionary) -> void:
	var tag := str(o.get("tag", ""))
	if tag == "pour":
		_fill_pools()
	if tag != "palm" or _part_cd > 0.0 or e.state != Enemy.State.MOVE:
		return
	for i in parts.size():
		if part_on[i] and (o["center"] as Vector2).distance_to(parts[i]) < float(o["r"]) + 0.4:
			part_on[i] = false
			_part_cd = float(cfg["carry"]["every"])
			_w._drop_enemy_pending(e.id)
			e.pass_slot()
			e.daze("gaze", float(cfg["carry"]["gaze"]))
			_w.events.push(&"part_taken", {"id": e.id, "i": i, "pos": parts[i], "time": float(cfg["carry"]["gaze"])})
			return


func _fill_pools() -> void:
	for i in pools.size():
		if pool_wait[i] == INF:
			pool_wait[i] = 0.0
			_w.events.push(&"pool_set", {"i": i, "pos": pools[i], "on": true, "why": "pour"})


func _tick_carry(c: Dictionary, dt: float) -> void:
	_part_cd = maxf(_part_cd - dt, 0.0)
	_burn_t = maxf(_burn_t - dt, 0.0)
	boss.shell_k = float(c["hurt"]) if boss.state == Enemy.State.GROGGY and boss.daze_why in ["gaze", "set"] else 1.0
	if boss.phase >= 2 and boss.state != Enemy.State.MOVE and pool_wait.has(INF):   # 막음을 깨다 끊겼어도 쇳물은 찬다
		_fill_pools()
	var pl := _w.player
	for i in pools.size():
		if pool_wait[i] > 0.0:
			if pool_wait[i] != INF:
				pool_wait[i] = maxf(pool_wait[i] - dt, 0.0)
				if pool_wait[i] <= 0.0:
					_w.events.push(&"pool_set", {"i": i, "pos": pools[i], "on": true, "why": "warm"})
			continue
		if pl.alive and _burn_t <= 0.0 and pl.pos.distance_to(pools[i]) < float(c["pool_r"]):
			_burn_t = float(c["tick"])
			_w._resolve_order(boss.id, {"shape": "circle", "center": pools[i], "r": float(c["pool_r"]) - pl.radius, "dmg": boss.dmg * float(c["burn"]), "fx": "none", "lingering": true, "dir": Vector2.RIGHT, "from": pools[i]})
		if boss.state == Enemy.State.MOVE and boss.move.has("haul") and boss.pos.distance_to(pools[i]) < float(c["pool_r"]) + 0.5:
			pool_wait[i] = float(c["cool"])
			_w._drop_enemy_pending(boss.id)
			boss.pass_slot()
			boss.daze("set", float(c["set"]))
			_w.events.push(&"pool_set", {"i": i, "pos": pools[i], "on": false, "why": "feet", "id": boss.id})
			return


## 막음을 깨면 가운데에서 도랑 넷으로 쇳물이 달린다.
func _pour(m: Dictionary) -> Dictionary:
	var out := m.duplicate(true)
	var p: Dictionary = m["pour"]
	for i in pools.size():
		var to := pools[i] - hub
		(out["strikes"] as Array).append({"t": float(p["t0"]), "lead": float(p["lead0"]), "shape": "line", "length": to.length(), "width": 1.7, "hub": hub, "deg": rad_to_deg(to.angle()), "dmg": float(p["dmg"]), "fx": "blast"})
		(out["strikes"] as Array).append({"t": float(p["t1"]), "lead": float(p["lead1"]), "shape": "circle", "r": float(cfg["carry"]["pool_r"]), "hub": pools[i], "dmg": float(p["dmg"]), "fx": "blast", "tag": "pour" if i == 0 else ""})
	return out


## 관을 박다: 지금 사람이 선 자리를 둘러 관 셋이 꽂히고, 뒤이어 관마다 십자로 그늘이 샌다.
func _stakes(e: Enemy, m: Dictionary) -> Dictionary:
	var c: Dictionary = m["stakes"]
	var out := m.duplicate(true)
	var a0 := (_w.player.pos - e.pos).angle()
	var spots: Array[Vector2] = []
	for i in 3:
		var at := _w.nav.nearest_walkable(_w.player.pos + Vector2.from_angle(a0 + TAU * (i + 0.5) / 3.0) * float(c["off"]), 4.0)
		if at != Vector2.INF:
			spots.append(at)
	for i in spots.size():
		(out["strikes"] as Array).append({"t": float(c["t0"]) + float(c["each"]) * i, "lead": float(c["lead0"]), "shape": "circle", "r": float(c["r"]), "hub": spots[i], "dmg": float(c["dmg"]), "fx": "slam", "tag": "stake"})
		for k in 4:
			(out["strikes"] as Array).append({"t": float(c["t1"]), "lead": float(c["lead1"]), "shape": "line", "length": float(c["length"]), "width": float(c["width"]), "hub": spots[i],
				"deg": rad_to_deg(a0) + 45.0 + 90.0 * k, "dmg": float(c["dmg"]), "fx": "rune_cross"})
	_w.events.push(&"stakes_set", {"id": e.id, "spots": spots, "t0": float(c["t0"]) * e.tempo, "each": float(c["each"]) * e.tempo, "t1": float(c["t1"]) * e.tempo})
	return out


# ------------------------------------------------------------------ 창에 불빛 돌려놓기

func _set_homes(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	homes.clear()
	home_lit.clear()
	warm.clear()
	spark = Vector2.INF
	spark_held = false
	_spark_mark = 1.0
	_spark_cd = 0.0
	_home_gaze = -1
	for i in HOMES:
		var d := Vector2.from_angle(deg_to_rad(float((c["deg"] as Array)[i])))
		var at := hub + d * float(c["at"])
		for back in 8:
			if _w.nav.walkable(at) and _w.nav.walkable(at + d * float(c["r"])):
				break
			at -= d * 0.7
		homes.append(at)
		home_lit.append(false)
		_w.nav.set_gate("home_%d" % i, MapShape.make_circle(at, float(c["r"]), "home", 4.0), true)
	_w.events.push(&"homes_set", {"id": e.id})


## 집 문 앞: 불빛을 돌려놓는 자리이자, 켜진 뒤에는 그의 불이 닿지 않는 자리.
func home_door(i: int) -> Vector2:
	return homes[i] + (hub - homes[i]).normalized() * (float(cfg["homes"]["r"]) + 1.0)


## 켜진 등·창 곁에서 비워 두는 반지름(기술의 safe 칸, World._enemy_order).
func warm_r() -> float:
	return float((cfg.get("rounds", cfg.get("homes", {})) as Dictionary).get("safe", 0.0))


func _drop_spark(why: String) -> void:
	if spark == Vector2.INF:
		return
	_w.events.push(&"spark_gone", {"pos": spark, "to": boss.pos, "why": why})
	spark = Vector2.INF
	spark_held = false


func _tick_homes(c: Dictionary, dt: float) -> void:
	var dazed := boss.state == Enemy.State.GROGGY and boss.daze_why == "home"
	boss.shell_k = float(c["hurt"]) if dazed else 1.0
	if dazed:
		boss.facing = rotate_toward(boss.facing, (_gaze_at - boss.pos).angle(), 4.0 * dt)
	elif _home_gaze >= 0 and boss.state == Enemy.State.CHASE:   # 하던 공격은 마치고 나서 바라본다
		_gaze_at = homes[_home_gaze]
		_home_gaze = -1
		boss.daze("home", float(c["gaze"]))
	_spark_cd = maxf(_spark_cd - dt, 0.0)
	if spark == Vector2.INF:
		if _spark_cd > 0.0 or home_lit.count(false) == 0 or boss.hp > boss.hp_max * (_spark_mark - float(c["step"])):
			return
		var way := (_w.player.pos - boss.pos).normalized()
		var at := _w.nav.nearest_walkable(boss.pos + way * (boss.radius + float(c["fall"])), 4.0)
		if at == Vector2.INF:
			return
		spark = at
		_spark_t = float(c["stay"])
		_spark_mark = boss.hp / boss.hp_max
		_w.events.push(&"spark_fall", {"from": boss.pos, "pos": at, "time": _spark_t})
		return
	_spark_t -= dt
	if _spark_t <= 0.0:   # 주워 가지 않은(또는 들고 헤맨) 불빛은 도로 삼켜진다
		boss.hp = minf(boss.hp + boss.hp_max * float(c["back"]), boss.hp_max)
		_drop_spark("eaten")
		_spark_cd = float(c["again"])
		return
	if not _w.player.alive:
		return
	if not spark_held:
		if _w.player.pos.distance_to(spark) < float(c["take"]):
			spark_held = true
			_spark_t = float(c["hold"])
			_w.events.push(&"spark_take", {"pos": spark, "time": _spark_t})
		return
	spark = _w.player.pos
	for i in homes.size():
		if not home_lit[i] and spark.distance_to(home_door(i)) < float(c["reach"]):
			home_lit[i] = true
			warm.append(home_door(i))
			spark = Vector2.INF
			spark_held = false
			_spark_cd = float(c["again"])
			_spark_mark = boss.hp / boss.hp_max
			_home_gaze = i
			_w.events.push(&"home_lit", {"id": boss.id, "i": i, "pos": homes[i], "n": home_lit.count(true)})
			return


# ------------------------------------------------------------------ 봉인의 금

func _set_seal(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	seal_lv = 0
	sips = 0
	drop = Vector2.INF
	_sip_want = false
	_spit_want = false
	_sip_hp = -1.0
	_seal_cd = float(c["first"])
	_w.events.push(&"seal_set", {"id": e.id, "pos": hub})


func _tick_seal(c: Dictionary, dt: float) -> void:
	if hub == Vector2.INF:   # 자리 잡기(post_crew)를 거치지 않고 선 어미: 끝없이 먼 봉인으로 날아가 사라지지 않게 제 집을 봉인으로 삼는다
		_set_seal(boss, c)
	var pl := _w.player
	if drop != Vector2.INF and pl.alive and pl.pos.distance_to(drop) < float(c["take"]):
		_w.events.push(&"seal_light", {"pos": drop, "got": pl.add_light(pl.light_sip * float(c["light"]))})
		drop = Vector2.INF
	_seal_cd = maxf(_seal_cd - dt, 0.0)
	if boss.state != Enemy.State.MOVE or str(boss.move.get("id", "")) != str(c["move"]):
		if _seal_cd <= 0.0 and sips < int(c["max"]) and hub != Vector2.INF:
			_sip_want = true
		return
	if _sip_want:
		_sip_want = false
		_sip_hp = -1.0
		sips += 1
		_seal_cd = float(c["every"])
	var t := boss.state_t / boss.tempo - float(c["grip"])
	if t < 0.0 or _sip_hp <= -2.0:
		return
	if _sip_hp < 0.0:
		_sip_hp = boss.hp
		_w.events.push(&"seal_sip", {"id": boss.id, "pos": hub, "time": float(c["stay"])})
	if boss.hp <= _sip_hp - boss.hp_max * float(c["tear"]):
		_sip_hp = -2.0
		_spit_want = true
		_w._drop_enemy_pending(boss.id)
		boss.pass_slot()
		boss.daze("torn", float(c["torn"]))
		var way := (pl.pos - hub).normalized()
		var at := _w.nav.nearest_walkable(hub - way * 2.2, 4.0)   # 어미 너머에 떨어진다: 주우려면 돌아가야 한다
		drop = at if at != Vector2.INF else hub
		_w.events.push(&"seal_torn", {"id": boss.id, "pos": drop, "from": boss.pos})
	elif t >= float(c["stay"]):
		_sip_hp = -2.0
		seal_lv = mini(seal_lv + 1, int(c["cracks"]))
		_w.events.push(&"seal_crack", {"id": boss.id, "pos": hub, "n": seal_lv})


## 떼가 지나는 줄(기술의 lanes 칸: n 줄 수, most 가장 많을 때, gap 줄 사이, width, length, t 줄이 지나는 때들). 사람이 선 자리에 첫 줄이 놓이고,
## 다음 때에는 방금 비어 있던 사이로 옮겨 간다. 봉인의 금이 자란 만큼 줄이 는다.
func _lanes(e: Enemy, m: Dictionary) -> Dictionary:
	var c: Dictionary = m["lanes"]
	var out := m.duplicate(true)
	var n := mini(int(c["n"]) + seal_lv, int(c["most"]))
	var dir := (_w.player.pos - e.pos).normalized().rotated(deg_to_rad(_w.rng.range_f(50.0, 130.0)))
	var side := dir.orthogonal()
	var rows: Array = []
	for i in (c["t"] as Array).size():
		var t := float(c["t"][i])
		var shift := 0.5 * float(i % 2)
		for k in n:
			var step := (ceilf(k * 0.5) * (1.0 if k % 2 else -1.0) + shift) * float(c["gap"])   # 0, 1, -1, 2, -2…
			var from := _w.player.pos + side * step - dir * float(c["length"]) * 0.5
			(out["strikes"] as Array).append({"t": t, "lead": float(c["lead"]), "shape": "line", "hub": from, "deg": rad_to_deg(dir.angle()), "length": float(c["length"]), "width": float(c["width"]), "dmg": float(c["dmg"]), "fx": "rush", "tag": "lane"})
			rows.append({"from": from, "t": t * e.tempo})
	_w.events.push(&"swarm_rows", {"id": e.id, "rows": rows, "dir": dir, "length": float(c["length"])})
	return out


# ------------------------------------------------------------------ 관 여섯

func _set_coffins(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	coffins.clear()
	coffin_open.clear()
	shut_n = 0
	bed = -1
	king_shut = false
	_rung = false
	_gaze = -1
	_bury_t = 0.0
	_shut_i = -1
	for i in COFFINS:
		var d := Vector2.from_angle(TAU * (i + 0.5) / COFFINS)
		var at := hub + d * float(c["at"])
		coffins.append(at)
		coffin_open.append(true)
		var a := d * float(c["l"]) * 0.5
		var b := d.orthogonal() * float(c["w"]) * 0.5
		_w.nav.set_gate("coffin_%d" % i, MapShape.make_poly(PackedVector2Array([at - a - b, at + a - b, at + a + b, at - a + b]), "coffin", 1.1), true)
	_w.events.push(&"graves_set", {"id": e.id})


func _coffin_near(p: Vector2, open: bool) -> int:
	var best := -1
	for i in coffins.size():
		if coffin_open[i] == open and (best < 0 or p.distance_squared_to(coffins[i]) < p.distance_squared_to(coffins[best])):
			best = i
	return best


func _tick_coffins(c: Dictionary, dt: float) -> void:
	boss.shell_k = float(c["hurt"]) if boss.state == Enemy.State.GROGGY and boss.daze_why == "mourn" else 1.0
	if boss.state == Enemy.State.GROGGY and boss.daze_why == "mourn":
		boss.facing = rotate_toward(boss.facing, (_gaze_at - boss.pos).angle(), 5.0 * dt)
	elif _gaze >= 0 and boss.state == Enemy.State.CHASE:   # 하던 공격은 마치고 나서 돌아본다
		_gaze_at = coffins[_gaze]
		_gaze = -1
		boss.daze("mourn", float(c["gaze"]))
	if boss.state != Enemy.State.MOVE:
		bed = -1
	var by := -1
	if _w.player.alive and coffin_open.count(true) > int(c["least"]):
		var i := _coffin_near(_w.player.pos, true)
		if i >= 0 and i != bed and _w.player.pos.distance_to(coffins[i]) < float(c["reach"]):
			by = i
	if by != _shut_i:
		_shut_i = by
		_shut_t = 0.0
		_w.events.push(&"grave_push", {"i": by, "time": float(c["time"])})
	if by < 0:
		return
	_shut_t += dt
	if _shut_t >= float(c["time"]):
		_shut_i = -1
		shut_n += 1
		coffin_open[by] = false
		_gaze = by
		_w.events.push(&"grave_shut", {"id": boss.id, "i": by, "pos": coffins[by], "n": coffin_open.count(false)})


## 끝난 뒤: 왕이 제 관에 누우면, 곁에 선 사람이 뚜껑을 밀어 닫아 준다.
func _tick_burial(c: Dictionary, dt: float) -> void:
	if king_shut or boss.dead_t < 2.5:
		return
	_shut_t = _shut_t + dt if _w.player.alive and _w.player.pos.distance_to(boss.pos) < float(c["reach"]) + 1.6 else 0.0
	_bury_t += dt   # 다 누울 때까지 기다린다
	if _shut_t >= float(c["time"]) and _bury_t >= float(c["bury"]):
		king_shut = true
		_w.events.push(&"king_shut", {"id": boss.id, "pos": boss.pos})


## 관을 쓰는 기술. names = 열린 관만큼 돌이 떨어진다 · lids = 열린 관마다 뚜껑이 안쪽으로 넘어진다 · rise = 누웠다가 다른 관 곁에서 일어난다 · last = 닫힌 관이 다시 열린다.
func _coffin_move(e: Enemy, m: Dictionary) -> Dictionary:
	var c: Dictionary = cfg["coffins"]
	var out := m.duplicate(true)
	var strikes: Array = out["strikes"]
	match str(m["coffin"]):
		"names":
			var left := coffin_open.count(true)
			out["strikes"] = strikes.filter(func(st: Dictionary) -> bool: return str(st.get("tag", "")) != "name" or strikes.find(st) < left)
		"lids":
			var ld: Dictionary = m["lid"]
			var from := _coffin_near(_w.player.pos, true)
			var falls := {}   # 관 번호 → 뚜껑이 바닥에 닿는 초
			for k in COFFINS:   # 사람에게서 가까운 관부터 하나 건너 하나씩
				var i := (from + k * 2 + (1 if k >= 3 else 0)) % COFFINS
				if coffin_open[i]:
					falls[i] = (float(ld["t"]) + float(ld["each"]) * k) * e.tempo
					strikes.append({"t": float(ld["t"]) + float(ld["each"]) * k, "lead": float(ld["lead"]), "shape": "line", "length": float(ld["length"]), "width": float(ld["width"]),
						"hub": coffins[i], "deg": rad_to_deg((hub - coffins[i]).angle()), "dmg": float(ld["dmg"]), "fx": "slam", "tag": "lid%d" % i})
			_w.events.push(&"grave_lids", {"id": e.id, "falls": falls})
		"rise":
			var pick: Array[int] = []
			for i in COFFINS:
				if coffin_open[i] and coffins[i].distance_to(e.pos) > 5.0:
					pick.append(i)
			bed = pick[_w.rng.range_i(0, pick.size() - 1)] if not pick.is_empty() else _coffin_near(e.pos, true)
			var into := (hub - coffins[bed]).normalized()
			(out["away"] as Array)[0]["at"] = coffins[bed] + into * float(c["step_out"])
			_w.events.push(&"grave_bed", {"id": e.id, "i": bed, "pos": coffins[bed], "t": float(((m["away"] as Array)[0]["in"] as Array)[0]) * e.tempo})
	if m.has("reopen"):
		var n := int(m["reopen"]) if not _rung else 0
		_rung = true
		for i in COFFINS:
			if n > 0 and not coffin_open[i]:
				n -= 1
				coffin_open[i] = true
				_w.events.push(&"grave_open", {"id": e.id, "i": i, "pos": coffins[i]})
	if m.has("hub"):
		for st: Dictionary in strikes:
			if st.has("hub"):
				st["hub"] = hub
	return out


# ------------------------------------------------------------------ 빛 도관 다섯

func _set_pipes(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	pipes.clear()
	pipe_on.clear()
	for i in PIPES:
		var d := Vector2.from_angle(TAU * (i + 0.25) / PIPES)
		var at := hub + d * float(c["at"])
		for back in 8:
			if _w.nav.walkable(at) and _w.nav.walkable(at + d * float(c["r"])):
				break
			at -= d * 0.8
		pipes.append(at)
		pipe_on.append(true)
		_w.nav.set_gate("pipe_%d" % i, MapShape.make_circle(at, float(c["r"]), "pipe", 3.0), true)
	_w.events.push(&"pipes_set", {"id": e.id})


func _set_pipe(i: int, on: bool, why: String) -> void:
	pipe_on[i] = on
	_w.events.push(&"pipe_set", {"i": i, "pos": pipes[i], "on": on, "why": why, "n": gulped})


## 가장 가까운 켜진 도관으로 간다. 돌려줌 = 지금 시작할 기술(빈 사전 = 걸어가는 중). 남은 도관이 없으면 다른 것을 한다.
func go_drink(e: Enemy, m: Dictionary) -> Dictionary:
	var best := pipes.find(e.manner.post)   # 가던 도관이 있으면 끝까지 그리로 간다
	if best >= 0 and not pipe_on[best]:
		best = -1
	for i in (pipes.size() if best < 0 else 0):
		if pipe_on[i] and (best < 0 or e.pos.distance_to(pipes[i]) < e.pos.distance_to(pipes[best])):
			best = i
	if best < 0 or not cfg.has("pipes"):
		return e._move_def(str(m["else"]))
	if e.manner.post == pipes[best] and e.pos.distance_to(pipes[best]) < float(cfg["pipes"]["reach"]) + 1.0:
		pipe_i = best
		_drink_hp = e.hp
		e.shell_k = float(cfg["pipes"]["hurt"])
		_w.events.push(&"pipe_bite", {"id": e.id, "i": best, "pos": pipes[best], "t": float(m["drink"]) * e.tempo})
		return m
	e.manner.post = pipes[best]
	e.manner.open(m)
	return {}


func _tick_pipes(c: Dictionary) -> void:
	if pipe_i < 0:
		return
	if boss.state != Enemy.State.MOVE or not boss.move.has("drink"):   # 다른 까닭으로 놓쳤다
		_let_go()
		return
	if boss.hp <= _drink_hp - boss.hp_max * float(c["cut"]):
		_let_go()
		gulped = maxi(gulped - 1, 0)
		for i in pipes.size():
			if not pipe_on[i]:
				_set_pipe(i, true, "cough")
				break
		boss.pass_slot()   # 끊긴 차례를 되풀이하지 않는다
		boss.daze("choke", float(c["daze"]))
		_w.events.push(&"pipe_choke", {"id": boss.id, "pos": boss.pos, "n": gulped})
		return
	if boss.state_t >= float(boss.move["drink"]) * boss.tempo:
		gulped = mini(gulped + 1, PIPES)
		var i := pipe_i
		_let_go()
		_set_pipe(i, false, "drink")


func _let_go() -> void:
	pipe_i = -1
	boss.shell_k = 1.0
	if boss.manner != null:
		boss.manner.post = Vector2.INF


## 삼킨 도관마다 hot만큼 세진다. 「다섯 갈래」는 도관이 선 쪽마다 한 줄씩 뻗는다.
func _gulped(e: Enemy, m: Dictionary) -> Dictionary:
	if gulped == 0 and not m.has("burst"):
		return m
	var out := m.duplicate(true)
	if m.has("burst"):
		var c: Dictionary = m["burst"]
		for p in pipes:
			(out["strikes"] as Array).append({"t": float(c["t"]), "lead": float(c["lead"]), "shape": "line", "length": float(c["length"]), "width": float(c["width"]),
				"hub": e.pos, "deg": rad_to_deg((p - e.pos).angle()), "dmg": float(c["dmg"]), "fx": "rune_cross"})
	for st: Dictionary in out["strikes"]:
		st["dmg"] = float(st["dmg"]) * (1.0 + float(cfg["pipes"]["hot"]) * gulped)
	return out


# ------------------------------------------------------------------ 실뜨기

func _set_pegs(e: Enemy, c: Dictionary) -> void:
	hub = e.home + Vector2(float(c["hub"][0]), float(c["hub"][1]))
	pegs.clear()
	cords.clear()
	fence.clear()
	peg_i = -1
	peg_t = 0.0
	_weave_cd = float(c["first"])
	_yank_cd = 0.0
	for i in int(c["n"]):
		var d := Vector2.from_angle(TAU * (i + 0.5) / float(c["n"]))
		var at := hub + d * float(c["at"])
		for back in 8:
			if _w.nav.walkable(at):
				break
			at -= d * 0.5
		pegs.append(at)
	var f: Dictionary = c["fence"]
	for i in FENCE + 1:
		fence.append(hub + Vector2.from_angle(deg_to_rad(float(f["deg"]) + float(f["arc"]) * (float(i) / FENCE - 0.5))) * float(f["at"]))
	for i in FENCE:   # 자는 사람들 앞에 둘러친 줄: 넘어가지 못한다
		var o := (fence[i + 1] - fence[i]).normalized().orthogonal() * 0.2
		_w.nav.set_gate("peg_fence_%d" % i, MapShape.make_poly(PackedVector2Array([fence[i] - o, fence[i + 1] - o, fence[i + 1] + o, fence[i] + o]), "fence", 1.2), true)
	_w.events.push(&"pegs_set", {"id": e.id})


## 다음에 걸 줄: 덜 걸린 말뚝에서, 마주 보는 쪽(둘 넘게 떨어진) 말뚝으로. 더 걸 데가 없으면 (-1, -1).
func _next_cord() -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_n := 99.0
	var n := pegs.size()
	for a in n:
		for b in range(a + 1, n):
			var gap := mini(b - a, n - b + a)
			if gap < 2 or cords.has(Vector2i(a, b)):
				continue
			var used := _w.rng.range_f(0.0, 0.9)
			for k in cords:
				used += float(k.x == a or k.y == a) + float(k.x == b or k.y == b)
			if used < best_n:
				best_n = used
				best = Vector2i(a, b)
	return best


func _tick_pegs(c: Dictionary, dt: float) -> void:
	if pegs.is_empty():
		return
	_yank_cd = maxf(_yank_cd - dt, 0.0)
	var most := int((c["most"] as Array)[mini(boss.phase, 3) - 1])
	if boss.state != Enemy.State.GROGGY:
		_weave_cd -= dt
	if _weave_cd <= 0.0:
		_weave_cd = float((c["every"] as Array)[mini(boss.phase, 3) - 1])
		if cords.size() < most:
			_weave()
	var pl := _w.player
	var near := -1
	for i in pegs.size():
		if pl.alive and pl.pos.distance_to(pegs[i]) < float(c["r"]) and _hung(i) > 0:
			near = i
	if near != peg_i:
		peg_i = near
		peg_t = 0.0
	if peg_i < 0:
		return
	peg_t += dt
	if peg_t >= float(c["time"]):
		_unhook(c, peg_i)


func _weave() -> void:
	var k := _next_cord()
	if k.x >= 0:
		cords.append(k)
		_w.events.push(&"peg_weave", {"id": boss.id, "a": k.x, "b": k.y, "pos": pegs[k.y]})


## 말뚝에 걸린 줄의 수.
func _hung(i: int) -> int:
	var n := 0
	for k in cords:
		n += int(k.x == i or k.y == i)
	return n


func _unhook(c: Dictionary, i: int) -> void:
	var n := _hung(i)
	peg_i = -1
	peg_t = 0.0
	cords = cords.filter(func(k: Vector2i) -> bool: return k.x != i and k.y != i)
	_w.events.push(&"peg_off", {"id": boss.id, "i": i, "n": n, "pos": pegs[i]})
	if n < int(c["yank"]) or _yank_cd > 0.0:
		return
	_yank_cd = float(c["yank_cd"])
	_weave_cd = maxf(_weave_cd, float(c["yank_t"]) + 2.0)
	_w._drop_enemy_pending(boss.id)
	boss.pass_slot()
	boss.daze("yank", float(c["yank_t"]))
	_w.events.push(&"peg_yank", {"id": boss.id, "i": i, "pos": boss.pos, "from": pegs[i]})


## 걸린 줄을 모두 당긴다(기술의 cords 칸: t = 앞 절반과 뒤 절반이 튕기는 때). 당기고 나면 줄은 벗겨져 처음부터 다시 건다. 걸린 줄이 적으면 least까지 급히 건다.
func _pull(m: Dictionary) -> Dictionary:
	var c: Dictionary = m["cords"]
	while cords.size() < int(c["least"]):
		_weave()
	var out := m.duplicate(true)
	var times: Array = c["t"]
	for i in cords.size():
		var a := pegs[cords[i].x]
		var b := pegs[cords[i].y]
		(out["strikes"] as Array).append({"t": float(times[0 if i * 2 < cords.size() else 1]), "lead": float(c["lead"]), "shape": "line", "hub": a, "deg": rad_to_deg((b - a).angle()), "length": a.distance_to(b),
			"width": float(c["width"]), "dmg": float(c["dmg"]), "fx": "crack", "tag": "cord%d" % i})
	_w.events.push(&"peg_pull", {"id": boss.id, "t": [float(times[0]) * boss.tempo, float(times[1]) * boss.tempo], "cords": cords.duplicate()})
	cords.clear()
	_weave_cd = maxf(_weave_cd, float(times[1]) + 1.5)
	return out


# ------------------------------------------------------------------ 창 아흔아홉

func _set_racks(e: Enemy, c: Dictionary) -> void:
	hub = e.home
	racks.clear()
	rack_full.clear()
	_lend_cd = float(c["first"])
	for i in RACKS:
		var d := Vector2.from_angle(deg_to_rad(float((c["deg"] as Array)[i])))
		var at := hub + d * float(c["at"])
		for back in 10:
			if _w.nav.walkable(at) and _w.nav.walkable(at + d * float(c["r"])):
				break
			at -= d * 0.6
		racks.append(at)
		rack_full.append(true)
		_w.nav.set_gate("rack_%d" % i, MapShape.make_circle(at, float(c["r"]), "rack", 3.4), true)
	_w.events.push(&"rack_set", {"id": e.id})


## 차례를 제치고 할 것: 방패 닫기 · 빌린 창 돌려놓기(걸이까지 걷는다) · 창 빌리기. 빈 사전 = 하던 대로.
func _rack_next(e: Enemy, c: Dictionary) -> Dictionary:
	if racks.is_empty() or e.phase >= int(c["quiet"]):
		return {}
	if _shut_want:
		_shut_want = false
		return e._move_def(str(c["shut"]))
	if held >= 0:
		var back := e._move_def(str(c["back"]))
		if e.manner == null or (e.manner.post == racks[held] and e.pos.distance_to(racks[held]) < float(c["reach"]) + 1.0):
			return back
		e.manner.post = racks[held]
		e.manner.open(back)
		return {}
	if _lend_cd > 0.0 or lent >= int(c["max"]):
		return {}
	var names: Array = c["moves"]
	return e._move_def(str(names[lent % names.size()]))


## 기술이 시작됐다: 빌리는 기술이면 그와 가장 먼 빛나는 창이 날아오고(돌려놓으러 걷는 길이 생긴다), 돌려놓는 기술이면 등을 보인다.
func _rack_move(e: Enemy, m: Dictionary) -> void:
	var c: Dictionary = cfg["racks"]
	if m.has("borrow"):
		var pick := -1
		for i in racks.size():
			if rack_full[i] and (pick < 0 or _w.player.pos.distance_to(racks[i]) > _w.player.pos.distance_to(racks[pick])):
				pick = i
		if pick < 0:
			return
		rack_full[pick] = false
		lent += 1
		_lend_cd = float(c["every"])
		held = pick if e.phase < int(c["quiet"]) else -1
		_w.events.push(&"rack_take", {"id": e.id, "i": pick, "pos": racks[pick], "t": float(m["borrow"]) * e.tempo})
	elif str(m.get("id", "")) == str(c["back"]):
		_backing = true
		e.shell_k = float(c["hurt"])
		_w.events.push(&"rack_back", {"id": e.id, "i": held, "pos": racks[held], "t": float(c["put"]) * e.tempo})


func _tick_racks(c: Dictionary, dt: float) -> void:
	_lend_cd = maxf(_lend_cd - dt, 0.0)
	if held >= 0 and boss.phase >= int(c["quiet"]):   # 셋째 단계: 쥔 창을 놓지 않는다
		held = -1
		_end_back()
	if not _backing:
		return
	var there := boss.state == Enemy.State.MOVE and str(boss.move.get("id", "")) == str(c["back"])
	if there and held >= 0 and boss.state_t >= float(c["put"]) * boss.tempo:
		rack_full[held] = true
		_w.events.push(&"rack_full", {"id": boss.id, "i": held, "pos": racks[held]})
		held = -1
	if not there:
		_shut_want = _w.player.alive and _w.player.pos.distance_to(boss.pos) < float(c["near"]) and held < 0
		_end_back()


func _end_back() -> void:
	_backing = false
	boss.shell_k = 1.0
	if boss.manner != null:
		boss.manner.post = Vector2.INF


func crew_of() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for o in _w.enemies:
		if o.crew >= 0 and o.state != Enemy.State.DEAD:
			out.append(o)
	return out


## 감독이 크게 내리쳤다: 벽 한 면이 따라 한다. next = 차례로 다음 벽(신호 셋), 아니면 그와 가장 가까운 벽.
func echo(e: Enemy, next: bool) -> void:
	var c: Dictionary = cfg.get("echo", {})
	if c.is_empty() or e.phase >= int(c.get("quiet", 99)):
		return
	var by := {}
	for m in crew_of():
		if not by.has(m.crew):
			by[m.crew] = []
		(by[m.crew] as Array).append(m)
	if by.is_empty():
		return
	var keys := by.keys()
	keys.sort()
	var pick: int = keys[0]
	if next:
		_echo_i += 1
		pick = keys[_echo_i % keys.size()]
	else:
		var best := INF
		for k: int in keys:
			for m: Enemy in by[k]:
				var d := m.pos.distance_to(e.pos)
				if d < best:
					best = d
					pick = k
	for m: Enemy in by[pick]:
		m.crew_echo = c["strike"]


func tick(dt: float) -> void:
	for i in range(wax.size() - 1, -1, -1):
		wax[i]["left"] = float(wax[i]["left"]) - dt
		if float(wax[i]["left"]) <= 0.0:
			wax.remove_at(i)
	if boss == null or not boss.alive:
		_find_boss()
		if boss == null:
			return
	if boss.state == Enemy.State.DEAD:
		if boss.manner != null:   # 재가 되지 않고 마지막 자세 그대로 굳는다: 몸을 치우지 않는다
			boss.dead_t = minf(boss.dead_t, 2.9)
			boss.facing = lerp_angle(boss.facing, (boss.manner.post - boss.pos).angle(), minf(dt * 2.0, 1.0)) if boss.manner.post != Vector2.INF else boss.facing
		if not _done:
			_done = true
			lit = false
			for m in crew_of():   # 부리던 이가 사라지면 묶여 있던 것들도 스러진다
				m.hp = 0.0
				_w._drop_enemy_pending(m.id)
				m._enter(Enemy.State.DEAD)
			for i in pipes.size():   # 삼킨 빛이 모두 도관으로 돌아간다
				_set_pipe(i, true, "free")
			_drop_spark("done")
			drop = Vector2.INF
			for i in altar.size():   # 성소의 등이 다시 켜진다
				_set_lamp_of(i, true, "free")
			cords.clear()
			if cfg.has("pegs"):   # 울타리 줄도 느슨해진다
				for i in FENCE:
					_w.nav.set_gate("peg_fence_%d" % i, _leaf_shape(Vector2.ZERO), false)
			_w.events.push(&"arena_done", {"id": boss.id})
			_say("death")
		if cfg.has("coffins"):
			_tick_burial(cfg["coffins"], dt)
		return
	if boss.state == Enemy.State.IDLE or boss.state == Enemy.State.RETURN:
		if fight_t > 0.0 and boss.state == Enemy.State.IDLE and boss.hp >= boss.hp_max:   # 생명을 다 되찾아야 처음부터(g1.3.311)
			boss.phase = 1
			boss.calm()
			boss.shell = 0
			boss.shell_k = 1.0
			_reset()
			post_crew(boss)
		return
	if fight_t <= 0.0:
		_say("spot")
	fight_t += dt
	if boss.phase != _said_phase:
		_said_phase = boss.phase
		var quiet := boss.phase >= int((cfg.get("echo", {}) as Dictionary).get("quiet", 99))
		for m in crew_of():
			m.crew_quiet = quiet
		_say("phase%d" % boss.phase)
	# 문짝을 세우다 끊겼으면(무릎 꿇음 · 교대 나팔) 그 자리에 놓친다 — 셋째 단계에는 늘 등질 문짝이 있다
	if not cfg.has("racks") and not boss.seq.is_empty() and not bool(boss._phase().get("guard", true)) and leaf == Vector2.INF and boss.state != Enemy.State.MOVE:
		var d := Vector2.from_angle(boss.facing)
		_plant(boss, {"center": boss.pos + d * (boss.radius + 0.9), "dir": d})
	if relay != Vector2.INF:
		_tick_bell()
	if cfg.has("queue"):
		_tick_queue(cfg["queue"])
	if cfg.has("rounds"):
		_tick_rounds(cfg["rounds"], dt)
	if cfg.has("loads"):
		_tick_loads(cfg["loads"], dt)
	if cfg.has("pipes"):
		_tick_pipes(cfg["pipes"])
	if cfg.has("shade"):
		_tick_shade(cfg["shade"], dt)
	if cfg.has("bait"):
		_tick_bait(cfg["bait"], dt)
	if cfg.has("carry"):
		_tick_carry(cfg["carry"], dt)
	if cfg.has("crack"):
		_tick_crack(cfg["crack"], dt)
	if cfg.has("seal"):
		_tick_seal(cfg["seal"], dt)
	if cfg.has("racks"):
		_tick_racks(cfg["racks"], dt)
	if cfg.has("pegs"):
		_tick_pegs(cfg["pegs"], dt)
	if cfg.has("coffins"):
		_tick_coffins(cfg["coffins"], dt)
	if cfg.has("homes"):
		_tick_homes(cfg["homes"], dt)
	if cfg.has("brood"):
		_tick_brood(cfg["brood"], dt)


## 목소리: 사람을 가운데 두고 n쪽에서 부르고, 남은 한쪽을 quiet로 정한다. 솟을 수 있는 바닥이 있는 방향만 고른다.
func voice(e: Enemy, rq: Dictionary) -> void:
	var n := int(rq.get("n", 1))
	var r := float(rq.get("r", 7.0))
	var dist := float(rq.get("dist", 3.3))
	var from := _w.rng.range_f(-PI, PI)
	quiet = Vector2.INF
	for i in 12:
		var d := Vector2.from_angle(from + TAU * float(i) / 12.0)
		var at := _w.player.pos + d * dist
		if _w.nav.walkable(at) and _w.nav.walkable(_w.player.pos + d * (dist + 1.5)):
			quiet = at
			from = d.angle()
			break
	var lines: Array = (cfg.get("voices", {}) as Dictionary).get("lines", [])
	if lines.is_empty():
		return
	var k := _w.rng.range_i(0, lines.size() - 1)
	for i in n:
		var a := from + (PI if n == 1 else TAU * float(i + 1) / 3.0)
		_w.events.push(&"rift_voice", {"id": e.id, "pos": _w.player.pos + Vector2.from_angle(a) * r, "text": str(lines[(k + i) % lines.size()])})


func _tick_queue(c: Dictionary) -> void:
	if boss.seq.is_empty():
		return
	boss.make_plan(_w.rng)
	if boss.plan_n != _jam_at and _jam_n < int(c["max"]) and boss.back_hits >= int(c["hits"]):
		var i := boss.plan_at() + (1 if boss.state == Enemy.State.MOVE and str(boss.move.get("id", "")) != boss._seq_open() else 0)
		if i < boss.plan.size():
			boss.plan[i] = ""
			_jam_at = boss.plan_n
			_jam_n += 1
			boss.back_hits = 0
			_w.events.push(&"plan_cut", {"id": boss.id, "slot": i})
	elif boss.plan_n == _jam_at:
		boss.back_hits = 0


func _find_boss() -> void:
	var rules: Dictionary = _w.data.section("boss").get("rules", {})
	for e in _w.active:
		if e.rank == "boss" and e.state != Enemy.State.DEAD and rules.has(e.kind):
			boss = e
			cfg = rules[e.kind]
			fight_t = 0.0
			e.rest_look = relay
			return


func _tick_bell() -> void:
	var every := float(cfg.get("bell_every", 40.0))
	if bells >= int(cfg.get("bell_max", 3)):
		return
	var due := every * float(bells + 1)
	if not lit and fight_t >= due - float(cfg.get("bell_lead", 3.0)):
		lit = true
		_w.events.push(&"relay_lit", {"pos": relay, "r": relay_r, "in": due - fight_t})
	if fight_t < due:
		return
	bells += 1
	lit = false
	var there := _w.player.alive and _w.player.pos.distance_to(relay) <= relay_r + _w.player.radius
	var lines: Array = cfg.get("bell_took" if there else "bell_missed", [])
	if there:
		taken += 1
		_w._drop_enemy_pending(boss.id)
		boss.daze("relay", float(cfg.get("relay_t", 4.0)))
	_w.events.push(&"relay_bell", {"id": boss.id, "n": bells, "took": there, "pos": relay,
		"text": str(lines[mini((taken if there else bells) - 1, lines.size() - 1)]) if not lines.is_empty() else ""})


# ------------------------------------------------------------------ 기술에 손대는 자리

## 이 적의 대사는 규칙이 맡는다(집단 공통 대사를 겹쳐 하지 않게).
func speaks_for(e: Enemy) -> bool:
	if e.rank != "boss":
		return false
	return ((_w.data.section("boss")["rules"] as Dictionary).get(e.kind, {}) as Dictionary).has("say")   # 알아챈 그 순간에는 아직 boss가 비어 있다


func _say(when: String) -> void:
	var t := str((cfg.get("say", {}) as Dictionary).get(when, ""))
	if t != "":
		_w.events.push(&"enemy_say", {"id": boss.id, "text": t})


## 기술을 시작할 때 모양을 그 싸움에 맞춘다(돌려주는 것 = 이번에 쓸 정의).
func shape_move(e: Enemy, m: Dictionary) -> Dictionary:
	if str(m.get("volley", "")) != "":
		return _volley(e, m)
	if m.has("hub") and not m.has("coffin") and hub != Vector2.INF and (cfg.has("plinth") or cfg.has("crack") or cfg.has("coffins") or cfg.has("pegs")):
		if m.has("panels"):
			return _panels(e, m)
		var h := m.duplicate(true)
		for st: Dictionary in h["strikes"]:
			if st.has("hub"):
				st["hub"] = hub
		return h
	if cfg.has("racks") and e == boss:
		_rack_move(e, m)
		return m
	if m.has("cords") and cfg.has("pegs"):
		return _pull(m)
	if m.has("cling") and cfg.has("seal"):
		var g := m.duplicate(true)
		(g["away"] as Array)[0]["at"] = hub
		return g
	if m.has("lanes"):
		return _lanes(e, m)
	if m.has("nine") and cfg.has("loads"):
		return _nine(e, m)
	if m.has("leak") and cfg.has("loads"):
		return _leak(m)
	if cfg.has("pipes") and e == boss:
		return _gulped(e, m)
	if m.has("coffin") and cfg.has("coffins"):
		return _coffin_move(e, m)
	if m.has("stakes"):
		return _stakes(e, m)
	if m.has("cages"):
		return _cages(e, m)
	if m.has("pour"):
		return _pour(m)
	if cfg.has("bait") and e == boss:
		return _seen_through(m)
	if m.has("spill"):   # 거둔 빛만큼만 쏟는다(적어도 한 겹)
		var c := m.duplicate(true)
		var n := clampi(light, 1, (c["strikes"] as Array).size())
		(c["strikes"] as Array).resize(n)
		c["time"] = float(m["time"]) - float(m["each"]) * float((m["strikes"] as Array).size() - n)
		light = 0
		_w.events.push(&"lamp_spill", {"id": e.id, "n": n})
		return c
	if fallen and m.has("after"):   # 이미 무너진 뒤의 옥탑 무너뜨리기는 남은 바닥의 가장자리를 친다
		var a := m.duplicate(true)
		a["strikes"] = (m["after"] as Array).duplicate(true)
		return a
	if leaf != Vector2.INF:
		for st: Dictionary in m["strikes"]:
			if str(st.get("away", "")) == "leaf":
				var b := m.duplicate(true)
				for x: Dictionary in b["strikes"]:
					if str(x.get("away", "")) == "leaf":
						x["away"] = leaf
				return b
	return m


## 부르는 액수: call이면 새로 부르고, 그 끝자리(1~3)만큼만 살을 보낸다.
func _volley(e: Enemy, m: Dictionary) -> Dictionary:
	if str(m["volley"]) == "call" or e.call_n == 0:
		e.call_n = _w.rng.range_i(1, 3)
		var tens := _w.rng.range_i(2, 9)
		_w.events.push(&"enemy_say", {"id": e.id, "text": "외상 %s%s. 지금 받아 가지." % [TENS[tens], ONES[e.call_n]]})
	var out := m.duplicate(true)
	var st: Array = out["strikes"]
	var full := st.size()
	st.resize(mini(e.call_n, full))
	out["time"] = float(m["time"]) - float(m.get("each", 0.6)) * float(full - st.size())
	return out


const TENS := ["", "", "스물", "서른", "마흔", "쉰", "예순", "일흔", "여든", "아흔"]
const ONES := ["", "하나", "둘", "셋"]


## 돌진이 막혔다: 앞에 선 담이면 박힌다(문짝을 빼는 동안 열림). 돌려줌 = 박혔나.
func try_wedge(e: Enemy) -> bool:
	if not e.move.has("wedge"):
		return false
	var tip := e.pos + e.attack_dir * (e.radius + 0.4)
	for c in covers:
		if not bool(c["up"]):
			continue
		if _cover_shape(c).sdf(tip) < -1.1:
			continue
		c["left"] = int(c["left"]) - 1
		_w.events.push(&"cover_hit", {"id": str(c["id"]), "left": int(c["left"]), "pos": c["pos"], "dir": e.attack_dir})
		if int(c["left"]) <= 0:
			_drop_cover(c)
		e.daze("wedge", float(e.move["wedge"]))
		return true
	return false


func _drop_cover(c: Dictionary) -> void:
	c["up"] = false
	_w.nav.set_gate("cover_" + str(c["id"]), _cover_shape(c), false)
	_w.events.push(&"cover_down", {"id": str(c["id"]), "pos": c["pos"]})


## 판정이 떨어진 순간(World._resolve_order가 부름).
func on_strike(e: Enemy, o: Dictionary) -> void:
	if cfg.has("carry") and e != null and e == boss:
		_palm(e, o)
	if cfg.has("loads") and e != null and e == boss and e.state == Enemy.State.MOVE:
		_count(e, str(o.get("tag", "")))
	if str(o.get("tag", "")).begins_with("panel:") and e != null and e == boss and e.state == Enemy.State.MOVE:
		_panel_hit(e, int(str(o["tag"]).get_slice(":", 1)))
	elif str(o.get("tag", "")) == "edge" and not fallen and center != Vector2.INF:
		_fall(e)
	elif str(o.get("tag", "")) == "plant" and leaf == Vector2.INF:
		_plant(e, o)
	elif str(o.get("tag", "")) == "frame":   # 오르엔이 등 틀을 내려놓는다
		frame_at = e.pos - Vector2.from_angle(e.facing) * 1.6
		_w.events.push(&"frame_down", {"id": e.id, "pos": frame_at, "yaw": e.facing})
	elif str(o.get("tag", "")) == "slab":   # 문지기의 등에서 묘문이 떨어진다
		var back := e.pos - Vector2.from_angle(e.facing) * 1.5
		_w.events.push(&"slab_drop", {"id": e.id, "pos": back, "yaw": e.facing})


func _fall(e: Enemy) -> void:
	fallen = true
	for c in covers:
		if (c["pos"] as Vector2).distance_to(center) > edge_r - 0.5:
			c["up"] = false
			_w.nav.set_gate("cover_" + str(c["id"]), _cover_shape(c), false)
			_w.events.push(&"cover_down", {"id": str(c["id"]), "pos": c["pos"]})
	_w.nav.set_gate("top_edge", _edge_shape(), true)
	_w.events.push(&"edge_fall", {"pos": center, "r0": edge_r, "r": outer_r})
	_tuck(e)


func _plant(e: Enemy, o: Dictionary) -> void:
	leaf = o["center"]
	if not _w.nav.walkable(leaf):
		leaf = _w.nav.nearest_walkable(leaf, 4.0)
	leaf_dir = o["dir"]
	_w.nav.set_gate("leaf", _leaf_shape(leaf), true)
	if e.manner != null:
		e.manner.post = leaf   # 이제 문짝이 지키는 자리다: 사람과 문짝 사이로 끼어든다(BossManner guard)
	_w.events.push(&"leaf_set", {"pos": leaf, "dir": leaf_dir})
	_tuck(e)


## 막힌 자리에 있게 된 사람과 적은 가장 가까운 바닥으로 옮긴다(떨어져 죽지 않는다).
func _tuck(e: Enemy) -> void:
	var all: Array[Entity] = [_w.player, e]
	for o in _w.active:
		all.append(o)
	for who in all:
		if not _w.nav.walkable(who.pos):
			var to := _w.nav.nearest_walkable(who.pos, outer_r)
			if to != Vector2.INF:
				who.pos = to


## 무너지는 고리(남쪽 계단 앞 다리만 남긴다: 나가는 길을 막지 않는다).
func _edge_shape() -> MapShape:
	var gap := 0.0
	var south := PI * 0.5
	for mk in _w.map.markers_of("edge"):
		gap = deg_to_rad(float(mk.get("keep", 0.0))) * 0.5
		south = deg_to_rad(float(mk.get("keep_yaw", 90.0)))
	var pts := PackedVector2Array()
	var n := 48
	for i in n + 1:
		pts.append(center + Vector2.from_angle(south + gap + (TAU - gap * 2.0) * i / n) * (outer_r + 2.0))
	for i in n + 1:
		pts.append(center + Vector2.from_angle(south - gap - (TAU - gap * 2.0) * i / n) * (edge_r + 0.45))
	return MapShape.make_poly(pts, "edge", 1.0)


func _leaf_shape(p: Vector2) -> MapShape:
	return MapShape.make_circle(p, 0.75, "leaf", 2.7)


func _cover_shape(c: Dictionary) -> MapShape:
	var a := Vector2.from_angle(float(c["yaw"])) * float(c["l"]) * 0.5
	var b := a.normalized().orthogonal() * float(c["w"]) * 0.5
	var p: Vector2 = c["pos"]
	return MapShape.make_poly(PackedVector2Array([p - a - b, p + a - b, p + a + b, p - a + b]), "cover", 1.6)


# ------------------------------------------------------------------ 촛농

## 남는 바닥이 다한 자리(harden초 동안 굳어 남는다).
func harden(o: Dictionary) -> void:
	var t := float(o.get("harden", 0.0))
	if t <= 0.0:
		return
	var spots: Array[Vector2] = [o["center"]]
	var r := float(o["r"]) * 0.8
	if str(o["shape"]) == "line":
		spots.clear()
		r = float(o["width"]) * 0.55
		var n := int(float(o["length"]) / (r * 2.4))
		for i in n:
			spots.append((o["center"] as Vector2) + (o["dir"] as Vector2) * (r + i * r * 2.4))
	for p in spots:
		if _w.nav.walkable(p):
			wax.append({"pos": p, "r": r, "left": t})
			_w.events.push(&"wax_hard", {"pos": p, "r": r, "time": t})


## 굳은 촛농이 이 자리의 적 탄을 막나.
func stops_shot(p: Vector2) -> bool:
	for x in wax:
		if (x["pos"] as Vector2).distance_to(p) <= float(x["r"]):
			return true
	return false
