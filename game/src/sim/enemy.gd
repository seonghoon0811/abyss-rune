class_name Enemy
extends Entity
## 적 개체(몹). 작은 상태 기계(설계서 4장): 대기 → 추격 → 공격 준비 → (타격 순간 판정) → 마무리 → 추격 …,
## 맞으면 움찔(정예·네임드는 버팀), 멀리 끌려가면 제자리로 돌아감(돌아가는 동안 무적, 도착하면 체력 다 참).
## 피해는 공격 동작의 타격 순간에만 준다(게임 규칙: 닿기만 해서는 피해 없음). 예고 장판은 네임드·보스만.
## 수치는 balance.json enemies.<종류>. 규칙 세계(World)가 매 칸 tick()을 부르고, 타격·소식은 World가 처리한다.

enum State { IDLE, CHASE, WINDUP, RECOVER, HURT, RETURN, DEAD, MOVE, GROGGY, RISE }

var spill_i: int = 0                 ## 보스가 흘린 빛 구간(World._boss_spill)
var kind: String = "husk"
var name: String = ""
var rank: String = "normal"     ## normal | elite | named
var pack: int = -1              ## 무리 번호(하나가 깨면 무리 전체가 깬다)
var height: float = 1.8
var hp: float = 100.0
var hp_max: float = 100.0
var state: State = State.IDLE
var home := Vector2.ZERO
var least_lv := 0   ## 이야기가 정한 가장 낮은 레벨(지도 표식·불 지키기의 lv, 0 = 땅의 레벨 그대로)
var respawn: float = -1.0       ## 0 이상이면 죽은 뒤 이 시간 후 되살아남(허수아비)

var walk_speed: float = 2.0
var run_speed: float = 4.0
var aggro: float = 10.0
var leash: float = 24.0
var dark_bound := false   ## 들판의 망자(g1.3.218): 불 꺼진 땅 밖으로 쫓아 나오지 않고, 밖에 선 주인공을 알아채지 않는다
var reach: float = 1.5          ## 내 몸 가장자리에서 상대 몸 가장자리까지 닿는 거리(m)
var arc: float = 100.0          ## 공격 부채꼴(도)
var windup: float = 0.5
var recover: float = 0.7
var cooldown: float = 1.2
var dmg: float = 6.0
var poise: bool = false         ## true면 맞아도 공격 준비가 끊기지 않음(정예·네임드)
var lunge: float = 0.0          ## 공격 준비 끝에 앞으로 뛰어드는 거리(m)
## 일반 몹 공격 여러 가지(g1.3.184, 지적 14 「패턴이 다 똑같고 터무니없이 먼 돌진만」): balance enemies.<종류>.attacks =
## [{id, w 무게, d [가까이,멀리] 몸 사이 거리, windup, reach, arc, dmg_k, lunge, recover, cd 이 공격만의 대기, anim [동작, 타격 순간, 길이]}].
## 고른 공격 값이 reach·arc·windup·dmg·lunge·recover를 잠깐 바꾸고, 다시 쫓을 때 기본으로 돌아간다.
var attacks: Array = []
## 멀리서 떨어뜨리는 공격(g1.3.242, 성훈 님 12-22 「공중으로 쏴서 떨어지는 패턴은 왜 없어?」): balance enemies.<종류>.lob =
## {d 쓰는 거리[가까이, 멀리], windup, recover, cd, anim, strikes[보스 판정 칸과 같음 + wait 초]}. 준비가 끝나면 strikes가 예고부터 뜬다.
var lob: Dictionary = {}
var lobbing := false             ## 지금 준비·마무리가 lob인가
var attack_id: String = ""
var attack_anim: Array = []     ## 보기 쪽이 쓸 동작(비면 종류 기본 동작)
var _base: Dictionary = {}
var room_k := 1.0                ## 같은 편끼리 비켜 서는 틈 = 반지름 × 이만큼(네발짐승은 몸이 길어 반지름만으로는 서로 겹쳤다, g1.3.875)
var fan := 0.0                   ## 달려올 때 벌어지는 각의 끝(라디안)
var near_d: float = 1.65          ## 이 거리(몸 사이)까지 다가가 멈춘다
const SHOT_LOCK := 0.6         ## 쏘는 적의 겨눔이 굳어 있는 초
var lunge_t := LUNGE_T           ## 이번 공격이 뛰어드는 데 드는 시간(공격의 fly)
var lock_t := 0.0               ## 이번 공격이 닿기 몇 초 전에 겨눔이 굳나(공격의 lock, 0 = 준비의 70%에서, g1.3.402)
const LUNGE_T := 0.16           ## 뛰어드는 데 드는 시간(준비 마지막 구간, 초)
var exp_value: int = 0
## 역할(g1.3.129, 몬스터 설정 2-0 — 돌격·도약·버팀만 있던 것에 원거리·자폭·비행을 더함, 6단계 월드 v1 6장 세력표):
## shot = 원거리 {range 쏘는 거리, speed 투사체 빠르기, r 투사체 반지름, life 날아가는 시간, keep 이보다 가까우면 물러섬}.
## 타격 순간에 World가 투사체를 띄운다(적 색 + 꼬리, 대시로 피함). blast = 자폭 반지름(타격 순간 둘레를 치고 스스로 부서짐).
## fly = 나는 높이(m, 화면만 — 규칙상 걷는 곳은 같다: 쿼터뷰에서 떠 있는 몸 + 땅에 따로 떨어진 그림자로 읽힘).
var shot: Dictionary = {}
var blast_r: float = 0.0
var fly: float = 0.0
## 둘레 강화(지상 던전 기준서 v1 4장 등불지기 망자): aura = {r 반지름, speed 둘레 동료 빠르기 배수}. 살아 있는 동안
## World가 둘레 동료의 haste를 올린다(이동·공격 대기 회복이 빨라짐) — 먼저 잡을 표적.
var aura: Dictionary = {}
var haste: float = 1.0
## 막기(지상 던전 기준서 v1 5장 — 방패 역할 첫 등장: 얼굴 없는 방패병·교대 없는 문지기 드랄): guard = {arc 앞 막는 각도(도),
## k 막았을 때 받는 피해 배수}. 앞에서 친 것은 k배만 들고 밀림·묶임이 없다. 옆·뒤, 그리고 빈틈(RECOVER)·움찔·무력화 중엔 그대로.
var guard: Dictionary = {}
var swarm := false               ## 재 떼(g1.3.211): 한두 대에 부서지는 몹. 한꺼번에 때리는 수를 World._swarm_turns가 묶는다
var turn := false                ## 이번 칸에 때릴 차례를 받았다
var turn_want := false           ## 때릴 거리에 들어 차례를 기다린다
var turn_at: float = -1.0        ## 마지막으로 차례를 받은 시각
var tier := ""                   ## 네임드 등급(g1.3.210): minor 떠도는 · named · mid 중간 보스("" = 등급 없는 옛 네임드·일반)
var ground := ""                 ## 이 적이 때린 땅이 무엇으로 변하나(화면만, TelegraphFx.MATTER, g1.3.786)
var hold := 0.0                  ## 0보다 크면 이 거리(m) 밖에서 우두머리 싸움을 지켜본다(RuneTurns._make_room)
var drift := 0.0                 ## 지켜보는 동안 둘레를 어느 쪽으로 옮겨 가나(-1·0·1, RuneTurns._spread)
var jeer_t := 0.0                ## 으르렁대는 몸짓이 남은 시간(그동안 제자리)
var jeer_at := -99.0             ## 마지막으로 으르렁댄 시각
var named_id := ""               ## balance named.foes의 이름표(지닌 물건·대사·크기를 화면이 읽음)
var shard_k: float = 1.0         ## 빛 조각 배수(등급)
var last_dmg: float = 0.0        ## 막기까지 반영해 실제로 든 피해(World가 숫자·사건에 씀)
var last_blocked := false
var _boss_kind := false          ## 보스 전용 몸 종류(문지기·모르크·오르엔 …) — 이름표가 없으면 제 이름을 쓴다
var level: int = 1               ## 적 레벨(5단계 성장 v2 8-3 — World.level_enemy가 지도 범위로 정함)

## 켜진 룬(g1.3.216, RuneTurns): turns = 순번 규칙을 따르는 적. lit_t = 순번을 쥔 남은 시간, lit_at = 마지막으로 켜진 시각.
var turns := false
var lit_t: float = 0.0
var windup_k := 1.0            ## 준비 동작 배율(레벨 단) — 공격마다 따로 적힌 준비 시간에도 곱한다
var lit_at: float = -99.0
var ember_t: float = 0.0        ## 맞아 꺼지는 중인 빛이 남은 시간(이 안에 쓰러져도 빛이 튄다)
## 쌍도끼 상처(12-23 g1.3.334, 연출 전): 쌍도끼로 맞을 때마다 하나(최대 kits.da.wounds.max), 마지막으로 새로 난 뒤 time초가 지나면 아묾.
## 터뜨리는 기술(per_wound)이 수만큼 세게 친다. 금(crack_t초): 그동안 맞을 때마다 상처 하나가 터져 crack_mul배 한 대 더(천 개의 상처).
var wounds: int = 0
var wound_t: float = 0.0
var crack_t: float = 0.0
var crack_mul: float = 0.0
var crack_spread: Dictionary = {}   ## 금 간 채 쓰러지면 곁 적에게 번짐 {r, n, add}(천 개의 상처 a)
var crack_shatter: Dictionary = {}  ## 금이 터질 때 곁의 금 간 적까지 {r, mul}(천 개의 상처 a2)
var crack_key: StringName = &""     ## 금을 낸 기술(터지는 한 대가 그 기술의 진화·룬 피해 배를 따름)
var cut := false                ## 치기 전에 쓰러졌다(빛 끊기, World가 튀게 한다)
var settle := 0.0               ## 닿는 곳까지 온 뒤 처음 치기까지 숨 고르는 시간(초)
var notice := 0.0               ## 알아챈 뒤 다가오기 전에 살피는 시간(초)
var _near_t := 0.0
var called_t := 0.0             ## 순번을 받고도 아직 못 친 시간(길이 막혔으면 차례를 넘긴다)
var _notice_t := 0.0
var _wait_side := 1.0
var _wait_t := 0.0
## 큰 무리(g1.3.218, Kindle): called = 타오름이 불러낸 적(지도에 남지 않음). RISE = 땅에서 일어나는 중(맞지만 못 침).
var called := false
var rise_time := 0.0
const EMBER := 0.4
## 맡은 일(g1.3.213, Watch): march 줄지어 자리 바꿈 · stand 엉켜 섬 · cower 엎드림 · feud 다른 집단과 싸움 · fall 떨어짐 · leave 무기를 내려놓고 떠남
var duty := ""
var duty_t := 0.0                ## 남은 시간
var duty_wait := 0.0             ## 앞줄이 나가기를 기다리는 시간
var duty_goal := Vector2.ZERO
var stowed := false              ## 방패를 등에 멨다(앞을 못 막음)
var foe: Enemy = null            ## 지금 싸우는 다른 집단의 적
var hole := Vector2.ZERO         ## 걸어 들어갈 바닥 없는 자리
var hole_r := 0.0
## 징발군(Troops, g1.3.434): post = 조에서 맡은 자리(shield·bow·catch·draw·chief·clerk, 빈 글 = 군대가 아님). stance "drill" = 순찰하는 몸(화면이 걸음을 고름)
var post := ""
var stance := ""
var home_facing := 0.0
var brace_t := 0.0               ## 방패를 찍어 세우는 남은 시간
var duty_hp := 0.0               ## 이 아래로 다치면 하던 일이 끊긴다(나팔)
var vials := 0                   ## 추출병의 남은 유리통
var duty_pace := 0.0             ## 달려갈 때의 빠르기(0 = 행진 빠르기 watch.pace)
var lain := 0.0                  ## 쓰러져 누운 시간(징발군)
var kept := false                ## 추출병이 일으킬 수 있게 몸이 남아 있다(화면도 굳히지 않는다)
var stands := false              ## 쓰러지지 않는 이(무리에 ease가 걸림): 생명이 다하면 잠시 멈췄다가 다시 선다
var eased := false               ## 싸움을 그만뒀다(무리의 ease 조건 — 공방의 제7호): 제자리로 걸어 돌아가 서고, 서로 때리지 않는다
var ended := false               ## 할 일이 끝나 멈췄다(무리의 end 조건): 선 채로 꺼져 있다
var raised := false              ## 한 번 일으켜졌다(또 일으키지 않는다)
var run_to: RefCounted = null    ## 기록병이 알리러 가는 조

var hurt_t: float = 0.0
var slow_t: float = 0.0          ## 남은 느려짐 시간(g1.3.113 — 신호 화살·서리 문자·등불 결계·물러서며 쏘기)
var hex_t: float = 0.0           ## 룬 변형 그림자(g1.3.194): 남은 약해짐 시간
var hex_k: float = 0.0           ## 약해짐 = 더 받는 피해 비율
var burn_t: float = 0.0          ## 룬 변형 잿불: 남은 불탐 시간(피해는 World._tick_burns)
var burn_dps: float = 0.0        ## 초당 불탐 피해
var burn_tick: float = 0.0
var burn_spread: float = 0.0     ## 옮겨붙는 불(룬 변화 burn_spread): 타다 쓰러지면 이 반지름(m) 안 적에게 불이 옮음
var frozen_t: float = 0.0        ## 얼음(룬 변화 freeze·shatter, g1.3.195): 남은 언 시간 — 걷기·공격 멈춤(정예 절반, 보스는 안 얼고 20% 느려짐)
var shatter_amt: float = 0.0     ## 언 채로 쓰러지면 둘레로 튀는 얼음 피해(서릿발·살얼음)
var shatter_r: float = 0.0
var slow_k: float = 0.0          ## 느려짐 정도(0~0.8, 이동 빠르기에서 뺌)
var root_t: float = 0.0          ## 묶임 남은 시간(g1.3.189 길잡이 바람 덫) — 제자리에 묶여 걷기·뛰어들기·밀림 없음, 공격은 함
var launch_t: float = -1.0       ## 띄워진 순간의 세계 시각(화면이 몸을 띄움). 띄워진 동안은 움찔(HURT)로 묶임
var launch_h: float = 0.0        ## 띄운 높이(m)
var dead_t: float = 0.0
## 사슬에 묶여 부려지던 사람(g1.3.292, balance enemies.<종류>.loose): 쓰러지면 죽지 않고 사슬이 끊긴다. 주저앉았다가 달아난다.
var loose := false
var _flee := Vector2.INF
const LOOSE_KNEEL := 1.3
const LAST_TIME := 4.6   ## 이름 있는 적: 마지막 몸짓(길게 2.8초)과 부서짐이 끝날 때까지(g1.3.784)
const LOOSE_TIME := 9.0
var state_t: float = 0.0        ## 지금 상태로 들어온 뒤 지난 시간
var cd_t: float = 0.0
var knock_v := Vector2.ZERO
var last_hit_dir := Vector2.ZERO
var hits_taken: int = 0
var laps := 0                  ## 차례표를 몇 바퀴 돌았나
var struck_t: float = 0.0   ## 마지막으로 맞은 뒤 아직 물러서지 않는 시간(초)
var speed_now: float = 0.0      ## 화면이 걷기·뛰기 동작을 고르는 데 쓰는 지금 속도
var attack_dir := Vector2.RIGHT
var strike_now := false         ## 이번 칸에 타격 순간(World가 판정)
var _path := PackedVector2Array()
var _repath: float = 0.0
var _los: bool = false          ## 목표가 곧게 보이나(LOOK_EVERY칸마다 다시 봄)
var _crowd: bool = false        ## 앞길을 같은 편이 막고 있나(LOOK_EVERY칸마다 다시 봄)
var _look_tick: int = -100      ## 위 둘을 마지막으로 본 칸
## 배회(g1.3.38): wander_r > 0이면 대기 중에 집 둘레 이 반지름 안을 걷다 서다 한다. leader가 있으면 그 곁을 따른다.
var wander_r: float = 0.0
var faction: String = ""        ## 적 집단(g1.3.71 대사 고르기): raiders · miners · vault · rift · beasts · "" = 감염자
var barked: int = 0             ## 대사 한 것(비트): 1 = 알아챔 · 2 = 반 꺾임
var leader: Enemy = null
## 보스·네임드 기술 패턴(g1.3.110, 성훈 님 12-21 「보스 패턴이 멍때리다 한 대 크게 휘두르는 것 말곤 없다」):
## balance boss.moves의 기술 여럿을 거리·대기·단계로 골라 쓴다. 기술 = 시간표(판정마다 예고 시간 lead·모양·피해 배수 +
## 내딛기·돌진·도약 구간 + 동작). 판정은 '예고를 띄운 순간' 자리가 굳고(lead초 뒤 그 자리에 떨어짐) — 로스트아크·디아블로4 보스처럼
## 붉은 장판이 차오르는 걸 보고 대시로 피한다. 기술 사이는 쉬지 않고 옆걸음으로 거리를 잰다(멍하게 서 있지 않음).
## 체력이 phase2 비율 아래로 내려가면 포효(2단계) — 빨라지고 새 기술(충격파 고리·룬 분출)이 열린다.
## 무력화(로아): 큰 기술·연타로 쌓인 무력화 수치가 차면 groggy초 동안 무릎 꿇고 아무것도 못 한다.
var moves: Array = []            ## 쓸 수 있는 기술 정의(이름 붙은 사전)
var move: Dictionary = {}        ## 지금 하는 기술
var move_cd: Dictionary = {}     ## 기술 이름 → 남은 대기(초)
var phase: int = 1
var phase2_at: float = 0.0       ## 0이면 2단계 없음
var tempo: float = 1.0           ## 기술 시간 배율(2단계 = 더 빠름)
var min_lead: float = 0.0        ## 예고가 판정보다 적어도 이만큼 먼저(초, g1.3.143)
var _p2_gap := 0.55              ## 2단계 쉬는 틈 배율
var _p2_tempo := 0.86            ## 2단계 기술 시간 배율
var stagger: float = 0.0
var stagger_max: float = 0.0     ## 0이면 무력화 없음
var act_boss := false            ## 막 끝 보스(balance enemies.<종류>.act_boss) — 체력 배율 spawn.act_boss_hp
var groggy_new := false          ## 방금 무력화됨 — World가 다음 적 차례에 소식(boss_groggy)을 내고 끈다
var groggy_time: float = 2.5
var orders: Array = []           ## 이번 칸에 낸 공격(World가 예고를 띄우고 lead초 뒤 판정)
var summoner := -1               ## 불러낸 보스 id(부르기로 나온 졸개, g1.3.129)
var crew := -1                   ## 벽에 묶인 일꾼: 몇째 벽인가(g1.3.243 「따라 하는 벽」, BossRules) — 걷지도 쫓지도 않는다
var crew_dir := Vector2.RIGHT    ## 벽에서 방 안쪽
var crew_echo: Dictionary = {}   ## 이번 칸에 따라 할 일(BossRules.echo가 넣는다)
var crew_n := 0                  ## 지금까지 따라 한 수(화면이 알아봄)
var crew_t := 0.0                ## 따라 하는 동작이 남은 시간
var crew_quiet := false          ## 손을 놓고 감독을 바라본다(감독이 혼자 남은 단계)
var requests: Array = []         ## 이번 칸에 낸 기술 행동(부르기·순간이동 — World가 처리, g1.3.129)
var _acted := 0                  ## 지금 기술에서 낸 행동 수(acts)
const EAR_OFF := 3.4             ## 못 들었을 때 바위가 떨어지는 자리(등 뒤 m)
const SPOT_GAP := 1.0            ## 흩뿌리는 판정끼리 원 사이에 남기는 틈(m, 몸 지름보다 넓게)
var _spots: Array[Vector2] = []  ## 이번 기술이 이미 놓은 자리
var _last_center := Vector2.ZERO ## 앞 판정 자리(on = prev)
var _pin := Vector2.INF          ## 이 기술의 첫 on = pin이 굳은 때 상대가 선 자리: 둘러 가두는 고리가 움직이는 상대를 따라 흩어지지 않게(g1.3.827)
var air: float = 0.0             ## 도약 높이(m, 화면)
var veil := false                ## 어둠에 몸을 숨김(눈빛만 보임, 때리면 그대로 맞는다 — g1.3.232 「밤을 우는 것」)
var gone := false                ## 자리에 없음: 하늘 위나 땅속(away). 짧게만 — 그사이 때릴 수도 부딪칠 수도 없다
var _away_i := -1                ## 지금 기술에서 자리를 비운 차례(away 목록의 몇 번째)
var fed_at := -1                 ## 뜯어 먹기 시작할 때까지 맞은 수(그 뒤 맞으면 못 먹음)
var _prowl_side := 1.0           ## 상대 둘레를 도는 쪽
var move_n: int = 0              ## 지금까지 시작한 기술 수(화면이 새 기술을 알아봄)
var _gap: float = 0.0
var _gap_range := Vector2(0.4, 0.9)
var _strafe: float = 1.0
var _tempo0 := 1.0
var _gap0 := Vector2(0.4, 0.9)
var _guard0: Dictionary = {}
var _face_t := 0.0
var _face_move: Dictionary = {}   ## 돌아서면 쓸 기술
var _aim_rate := 0.0
var _spin := 0.0              ## 지금 도는 빠르기(라디안/초) — 붙고 풀리는 데 시간이 든다
var _spun := -1.0             ## 마지막으로 돈 때(clock)
var _clock := 0.0
var unheard: int = 0             ## 이번 기술에서 발소리를 못 들어 엉뚱한 데 떨어뜨린 수(strike의 ear)
var _sent: int = 0               ## 이번 기술에서 낸 판정 수
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
var _locked := false
## 차례표(기획서 18 · 2.2 「네 칸 박자」): 단계마다 칸을 왼쪽부터 쓰고 마지막 칸(큰 것) 뒤에 길게 쉰다. 비면 예전처럼 무게로 뽑는다.
## seq = {gap: [짧게, 길게], phases: [{at: 시작 체력(1 = 처음), open: 단계가 바뀌면 먼저 쓰는 기술, name: 단계 이름,
##         gap·tempo: 이 단계의 쉬는 틈·빠르기(없으면 처음 것), guard: false면 앞 막기를 버림, bar: [[[기술, 무게], …], …]}, …]}
## 단계 수는 정해져 있지 않다. 장비가 좋아도 단계는 건너뛰지 않는다: 다음 문턱보다 SEQ_FLOOR 아래로는 그 단계가 열릴 때까지 안 내려간다.
var seq: Dictionary = {}
var manner: BossManner = null    ## 기술 사이의 몸가짐(g1.3.241, balance boss.manners) — 없으면 옛 옆걸음
var phase_new := false           ## 방금 단계가 바뀜(World가 알리고 끈다)
var _slot := 0
var shell := 0                   ## 결정 포식자가 먹어 두른 껍질 겹 수(BossRules.eat)
var ward_n := 0                  ## 앞세운 묶인 사람 수(named foes wards, 사슬 왕 가르드): 하나마다 ward_k만큼 덜 아프다
var ward_k := 0.0
var shell_k := 1.0               ## 껍질이 받아 내고 남은 피해 배
var plan: Array[String] = []     ## 미리 정한 다음 칸들(seq.plan, 거상의 「다음 할 일」 — 화면이 보여 준다). "" = 빠진 칸(헛돈다)
var plan_n := 0                  ## 지금까지 짠 차례 수
var back_hits := 0               ## 등 뒤에서 맞은 수(BossRules가 세고 지운다)
var _slot_wait := 0.0            ## 이 칸 기술이 닿는 거리까지 걸어간 시간
var _last_move := ""
var share := 1.0                ## 쓰러뜨렸을 때 주는 것(경험치·장비·빛)의 몫. 큰 무리에 더 세운 만큼 줄어든다(Spawner._gathered)
var _shown := {}                 ## 이 싸움에서 이미 쓴 기술
const UNSEEN := 8.0
var resting := false             ## 큰 것 뒤의 긴 틈(몸짓을 하며 선다)
var rest_look := Vector2.INF     ## 긴 틈에 바라보는 자리(드랄 = 교대할 사람이 올 계단)
var daze_why := ""               ## 무력화가 아닌 열림: wedge 담에 박힘 · relay 자리를 넘김
var call_n := 0                  ## 네드가 부른 끝자리
var _wander_goal := Vector2.INF
var _wander_wait: float = 0.0

const FALL_T := 1.1              ## 바닥 없는 자리로 떨어지는 시간(초)
const HURT_TIME := 0.18          ## Q3 4-2: 맞으면 짧게 움찔
const KNOCK_DECAY := 14.0
const SEQ_FLOOR := 0.08
const STRUCK_HOLD := 5.0        ## 이름 있는 적은 맞은 지 이 시간 안에는 자리에서 멀어도 돌아서지 않는다(초)
const STRUCK_LEASH := 2.0       ## 그동안 자리에서 떨어질 수 있는 거리의 배수
const STRUCK_MIN := 40.0        ## 그 거리의 하한(m). 자리를 못 비우는 이(leash 10)는 두 배도 20m라, 싸우며 밀려나면 코앞에서 돌아가 체력이 다 찼다
const SEQ_WAIT := 1.5              ## 차례표: 거리가 안 맞을 때 걸어서 맞춰 보는 시간(초)
const LOOK_EVERY := 4             ## 앞길·시야를 몇 칸마다 다시 보나(g1.3.196: 매 칸 → 0.07초마다, 적마다 다른 칸에)
const REPATH_MARCH := 30.0         ## 행진은 갈 자리가 안 움직이니 길을 자주 다시 찾지 않는다(g1.3.336)
const REPATH_BLOCKED := 0.1      ## 벽에 막혔을 때 길을 다시 찾기까지(예전엔 매 칸 찾아 무리가 벽에 붙으면 느렸다)
const REPATH := 0.35             ## 설계서 4장: 적은 0.35초마다만 길을 다시 찾는다
const REACH_SLACK := 0.15        ## 닿는 거리 여유(m): 몸 밀어내기에 조금 밀려도 다시 걷지 않게(타격 판정은 +0.25까지 닿음)
const FACE_AT := 0.7              ## 라디안. 이보다 비껴 있으면 기술보다 먼저 돌아선다(g1.3.403)
const FACE_RATE := 3.4
const FACE_MAX := 0.9
const LUNGE_STEP := 0.36          ## 한 걸음 내딛는 데 드는 시간(초)
const LUNGE_RUN := 3.0            ## 이만큼(m) 넘게 가는 내딛기는 달음질
const PATH_TRIES := 6             ## 길이 막히면 디딤을 이만큼 나누어 줄여 본다
const REAIM := 1.0                ## 연타 사이에 겨눔을 고칠 수 있는 가장 큰 각(라디안)
const SPIN_UP := 9.0              ## 도는 빠르기가 붙는 정도: 최고 빠르기까지 1/9초
const TURN_MOVE := 10.0          ## 걸으며 몸 돌리는 빠르기(라디안/초, g1.3.163 — 가는 쪽과 몸이 어긋나면 그만큼 느리게 걷는다)


func setup(kind_name: String, cfg: Dictionary, at: Vector2) -> void:
	kind = kind_name
	name = str(cfg.get("name", kind_name))
	rank = str(cfg.get("rank", "normal"))
	radius = float(cfg["radius"])
	room_k = float(cfg.get("room_k", 1.0))
	fan = deg_to_rad(float(cfg.get("fan", 65.0)))
	height = float(cfg["height"])
	hp_max = float(cfg["hp"])
	hp = hp_max
	respawn = float(cfg.get("respawn", -1.0))
	walk_speed = float(cfg.get("speed", 2.0))
	run_speed = float(cfg.get("run", walk_speed * 1.6))
	aggro = float(cfg.get("aggro", 10.0))
	leash = float(cfg.get("leash", 24.0))
	reach = float(cfg.get("reach", 1.5))
	arc = float(cfg.get("arc", 100.0))
	windup = float(cfg.get("windup", 0.5))
	recover = float(cfg.get("recover", 0.7))
	cooldown = float(cfg.get("cd", 1.2))
	dmg = float(cfg.get("dmg", 6.0))
	poise = bool(cfg.get("poise", false))
	loose = bool(cfg.get("loose", false))
	lunge = float(cfg.get("lunge", 0.0))
	attacks = cfg.get("attacks", []) as Array
	_base = {}
	near_d = 99.0 if not attacks.is_empty() else reach + REACH_SLACK
	for a: Dictionary in attacks:   # 붙어서 쓰는 공격(d가 0부터) 가운데 가장 짧은 거리까지 다가간다
		var d: Array = a.get("d", [0.0, float(a.get("reach", reach)) + REACH_SLACK])
		if float(d[0]) <= 0.0:
			near_d = minf(near_d, float(d[1]))
	if near_d > 90.0:
		near_d = reach + REACH_SLACK
	exp_value = int(cfg.get("exp", 0))
	shot = cfg.get("shot", {}) as Dictionary
	lob = cfg.get("lob", {}) as Dictionary
	lobbing = false
	if not lob.is_empty():
		move_cd["a_lob"] = float(lob["cd"]) * 0.35   # 만나자마자 쓰지 않는다
	blast_r = float(cfg.get("blast", 0.0))
	fly = float(cfg.get("fly", 0.0))
	aura = cfg.get("aura", {}) as Dictionary
	_boss_kind = bool(cfg.get("boss_body", false))
	act_boss = bool(cfg.get("act_boss", false))
	ground = str(cfg.get("ground", ""))   # 보스가 때린 땅(g1.3.793)
	guard = cfg.get("guard", {}) as Dictionary
	swarm = bool(cfg.get("swarm", false))
	shard_k = 0.0 if swarm else 1.0
	post = str(cfg.get("post", ""))
	stance = "drill" if post != "" else ""
	vials = int(cfg.get("vials", 0))
	home = at
	teleport(at)


## 맞음. 돌려주는 것: 이번에 죽었나.
## stun = 묶어 둘 시간(초, 굳센 몸(poise)은 안 묶임), launch = 띄울 높이(m, 굳센 몸은 안 뜸), now = 세계 시각(띄운 순간 기록).
## brk = 무력화 배수(g1.3.181 파성추「메」처럼 무력화를 크게 쌓는 판정, 판정의 break).
func take_hit(amount: float, from_dir: Vector2, knock: float, stun := 0.0, launch := 0.0, now := 0.0, brk := 1.0) -> bool:
	last_blocked = false
	last_dmg = amount
	if not targetable():
		return false
	if duty == "feud":
		duty = ""   # 나를 친 사람부터 본다
	if blocks(from_dir):
		var br := _braced()
		amount *= float(br[3]) if not br.is_empty() else float(guard.get("k", 0.2))
		knock = 0.0
		stun = 0.0
		launch = 0.0
		last_blocked = true
	if ward_n > 0:
		amount *= maxf(1.0 - ward_k * ward_n, 0.1)
		last_blocked = true
	if manner != null:
		amount = manner.soak(self, amount * shell_k, from_dir)
	last_dmg = amount
	hp -= amount
	if not seq.is_empty():
		var nx := next_phase_at()
		if nx > 0.0:
			hp = maxf(hp, minf(hp + amount, hp_max * (nx - SEQ_FLOOR)))
	hits_taken += 1
	struck_t = STRUCK_HOLD
	last_hit_dir = from_dir
	if from_dir.dot(Vector2.from_angle(facing)) > 0.35:
		back_hits += 1
	if knock > 0.0 and not poise:
		knock_v = from_dir * knock * KNOCK_DECAY
	if launch > 0.0 and not poise:
		launch_t = now
		launch_h = launch
		stun = maxf(stun, 0.35 + launch * 0.4)
	if hp <= 0.0 and stands:
		hp = hp_max
		stagger = 0.0
		daze("down", DOWN_TIME)
		return false
	if hp <= 0.0:
		hp = 0.0
		air = 0.0
		daze_why = ""
		_enter(State.DEAD)
		return true
	if stagger_max > 0.0 and state != State.GROGGY:
		stagger += amount * (1.0 + stun * 2.0 + launch) * brk
		if stagger >= stagger_max:
			stagger = 0.0
			air = 0.0
			move = {}
			daze_why = ""
			_enter(State.GROGGY)
			groggy_new = true
			hurt_t = groggy_time
			return false
	if state == State.GROGGY or state == State.MOVE or last_blocked:
		return false   # 막은 타격엔 움찔하지 않는다(방패를 든 채 버팀)
	if stun > HURT_TIME and not poise:   # 굳센 몸(정예·네임드·보스)은 묶이지 않는다
		_enter(State.HURT)
		hurt_t = stun
		return false
	if not poise or state == State.IDLE:
		_enter(State.HURT)
		hurt_t = HURT_TIME
	return false


## 무력화가 아닌 까닭으로 잠깐 열린다(담에 박힘 · 자리를 넘김). 이동안은 앞도 막지 않는다.
func daze(why: String, t: float) -> void:
	air = 0.0
	move = {}
	daze_why = why
	_enter(State.GROGGY)
	groggy_new = true
	hurt_t = t


## 종소리에 고개를 숙인다(묘소 — CryptBells). 굳센 몸·보스·이제 막 일어나는 이·하던 일에 묶인 이는 숙이지 않는다.
func bow(t: float) -> bool:
	if heavy() or manner != null or state in [State.DEAD, State.RISE, State.GROGGY]:
		return false
	daze("bell", t)
	groggy_new = false   # 무력화 알림은 띄우지 않는다
	return true


func bowed() -> bool:
	return state == State.GROGGY and daze_why == "bell"


## 싸움이 처음으로 돌아감: 단계·차례·빠르기를 되돌린다.
func calm() -> void:
	phase = 1
	tempo = _tempo0
	_gap_range = _gap0
	guard = _guard0
	_slot = 0
	_shown.clear()
	plan.clear()
	_slot_wait = 0.0
	resting = false
	stagger = 0.0
	barked = 0
	if manner != null:
		manner.reset()


## 기술 도중 앞을 막는가(brace: [시작, 끝, 막는 각, 받는 몫], g1.3.642): 방패 속에 웅크린 동안. 옆과 뒤는 그대로 들어간다.
func _braced() -> Array:
	if state != State.MOVE or not move.has("brace"):
		return []
	var br: Array = move["brace"]
	return br if state_t >= float(br[0]) * tempo and state_t < float(br[1]) * tempo else []


## 앞에서 오는 타격을 막는가(from_dir = 맞은 쪽에서 나에게로). 빈틈·움찔·무력화·죽음 중엔 못 막음.
func blocks(from_dir: Vector2) -> bool:
	if from_dir.length_squared() < 1e-6:
		return false
	var br := _braced()
	if not br.is_empty():
		return absf(angle_difference(facing, (-from_dir).angle())) <= deg_to_rad(float(br[2])) * 0.5
	if guard.is_empty() or stowed or _laid_open():
		return false
	if state == State.RECOVER or state == State.HURT or state == State.GROGGY or state == State.DEAD:
		return false
	return absf(angle_difference(facing, (-from_dir).angle())) <= deg_to_rad(float(guard.get("arc", 120.0))) * 0.5


## 무리가 깨움(플레이어를 봤거나 맞았다).
## 느려짐(더 센 쪽·더 긴 쪽을 남김).
func slow(k: float, t: float) -> void:
	if state == State.DEAD:
		return
	slow_k = maxf(slow_k if slow_t > 0.0 else 0.0, clampf(k, 0.0, 0.8))
	slow_t = maxf(slow_t, t)


## 약해짐(룬 변형 그림자): 더 센 쪽·더 긴 쪽을 남김.
func hex(k: float, t: float) -> void:
	if state == State.DEAD:
		return
	hex_k = maxf(hex_k if hex_t > 0.0 else 0.0, k)
	hex_t = maxf(hex_t, t)


## 불탐(룬 변형 잿불): 초당 피해는 센 쪽, 시간은 새로 채움.
func ignite(dps: float, t: float) -> void:
	if state == State.DEAD:
		return
	burn_dps = maxf(burn_dps if burn_t > 0.0 else 0.0, dps)
	burn_t = maxf(burn_t, t)


## 얼음(g1.3.195 룬 변화): 보통 적은 t초 꽁꽁 묶임(걷기·공격·몸 돌리기 멈춤), 정예·네임드는 절반, 보스는 얼지 않고 20% 느려짐.
## 돌려줌: 실제로 얼었나.
func freeze(t: float) -> bool:
	if state == State.DEAD or t <= 0.0:
		return false
	if rank == "boss":
		slow(0.2, t)
		return false
	frozen_t = maxf(frozen_t, t * (0.5 if heavy() else 1.0))
	return true


func frozen() -> bool:
	return frozen_t > 0.0 and state != State.DEAD


## 묶임(g1.3.189 바람 덫): 정예·보스는 절반만. 더 긴 쪽을 남김.
func root(t: float) -> void:
	if state == State.DEAD:
		return
	root_t = maxf(root_t, t * (0.5 if heavy() else 1.0))


func wake() -> void:
	if state == State.IDLE:
		_notice_t = notice
		_near_t = 0.0
		_gap = maxf(_gap, notice + settle)
		if manner != null:
			manner.wake()
		_enter(State.CHASE)


## 보스는 돌아가자마자 다 낫지 않는다(g1.3.311): 문밖 등불까지 한 번 물러섰다고 거의 이긴 싸움이 처음부터가 되던 것.
## 집에 닿고 REST_WAIT초 뒤부터 1초에 REST_RATE씩 되찾는다. 그 전에 다시 들어가면 이어서 싸운다.
const REST_WAIT := 10.0
const REST_RATE := 0.05
const DOWN_TIME := 40.0  ## 쓰러지지 않는 이가 멈춰 서 있는 시간(그동안 지키던 문을 지날 수 있다)
const EASE_LOOK := 9.0   ## 싸움을 그만둔 이는 이 안에 선 사람 쪽으로 몸을 돌린다


## 쫓던 것을 그만두고 집으로(플레이어가 쓰러졌을 때 등).
func go_home() -> void:
	air = 0.0
	gone = false
	veil = false
	move = {}
	if rank == "boss" and state != State.DEAD:
		hp = hp_max   # 쓰러졌다 다시 오거나 지도를 나갔다 오면 처음부터(물러섰을 때와 다름, REST_WAIT)
	if state != State.DEAD and state != State.IDLE:
		_enter(State.RETURN)


## 싸움을 그만둔다(이야기가 까닭을 준 이). 하던 공격을 거두고 제자리로 걸어 돌아간다. here = 처음부터 그만둔 채로 서 있다.
func ease(here := false) -> void:
	if state == State.DEAD or eased:
		return
	eased = true
	daze_why = ""
	hp = hp_max
	stagger = 0.0
	go_home()
	if here:
		teleport(home)
		_enter(State.IDLE)


## 순위(정예·네임드·보스) 배율. 정예는 종류 자체가 정예(거구 등)라 r이 비어 있어도 정예 배율을 받는다.
func apply_rank(r: String, s: Dictionary, label: String) -> void:
	var promoted := r == "elite" and rank != "elite"
	if r == "" or r == "elite":   # 무리 표가 "elite"라고 적은 것도 같다(g1.3.557: 그때는 배율이 빠졌다)
		if r == "elite":
			rank = r
		if rank == "elite":   # 정예는 종류가 정하지만 배율은 순위 표에서(시트 10 rank.정예, g1.3.221)
			if promoted:   # 작은 몸을 정예로 세우면 정예의 바탕 값까지 올린다(종류 값 그대로면 보통 적과 함께 쓸려 나감)
				hp_max = maxf(hp_max, float(s.get("elite_base_hp", 0.0)))
				dmg = maxf(dmg, float(s.get("elite_base_dmg", 0.0)))
				exp_value = maxi(exp_value, int(s.get("elite_base_exp", 0)))
			hp_max *= float(s.get("elite_hp", 1.0))
			dmg *= float(s.get("elite_dmg", 1.0))
			hp = hp_max
		return
	rank = r
	if r == "named":
		hp_max *= float(s.get("named_hp", 2.5))
		dmg *= float(s.get("named_dmg", 1.3))
		poise = true
		name = label if label != "" else "이름 있는 " + name
	elif r == "boss":
		hp_max *= float(s.get("act_boss_hp", s.get("boss_hp", 5.0))) if act_boss else float(s.get("boss_hp", 5.0))   # 막 끝 보스는 더 길게(g1.3.222)
		dmg *= float(s.get("boss_dmg", 1.5))
		poise = true
		name = label if label != "" else (name if _boss_kind else "묘역의 문지기")
	hp = hp_max


## 이름 있는 적으로 세운다(g1.3.210): 등급이 체력·피해·경험치의 절대값(레벨 1)을 정한다 — 몸 종류는 걷기·크기 틀만.
func apply_named(nid: String, foe: Dictionary, t: Dictionary) -> void:
	rank = "named"
	named_id = nid
	ground = str(foe.get("ground", ""))
	tier = str(foe.get("tier", "named"))
	name = str(foe["name"])
	loose = loose or bool(foe.get("flees", false))   # 죽지 않고 등을 보이며 달아난다(사슬 왕 가르드)
	hp_max = float(t["hp"]) * float(foe.get("hp_k", 1.0))
	hp = hp_max
	dmg = float(t["dmg"]) * float(foe.get("dmg_k", 1.0))
	exp_value = int(t["exp"])
	shard_k = float(t.get("shards", 1.0))
	poise = true
	shot = {}
	aggro = maxf(aggro, 13.0)
	leash = float(foe.get("leash", maxf(leash, 30.0)))   # 자리를 못 비우는 이는 멀리 쫓지 않는다


## 처음 만나는 보스는 덜 아프게(g1.3.284): 레벨 boss_early_lv까지 boss_early배 → boss_early_until 레벨에 1배(고르게).
## 레벨 8쯤에는 장비를 대충 끼운 사람이 많아 같은 배율이면 한두 번 늦은 것으로 진다.
static func boss_early(lv: int, s: Dictionary) -> float:
	var from := float(s.get("boss_early_lv", 1))
	return lerpf(float(s.get("boss_early", 1.0)), 1.0, clampf((float(lv) - from) / maxf(float(s.get("boss_early_until", 1)) - from, 1.0), 0.0, 1.0))


## 레벨을 정하고 체력·피해에 배수를 곱한다(종류·순위 값 위에). 한 번만 부른다.
func set_level(lv: int, hp_k: float, dmg_k: float) -> void:
	level = maxi(lv, 1)
	hp_max *= hp_k
	hp = hp_max
	dmg *= dmg_k


## 상처 n개 더(최대 mx, 아무는 시간 t초로 새로).
func add_wound(n: int, mx: int, t: float) -> void:
	if n <= 0 or not targetable():
		return
	wounds = mini(wounds + n, mx)
	wound_t = t


## 주인공이 몸으로 밀 수 없는 무거운 몸: 정예(거구)·네임드·보스(g1.3.34).
func heavy() -> bool:
	return poise or rank != "normal"


## 방을 지키는 보스의 몸(몸가짐이 있는 보스): 화면 위 큰 막대가 이름을 맡고, 쓰러지면 돌로 남는다. 이름 있는 적은 몸가짐이 있어도 아니다.
func grand() -> bool:
	return manner != null and rank == "boss"


func targetable() -> bool:
	return not eased and daze_why != "down" and state != State.DEAD and state != State.RETURN and duty != "leave" and duty != "fall" and not gone


func tick(dt: float, w: World) -> void:
	if frozen_t > 0.0:   # 얼음: 이 칸은 아무것도 안 함(하던 공격도 멈춘 채 — 녹으면 이어 함)
		frozen_t = maxf(frozen_t - dt, 0.0)
		slow_t = maxf(slow_t - dt, 0.0)
		hex_t = maxf(hex_t - dt, 0.0)
		root_t = maxf(root_t - dt, 0.0)
		knock_v = Vector2.ZERO
		speed_now = 0.0
		strike_now = false
		return
	var p0 := pos
	_tick(dt, w)
	if root_t > 0.0:   # 묶임: 이 칸의 제 발 움직임(걷기·옆걸음·뛰어들기·밀림)을 모두 되돌림
		root_t = maxf(root_t - dt, 0.0)
		pos = p0
		knock_v = Vector2.ZERO
		speed_now = 0.0


func _tick(dt: float, w: World) -> void:
	strike_now = false
	slow_t = maxf(slow_t - dt, 0.0)
	hex_t = maxf(hex_t - dt, 0.0)
	lit_t = maxf(lit_t - dt * haste, 0.0)
	struck_t = maxf(struck_t - dt, 0.0)
	ember_t = maxf(ember_t - dt, 0.0)
	crack_t = maxf(crack_t - dt, 0.0)
	if wounds > 0:
		wound_t -= dt
		if wound_t <= 0.0 and crack_t <= 0.0:   # 금이 간 동안은 상처가 아물지 않음
			wounds = 0
	orders.clear()
	requests.clear()
	if manner != null:
		manner.cool(dt)
	for k: String in move_cd:
		move_cd[k] = maxf(float(move_cd[k]) - dt, 0.0)
	state_t += dt
	_clock += dt
	cd_t = maxf(cd_t - dt * haste, 0.0)
	speed_now = 0.0
	_knock(dt, w.nav)
	if duty != "" and state != State.DEAD:
		_tick_duty(dt, w)
		return
	var pl := w.player
	var to_pl := pl.pos - pos
	var dist := maxf(to_pl.length() - radius - pl.radius, 0.0)   # 몸이 겹쳐 음수가 되면 거리 [0, …]인 공격을 아무것도 못 골라 멈춰 서던 것(g1.3.225)
	if crew >= 0 and state != State.DEAD and state != State.HURT:
		_work(dt, w)
		return
	match state:
		State.IDLE:
			if rank == "boss" and hp < hp_max and state_t > REST_WAIT:
				hp = minf(hp + hp_max * REST_RATE * dt, hp_max)
			if rank == "boss" and phase > 1 and hp >= hp_max:
				calm()   # 고유 규칙이 없는 보스는 단계가 남아, 다시 만나면 가득 찬 생명으로 마지막 단계부터 싸웠다(g1.3.311)
			if eased:
				_turn(to_pl.angle() if dist < EASE_LOOK and not ended else home_facing, dt, 2.0)
			elif w.kindle.calms(self, w):
				pass
			elif pl.alive and dist < aggro and not w.watch.holds_back(self) and not w.in_safe(pl.pos) and w.can_wake(pack) and not (dark_bound and w.lit_ground(pl.pos)) and _senses(dist, dt, w):
				w.wake_pack(self)
			elif post != "":
				w.troops.drill(self, dt, w)
			elif w.kindle.stares(self, w):
				_turn(to_pl.angle(), dt, 2.5)
			elif wander_r > 0.0:
				_wander(dt, w)
			elif leader != null and leader.state == State.IDLE:
				_follow_leader(dt, w)
		State.CHASE:
			# 안전 구역에 집이 있는 적(떠돌이 상인이 곁에 자리 잡은 네임드 등)은 돌아서지 않는다: 예전엔 맞을 때마다
			# 제자리에서 돌아가 생명이 가득 차 끝내 안 쓰러졌다(굶주린 순례자 엘다, g1.3.279)
			# 이름 있는 적은 맞는 동안 돌아서지 않는다: 멀리서 쏘면 자리 끝에 닿을 때마다 돌아가 생명이 가득 차, 길잡이는 제7호를
			# 네댓 번 처음부터 다시 잡았다(22초 싸움이 135초, g1.3.636)
			var tether := maxf(leash * STRUCK_LEASH, STRUCK_MIN) if named_id != "" and struck_t > 0.0 else leash
			if not pl.alive or pos.distance_to(home) > tether or (dark_bound and w.lit_ground(pos)) or (w.in_safe(pos, home) and (rank != "boss" or w.in_safe(pl.pos))):   # 보스는 주인공까지 안전 구역에 들어가야 물러난다(g1.3.311)
				_enter(State.RETURN)
			elif not moves.is_empty():
				_boss_think(dt, w, dist, to_pl)
			elif _notice_t > 0.0 or _side_goal == Vector2.INF or not _unstick(dist, dt, w):
				_chase(dist, to_pl, dt, w)
				if _notice_t <= 0.0 and state == State.CHASE:
					_unstick(dist, dt, w)
		State.WINDUP:
			# 준비 동작 동안 몸을 상대 쪽으로 천천히 튼다(끝 무렵은 고정 — 피할 틈)
			if state_t < aim_lock() and pl.alive:
				attack_dir = attack_dir.slerp(to_pl.normalized(), clampf(dt * 6.0, 0.0, 1.0))
			_turn(attack_dir.angle(), dt, 12.0)
			# 뛰어들기: 준비 끝 LUNGE_T초 동안 미끄러지듯 앞으로(g1.3.142 — 예전엔 판정 순간 한 틱에 1.4~1.8m를 옮겨
			# 「공격할 때 순간이동」으로 보였다, QA 12-21). 막히면 거기서 멈춘다.
			if lunge > 0.0:
				var lt := minf(lunge_t, windup * 0.5)
				var t0 := maxf(state_t - dt, windup - lt)
				var t1 := minf(state_t, windup)
				if t1 > t0:
					var to := pos + attack_dir * lunge * (t1 - t0) / lt
					if w.nav.walkable(to) and w.nav.line_clear(pos, to):
						pos = to
			if state_t >= windup:
				if lobbing:
					for st: Dictionary in lob["strikes"]:
						var o := _order(st, pl, w.rng)
						o["delay"] = float(o["delay"]) + float(st.get("wait", 0.0))
						orders.append(o)
				else:
					strike_now = true
				cd_t = cooldown
				_enter(State.RECOVER)
		State.RECOVER:
			if state_t >= recover:
				_enter(State.CHASE)
		State.RISE:
			if state_t >= rise_time:
				_enter(State.CHASE)
		State.MOVE:
			_tick_move(dt, w)
		State.GROGGY:
			hurt_t -= dt
			if hurt_t <= 0.0:
				daze_why = ""
				_gap = 0.2 if seq.is_empty() else _seq_gap(0)
				resting = false
				_enter(State.CHASE)
		State.HURT:
			hurt_t -= dt
			if hurt_t <= 0.0:
				_enter(State.CHASE)
		State.RETURN:
			# 돌아가는 길에 곁을 지나가면 다시 쫓는다(g1.3.226 — 예전엔 집에 닿을 때까지 나를 못 본 척했다)
			if not eased and pl.alive and state_t > 1.5 and dist < aggro * 0.7 and pos.distance_to(home) < leash * 0.7 and not w.in_safe(pl.pos) \
					and not w.kindle.calms(self, w) and w.can_wake(pack) and _senses(dist, dt, w):
				_enter(State.CHASE)
			elif pos.distance_to(home) < 1.0:
				if rank != "boss" or not pl.alive:
					hp = hp_max
				_wander_goal = Vector2.INF
				_enter(State.IDLE)
			else:
				_go_toward(home, walk_speed if eased else run_speed * 1.2, dt, w.nav)
		State.DEAD:
			dead_t += dt
			if loose:
				_run_off(dt, w)
			if respawn >= 0.0 and dead_t >= respawn:
				_revive()


## 겨눔이 굳는 때(준비 시작부터 초). 쏘는 적은 쏘기 SHOT_LOCK초 전에 굳는다: 0.27초 전이면 코앞에서 걸어서 비켜설 틈이 없었다(g1.3.248, dodge_bot).
func aim_lock() -> float:
	if lock_t > 0.0:
		return maxf(windup - lock_t, windup * 0.2)
	return windup * 0.7 if shot.is_empty() else clampf(windup - SHOT_LOCK, windup * 0.2, windup * 0.7)


## 알아챔(g1.3.226, 성훈 님 12-22 15:58 「몬스터들도 나를 인식하고 오지 않아」): 예전엔 걷는 길이 곧게 뚫려야만 봐서,
## 돌담·상자 하나 너머 몇 걸음 거리의 무리가 서 있기만 했다. 이제 셋 중 하나면 알아챈다.
##   곧게 보임 · 낮은 물건만 사이에 있음(돌아가는 길이 거의 곧음) · 가까운 발소리(HEAR m 안, 돌아올 길이 있음)
const HEAR := 6.0
const HEAR_PATH := 26.0
var _sense_t := 0.0
func _senses(dist: float, dt: float, w: World) -> bool:
	if w.nav.line_clear(pos, w.player.pos):
		return true
	_sense_t -= dt
	if _sense_t > 0.0:
		return false
	_sense_t = 0.4 + 0.05 * float(id % 5)   # 길 찾기는 비싸다 — 무리가 한 칸에 몰려 찾지 않게
	var way := w.nav.path_length(pos, w.player.pos)
	return way >= 0.0 and way <= (HEAR_PATH if dist < HEAR else (dist + radius + w.player.radius) * 1.35)


## 길이 막혀 제자리에 선 몸을 풀어 준다(g1.3.226): 다가가야 하는데 STUCK초 동안 못 움직이면 옆으로 자리를 옮겨 보고,
## 세 번 그래도 안 되면 집으로 물러난다(멍하니 서 있지 않는다).
const STUCK := 1.6
var _stuck_t := 0.0
var _stuck_n := 0
var _side_goal := Vector2.INF
func _unstick(dist: float, dt: float, w: World) -> bool:
	if _side_goal != Vector2.INF:
		_stuck_t -= dt
		_go_toward(_side_goal, walk_speed * 1.4, dt, w.nav)
		if _stuck_t <= 0.0 or pos.distance_to(_side_goal) < 0.4:
			_side_goal = Vector2.INF
			_stuck_t = 0.0
		return true
	if dist <= attack_reach() + RuneTurns.NEAR or speed_now > 0.3:
		_stuck_t = 0.0
		if dist <= attack_reach() + RuneTurns.NEAR:
			_stuck_n = 0
		return false
	_stuck_t += dt
	if _stuck_t < STUCK:
		return false
	_stuck_n += 1
	if _stuck_n > 3:
		_stuck_n = 0
		_stuck_t = 0.0
		_enter(State.RETURN)
		return true
	for i in 6:
		var g := pos + Vector2.from_angle(w.wander_rng.range_f(-PI, PI)) * w.wander_rng.range_f(2.0, 3.5)
		if w.nav.walkable(g) and w.nav.line_clear(pos, g):
			_side_goal = g
			break
	_stuck_t = 1.5
	return _side_goal != Vector2.INF


var _walled := false             ## 바로 곁인데 담이 가로막음


## 담이 사이에 있나: 곧은 길이 막혔고 돌아가는 길이 눈에 띄게 길 때만(담에 바짝 붙어 선 사람은 가려진 것이 아니다).
func _behind_wall(dist: float, w: World) -> bool:
	if dist < radius + 0.6 or w.nav.line_clear(pos, w.player.pos):
		return false
	var way := w.nav.path_length(pos, w.player.pos)
	return way <= 0.0 or way > dist * 1.35 + 0.8


# ------------------------------------------------------------------ 맡은 일(g1.3.213, 교대 나팔)

func set_duty(what: String, t: float, goal := Vector2.INF, wait := 0.0) -> void:
	if state == State.DEAD:
		return
	duty = what
	duty_t = t
	duty_wait = wait
	duty_pace = 0.0
	duty_goal = goal if goal != Vector2.INF else pos
	air = 0.0
	move = {}
	_enter(State.CHASE)


## 앞사람이 찾은 길을 그대로 받아 걷는다(부른 조가 저마다 먼 길을 찾지 않게).
func follow_path(path: PackedVector2Array) -> void:
	_path = path.duplicate()
	_los = false
	_repath = REPATH_MARCH


## 맡은 일을 놓는다: 선 자리가 새 자리. 맞은 적이 있으면 바로 덤비고, 아니면 그 자리를 지킨다.
func end_duty() -> void:
	duty = ""
	foe = null
	hole_r = 0.0
	home = pos
	_wander_goal = Vector2.INF
	if state != State.DEAD:
		_enter(State.IDLE)


func _tick_duty(dt: float, w: World) -> void:
	if duty == "horn" or duty == "draw":   # 맞으면 끊기는 일은 제 규칙이 센다
		if duty == "horn":
			w.troops.horn_tick(self, dt, w)
		else:
			w.troops.draw_tick(self, dt, w)
		return
	duty_t -= dt
	if state == State.HURT:   # 맞으면 움찔하되 하던 일은 놓지 않는다
		hurt_t -= dt
		if hurt_t <= 0.0:
			_enter(State.CHASE)
		return
	match duty:
		"march", "leave":
			duty_wait -= dt
			if duty_wait > 0.0:
				return
			if hole_r > 0.0 and pos.distance_to(hole) < hole_r + 1.4:
				duty = "fall"
				duty_t = FALL_T
				duty_goal = pos
				return
			var spd := duty_pace if duty_pace > 0.0 else float(w.data.section("watch")["pace"])
			if pos.distance_to(duty_goal) > 0.35:
				_go_toward(duty_goal, spd, dt, w.nav, w, (w.tick + id) % LOOK_EVERY == 0)
			if duty == "march" and duty_t <= 0.0:
				stowed = false
				end_duty()
		"fall":
			# 없는 바닥으로 한 걸음 더 내딛는다
			var u := 1.0 - clampf(duty_t / FALL_T, 0.0, 1.0)
			pos = duty_goal.lerp(hole, minf(u * 1.4, 0.75))
			air = -9.0 * maxf(u - 0.25, 0.0) * maxf(u - 0.25, 0.0) * 1.8
			if duty_t <= 0.0:
				w.watch.fell(w, self)
		"stand":
			if duty_t <= 0.0:
				end_duty()
		"cower":
			if duty_t <= 0.0:
				end_duty()
		"feud":
			_tick_feud(dt, w)


## 다른 집단과 싸우기: 다가가 때린다. 상대가 죽거나 주인공이 가까이 오면 그만둔다.
func _tick_feud(dt: float, w: World) -> void:
	if duty_t <= 0.0 or foe == null or not foe.alive or foe.state == State.DEAD \
			or pos.distance_to(w.player.pos) < float(w.data.section("watch")["feud_break"]) * 0.7:
		end_duty()
		return
	var d := foe.pos - pos
	var gap := d.length() - radius - foe.radius
	match state:
		State.WINDUP:
			attack_dir = d.normalized()
			_turn(attack_dir.angle(), dt, 12.0)
			if state_t >= windup:
				cd_t = cooldown
				foe.feud_hit(attack_dir, float(w.data.section("watch")["feud_dmg"]))
				w.events.push(&"feud_hit", {"id": foe.id, "by": id, "pos": foe.pos, "dir": attack_dir, "died": foe.state == State.DEAD})
				_enter(State.RECOVER)
		State.RECOVER:
			if state_t >= recover:
				_enter(State.CHASE)
		_:
			if gap > attack_reach():
				_go_toward(foe.pos, run_speed * 0.8, dt, w.nav, w, (w.tick + id) % LOOK_EVERY == 0)
			else:
				_turn(d.angle(), dt, 10.0)
				if cd_t <= 0.0:
					attack_dir = d.normalized()
					_enter(State.WINDUP)


## 다른 집단에게 맞음: 최대 체력의 몫만큼. 경험치는 아무도 받지 않는다.
func feud_hit(dir: Vector2, k: float) -> void:
	if state == State.DEAD:
		return
	hp -= hp_max * k
	last_hit_dir = dir
	if hp <= 0.0:
		hp = 0.0
		duty = ""
		_enter(State.DEAD)


## 쫓기(g1.3.129): 근접 = 닿으면 공격 준비. 원거리 = 쏘는 거리 안이고 곧게 보이면 멈춰 겨눔, 너무 가까우면 뒤로 물러섬,
## 벽에 가려 안 보이면 보이는 곳까지 다가감.
func _chase(dist: float, to_pl: Vector2, dt: float, w: World) -> void:
	if post != "" and w.troops.lead(self, dist, to_pl, dt, w):
		return
	if hold > 0.0 and state == State.CHASE and dist < hold + 3.0:
		_stand_off(dist, to_pl, dt, w)
		return
	if jeer_t > 0.0:   # 나설 차례가 되면 하던 몸짓을 그만둔다
		jeer_t = 0.0
		w.events.push(&"foe_cue", {"id": id, "cue": "", "t": 0.0})
	if shot.is_empty() and dist < 6.0 and (w.tick + id) % LOOK_EVERY == 0:
		_walled = _behind_wall(dist, w)
	if shot.is_empty() and _walled and dist < 6.0 and _notice_t <= 0.0:   # 담 너머로는 치지 않는다: 돌아서 간다(g1.3.240)
		turn_want = false
		_go_toward(w.player.pos, run_speed, dt, w.nav)
		return
	if not attacks.is_empty() and shot.is_empty():   # 공격 여러 가지를 고르는 몸(g1.3.184) — 떼는 때릴 차례를 받아야 고른다
		turn_want = cd_t <= 0.0 and dist <= near_d
		if turns and _wait_turn(dist, to_pl, near_d, true, dt, w):
			return
		# 순번을 따르는 몸이 멀리서 뛰어드는 공격도 순번을 받아야 한다(곁에 온 뒤의 차례는 _wait_turn이 이미 받음)
		var may := cd_t <= 0.0 and (not swarm or turn) and w.foe_rules.may(self)
		if may and turns and dist > near_d + RuneTurns.NEAR:
			may = (_has_attack(dist) or _has_lob(dist, w)) and w.turns.ask(self, w)
		if may and _has_lob(dist, w):
			_start_lob(to_pl, w)
			if turns:
				w.turns.light(self, w)
			return
		if may and dist > near_d and not w.nav.line_clear(pos, w.player.pos):
			may = false   # 뛰어드는 공격은 담 너머로 하지 않는다
		if may and _try_attack(w, dist, to_pl):
			if turns:
				w.turns.light(self, w)
			return
		if dist > near_d:
			_approach(dist, dt, w)
		else:
			_turn(to_pl.angle(), dt, 10.0)
		return
	var r := minf(attack_reach(), w.turns.shot_range()) if turns else attack_reach()
	var clear := shot.is_empty() or w.nav.line_clear(pos, w.player.pos)
	if turns and _wait_turn(dist, to_pl, r, clear, dt, w):
		return
	var ready := dist <= r + REACH_SLACK and cd_t <= 0.0 and clear and w.foe_rules.may(self)
	turn_want = ready
	if ready and (not swarm or turn):
		attack_dir = to_pl.normalized()
		if turns:
			w.turns.light(self, w)
		if _has_lob(dist, w):
			_start_lob(to_pl, w)
		else:
			_enter(State.WINDUP)
	elif not shot.is_empty():
		if clear and dist < float(shot.get("keep", 0.0)):
			var back := pos - to_pl.normalized() * 2.0
			if w.nav.walkable(back) and w.nav.line_clear(pos, back):
				_go_toward(back, walk_speed * 1.3, dt, w.nav)
			_turn(to_pl.angle(), dt, 10.0)
		elif dist > r or not clear:
			_go_toward(w.player.pos, run_speed, dt, w.nav)
		elif cd_t > 0.35:   # 순번 없이 쏘는 적(불려 나온 적)도 쏘고 나면 자리를 옮긴다. 한곳에 박혀 쏘기만 했다(g1.3.867)
			_shift_round(to_pl, dt, w)
		else:
			_turn(to_pl.angle(), dt, 10.0)
	elif dist > r + REACH_SLACK:
		# g1.3.163: 닿는 거리 안에서는 걷지 않고, 가까우면 둘러싸는 자리(슬롯)로 돌아 다가온다
		_approach(dist, dt, w)
	else:
		_turn(to_pl.angle(), dt, 10.0)


## 둘러싸는 자리로 다가가기: 앞길·시야는 LOOK_EVERY칸마다만 다시 본다(g1.3.231 무리 계산 가볍게).
func _approach(dist: float, dt: float, w: World) -> void:
	var look := w.tick - _look_tick >= LOOK_EVERY or (w.tick + id) % LOOK_EVERY == 0
	if look:
		_look_tick = w.tick
	_go_toward(_surround_goal(w, w.player, dist, look), run_speed, dt, w.nav, w, look)


## 순번을 기다리는 동안의 움직임(g1.3.216). 돌려줌 = 이번 칸은 기다렸다(치지도 다가가지도 않음).
## 근접은 2.2~4m 둘레를 돌고, 원거리는 옆걸음으로 자리를 바꾼다. 화면 밖이면 기다리지 않고 다가온다.
func _wait_turn(dist: float, to_pl: Vector2, r: float, clear: bool, dt: float, w: World) -> bool:
	var ranged := not shot.is_empty()
	if _notice_t > 0.0:
		_notice_t -= dt
		_turn(to_pl.angle(), dt, 6.0)
		return true
	_near_t = _near_t + dt if dist <= r + RuneTurns.NEAR else (0.0 if dist > r + 4.0 else _near_t)
	if ranged:
		if not w.turns.on_screen(pos, w.player.pos):
			_go_toward(w.player.pos, run_speed, dt, w.nav)
			return true
		if dist > r or not clear or dist < float(shot.get("keep", 0.0)):
			return false
	elif dist > (r + RuneTurns.NEAR if cd_t <= 0.0 else 4.5):
		return false
	elif dist > r and not w.nav.line_clear(pos, w.player.pos):
		return false   # 사이에 담이 있으면 거기서 차례를 기다리지 않고 돌아서 온다(g1.3.226)
	if cd_t <= 0.0 and _near_t >= settle and w.turns.ask(self, w):
		return false
	_shift_round(to_pl, dt, w)
	return true


## 우두머리 싸움을 둘레에서 지켜본다(RuneTurns._make_room): hold m 밖에 서서 이쪽을 보며 천천히 자리를 옮긴다.
func _stand_off(dist: float, to_pl: Vector2, dt: float, w: World) -> void:
	turn_want = false
	if jeer_t > 0.0:
		jeer_t -= dt
		_turn(to_pl.angle(), dt, 6.0)
		return
	_wait_t -= dt
	if _wait_t <= 0.0:
		_wait_t = 2.4 + float(id % 5) * 0.5
		_wait_side = -_wait_side
	var side := drift if drift != 0.0 else _wait_side
	var out := -to_pl.normalized() if dist > 0.01 else Vector2.RIGHT.rotated(float(id))
	var goal := w.player.pos + out.rotated(0.22 * side) * hold
	if absf(dist - hold) < 0.5 and drift == 0.0 and id % 3 != int(w.time * 0.5) % 3:   # 셋에 하나만 서성이고 나머지는 선 채로 본다
		_turn(to_pl.angle(), dt, 6.0)
	elif w.nav.walkable(goal) and w.nav.line_clear(pos, goal):
		_go_toward(goal, walk_speed * (1.0 if dist > hold - 1.0 else 1.4), dt, w.nav)
		if dist < hold:   # 물러설 때도 등을 보이지 않는다
			_turn(to_pl.angle(), dt, 10.0)
	else:
		_turn(to_pl.angle(), dt, 6.0)


## 노리는 이의 둘레를 돌며 자리를 바꾼다. 근접은 2.2~4m, 원거리는 지금 거리 그대로 두 초마다 방향을 바꿔서.
func _shift_round(to_pl: Vector2, dt: float, w: World) -> void:
	var ranged := not shot.is_empty()
	_wait_t -= dt
	if _wait_t <= 0.0:
		_wait_t = 2.0
		_wait_side = -_wait_side if ranged else (1.0 if id % 2 == 0 else -1.0)
	var from_pl := -to_pl.normalized() if to_pl.length_squared() > 1e-4 else Vector2.RIGHT
	var keep := to_pl.length() if ranged else 2.2 + w.player.radius + radius + float(id % 4) * 0.45
	var goal := w.player.pos + from_pl.rotated(0.35 * _wait_side) * keep
	if not w.nav.walkable(goal) or not w.nav.line_clear(pos, goal):
		_wait_side = -_wait_side
		_wait_t = 2.0
		_turn(to_pl.angle(), dt, 10.0)
	else:
		_go_toward(goal, walk_speed * 1.2, dt, w.nav)


## 공격을 시작하는 거리: 원거리면 쏘는 거리, 아니면 닿는 거리.
func attack_reach() -> float:
	return float(shot.get("range", reach)) if not shot.is_empty() else reach


## 땅에서 일어난다(큰 무리).
func rise(t: float) -> void:
	rise_time = t
	_enter(State.RISE)


## 추출병이 룬을 넣어 다시 일으켰다: 생명은 k만큼, 다시 쓰러뜨려도 더 주는 것은 없다.
func stand_up(k: float) -> void:
	hp = hp_max * k
	raised = true
	share = 0.0
	knock_v = Vector2.ZERO
	launch_t = -1.0
	cd_t = 1.0
	rise(1.1)


## 몸은 face 쪽을 본 채 옮겨 선다(줄 맞추기).
func sidestep(goal: Vector2, spd: float, face: Vector2, dt: float, nav: NavGrid) -> void:
	_turn(face.angle(), dt, 5.0)
	var d := goal - pos
	var ln := d.length()
	if ln < 1e-4:
		return
	var nxt := pos + d / ln * minf(spd * haste * (1.0 - (slow_k if slow_t > 0.0 else 0.0)) * dt, ln)
	if not nav.walkable(nxt):
		return
	speed_now = pos.distance_to(nxt) / maxf(dt, 1e-4)
	pos = nxt


## 부른 빛이 사라져 재로 돌아간다(처치가 아님 — 경험치·점수 없음).
func crumble() -> void:
	hp = 0.0
	lit_t = 0.0
	_enter(State.DEAD)


## 자폭(g1.3.129): 터진 뒤 그 자리에서 바로 부서진다(경험치는 World가 처치처럼 준다).
func blow_up() -> void:
	hp = 0.0
	_enter(State.DEAD)

# ------------------------------------------------------------------ 보스·네임드 기술(g1.3.110)

## 기술 묶음을 단다. defs = 이름 → 정의(balance boss.moves), names = 이 개체가 쓰는 기술 이름들.
func set_moves(defs: Dictionary, names: Array, cfg: Dictionary) -> void:
	moves.clear()
	for n: String in names:
		if defs.has(n):
			var d: Dictionary = (defs[n] as Dictionary).duplicate()
			d["id"] = n
			moves.append(d)
			move_cd[n] = float(d.get("first_cd", 0.0))
	phase2_at = float(cfg.get("phase2_at", 0.0))
	tempo = float(cfg.get("tempo", 1.0))
	min_lead = float(cfg.get("min_lead", 0.0))
	_p2_gap = float(cfg.get("phase2_gap", 0.55))
	_p2_tempo = float(cfg.get("phase2_tempo", 0.86))
	var g: Array = cfg.get("gap", [0.4, 0.9])
	_gap_range = Vector2(float(g[0]), float(g[1]))
	stagger_max = hp_max * float(cfg.get("stagger", 0.0))
	groggy_time = float(cfg.get("groggy", 2.5))
	seq = cfg.get("seq", {})
	manner = BossManner.make(cfg["manner"]) if cfg.has("manner") else null
	_tempo0 = tempo
	_gap0 = _gap_range
	_guard0 = guard


## 쫓는 중(기술 쓰는 개체): 2단계 문턱 → 포효. 쉬는 틈이면 옆걸음, 아니면 거리에 맞는 기술을 고른다(없으면 다가감).
func _boss_think(dt: float, w: World, dist: float, to_pl: Vector2) -> void:
	if not seq.is_empty():
		var nx := next_phase_at()
		if nx > 0.0 and hp < hp_max * nx:
			phase += 1
			var ph := _phase()
			tempo = _tempo0 * float(ph.get("tempo", 1.0))
			if not bool(ph.get("guard", true)):
				guard = {}
			_slot = 0 if bool(seq.get("plan", false)) else maxi(_bar().size() - 2, 0)   # 단계가 열리면 아는 것 하나, 그다음 이 단계의 큰 것
			plan.clear()
			_slot_wait = 0.0
			resting = false
			phase_new = true
			if rank == "named" and w.foe_rules.at_phase(self):
				return
			var open := _move_def(_seq_open())
			if not open.is_empty():
				if manner != null and str(open.get("face", "")) == "post" and manner.post != Vector2.INF:
					manner.pending = open   # 지키는 자리로 돌아가 거기서 연다
					manner._pend_t = 0.0
				else:
					_start_move(open, w)
					return
	elif phase == 1 and phase2_at > 0.0 and hp < hp_max * phase2_at:
		phase = 2
		tempo *= _p2_tempo
		_gap_range *= _p2_gap
		var roar := _move_def("roar")
		if not roar.is_empty():
			_start_move(roar, w)
			return
	_gap -= dt
	if manner != null:
		if manner.tick(self, dt, w, dist, to_pl, _gap):
			return
	elif _gap > 0.0 and resting and rest_look != Vector2.INF:
		_turn((rest_look - pos).angle(), dt, 2.2)   # 큰 것 뒤: 싸우다 말고 그쪽을 본다(그동안 등이 비기도 한다)
		return
	if manner == null and _gap > 0.0 and guard.has("turn"):
		# 앞을 막는 몸은 옆걸음을 치지 않는다: 문짝을 앞에 두고 느리게 따라 돈다 → 옆으로 돌면 열린다
		_turn(to_pl.angle(), dt, float(guard["turn"]))
		if dist > 2.2:
			var ahead := pos + Vector2.from_angle(facing) * walk_speed * dt
			if w.nav.walkable(ahead):
				pos = ahead
				speed_now = walk_speed
		return
	resting = resting and _gap > 0.0
	if _gap > 0.0:
		# 옆걸음: 상대를 보며 둘레를 돈다(너무 멀면 다가가며, 너무 가까우면 물러나며)
		var n := to_pl.normalized() if to_pl.length_squared() > 1e-4 else Vector2.RIGHT
		var side := Vector2(-n.y, n.x) * _strafe
		var want := side * 0.8 + n * clampf((dist - 2.6) * 0.5, -0.6, 0.8)
		var goal := pos + want.normalized() * 1.5
		if not w.nav.walkable(goal):
			_strafe = -_strafe
		else:
			# g1.3.163(성훈 님 「대각선으로 미끄러지는 문워크」): 옆걸음 동작이 없으니 옆으로 걸을 땐 몸을 가는 쪽으로 돌려
			# 걷는다(상대를 본 채 옆으로 미끄러지면 앞으로 걷는 다리가 옆으로 가 문워크가 된다). 거리를 재는 원을 도는 모습.
			var wd := want.normalized()
			_turn(wd.angle(), dt, 9.0)
			var k := clampf(cos(angle_difference(facing, wd.angle())), 0.0, 1.0)
			var step := wd * walk_speed * 1.1 * k * dt
			if k > 0.05 and w.nav.walkable(pos + step):
				pos += step
				speed_now = walk_speed * 1.1 * k
		return
	if not _face_move.is_empty():
		_face_first(to_pl, dt, w)
		return
	var pick := _pick_move(w, dist) if seq.is_empty() else _pick_seq(w, dist, dt)
	if pick.is_empty():
		if manner != null and dist < float(manner.cfg.get("walk_in", 5.0)):   # 가까우면 뛰지 않고 노려보며 걸어 들어온다
			manner._go(self, to_pl.normalized() * walk_speed * 1.5 if dist > 0.6 else Vector2.ZERO, to_pl.angle(), dt, w)
		elif dist > 1.0:
			_go_toward(w.player.pos, run_speed, dt, w.nav)
			if manner != null:
				manner.vel = Vector2.from_angle(facing) * speed_now   # 전엔 비어 있어 앞으로 뛰면서 옆걸음·뒷걸음 동작이 나왔다(밀리는 듯, g1.3.403)
		else:
			_turn(to_pl.angle(), dt, 10.0)
		return
	if absf(angle_difference(facing, to_pl.angle())) > FACE_AT:   # 고른 기술을 쥔 채 먼저 돌아선다
		_face_move = pick
		_face_t = 0.0
		return
	_start_move(pick, w)


## 이 거리에서 고를 수 있는 공격이 있나.
func _has_attack(dist: float) -> bool:
	for a: Dictionary in attacks:
		if float(move_cd.get("a_" + str(a.get("id", "")), 0.0)) > 0.0:
			continue
		var d: Array = a.get("d", [0.0, float(a.get("reach", reach)) + REACH_SLACK])
		if dist >= float(d[0]) and dist <= float(d[1]):
			return true
	return false


func _has_lob(dist: float, w: World) -> bool:
	if lob.is_empty() or float(move_cd.get("a_lob", 0.0)) > 0.0 or w.time < w.lob_clear:
		return false
	var d: Array = lob["d"]
	return dist >= float(d[0]) and dist <= float(d[1])


## 여럿이 한꺼번에 떨어뜨리면 피할 자리가 없다: 앞선 것이 거의 다 떨어진 뒤에야 다음 적이 쏘아 올린다(g1.3.863). 그사이에는 바로 쏜다.
func _start_lob(to_pl: Vector2, w: World) -> void:
	_keep_base()
	windup = float(lob["windup"]) * windup_k
	recover = float(lob.get("recover", _base["recover"]))
	attack_anim = lob["anim"] as Array
	move_cd["a_lob"] = float(lob["cd"])
	attack_dir = to_pl.normalized()
	lobbing = true
	var last := 0.0
	for st: Dictionary in lob["strikes"]:
		last = maxf(last, float(st["lead"]) + float(st.get("wait", 0.0)))
	w.lob_clear = w.time + windup + last - 0.3
	_enter(State.WINDUP)


## 순위·레벨 배율이 다 곱해진 뒤의 값을 기본으로(처음 공격할 때 한 번)
func _keep_base() -> void:
	if _base.is_empty():
		_base = {"reach": reach, "arc": arc, "windup": windup, "recover": recover, "dmg": dmg, "lunge": lunge}


## 일반 몹 공격 고르기(g1.3.184): 거리(d)·대기(cd)가 맞는 것 가운데 무게로 하나, 방금 쓴 것은 무게 절반.
## 고른 게 없으면 false(계속 다가감).
func _try_attack(w: World, dist: float, to_pl: Vector2) -> bool:
	_keep_base()
	var cands: Array = []
	var total := 0.0
	for a: Dictionary in attacks:
		var id := str(a.get("id", ""))
		if float(move_cd.get("a_" + id, 0.0)) > 0.0:
			continue
		var r := float(a.get("reach", _base["reach"]))
		var d: Array = a.get("d", [0.0, r + REACH_SLACK])
		if dist < float(d[0]) or dist > float(d[1]):
			continue
		var wt := float(a.get("w", 1.0)) * (0.5 if id == attack_id else 1.0)
		cands.append([a, wt])
		total += wt
	if cands.is_empty():
		return false
	var x := w.rng.range_f(0.0, total)
	var pick: Dictionary = cands[cands.size() - 1][0]
	for c: Array in cands:
		x -= float(c[1])
		if x <= 0.0:
			pick = c[0]
			break
	attack_id = str(pick.get("id", ""))
	reach = float(pick.get("reach", _base["reach"]))
	arc = float(pick.get("arc", _base["arc"]))
	windup = float(pick["windup"]) * windup_k if pick.has("windup") else float(_base["windup"])
	recover = float(pick.get("recover", _base["recover"]))
	dmg = float(_base["dmg"]) * float(pick.get("dmg_k", 1.0))
	lunge = float(pick.get("lunge", 0.0))
	lunge_t = float(pick.get("fly", LUNGE_T))
	lock_t = float(pick.get("lock", 0.0))
	attack_anim = pick.get("anim", []) as Array
	if pick.has("cd"):
		move_cd["a_" + attack_id] = float(pick["cd"])
	attack_dir = to_pl.normalized()
	_enter(State.WINDUP)
	return true


func _reset_attack() -> void:
	if _base.is_empty():
		return
	lobbing = false
	reach = float(_base["reach"])
	arc = float(_base["arc"])
	windup = float(_base["windup"])
	recover = float(_base["recover"])
	dmg = float(_base["dmg"])
	lunge = float(_base["lunge"])
	lunge_t = LUNGE_T
	lock_t = 0.0
	attack_anim = []


## 기술 박자를 k배로 늦춘다(낮은 레벨 네임드 — 예고도 기술 사이도 길어진다).
func pace(k: float) -> void:
	tempo *= k
	_gap_range *= k


func _move_def(id: String) -> Dictionary:
	for m: Dictionary in moves:
		if str(m["id"]) == id:
			return m
	return {}


## 거리·대기·단계가 맞는 기술 가운데 무게(weight)로 하나(같은 기술 연달아 덜 나오게 무게 절반).
func _pick_move(w: World, dist: float) -> Dictionary:
	var cands: Array = []
	var total := 0.0
	for m: Dictionary in moves:
		if str(m["id"]) == "roar" or float(move_cd.get(m["id"], 0.0)) > 0.0 or int(m.get("phase", 1)) > phase:
			continue
		var r: Array = m.get("range", [0.0, 99.0])
		if dist < float(r[0]) or dist > float(r[1]):
			continue
		var wt := float(m.get("weight", 1.0)) * (0.5 if not move.is_empty() and str(move.get("id", "")) == str(m["id"]) else 1.0)
		cands.append([m, wt])
		total += wt
	if cands.is_empty():
		return {}
	var x := w.rng.range_f(0.0, total)
	for c: Array in cands:
		x -= float(c[1])
		if x <= 0.0:
			return c[0]
	return cands[cands.size() - 1][0]


## 지금 단계(차례표).
func _phase() -> Dictionary:
	var ph: Array = seq["phases"]
	return ph[mini(phase, ph.size()) - 1]


## 다음 단계가 열리는 체력(0~1). 마지막 단계면 0.
func next_phase_at() -> float:
	var ph: Array = seq["phases"]
	return float((ph[phase] as Dictionary).get("at", 0.0)) if phase < ph.size() else 0.0


## 지금 단계의 칸들.
func _bar() -> Array:
	return _phase()["bar"]


func _seq_open() -> String:
	return str(_phase().get("open", ""))


## 쉬는 틈: 0 = 보통 칸 뒤, 1 = 큰 것 뒤.
func _seq_gap(big: int) -> float:
	return float((_phase().get("gap", seq["gap"]) as Array)[big])


## 차례표에서 고르기: 이 칸 후보 가운데 방금 쓴 것과 거리가 안 맞는 것을 뺀다. 남는 것이 없으면 SEQ_WAIT초까지 걸어 거리를 맞추고
## (호출한 쪽이 다가감), 그래도 없으면 다음 칸으로 넘어간다 — 멀리 도망만 다녀도 기술은 온다.
func _pick_seq(w: World, dist: float, dt: float) -> Dictionary:
	var bar := _bar()
	var lured := w.rules.lure(self) if rank == "boss" else w.foe_rules.lure(self)
	if not lured.is_empty():
		return lured
	if bool(seq.get("plan", false)):
		return _pick_plan(w, dist, dt)
	var cands: Array = []
	var total := 0.0
	var close := true   # 이 칸은 모두 먼 데서만 쓰는 기술이다(상대가 붙어 있다)
	for c: Array in bar[_slot % bar.size()]:
		var m := _move_def(str(c[0]))
		if m.is_empty() or ((bar[_slot % bar.size()] as Array).size() > 1 and str(c[0]) == _last_move):
			continue
		var r: Array = m.get("range", [0.0, 99.0])
		if dist < float(r[0]) or dist > float(r[1]):
			close = close and dist < float(r[0])
			continue
		var weigh := _slot_weight(c)
		cands.append([m, weigh])
		total += weigh
	if cands.is_empty():
		_slot_wait += dt
		if _slot_wait >= (0.15 if close else SEQ_WAIT):   # 붙어 있는 상대에게 못 쓰는 칸은 기다리지 않고 넘긴다(g1.3.469)
			_slot_wait = 0.0
			_step_slot(bar.size())
		return {}
	var x := w.rng.range_f(0.0, total)
	for c: Array in cands:
		x -= float(c[1])
		if x <= 0.0:
			return c[0]
	return cands[cands.size() - 1][0]


## 차례표 한 칸의 비중: 이 싸움에서 아직 안 보인 기술이 먼저 나온다(g1.3.371, 셋째 단계의 새 공격이 열두 판에 한 번만 나왔다).
func _slot_weight(c: Array) -> float:
	return float(c[1]) * (1.0 if _shown.has(str(c[0])) else UNSEEN)


## 기술이 중간에 끊겨 멈출 때 그 칸을 마친 것으로 친다.
func pass_slot() -> void:
	if not _bar().is_empty():
		_step_slot(_bar().size())


func _step_slot(n: int) -> void:
	_slot = (_slot + 1) % n
	if _slot == 0:
		laps += 1
		plan.clear()


## 미리 짠 차례를 한 번도 어기지 않고 쓴다. 빠진 칸은 헛돌아 jam초 멈춘다.
func _pick_plan(w: World, dist: float, dt: float) -> Dictionary:
	make_plan(w.rng)
	var id := plan[_slot]
	if id == "":
		_step_slot(plan.size())
		daze("jam", float(seq.get("jam", 1.8)))
		return {}
	var m := _move_def(id)
	var r: Array = m.get("range", [0.0, 99.0])
	if (dist < float(r[0]) or dist > float(r[1])) and _slot_wait < SEQ_WAIT:
		_slot_wait += dt
		return {}
	return m


## 한 바퀴를 미리 정한다(이미 있으면 그대로). 앞 칸과 같은 일은 되도록 잇지 않는다.
func make_plan(rng: Rng) -> void:
	var bar := _bar()
	if plan.size() == bar.size():
		return
	plan.clear()
	plan_n += 1
	for slot: Array in bar:
		var total := 0.0
		var ok: Array = []
		for c: Array in slot:
			if slot.size() > 1 and not plan.is_empty() and plan[plan.size() - 1] == str(c[0]):
				continue
			ok.append([c[0], _slot_weight(c)])
			total += _slot_weight(c)
		var x := rng.range_f(0.0, total)
		var id := str((ok[ok.size() - 1] as Array)[0])
		for c: Array in ok:
			x -= float(c[1])
			if x <= 0.0:
				id = str(c[0])
				break
		plan.append(id)


## 다음에 할 칸(0부터).
func plan_at() -> int:
	return _slot


## 공격하는 동안 막는 것을 내린 몸(guard.swing, g1.3.454): 문짝을 휘두르거나 던지는 동안에는 앞에서 쳐도 다 들어간다. 다가올 때만 막는다.
func _laid_open() -> bool:
	return state == State.MOVE and bool(guard.get("swing", false))


func _start_move(m: Dictionary, w: World) -> void:
	m = w.rules.count_move(self, m)
	if m.has("eat") and manner != null:
		m = w.rules.go_eat(self, m)
		if m.is_empty():
			return
	if m.has("snuff") and manner != null:
		m = w.rules.go_snuff(self, m)
		if m.is_empty():
			return
	if m.has("drink") and manner != null:
		m = w.rules.go_drink(self, m)
		if m.is_empty():
			return
	if m.has("douse") and not m.has("all") and manner != null:
		m = w.rules.go_douse(self, m)
		if m.is_empty():
			return
	if m.has("hub") and manner != null:
		m = w.rules.go_hub(self, m)
		if m.is_empty():
			return
	_face_move = {}
	move = w.foe_rules.shape_move(self, w.rules.shape_move(self, m))
	_last_move = str(m["id"])
	_shown[_last_move] = true
	_slot_wait = 0.0
	resting = false
	move_cd[str(m["id"])] = float(m.get("cd", 4.0))
	_sent = 0
	unheard = 0
	_acted = 0
	_prowl_side = 1.0 if w.rng.chance(0.5) else -1.0
	_locked = false
	_away_i = -1
	gone = false
	air = 0.0
	_path_plan.clear()
	_steps = _steps_of(move)
	_aims.clear()
	move_n += 1
	attack_dir = (w.player.pos - pos).normalized() if w.player.pos.distance_squared_to(pos) > 1e-4 else Vector2.from_angle(facing)
	# 보던 쪽에서부터 돌린다(g1.3.403 — 전엔 시작하는 순간 겨눔이 상대로 홱 옮겨 갔다). 첫 예고가 굳기 전에는 다 돌 만큼의 빠르기로,
	# 앞을 막는 몸(guard.turn)은 기술의 turn 그대로 느리게.
	_aim_rate = 0.0
	if not guard.has("turn") and not (move.get("strikes", []) as Array).is_empty():
		var first: Dictionary = move["strikes"][0]
		var room := float(first["t"]) - _lead(first)
		if room > 0.2:   # 예고가 바로 나오는 기술은 돌 틈이 없다: 겨눔은 상대에게, 몸이 뒤따른다
			_aim_rate = absf(angle_difference(facing, attack_dir.angle())) / (room * 0.75)
			attack_dir = Vector2.from_angle(facing)
	else:
		attack_dir = Vector2.from_angle(facing)
	_spots.clear()
	_pin = Vector2.INF
	_enter(State.MOVE)


## 등이나 옆을 보인 채로는 기술을 시작하지 않는다(g1.3.403): 전엔 시작하는 순간 몸이 0.1초 만에 홱 돌아 상대를 봤다.
## 오래 끌리지 않게 FACE_MAX초까지만 돌고, 다 돌면 쥐고 있던 기술(_face_move)을 쓴다.
func _face_first(to_pl: Vector2, dt: float, w: World) -> void:
	_face_t += dt
	_turn(to_pl.angle(), dt, FACE_RATE)
	if absf(angle_difference(facing, to_pl.angle())) < FACE_AT * 0.5 or _face_t > FACE_MAX:
		_start_move(_face_move, w)


## 내딛기의 u(0~1)에서 간 몫: 천천히 나가 빨라졌다가 발을 디디며 선다.
static func lunge_ease(u: float) -> float:
	return lerpf(u, u * u * (3.0 - 2.0 * u), 0.75)


## 지금 하는 내딛기 [시작, 끝, 거리](기술 시간), 없으면 빈 배열. 짧은 내딛기는 발을 들어 옮길 틈만큼 일찍 나선다.
func lunge_now(t: float) -> Array:
	var from := 0.0
	for lg: Array in move.get("lunges", []):
		var b := float(lg[1])
		var a := maxf(minf(float(lg[0]), b - LUNGE_STEP), from) if float(lg[2]) < LUNGE_RUN else float(lg[0])
		if t > a and t <= b:
			return [a, b, float(lg[2])]
		from = b
	return []


## 기술 속 발놀림(path: [[시작, 끝, 길, m]], g1.3.454 — 성훈 님 「보스가 패턴을 쓰는데 정작 보스는 가만히 서있는게」):
## 치고 나서 다음 판정까지 상대 쪽(in)·뒤(out)·둘레(left·right, 상대를 가운데 두고 돈다)로 옮겨 디딘다.
## 예고가 디디기 전에 나가므로, 도착할 자리를 먼저 정하고 그 자리에서 판정을 굳힌다(_foot_at) → 몸이 제 예고 자리로 들어가 친다.
var _path_plan: Array[Dictionary] = []
var _steps: Array = []                 ## 이번 기술의 디딤(path + 친 뒤의 디딤)
const TAIL := [0.28, 0.85, 2.3]        ## 마지막 판정 뒤의 디딤(g1.3.469): [쉼, 가장 길게, m] — 친 자세로 1초 가까이 서 있었다
const IN_MIN := 0.5                    ## 상대까지 남은 거리가 디딤의 이 몫보다 짧으면 안으로 드는 대신 상대 둘레로 돈다(hold = 자리를 지키는 기술은 빼고)


## 보스는 마지막 판정 뒤에도 자리를 옮기며 자세를 거둔다.
func _steps_of(m: Dictionary) -> Array:
	var out: Array = (m.get("path", []) as Array).duplicate()
	var hits: Array = m.get("strikes", [])
	if manner == null or hits.is_empty() or m.has("face") or m.has("hold"):
		return out
	var a := TAIL[0] as float
	for st: Dictionary in hits:
		a = maxf(a, float(st["t"]) + (TAIL[0] as float))
	for st: Array in out:
		a = maxf(a, float(st[1]))
	var b := minf(float(m.get("time", 2.0)) - 0.05, a + (TAIL[1] as float))
	if b - a >= 0.3:
		out.append([a, b, "in", float(TAIL[2]) * (b - a) / float(TAIL[1])])
	return out


## 기술 시간 until까지 시작하는 디딤의 자리를 차례로 굳힌다.
func _plan_path(until: float, w: World) -> void:
	while _path_plan.size() < _steps.size():
		var st: Array = _steps[_path_plan.size()]
		if float(st[0]) > until:
			return
		var from: Vector2 = pos if _path_plan.is_empty() else _path_plan.back()["to"]
		_path_plan.append({"a": float(st[0]), "b": float(st[1]), "from": from, "to": _path_goal(from, str(st[2]), float(st[3]), w)})


## 디딤이 닿을 자리: in은 상대 몸 앞에서 서고, 벽에 막히면 줄이거나 반대로 돈다.
func _path_goal(from: Vector2, how: String, far: float, w: World) -> Vector2:
	var off := from - w.player.pos
	if how == "in" and manner != null and not move.has("hold") and off.length() - radius - w.player.radius - 0.3 < far * IN_MIN:
		how = "left" if (_prowl_side > 0.0) == (_path_plan.size() % 2 == 0) else "right"
	var away := off.normalized() if off.length_squared() > 1e-4 else -attack_dir
	var ways: Array[String] = [how]
	match how:
		"in":
			far = clampf(off.length() - radius - w.player.radius - 0.3, 0.0, far)
		"out":
			ways.append_array(["left", "right"])
		"left":
			ways.append("right")
		"right":
			ways.append("left")
	for go in ways:
		for i in PATH_TRIES:
			var d := far * (1.0 - float(i) / PATH_TRIES)
			var goal := from
			match go:
				"in":
					goal = from - away * d
				"out":
					goal = from + away * d
				_:
					goal = w.player.pos + off.rotated(d / maxf(off.length(), 2.0) * (1.0 if go == "left" else -1.0))
			if w.nav.walkable(goal) and w.nav.line_clear(from, goal):
				if d > far * 0.5 or go == ways.back():
					return goal
				break
	return from


## 기술 시간 t에 몸이 서 있을 자리(굳힌 디딤 기준). 디딤이 없는 기술은 지금 자리.
func _foot_at(t: float) -> Vector2:
	if _path_plan.is_empty():
		return pos
	var at: Vector2 = _path_plan[0]["from"]
	for st in _path_plan:
		if t >= float(st["b"]):
			at = st["to"]
		elif t > float(st["a"]):
			return (st["from"] as Vector2).lerp(st["to"], lunge_ease((t - float(st["a"])) / (float(st["b"]) - float(st["a"]))))
	return at


## 지금 옮겨 디디는 중이면 {a, b, from, to}, 아니면 빈 사전(화면이 발을 맞춘다).
func path_now(t: float) -> Dictionary:
	for st in _path_plan:
		if t > float(st["a"]) and t <= float(st["b"]):
			return st
	return {}


func _tick_path(t: float, t0: float, dt: float, w: World) -> void:
	_plan_path(t, w)
	if _path_plan.is_empty() or t0 > float(_path_plan.back()["b"]):
		return
	var step := _foot_at(t) - _foot_at(t0)
	if step.length_squared() > 1e-8 and w.nav.walkable(pos + step):
		pos += step
		speed_now = step.length() / dt


## 지금 무기를 내리치는 참인가(판정 앞뒤 잠깐). 치고 나서 무기를 거두는 동안에도 휘두른 자국이 남던 것을 막는다(g1.3.954).
func swinging() -> bool:
	var t := state_t / tempo
	for st: Dictionary in move.get("strikes", []) as Array:
		if t > float(st["t"]) - 0.30 and t < float(st["t"]) + 0.12:
			return true
	return false


## 기술 진행: 시간(tempo 배율)에 따라 몸 돌리기 → 내딛기·돌진·도약 → 판정마다 lead초 앞서 예고를 낸다 → 끝나면 쉬는 틈.
func _tick_move(dt: float, w: World) -> void:
	var t := state_t / tempo
	var t0 := (state_t - dt) / tempo
	var pl := w.player
	var strikes: Array = move.get("strikes", [])
	# 몸 돌리기: 판정 예고가 굳은 동안(예고 ~ 판정 + 0.1초)은 그 방향 그대로, 나머지는 상대 쪽으로
	var frozen := false
	for st: Dictionary in strikes:
		var hit := float(st["t"])
		if t >= hit - _lead(st) and t <= hit + 0.1:
			frozen = true
	var prowling := _prowl(t, dt, w)
	if str(move.get("face", "")) == "post" and manner != null and manner.post != Vector2.INF:
		prowling = true   # 지키는 것을 보고 하는 기술(문 두드리기): 사람을 보지 않는다
		attack_dir = (manner.post - pos).normalized()
	elif move.has("look_at"):   # 칸 차례(기단의 수호자): 사람이 아니라 첫 칸 쪽으로 몸을 맞춘다
		prowling = true
		attack_dir = Vector2.from_angle(rotate_toward(attack_dir.angle(), float(move["look_at"]), 5.0 * dt))
	if not frozen and not _locked and not prowling and pl.alive:
		var want := (pl.pos - pos).normalized()
		attack_dir = Vector2.from_angle(rotate_toward(attack_dir.angle(), want.angle(), maxf(float(move.get("turn", 5.0)), _aim_rate if _sent == 0 else 0.0) * dt))
	_face_hit(t)
	_turn(attack_dir.angle(), dt, 14.0)
	# 내딛기·돌진(lunges: [[시작, 끝, 거리]])
	var from := 0.0
	for raw: Array in move.get("lunges", []):
		var b := float(raw[1])
		var lg := lunge_now(minf(t, b)) if t > from else []
		if not lg.is_empty() and is_equal_approx(float(lg[1]), b) and t0 < b:
			var a := float(lg[0])
			var part := lunge_ease(clampf((t - a) / maxf(b - a, 0.01), 0.0, 1.0)) - lunge_ease(clampf((t0 - a) / maxf(b - a, 0.01), 0.0, 1.0))
			if move.has("crash") and w.rules.try_crash(self):
				return
			var step := attack_dir * float(lg[2]) * part
			if float(lg[2]) < LUNGE_RUN and pl.alive:   # 내딛는 몸은 상대 앞에서 선다(전엔 몸을 뚫고 지나가 겹쳤다)
				var off := pl.pos - pos
				if off.dot(attack_dir) > 0.0 and (off - step).length() < radius + pl.radius:
					step = Vector2.ZERO
			if w.nav.walkable(pos + step):
				pos += step
				speed_now = step.length() / dt
			elif w.rules.try_wedge(self) or w.foe_rules.try_wedge(self):
				return
		from = b
	if not _steps.is_empty():
		_tick_path(t, t0, dt, w)
	# 도약(leap: {lock, from, to, max, h}): lock 순간 상대 자리로 내릴 곳을 굳히고, from~to 동안 날아간다
	if move.has("leap"):
		var lp: Dictionary = move["leap"]
		if not _locked and t >= float(lp.get("lock", 0.4)):
			_locked = true
			_leap_from = pos
			var goal := pl.pos
			if lp.has("past") and goal.distance_squared_to(pos) > 0.01:   # 상대를 살짝 지나친 자리로 덮친다
				goal += (goal - pos).normalized() * float(lp["past"])
			var d := goal - pos
			if d.length() > float(lp.get("max", 11.0)):
				goal = pos + d.normalized() * float(lp.get("max", 11.0))
			if not w.nav.walkable(goal):
				var nw := w.nav.nearest_walkable(goal, 3.0)
				goal = nw if nw != Vector2.INF else pos
			_leap_to = goal
			if goal.distance_squared_to(pos) > 0.01:
				attack_dir = (goal - pos).normalized()
		var a := float(lp.get("from", 0.5))
		var b := float(lp.get("to", 1.1))
		if _locked and t >= a and t <= b + dt:
			var u := clampf((t - a) / maxf(b - a, 0.01), 0.0, 1.0)
			pos = _leap_from.lerp(_leap_to, u)
			air = float(lp.get("h", 2.0)) * 4.0 * u * (1.0 - u)
		elif t > b:
			air = 0.0
	if move.has("away"):
		_tick_away(t, dt, w)
	# 어둠에 숨기(veil: [시작, 끝])
	var vl: Array = move.get("veil", [])
	veil = vl.size() == 2 and t >= float(vl[0]) and t < float(vl[1])
	# 기술 행동(g1.3.129, acts: [{t, do: summon·blink, ...}]): 부르기·순간이동은 World가 처리
	var acts: Array = move.get("acts", [])
	while _acted < acts.size():
		var ac: Dictionary = acts[_acted]
		if t < float(ac["t"]):
			break
		requests.append(ac)
		_acted += 1
	# 판정 예고: hit - lead 순간에 모양·자리를 굳혀 World에 넘긴다
	while _sent < strikes.size():
		var st: Dictionary = strikes[_sent]
		var at := float(st["t"]) - _lead(st)
		if t < at:
			break
		if move.has("path"):
			_plan_path(float(st["t"]), w)
			_reaim(_foot_at(float(st["t"])), pl)
		orders.append(_order(st, pl, w.rng))
		_sent += 1
	if t >= float(move.get("time", 2.0)):
		air = 0.0
		gone = false
		veil = false
		var nxt := str(move.get("next", ""))
		if nxt != "" and w.rng.chance(float(move.get("next_p", 0.0))):
			var nd := _move_def(nxt)
			if not nd.is_empty() and int(nd.get("phase", 1)) <= phase:
				_start_move(nd, w)
				return
		_gap = w.rng.range_f(_gap_range.x, _gap_range.y)
		if not seq.is_empty():
			var n := _bar().size()
			resting = _slot % n == n - 1 or str(move["id"]) == _seq_open()
			_gap = _seq_gap(1 if resting else 0)
			if str(move["id"]) != _seq_open() or phase == 1 or _slot % n == n - 1:
				_step_slot(n)
		_strafe = 1.0 if w.rng.chance(0.5) else -1.0
		_enter(State.CHASE)


## 하늘로 뛰었다 떨어지며 닿는 판정인가: 몸이 안 보이는 동안 떨어질 자리에 그림자가 짙어진다(TelegraphFx, g1.3.841).
func _drops_in(st: Dictionary) -> bool:
	for aw: Dictionary in move.get("away", []):
		if str(aw["by"]) == "sky" and str(st.get("shape", "circle")) == "circle" and absf(float((aw["in"] as Array)[1]) - float(st["t"])) < 0.08:
			return true
	return false


## 자리를 비웠다 돌아오기(away: [{by: sky·ground, out: [떠나기 시작, 사라짐], in: [나타남, 닿음], until, follow, h}], g1.3.371).
## 사라진 동안 follow(m/초)로 상대를 따라가다 until에 자리를 굳힌다 — 판정 예고(on self)는 그 뒤에 나가므로 예고 자리와 내리는 자리가 같다.
func _tick_away(t: float, dt: float, w: World) -> void:
	var list: Array = move["away"]
	for i in list.size():
		var aw: Dictionary = list[i]
		var out: Array = aw["out"]
		var back: Array = aw["in"]
		if t < float(out[0]) or t >= float(back[1]) + dt * 1.5:
			continue
		var sky := str(aw["by"]) == "sky"
		var far := float(aw.get("h", 20.0)) if sky else -(height + 0.4)
		if t < float(out[1]):
			var u := (t - float(out[0])) / maxf(float(out[1]) - float(out[0]), 0.01)
			air = far * u * u
		elif t < float(back[0]):
			air = far
			if _away_i < i:
				_away_i = i
				gone = true
				requests.append({"do": "away", "by": aw["by"]})
			if aw.get("at") is Vector2:   # 정해진 자리로 돌아온다(다른 관에서 일어나기)
				pos = aw["at"]
			elif t < float(aw["until"]):
				pos = pos.move_toward(w.player.pos, float(aw.get("follow", 6.0)) * dt)
			elif not w.nav.walkable(pos):
				var at := w.nav.nearest_walkable(pos, 5.0)
				pos = at if at != Vector2.INF else w.player.pos
		else:
			var u := clampf((t - float(back[0])) / maxf(float(back[1]) - float(back[0]), 0.01), 0.0, 1.0)
			air = far * (1.0 - u * u) if sky else far * (1.0 - u)
			if gone:
				gone = false
				prev_pos = pos
				attack_dir = (w.player.pos - pos).normalized() if w.player.pos.distance_squared_to(pos) > 0.01 else attack_dir
				facing = attack_dir.angle()
				prev_facing = facing
				requests.append({"do": "back", "by": aw["by"]})
		return
	air = 0.0
	gone = false


## 상대 둘레를 돌며 거리를 잰다(prowl: [[시작, 끝, 반지름, 빠르기]], g1.3.232): 몸은 가는 쪽을 보고, 막히면 반대로 돈다.
func _prowl(t: float, dt: float, w: World) -> bool:
	for p: Array in move.get("prowl", []):
		if t < float(p[0]) or t >= float(p[1]):
			continue
		var out := pos - w.player.pos
		var n := out.normalized() if out.length_squared() > 1e-4 else Vector2.from_angle(facing + PI)
		for turn in 2:
			var go := (Vector2(-n.y, n.x) * _prowl_side + n * clampf((float(p[2]) - out.length()) * 0.7, -1.0, 1.0)).normalized()
			var nxt := pos + go * float(p[3]) * dt
			if w.nav.walkable(nxt + go * radius):
				pos = nxt
				speed_now = float(p[3])
				attack_dir = go
				break
			_prowl_side = -_prowl_side
		return true
	return false


## 예고 시간(기술 시간 기준): 기술마다 정한 lead, 단 min_lead보다 짧지 않게(g1.3.143 — 성훈 님 「너무 빠르다」).
func _lead(st: Dictionary) -> float:
	return maxf(float(st.get("lead", 0.4)), min_lead)


## 발놀림이 있는 기술은 판정마다 다시 겨눈다(한 번에 REAIM까지): 연타가 상대를 따라오고, 헛손질로 한쪽만 치지 않는다.
## 몸은 아직 치지 않은 첫 판정의 방향을 본다(_face_hit). 같은 때의 여러 갈래는 첫 갈래의 겨눔을 같이 쓴다.
var _aims: Array[Dictionary] = []


func _reaim(at: Vector2, pl: Player) -> void:
	var t := float(move["strikes"][_sent]["t"])
	if not _aims.is_empty() and is_equal_approx(float(_aims.back()["t"]), t):
		return
	var dir: Vector2 = attack_dir if _aims.is_empty() else _aims.back()["dir"]
	if str(move.get("face", "")) == "" and not move["strikes"][_sent].has("same") and pl.pos.distance_squared_to(at) > 0.04:   # same = 앞 판정과 같은 줄(던진 문짝이 돌아오는 길)
		dir = dir.rotated(clampf(angle_difference(dir.angle(), (pl.pos - at).angle()), -REAIM, REAIM))
	_aims.append({"t": t, "dir": dir})


## 기술 시간 t에 몸이 봐야 할 쪽: 다음에 칠 판정의 겨눔.
func _face_hit(t: float) -> void:
	for a in _aims:
		if t <= float(a["t"]) + 0.08:
			attack_dir = a["dir"]
			return


## 판정 하나를 굳힌다: on = self(내 앞 at m) · player(상대 발밑) · leap(내릴 자리).
## g1.3.129: ang = 내 앞에서 돌린 각도(도 — 도는 빛줄기·부채꼴 여러 갈래), side = 옆으로(m), scatter = 이 반지름 안 아무 데나
## (무너지는 바위), linger = 남는 장판(초, tick마다 다시 판정), pull = 맞으면 나 쪽으로 끌어옴(m), on = prev는 앞 판정 자리.
func _order(st: Dictionary, pl: Player, rng: Rng = null) -> Dictionary:
	var shape := str(st.get("shape", "circle"))
	var on := str(st.get("on", "self"))
	var aim: Vector2 = _aims.back()["dir"] if not _aims.is_empty() else attack_dir
	var dir := aim.rotated(deg_to_rad(float(st.get("ang", 0.0))))
	var here := _foot_at(float(st["t"])) if move.has("path") and st.has("t") else pos
	if st.get("away") is Vector2:   # 제 문짝 쪽으로는 휘두르지 않는다(드랄 3단계): 그 반대쪽을 본다
		var off: Vector2 = pos - (st["away"] as Vector2)
		dir = off.normalized() if off.length_squared() > 0.01 else dir
	elif str(st.get("aim", "")) == "player" and pl.pos.distance_squared_to(pos) > 0.01:
		dir = (pl.pos - pos).normalized()   # 줄마다 다시 겨눔(화살)
		if str(st.get("tell", "")) == "body":
			attack_dir = dir   # 이어 물기: 몸도 그쪽으로 튼다
	var center := here + dir * float(st.get("at", 0.0)) + Vector2(-dir.y, dir.x) * float(st.get("side", 0.0))
	if on == "player":
		center = pl.pos + dir * float(st.get("at", 0.0)) + Vector2(-dir.y, dir.x) * float(st.get("side", 0.0))
		if st.has("ear") and pl.quiet_for() >= float(st["ear"]):   # 귀를 댄 톨: 발소리가 안 나면 두드리는 소리 쪽(제 등 너머)이 무너진다
			center = pos - (pl.pos - pos).normalized() * EAR_OFF
			unheard += 1
	elif on == "pin":
		if _pin == Vector2.INF:
			_pin = pl.pos
		center = _pin + dir * float(st.get("at", 0.0)) + Vector2(-dir.y, dir.x) * float(st.get("side", 0.0))
	elif on == "leap":
		center = _leap_to
	elif on == "prev":
		center = _last_center
	elif st.get("hub") is Vector2:   # 싸움 자리의 한가운데를 축으로(몸이 선 자리와 상관없이)
		center = st["hub"]
		if st.has("deg"):   # 땅에 정해진 쪽(몸이 보는 쪽과 상관없는 각)
			dir = Vector2.from_angle(deg_to_rad(float(st["deg"])))
	var sc := float(st.get("scatter", 0.0))
	if sc > 0.0 and rng != null:
		# 한 기술 안의 자리끼리 떨어뜨린다: 원과 원 사이로 걸어 나갈 틈이 늘 남게(g1.3.241, 겹친 원에 갇히던 것)
		var room := 2.0 * float(st.get("r", 2.5)) + SPOT_GAP
		var best := center
		var best_d := -1.0
		for _try in 10:
			var at := center + Vector2.from_angle(rng.range_f(-PI, PI)) * sc * sqrt(rng.range_f(0.0, 1.0))
			var near := INF
			for p in _spots:
				near = minf(near, at.distance_to(p))
			if near > best_d:
				best_d = near
				best = at
			if near >= room:
				break
		center = best
		_spots.append(center)
	elif on == "player":
		_spots.append(center)
	_last_center = center
	var o := {"shape": shape, "center": center, "dir": dir, "delay": _lead(st) * tempo,
		"linger": float(st.get("linger", 0.0)), "tick": float(st.get("tick", 0.5)),
		"push": float(st.get("push", 0.0)),
		"from": here,
		"dmg": dmg * float(st.get("dmg", 1.0)), "r": float(st.get("r", 2.5)), "r0": float(st.get("r0", 0.0)),
		"length": float(st.get("length", 4.0)), "width": float(st.get("width", 2.0)), "angle": float(st.get("angle", 120.0)),
		"fx": str(st.get("fx", "slam")), "tempo": tempo, "move": str(move.get("id", "")),
		"tell": "fall" if _drops_in(st) else str(st.get("tell", "")), "live": bool(st.get("live", false)), "at": float(st.get("at", 0.0)),
		"tag": str(st.get("tag", "")), "harden": float(st.get("harden", 0.0))}
	if ground != "" and str(st.get("fx", "slam")) != "roar":   # 울음은 땅을 때리지 않는다
		o["ground"] = ground
	if move.has("mark"):
		o["mark"] = str(move["mark"])   # 무엇이 긋고 갔나(화면만, TelegraphFx.MARKS, g1.3.794)
	if st.has("snare"):
		o["snare"] = st["snare"]   # 그물: 맞으면 이만큼 걸음이 무겁다(대시로 벗는다)
	if st.has("slow"):
		o["slow"] = float(st["slow"])   # 젖은 자리·이끼: 밟고 있는 동안 걸음이 이 몫만큼 무겁다(g1.3.642)
	if st.has("toss"):
		o["toss"] = st["toss"]   # 날아가는 물건(화면만, TossFx)
	for k: String in ["sky", "under"]:   # 닿는 길(화면만, ReachFx): 하늘에서 · 땅속으로
		if st.has(k):
			o[k] = st[k]
	if st.get("shade") is Dictionary:   # 분신이 대신 내닫는 줄(화면만, ShadeView). 숫자 shade는 깃발 그림자의 번호다(FoeRules._along_shade)
		o["shade"] = st["shade"]
	for k: String in ["safe", "stick"]:   # 켜진 등 곁은 안전(World._enemy_order) · 폭약 막대를 던짐(화면만, BossFx)
		if st.has(k):
			o[k] = st[k]
	if st.has("fuse"):   # 박힌 뒤 늦게 터짐: 판정이 fuse초 더 늦다
		o["land"] = o["delay"]
		o["fuse"] = float(st["fuse"]) * tempo
		o["delay"] = float(o["delay"]) + float(o["fuse"])
	if shape == "wall":   # 밀려오는 벽: center에서 dir로 length를 speed로 간다. gaps = 빈틈 가운데(옆으로 m)
		o["length"] = float(st.get("length", 14.0))
		o["width"] = float(st.get("width", 12.0))
		o["thick"] = float(st.get("thick", 0.8))
		o["speed"] = float(st.get("speed", 6.5)) / tempo
		o["gaps"] = st.get("gaps", [])
		o["gap_w"] = float(st.get("gap_w", 2.4))
	if shape == "cone":
		o["length"] = float(st.get("length", reach + radius + 1.0))
	return o


## 집 둘레를 걷다 서다(걷기 빠르기). 다음 자리는 집에서 wander_r 안, 지금 자리에서 곧게 보이는 걷는 곳.
func _wander(dt: float, w: World) -> void:
	if _wander_goal == Vector2.INF:
		_wander_wait -= dt
		if _wander_wait > 0.0:
			return
		for _try in 6:
			var g := home + Vector2.from_angle(w.wander_rng.range_f(-PI, PI)) * w.wander_rng.range_f(wander_r * 0.3, wander_r)
			if g.distance_to(pos) > 2.0 and w.nav.walkable(g) and w.nav.line_clear(pos, g):
				_wander_goal = g
				break
		if _wander_goal == Vector2.INF:
			_wander_wait = 1.0
			return
	_go_toward(_wander_goal, walk_speed, dt, w.nav)
	if pos.distance_to(_wander_goal) < 0.4 or speed_now == 0.0:
		_wander_goal = Vector2.INF
		_wander_wait = w.wander_rng.range_f(1.5, 4.5)


## 배회하는 앞 개체 곁(2m 안팎)을 따라 걷는다.
func _follow_leader(dt: float, w: World) -> void:
	var side := Vector2.from_angle(leader.facing + PI * 0.75) * 1.8
	var goal := leader.pos + side
	if not w.nav.walkable(goal):
		# g1.3.69: 좁은 길(광산 입구·목책 틈)에선 옆자리가 막혀 따르는 개체가 멈춰 서 뒤처졌다 → 뒤에 붙고, 그것도 막히면 앞 개체 쪽으로
		goal = leader.pos + Vector2.from_angle(leader.facing + PI) * 1.6
		if not w.nav.walkable(goal):
			goal = leader.pos
	if pos.distance_to(goal) > 1.2:
		_go_toward(goal, walk_speed * (1.4 if pos.distance_to(goal) > 4.0 else 1.0), dt, w.nav)


## 벽의 일꾼: 벽을 보고 캐다가, 시키면 안쪽으로 돌아 같은 모양으로 내리친다.
func _work(dt: float, w: World) -> void:
	crew_t = maxf(crew_t - dt, 0.0)
	if not crew_echo.is_empty():
		attack_dir = crew_dir
		var o := _order(crew_echo, w.player)
		crew_echo = {}
		orders.append(o)
		crew_n += 1
		crew_t = float(o["delay"]) + 0.6
	var look := -crew_dir
	if crew_quiet and w.rules.boss != null:
		look = w.rules.boss.pos - pos
	elif crew_t > 0.0:
		look = crew_dir
	_turn(look.angle(), dt, 7.0)


func _enter(s: State) -> void:
	if crew >= 0 and s != State.HURT and s != State.DEAD:
		s = State.IDLE   # 벽에 묶여 있다
	if turns:
		if s == State.HURT and state == State.WINDUP:
			ember_t = EMBER
		cut = s == State.DEAD and (state == State.WINDUP or (state == State.HURT and ember_t > 0.0))
		if s != State.WINDUP and s != State.RECOVER and s != State.CHASE:
			lit_t = 0.0
	state = s
	if s != State.MOVE:
		veil = false
		if gone or not (move.get("away", []) as Array).is_empty():
			gone = false
			air = 0.0
	state_t = 0.0
	_path.clear()
	if s != State.WINDUP and s != State.RECOVER and not _base.is_empty():
		_reset_attack()
	_side_goal = Vector2.INF
	if s == State.DEAD:
		dead_t = 0.0
		alive = true   # 몸은 쓰러진 채 잠깐 남는다(화면이 dead_t로 사라짐을 그림)


## 맞지 않고 싸움을 그친다(사슬 감독이 쓰러져 풀려난 사람).
func drop_dead() -> void:
	_enter(State.DEAD)


## 사슬이 끊긴 사람이 싸움에서 멀어진다(나와 반대쪽 → 막히면 옆으로).
func _run_off(dt: float, w: World) -> void:
	speed_now = 0.0
	if dead_t < LOOSE_KNEEL:
		return
	if _flee == Vector2.INF:
		var away := pos - w.player.pos
		var a := away.angle() if away.length_squared() > 0.01 else facing
		var best := -1.0
		for k: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var p := w.nav.nearest_walkable(pos + Vector2.from_angle(a + k) * 26.0, 6.0)
			if p != Vector2.INF and p.distance_to(w.player.pos) > best and not w.nav.find_path(pos, p).is_empty():
				best = p.distance_to(w.player.pos)
				_flee = p
		if _flee == Vector2.INF:
			_flee = pos
	if pos.distance_to(_flee) > 0.6:
		_go_toward(_flee, run_speed, dt, w.nav)


func _go_toward(goal: Vector2, spd: float, dt: float, nav: NavGrid, w: World = null, look: bool = true) -> void:
	var target := goal
	if look:
		_los = nav.line_clear(pos, goal)
	if not _los:
		_repath -= dt
		# 한 칸에 길 찾기는 World가 정한 수까지만 — 무리가 한꺼번에 깨어도 한 프레임에 몰리지 않는다(차례는 다음 칸)
		if (_path.is_empty() or _repath <= 0.0) and (w == null or w.take_path()):
			_path = nav.find_path(pos, goal)
			_repath = REPATH if duty != "march" else REPATH_MARCH
		# 지난 꺾임점 버리기(g1.3.163): 가까이 왔고 '다음 점이 곧게 보일 때만'. 예전엔 0.3m 안이면 그냥 버려
		# 벽에 막힌 직선으로 가려다 제자리걸음했다(모든 지도 몹 약 5%, 성훈 님 「몹이 끼어 안 온다」).
		while _path.size() >= 2 and pos.distance_squared_to(_path[0]) < 0.36 and nav.line_clear(pos, _path[1]):
			_path.remove_at(0)
		if _path.size() == 1 and pos.distance_squared_to(_path[0]) < 0.01:
			_path.remove_at(0)
		if _path.is_empty():
			return
		target = _path[0]
	else:
		_path.clear()
	var d := target - pos
	var ln := d.length()
	if ln < 1e-4:
		return
	if slow_t > 0.0:
		spd *= 1.0 - slow_k
	spd *= haste
	# 몸 방향 먼저(g1.3.163 문워크): 가려는 쪽과 몸이 많이 어긋나면 돌면서 느리게 — 몸이 보는 쪽으로 걷는다
	_turn(d.angle(), dt, TURN_MOVE)
	var k := clampf(cos(angle_difference(facing, d.angle())), 0.2, 1.0)
	var step := minf(spd * k * dt, ln)
	var before := pos
	var nxt := pos + d / ln * step
	if nav.walkable(nxt):
		pos = nxt
	else:
		# 벽을 따라 미끄러지기(주인공 _slide와 같은 규칙) — 그래도 막히면 바로 길을 다시 찾는다
		var sx := pos + Vector2(nxt.x - pos.x, 0.0)
		var sy := pos + Vector2(0.0, nxt.y - pos.y)
		if nav.walkable(sx) and absf(nxt.x - pos.x) > 1e-4:
			pos = sx
		elif nav.walkable(sy) and absf(nxt.y - pos.y) > 1e-4:
			pos = sy
		_repath = minf(_repath, REPATH_BLOCKED if duty != "march" else 1.5)
		_look_tick = -100
	# 걷기 동작 빠르기 = 실제로 움직인 만큼(막혀 못 가면 서 있는 동작 — 제자리걸음 없음)
	speed_now = pos.distance_to(before) / maxf(dt, 1e-4)


## 둘러싸는 자리(g1.3.163, 성훈 님 12-21 「몹이 막히면 옆으로 돌아 자연스럽게 다가오게」): 상대에게 4.5m 안이면
## 같은 무리 몹이 내 앞길(상대 쪽 1.3m 폭)을 막고 있을 때 상대 둘레의 옆 자리(몹마다 정해진 쪽, 35~70°)를 노린다.
func _surround_goal(w: World, pl: Player, dist: float, look: bool = true) -> Vector2:
	if dist > 4.5:
		return _fan_goal(w, pl, dist) if turns else pl.pos
	var to_me := pos - pl.pos
	if to_me.length_squared() < 1e-4:
		return pl.pos
	if look:
		_crowd = _way_blocked(w, -to_me.normalized(), dist)
	if not _crowd:
		return pl.pos
	var side := 1.0 if id % 2 == 0 else -1.0
	var ang := deg_to_rad(35.0 + float(id % 3) * 17.0) * side
	var ring := pl.radius + radius + minf(reach, near_d) * 0.8
	var slot := pl.pos + to_me.normalized().rotated(ang) * ring
	if not w.nav.walkable(slot):
		slot = pl.pos + to_me.normalized().rotated(-ang) * ring
		if not w.nav.walkable(slot):
			return pl.pos
	return slot


## 멀리서 달려올 때 저마다 다른 쪽으로 벌어져 온다(g1.3.875). 모두가 한 점을 보고 뛰어 짐승 일곱이 한 덩이로 엉켜 따라왔다.
## 누가 어느 쪽으로 도는지는 번호로 정해져 있어 오다가 바뀌지 않는다. 짐승은 등 뒤까지, 사람은 옆까지.
func _fan_goal(w: World, pl: Player, dist: float) -> Vector2:
	var lane := fposmod(float(id) * 0.618034, 1.0) * 2.0 - 1.0
	var wide := fan * lane
	var ahead := pl.vel * minf(dist / maxf(run_speed, 1.0), 1.2) * absf(lane) if fan > 1.5 else Vector2.ZERO   # 바깥을 도는 짐승은 뛰는 앞을 가로막는다
	var slot := pl.pos + ahead + ((pos - pl.pos) / dist * 4.2).rotated(wide)
	return slot if w.nav.walkable(slot) and w.nav.line_clear(pos, slot) else pl.pos


## dir 쪽으로 dist만큼 가는 길에 같은 편 몸이 있나.
func _way_blocked(w: World, dir: Vector2, dist: float) -> bool:
	var far := dist + radius
	var pad := radius * 0.8
	for o in w.hash.query(pos + dir * dist * 0.5, dist * 0.5 + radius, 1.2):
		var rel := o.pos - pos
		var along := rel.dot(dir)
		if along > 0.0 and along < far and absf(rel.cross(dir)) < o.radius + pad \
				and o != self and (o as Enemy).state != State.DEAD:
			return true
	return false


## 몸을 돌린다. 도는 빠르기는 서서히 붙고, 다 돌 때쯤 서서히 풀린다(g1.3.403 — 전엔 처음부터 끝까지 같은 빠르기로 팽이처럼 돌았다).
func _turn(target_angle: float, dt: float, rate: float) -> void:
	if _clock - _spun > dt * 1.5:
		_spin = 0.0
	_spun = _clock
	var left := angle_difference(facing, target_angle)
	var want := clampf(left * SPIN_UP, -rate, rate)
	_spin = move_toward(_spin, want, rate * SPIN_UP * dt)
	var step := _spin * dt
	if absf(left) < 0.004 or (absf(step) >= absf(left) and step * left > 0.0):
		facing = wrapf(target_angle, -PI, PI)
	else:
		facing = wrapf(facing + step, -PI, PI)


func _knock(dt: float, nav: NavGrid) -> void:
	if knock_v.length_squared() > 0.0001:
		var step := knock_v * dt
		if nav.walkable(pos + step):
			pos += step
		knock_v *= exp(-KNOCK_DECAY * dt)
	else:
		knock_v = Vector2.ZERO


func _revive() -> void:
	hp = hp_max
	_enter(State.IDLE)
	knock_v = Vector2.ZERO
	teleport(home)


## 몸을 겹치지 않게 밀어냄(World가 공간 해시로 이웃을 골라 부른다).
func separate(other: Entity, strength: float) -> void:
	var d := pos - other.pos
	var min_d := radius + other.radius
	var l2 := d.length_squared()
	if l2 >= min_d * min_d or l2 < 1e-8:
		return
	var l := sqrt(l2)
	pos += d / l * (min_d - l) * strength   # 걷는 곳 검사는 World가 한다(밀린 자리가 벽이면 되돌림)


## 쓰러진 몸이 자리에 남는 시간(초).
func body_time() -> float:
	return LOOSE_TIME if loose else LAST_TIME if rank == "named" else 3.0
