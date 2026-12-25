class_name Player
extends Entity
## 플레이어 규칙. 1단계: 우클릭 이동(누르고 있기·클릭 한 번), 벽 돌아가기(길 찾기), 가속, 즉시 멈춤, 몸 돌리기.
## 2단계(g1.3.0): 좌클릭 3타 연속 베기(준비 → 타격 → 마무리, 마무리는 이동·대시로 끊김) · 적을 누르면 다가가 벰 ·
## 대시(Space, 무적 시간) · 입력 기억 0.3초 · 체력·자연 회복·룬빛 · 쓰러짐 → 귀환 지점에서 일어남.
## 수치는 balance.json의 player·controls·world·dash·combo에서 시작할 때 한 번 읽는다.
## 타격 판정(누가 맞나)은 World가 한다: 타격 순간이면 strike(지금 타 번호, 0부터)가 0 이상.

const AFTER_T := 2.0   ## 버팀·되받음 장비 룬이 이어지는 시간(초) — 시트 04 「장비_룬줄」
var speed: float
var accel_tau: float
var turn_rate: float      ## 라디안/초. 반 바퀴(π)를 turn_time에 돈다.
var arrive_dist: float
var corner_look: float   ## 꺾임점 앞 이만큼부터 다음 길을 보며 둥글게 돈다(g1.3.113)
var slide_reach: float   ## 벽 쪽으로 누르고 막혔을 때 커서 둘레 이 안의 걸을 곳으로 미끄러짐
var slide_detour: float
const HOLD_DEAD := 0.45  ## 누르고 끌 때 커서가 몸에서 이 안이면 따라가지 않음
var hold_repath: float
var snap: float
var hp: float
var hp_max: float
var regen: float
var regen_pct: float = 0.0      ## 초당 최대 생명 대비 회복(g1.3.101)
var rune_regen: float = 0.0     ## 초당 룬빛 회복(g1.3.101)
var regen_bonus: float = 0.0    ## 장비·성장이 더하는 초당 생명(아이템 옵션 '생명 재생' 자리)
var rune_regen_bonus: float = 0.0   ## 장비·성장이 더하는 초당 룬빛(아이템 옵션 '룬빛 재생' 자리)
var calm_time: float = 5.0      ## 이만큼 맞지도 때리지도 않으면 '싸움 밖'
var calm_mul: float = 1.0       ## 싸움 밖 회복 배수
var since_fight: float = 99.0   ## 마지막으로 맞거나 때린 뒤 지난 시간
var regen_blocked := false      ## 작은 심연 잠식이 가득하면 생명이 저절로 차지 않는다(World._tick_dark가 켬)
var base_dmg: float
var crit: float
var crit_mul: float
var rune: float
var rune_spent := 0.0           ## 지금까지 기술에 쓴 룬빛(타오름이 읽는다)
var ult_n := 0                  ## 지금까지 쓴 궁극기 수
var rune_max: float

enum Act { FREE, ATTACK, DASH, DOWN, SKILL }
var act: Act = Act.FREE
var act_t: float = 0.0          ## 지금 행동으로 들어온 뒤 지난 시간
var act_dt: float = 0.0         ## 이번 틱에 act_t가 흐른 양(스킬 빨라짐이면 dt보다 큼, g1.3.194)
var combo_i: int = 0            ## 지금(또는 마지막) 타 번호
var combo_hits: Array = []      ## balance combo.hits
var chain_window: float = 0.5
var approach: float = 0.85
var buffer: float = 0.3
var strike: int = -1            ## 이번 칸이 타격 순간이면 타 번호(World가 판정 후 -1로)
var swing_dir := Vector2.RIGHT  ## 이번 타가 향하는 쪽
var step_on := false            ## 이번 타에 앞으로 내딛나(타 처음에 정함 — 보기가 내딛는 동작을 고름, g1.3.275)
var _since_combo: float = 99.0  ## 마지막 타가 끝난 뒤 지난 시간
var _attack_buf: float = -1.0   ## 기억해 둔 공격 입력 남은 시간
var _dash_buf: float = -1.0
var attack_target: int = -1     ## 다가가서 벨 적 id(-1 = 없음)
var _press_target := -1   ## 좌클릭을 누른 순간 커서 아래 적(g1.3.193 — 끄는 동안 지나간 적에게는 안 걸어감)
var dash_dist: float
var dash_time: float
var dash_iframe: float
var dash_cd: float
var dash_cd_t: float = 0.0
## 대시 빠르기 곡선 세기(0 = 같은 빠르기, 0.6 = 처음 1.6배 → 끝 0.4배, g1.3.217)
const DASH_EASE_K := 0.6
var dash_dir := Vector2.RIGHT
var iframe_t: float = 0.0       ## 남은 무적 시간
var undying_t: float = 0.0      ## 고유 「이름을 건 자의 숨」(g1.3.222): 생명 1로 버티는 남은 시간
var undying_cd: float = 0.0     ## 다시 버틸 수 있기까지
var undying_leech: float = 0.0  ## 버티는 동안 준 피해 → 생명 비율(UniqueProcs가 채움)
var undying_n: int = 0          ## 버틴 수(UniqueProcs가 사건으로 알림)
var undying_id := ""
var drink_n: int = 0            ## 마신 수(고유 「늦불 마을의 마지막 등심」)
var skill_end_n: int = 0        ## 끝난 기술 수 · 마지막으로 끝난 기술 id(고유 「불씨 왕관」)
var skill_end_id := ""
var _kill_t: float = 0.0         ## 「처치 시 생명력 회복」을 1초씩 세는 시계
var _kill_healed: float = 0.0    ## 이번 1초에 처치로 회복한 생명력
var brace_t: float = 0.0        ## 장비 「버팀」: 맞은 뒤 받는 피해가 줄어드는 남은 시간(g1.3.209)
var riposte_t: float = 0.0      ## 장비 「되받음」: 회피 뒤 주는 피해가 느는 남은 시간
## 숨등(g1.3.274, 옛 빛 플라스크): 생명의 빛을 담는 등. 개수가 아니라 이어진 빛 하나 — 값은 balance.json flask.
## 1을 누르면 한 번 붓는 양(sip)까지, 모자라면 있는 만큼 부어 그만큼 낫는다. 처치·보스가 흘린 빛·시간으로 차고, 등불을 켤 때마다 담는 양이 는다.
var light: float = 0.0
var light_cap: float = 100.0
var light_sip: float = 25.0
var flask_heal: float = 0.0     ## 한 번 가득 부었을 때 최대 체력 대비
var flask_time: float = 1.0
var pour_n: int = 0             ## 부은 횟수(화면·소리가 순간을 알아봄)
var pour_wait: float = 0.0
var pour_amount: float = 1.0    ## 마지막에 부은 양(한 번 가득 대비)
var dry_n: int = 0              ## 빛이 모자라 못 부은 횟수(빈 소리)
var boon_t: float = 0.0         ## 부은 뒤 직업마다 다른 덤이 남은 시간
var boon: Dictionary = {}
var lamps_lit: int = 0
var _light_cfg: Dictionary = {}
var pour_hurt_t: float = 0.0    ## 유물 심지 「붓는 동안 받는 피해 +」가 남은 초(growth.lamp("pour_hurt"))
var lamp_push_n: int = 0        ## 심지 「부을 때 둘레 적 밀침」 한 횟수(화면·소리)
## 온전히 부을 수 있는 횟수(봇·소리용, 화면에는 숫자로 안 나옴).
var flask_charges: int:
	get:
		return floori((light + 0.001) / light_sip)
var _heal_left: float = 0.0     ## 퍼져서 들어올 회복량(체력)
var _heal_rate: float = 0.0
var down_t: float = 0.0         ## 쓰러진 뒤 지난 시간
## 불씨(g1.3.114, 파수꾼 장치 — 직업 기준서 v2 4장): 평타·스킬이 맞히면 1씩(최대 ember_max). 무거운 기술(burn)이 다 태워
## 하나에 +ember_dmg 피해, 가진 동안 받는 피해 −ember_guard씩, 빛 반경 +(화면). 싸움을 멈추면 decay_wait초 뒤 decay초마다 하나씩 꺼짐.
var embers: int = 0
var ember_max: int = 0             ## 0 = 이 직업은 불씨 없음
var ember_dmg: float = 0.12
var ember_guard: float = 0.03
var ember_decay_wait: float = 6.0
var ember_decay: float = 1.5
var _run_shoot: Dictionary = {}     ## 달리며 쏘기(길잡이 combo.run_shoot)
var _ember_idle: float = 0.0
var ember_reach_k: float = 0.0      ## 가진 불씨 하나마다 평타와 기술이 넓어지는 몫(embers.reach) — 칼끝의 불길이 길어짐
var device_speed: float = 0.0       ## 직업 장치가 더하는 걸음(길잡이 이어 쫓기) — World가 틱마다 넣음
var device_hurt: float = 1.0        ## 직업 장치가 곱하는 받는 피해(파수꾼 불 고리 뒤) — World가 틱마다 넣음
var burn_k: float = 1.0            ## 지금 스킬이 태운 불씨 배수(스킬이 끝나면 1)
var cursor := Vector2.ZERO   ## 이번 장면의 커서 자리(광휘의 비 빛기둥이 따라감 — g1.3.297)
var charge_t: float = 0.0          ## 더 당긴 초(매눈 b 끝까지 당긴 활 — def.charge, 다음 쓰기에 0)
var burned: int = 0                ## 지금 스킬이 태운 불씨 수(화면 연출)
var burn_n: int = 0                 ## 불씨를 태운 횟수(고유 「성문을 멘 어깨」가 알아봄)
var guard_hits: int = 0            ## 잿빛 방벽 동안 버틴 수
## 검과 방패(12-23 새 무기, 연출 전): 막은 뒤 지난 초 · 무기의 「막은 직후」 규칙(kits.<무기>.after_block {window, k}) — 막은 뒤
## window초 안에 쓰는 몸 기술은 불씨를 다 태워 피해 k배. 꺾어 달리기(삼연 돌파 zig)가 지나온 꺾인 자리들.
var block_t: float = 99.0
var _after_block: Dictionary = {}
var zig_pts: Array = []
## 꺾어 달리는 동안(zig 마디 안) — 몸이 적을 밀지 않고 꿰뚫고 지나감(곧은 돌파가 첫 적을 27m 떠밀고 가던 것, 12-23 g1.3.330)
var zig_on: bool = false
var ghost_on: bool = false   ## 몸을 감추고 스쳐 지나가는 돌진(dash_ghost — 쌍도끼 쏜살) 동안 적 몸을 꿰뚫고 지나감
var trail_t: float = 0.0           ## 잿불 회오리 자국 다음까지
## 양손도끼(12-23 새 무기, 연출 전): 무기의 「불씨만큼 넓어짐」(kits.<무기>.ember_area {k}) — 쓰는 순간 가진 불씨 하나마다
## 이 기술의 판정 크기 +k배(World._resolve_skill_strike가 읽음). 박자 누르기(천둥의 삼박 def.beat {from, to, k}) — from~to초에
## 다시 누르면 beat_ok(beat 표시 판정이 k배), from 전에 누르면 놓침(beat_miss — 마구 누르기 막음).
var _ember_area: Dictionary = {}
## 쌍도끼(12-23 g1.3.334): 무기의 「불씨를 태우지 않고 쥐고 있을수록 손이 빨라진다」(kits.da.ember_speed {k}) — 가진 불씨 하나마다 평타 빠르기 +k.
## 무아지경(trance_t초): 재사용 대기가 trance_cd배로 빨리 돌고, 다른 기술의 판정을 잔상이 trance_echo배로 한 번 더(World).
var _ember_speed: Dictionary = {}
var trance_t: float = 0.0
var trance_cd: float = 1.0
var trance_echo: float = 0.0
var trance_key: StringName = &""
var trance_n: int = 1            ## 무아지경 잔상 수(a 넘치는 신명 = 2)
var trance_ext: float = 0.0       ## 쓰러뜨릴 때마다 길어지는 초(b2)
var trance_ext_max: float = 0.0
var trance_ext_sum: float = 0.0
var trance_trail: Dictionary = {} ## 움직인 길마다 칼바람(a2) {every m, r, time, tick, mul}
var turn_n: int = 0               ## 야성 해방 a2: 이 쓰기에서 쓰러뜨려 방향을 튼 수
var drum_k: float = 0.0   ## 광란의 장단: 울림이 쌓여 빨라진 평타(drum_t초 동안)
var drum_t: float = 0.0
var area_k: float = 1.0
var beat_ok := false
var beat_miss := false

## 성장(5단계 성장 v2): 레벨·경험치·단련 점·칸 열림·그릇 룬·도감·빛 조각은 Growth가 가진다(저장 단위).
## 직업 기본 수치(_hp_base 등)는 1레벨 값이고, refresh_stats가 레벨 능력치를 얹어 hp_max·rune_max·crit을 다시 정한다.
var growth: Growth
var _hp_base := 100.0
var _rune_base := 100.0
var _crit_base := 0.0
var _speed_base := 5.0
var level: int:
	get:
		return growth.level
var xp: float:
	get:
		return growth.xp
	set(v):
		growth.xp = v
## 가진 룬 글자 id(룬 문자 기준서 v3 — 직업 스레드와 맞춘 이름)
var known_glyphs: Array:
	get:
		return growth.glyphs
## 임시 스킬(g1.3.41, balance skills): Q·W·E·R·F. 룬빛을 써서 쓰고 재사용 대기가 있다. 판정은 World._resolve_skill_strike.
const SKILL_KEYS: Array[StringName] = [&"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult"]
var skills: Dictionary = {}         ## 키 → 정의(고대 유물 고유 룬이 고친 것 — apply_gear)
var _skills_src: Dictionary = {}    ## 키 → balance 원본 정의
var _crit_mul_base := 1.5
var skill_cd: Dictionary = {}       ## 키 → 남은 재사용 대기(초)
var skill_key: StringName = &""     ## 지금(또는 마지막) 쓴 스킬 칸
var skill_id: StringName = &""      ## 그 칸에 끼워 있던 기술 id(g1.3.178 — 화면 연출·동작은 이것으로 고른다)
var _data: GameData
var skill_dir := Vector2.RIGHT
var skill_from := Vector2.ZERO      ## 쓰기 시작한 자리(돌진의 지나온 길·도약 출발점)
var skill_to := Vector2.ZERO        ## 도약 내려찍기의 내릴 자리
var skill_cursor := Vector2.ZERO   ## 쓴 순간의 커서 자리(사거리로 안 자름) — 머무는 탄이 멈출 곳
var skill_spot := Vector2.ZERO   ## 쓴 순간의 커서 자리(def.spot m까지) — 몸이 물러나도 판정은 그 자리(역천 강하 살비, g1.3.351)
var meet_k := 1.0                  ## 쌍익 투척: 도끼가 만나는 자리 = 커서 거리(def.meet {ref, min, max}) ÷ ref — 판정의 meet 칸이 앞 칸을 곱함
var skill_tick_n: int = 0           ## 도는 기술(회오리)의 지난 판정 수
var skill_strike: int = -1          ## 이번 칸이 판정 순간이면 판정 번호(World가 판정 후 -1로)
var skill_strike_more: Array[int] = []   ## 같은 칸에 겹친 판정(같은 t의 판정이 둘 이상 — 예전엔 마지막 것만 나갔다, 대일몰 본 폭발이 빠짐)
var cast_n: int = 0                 ## 스킬을 쓴 횟수(g1.3.195 — World가 새로 쓴 것을 알아채 한 번 쓰기 기록을 새로 함)
var cast_hits: int = 0              ## 이번에 쓴 스킬이 맞힌 수(World가 셈) — 늘어남(소나기 b2·도리깨 b2)이 읽음
var cast_kills: int = 0             ## 이번에 쓴 스킬로 쓰러뜨린 수(SkillMods가 셈) — extend.on = kill(꺼지지 않는 방아쇠)이 읽음
var skill_ext: float = 0.0          ## 맞힌 만큼 늘어난 스킬 시간(초, def.extend)
var cast_still := false             ## 서서 쏨(움직이지 않던 채로 씀 — 매눈 b 숨은 급소가 빨리 당김)
var cast_recast := false            ## 이번 쓰기가 다시 쓰기(치달음 b·b2)인가
var cast_final := false             ## 다시 쓰기의 마지막(치달음 b2 = 뛰어올라 내리찍기)
var recast_n: Dictionary = {}       ## 칸 → 남은 다시 쓰기 수(def.recast)
var recast_t: Dictionary = {}       ## 칸 → 다시 쓰기 남은 시간(초). 0이 되면 재사용 대기가 시작
var _recast_cd: Dictionary = {}     ## 칸 → 다시 쓰기가 끝나면 걸 재사용 대기
var _recast_base: Dictionary = {}   ## 칸 → 마지막 다시 쓰기 동안 바꿔 낀 정의의 원래 것
var haste_k: float = 0.0            ## 바람길 위 빨라짐(돌개 a2, World가 칸마다 채움)
var spree_t: float = 0.0            ## 휩쓰는 기세(패시브 힘 28 가) 남은 초 — PassiveTree가 켬
var spree_k: float = 0.0
var spree_cd: float = 0.0
var variety_n := 0                   ## 번갈아 쓰기(패시브 지능 9 가): 서로 다른 기술을 이어 쓴 수(같은 기술·t초 넘음 = 0)
var variety_t: float = 0.0           ## 다음 기술까지 남은 이음 시간
var _variety_last: StringName = &""
var twin_count := 0                  ## 세 번째는 두 번(지능 40 가): 맺음 기술을 뺀 기술 쓴 수
var twin_now := false                ## 이번 기술이 두 번 나가는가(World가 판정마다 늦은 한 번을 더 검)
var refill_n := 0                    ## 채우는 손(지능 4 나): 룬빛을 배로 채울 남은 평타 수
var w_blood_n := 0                   ## 생명으로 쓴 기술 수(시험·봇)
var full_cast := {}                  ## 넘치는 룬빛(지능 9 나): 기술 칸 → 마지막으로 누를 때 룬빛이 가득했나
var after_dodge_t := 0.0             ## 가벼운 발(민첩 4 나): 회피 뒤 빨라짐 남은 초
var dash_spare := 0                  ## 두 번째 회피(민첩 18 가): 지금 회피 말고 모아 둔 회피 수(0 ~ n−1)
var _dash_refill := 0.0              ## 모아 둘 회피가 차기까지 남은 초(지금 회피가 준비된 뒤에만 흐름 — 대기는 하나씩 참)
var _dash_cut_sum := 0.0             ## 이어 달리기(민첩 9 가): 지금 차는 대기에서 이미 줄인 초
var free_t := {}                     ## 멈추지 않는 칼(민첩 40 가): 칸 → 룬빛 없이 쓸 수 있는 남은 초
var cast_free := false               ## 이번 기술을 룬빛 없이 썼나(그 기술은 멈추지 않는 칼을 다시 안 켬)
var hit_taken_n := 0                 ## 맞은 수(패시브 되미는 힘이 새 맞음을 알아봄)
var tree_near := 0                   ## 둘러싸여도(체력 9 나): 4m 안 적 수(PassiveTree가 0.25초마다 셈)
var cheat_cd := 0.0                  ## 꺼지지 않는 숨(체력 40 가): 다시 켜지기까지 초
var cheat_n := 0                     ## 꺼지지 않는 숨이 켜진 수
const TRIG_EPS := 1e-6   ## 판정 시각 견줌 여유(g1.3.347 — 1/60초 눈금 오차로 0.25초 판정이 빠지던 것)
## 쌍석궁(12-23): run_age = 마지막으로 달린(빠르기 1m/s 넘게 움직인) 뒤 지난 초 — 달리며 맞히면 표식이 번짐(kits.hx.mark_spread) ·
## 바람이 자람(줄달음). wind_blink = 줄달음 셋째 단계 동안 회피가 짧은 번개 이동. press_age = 칸마다 마지막으로 누른 뒤 지난 초
## (미친바람: 떨어지는 석궁을 받는 순간 누르면 두 발이 터짐).
var run_age: float = 99.0
var wind_blink := false
var _dash_is_blink := false
var press_age: Dictionary = {}
var spin_end_done := false          ## 도는 기술 끝 내리찍기를 했나(회리 b2)
var skill_fail: StringName = &""    ## 마지막으로 룬빛이 모자라 못 쓴 스킬
var skill_fail_n: int = 0           ## 못 쓴 횟수(화면이 바뀐 것을 보고 칸을 번쩍 — 한 프레임에 칸이 여러 번 돌아도 안 놓침)
var _skill_buf: float = -1.0
var _skill_buf_key: StringName = &""
var buff_t: float = 0.0             ## 남은 강화 시간(전쟁 함성)
var buff_dmg: float = 0.0
var buff_speed: float = 0.0
var snare_t: float = 0.0            ## 그물에 걸린 남은 시간(징발군 포획병, g1.3.434): 걸음이 SNARE_K배, 회피로 벗는다
var hurt_flash: float = 99.0    ## 맞은 뒤 지난 시간(화면 연출용)
## 직업(g1.3.113, 직업 3종 기준서): 무기 · 대시 방식(점멸) · 등불막(마법사 마력 보호막)
var class_id: String = "berserker"
var weapon: String = "greatsword"
var dash_blink := false         ## 점멸: 대시가 순간이동(마법사)
var dash_n: int = 0             ## 지금까지 한 대시 수(World가 새 대시를 알아봄 — 덫 룬·서린 발자국 룬)
var dash_from := Vector2.ZERO   ## 마지막 대시를 시작한 자리
var ward: float = 0.0           ## 등불막 남은 양(체력보다 먼저 깎임)
var ward_max: float = 0.0
var ward_delay: float = 6.0
var ward_rate: float = 0.12     ## 초당 최대치 대비
var ward_k: float = 1.0         ## 차는 배수(등불 결계 안 — World가 매 칸 정함)
var _ward_wait: float = 0.0     ## 맞은 뒤 다시 차기 시작할 때까지 남은 시간
var ward_broke_n: int = 0       ## 등불막이 깨진 수(화면 연출)
var _ward_frac: float = 0.0
var use_anim: String = ""       ## 상호작용 손 쓰는 중 몸 동작(g1.3.126, Interacts가 정함 — 화면만 읽음)

var nav: NavGrid
var vel: Vector2 = Vector2.ZERO
var cur_speed: float = 0.0
## 따라갈 점들(마지막 = 목적지). 비면 멈춤.
var path := PackedVector2Array()
var _chase_at := Vector2.INF   ## 쫓는 길을 마지막으로 찾을 때 적이 선 자리
var _repath_cd: float = 0.0
## 바쁠 때(평타·기술·회피·맞아 묶임) 누른 이동을 기억해 두었다가 몸이 풀리면 그리로 간다(g1.3.544).
## 예전엔 누른 채로 있지 않으면 그 누름이 사라졌다 — 톡 누른 것의 절반 넘게, 만월 강림 같은 긴 기술에서는 전부.
var _late_goal := Vector2.INF
var _late_t := 0.0
const LATE_T := 1.6       ## 손을 뗀 뒤 이만큼 기억한다(가장 긴 기술이 풀리는 데 걸리는 시간)
var _move_last := false   ## 두 단추를 함께 쥐었을 때 나중에 누른 쪽이 이동인가
const STILL_T := 3.0
## 맞아 몸이 묶임(g1.3.390, 기획서 스레드 12-23 답): 보통 맞음은 안 멈춤(윗몸만 움찔 — 화면) · 비틀거림 = 정예 이상이 최대 생명
## frac(15%)를 넘게 친 한 방에 time(0.4)초 · 넘어짐 = 보스·네임드의 표시된 찍기·돌진(fx slam·rush·cart)에 누웠다 일어남,
## 누운 동안과 뒤 again(10)초는 다시 안 넘어짐, 누운 채 대시를 누르면 커서 쪽으로 구르며 일어남(로스트아크 기상). 값 = balance player.hurt.
var held_t: float = 0.0          ## 남은 묶인 시간(0이면 자유)
var held_kind: String = ""       ## "stagger" | "knock"(넘어져 누움) | "rise"(일어나는 중, 무적)
var held_age: float = 0.0
var knock_safe_t: float = 0.0    ## 남은 다시 안 넘어지는 시간
var stagger_safe_t: float = 0.0
var last_hit: float = 0.0        ## 마지막으로 받은 피해(줄인 뒤 — 비틀거림 문턱을 잼)
var stagger_n: int = 0
var knock_n: int = 0
var rise_roll_n: int = 0
var _hurt_cfg: Dictionary = {}
var _still_t: float = 0.0        ## 아무것도 안 하고 서 있은 시간(맞는 동안에도 흐름)
var _approach_best: float = INF   ## 다가가는 동안 가장 가까웠던 틈
var _approach_stall: float = 0.0   ## 그 뒤로 더 못 가까워진 시간
const APPROACH_STALL := 0.3
var _approach_pos := Vector2.INF
var _last_goal := Vector2.INF

## 측정용(봇·시험)
var walked: float = 0.0
var path_searches: int = 0


func _init(data: GameData) -> void:
	var p := data.section("player")
	var c := data.section("controls")
	class_id = data.class_id
	weapon = str(data.kit().get("kind", data.class_info().get("weapon", "greatsword")))
	radius = float(p["radius"])
	speed = float(p["speed"]) * float(data.kit().get("speed_k", 1.0))   # 무기 걷는 빠르기 배율(시트 무기)
	_speed_base = speed
	_hp_base = float(p["hp"])
	hp_max = _hp_base
	hp = hp_max
	accel_tau = float(c["accel_tau"])
	arrive_dist = float(c["arrive_dist"])
	hold_repath = float(c["hold_repath"])
	corner_look = float(c.get("corner_look", 0.0))
	slide_reach = float(c.get("slide_reach", 0.0))
	slide_detour = float(c.get("slide_detour", 2.5))
	snap = data.num("world.snap")
	var turn_time := float(c["turn_time"])
	turn_rate = PI / turn_time if turn_time > 0.0 else INF
	regen = float(p["regen"])
	regen_pct = float(p.get("regen_pct", 0.0))
	rune_regen = float(p.get("rune_regen", 0.0))
	calm_time = float(p.get("calm_time", 5.0))
	calm_mul = float(p.get("calm_mul", 1.0))
	base_dmg = float(p.get("dmg", 20.0))
	_crit_base = float(p.get("crit", 0.0))
	crit = _crit_base
	crit_mul = float(p.get("crit_mul", 1.5))
	_crit_mul_base = crit_mul
	_rune_base = float(p.get("rune_max", 100.0))
	rune_max = _rune_base
	rune = float(p.get("rune_start", 0.0))
	buffer = float(c.get("buffer", 0.3))
	var cb := data.section("combo")
	combo_hits = cb["hits"]
	chain_window = float(cb["chain_window"])
	approach = float(cb["approach"])
	var em: Dictionary = data.section("embers") if data.class_info().has("embers") else {}
	if not em.is_empty():
		ember_max = int(em["max"])
		ember_dmg = float(em["dmg"])
		ember_guard = float(em["guard"])
		ember_decay_wait = float(em["decay_wait"])
		ember_decay = float(em["decay"])
		ember_reach_k = float(em.get("reach", 0.0))
	var d := data.section("dash")
	dash_dist = float(d["dist"])
	dash_time = float(d["time"])
	dash_iframe = float(d["iframe"])
	dash_cd = float(d["cd"])
	dash_blink = bool(d.get("blink", false))
	if (data.class_info() as Dictionary).has("ward"):
		var wd := data.section("ward")
		_ward_frac = float(wd.get("frac", 0.5))
		ward_max = hp_max * _ward_frac
		ward = ward_max
		ward_delay = float(wd.get("delay", 6.0))
		ward_rate = float(wd.get("rate", 0.12))
	var f := data.section("flask")
	_light_cfg = f
	light_cap = float(f.get("cap", 100))
	light = light_cap
	light_sip = float(f.get("sip", 25))
	boon = (f.get("boon", {}) as Dictionary).get(class_id, {})
	flask_heal = float(f.get("heal", 0.4))
	flask_time = float(f.get("time", 1.0))
	Gear.use_opt10(data.balance.get("gear", {}) as Dictionary)
	growth = Growth.new(data.balance.get("growth", {}) as Dictionary, class_id)
	growth.gear_cfg = data.balance.get("gear", {})
	growth.tree_cfg = data.balance.get("passive", {})
	growth.lantern.cfg = data.balance.get("lantern", {})
	_data = data
	_hurt_cfg = (data.balance.get("player", {}) as Dictionary).get("hurt", {})
	_after_block = data.kit().get("after_block", {})
	_run_shoot = data.section("combo").get("run_shoot", {})
	_ember_area = data.kit().get("ember_area", {})
	_ember_speed = data.kit().get("ember_speed", {})
	growth.art_weapon = data.art_weapons(class_id)
	growth.set_default_slots(data.loadout(class_id))
	rebuild_skills()
	refresh_stats(true)


var _rune_gear: Array = []   ## 건 룬마다 장비 룬 피해 배(바뀌었는지 보는 데만)


## 레벨 능력치를 직업 기본 수치에 얹는다(생명의 빛 · 룬빛 최대 · 치명). full = 체력·룬빛 비율 대신 가득 채움.
func refresh_stats(full: bool = false) -> void:
	var hp_frac := hp / hp_max if hp_max > 0.0 else 1.0
	hp_max = _hp_base * growth.life_k() * (1.0 + growth.oath("hp") + growth.gear("hp_pct") + growth.tree_stat("hp")) + growth.gear("hp")
	rune_max = _rune_base + growth.rune_bonus() + growth.oath("rune") + growth.gear("rune") + growth.tree_stat("rune")
	crit = Gear.capped("crit", _crit_base + growth.crit_bonus() + growth.oath("crit") + growth.gear("crit") + growth.tree_stat("crit") \
		+ float(growth.tree_node("agi.arc1").get("crit", 0.0)))
	crit_mul = Gear.capped("crit_mul", _crit_mul_base + growth.gear("crit_mul"))
	speed = _speed_base * (1.0 + Gear.capped("speed", growth.oath("speed") + growth.gear("speed")))
	var rg := growth.lantern.rune_gear()
	if rg != _rune_gear and not _skills_src.is_empty():   # 룬 피해 옵션이 바뀜: 건 룬의 피해가 기술 정의에 들어 있어 다시 짓는다
		_rune_gear = rg
		rebuild_skills()
	else:
		_rune_gear = rg
		apply_gear()
	refresh_light_cap()
	ward_max = hp_max * _ward_frac
	if full:
		hp = hp_max
		ward = ward_max
	else:
		hp = clampf(hp_max * hp_frac, 0.0, hp_max)
		ward = minf(ward, ward_max)
	rune = minf(rune, rune_max)


## 패시브 나무 지능 길의 기술 넓이(1점마다 +0.5%). 장비 「넓힘」과 더해 끝 passive.area_cap(시트 10 넓이 끝 +60%).
func tree_area() -> float:
	var cap := float(growth.tree_cfg.get("area_cap", 0.6))
	return clampf(growth.tree_stat("area"), 0.0, maxf(cap - growth.gear("area"), 0.0))


## 나무를 고친 뒤(점 찍기·큰 칸 고르기·되돌리기·무기 바꾸기): 능력치와 기술 넓이를 다시 셈.
func tree_changed() -> void:
	refresh_stats()


## 고대 유물 고유 룬을 기술 정의에 얹는다(원본에서 다시 — 끼우고 뺄 때마다).
func apply_gear() -> void:
	var mods := growth.gear_mods()
	var area := growth.gear("area") + tree_area()   # 장비 「넓힘」·지능 길: 기술 넓이(반지름·폭) × (1 + area)
	for k: StringName in _skills_src:
		var src: Dictionary = _skills_src[k]
		var mine: Array = mods.filter(func(m: Dictionary) -> bool:   # 고유 룬은 기술 id로(어느 칸에 끼워도)
			return Gear.mod_hits(m, str(k), src) or str(m.get("skill", "")) == str(growth.skill_slots.get(str(k), "-")))
		skills[k] = Gear.apply_mods(_skills_src[k], mine)
		if area > 0.0:
			if is_same(skills[k], src):   # 고유 룬이 없으면 apply_mods가 원본을 그대로 돌려줌 → 원본을 넓히면 apply_gear마다 거듭 곱해짐(g1.3.380)
				skills[k] = src.duplicate(true)
			Gear.scale_area(skills[k], 1.0 + area)


## 이 기술을 지금 쓸 수 있나(성장: 칸이 열렸고 배웠나). 정의가 없으면 false.
func skill_usable(k: StringName) -> bool:
	return skills.has(k) and growth.can_use(k, skills[k])


var has_target: bool:
	get:
		return not path.is_empty()


var move_target: Vector2:
	get:
		return path[path.size() - 1] if not path.is_empty() else pos


func place(p: Vector2) -> void:
	teleport(p)
	stop()


## 그 자리를 바라본다(상호작용 손 쓰기 시작 — 돌리는 동작 없이 바로).
func face_to(p: Vector2) -> void:
	var d := p - pos
	if d.length_squared() > 1e-4:
		facing = d.angle()


const SNARE_K := 0.4
var mire_t: float = 0.0             ## 젖은 자리·이끼를 밟아 발이 무거운 남은 시간(g1.3.642): 걸음이 mire_k만큼 느리다
var mire_k: float = 0.0

func snare(t: float) -> void:
	snare_t = maxf(snare_t, t * tenacity_k())


## 발이 무거워진다: k = 느려지는 몫, t초. 자리를 벗어나면 곧 풀린다.
func mire(k: float, t: float) -> void:
	mire_k = maxf(mire_k if mire_t > 0.0 else 0.0, clampf(k, 0.0, 0.6))
	mire_t = maxf(mire_t, t * tenacity_k())


## 그물과 젖은 자리가 걸음에 거는 배수.
func _drag_k() -> float:
	return (SNARE_K if snare_t > 0.0 else 1.0) * (1.0 - mire_k if mire_t > 0.0 else 1.0)


func stop() -> void:
	path.clear()
	vel = Vector2.ZERO
	cur_speed = 0.0
	_last_goal = Vector2.INF
	_late_t = 0.0


## w: 적 위치를 묻는 데만 쓴다(다가가서 벨 적). 판정은 World.
func tick(cmd: PlayerCmd, dt: float, w: World = null) -> void:
	_repath_cd -= dt
	snare_t = maxf(snare_t - dt, 0.0)
	mire_t = maxf(mire_t - dt, 0.0)
	cursor = cmd.cursor
	if shove.length_squared() > 0.04:   # 떠밀림(보스 떠밀기, g1.3.241): 미끄러지며 잦아든다
		_slide(shove * dt)
		shove *= exp(-SHOVE_K * dt)
	act_dt = dt * skill_speed() if act == Act.SKILL else dt   # 빨라짐(룬 변형 quick·진화 speed): 스킬 동작 시간이 빨리 흐름
	if act == Act.ATTACK:
		act_dt = dt * attack_speed()   # 쌍도끼: 쥔 불씨만큼 평타가 빨라짐
	act_t += act_dt
	_since_combo += dt
	strike = -1
	skill_strike = -1
	skill_strike_more.clear()
	drum_t = maxf(drum_t - dt, 0.0)
	var cd_dt := dt
	if trance_t > 0.0:   # 무아지경: 대기가 빨리 돎
		trance_t = maxf(trance_t - dt, 0.0)
		cd_dt = dt * trance_cd
	for k: StringName in skill_cd:
		skill_cd[k] = maxf(float(skill_cd[k]) - cd_dt * (1.0 + (spree_cd if spree_t > 0.0 else 0.0)), 0.0)   # 휩쓰는 기세: 켜진 동안 쉬는 시간도 빨리 돎
	_tick_recast(dt)
	buff_t = maxf(buff_t - dt, 0.0)
	if act != Act.ATTACK:   # 평타를 휘두르는 동안 누른 기술은 휘두름이 끝날 때까지 기억(내려찍기 0.55초 앞쪽에서 누르면 기억이 먼저 끝나 사라졌다, g1.3.544)
		_skill_buf -= dt
	dash_cd_t = maxf(dash_cd_t - dt, 0.0)
	_tick_dash_spare(dt)
	cheat_cd = maxf(cheat_cd - dt, 0.0)
	after_dodge_t = maxf(after_dodge_t - dt, 0.0)
	for k: StringName in free_t.keys():
		free_t[k] = float(free_t[k]) - dt
		if float(free_t[k]) <= 0.0:
			free_t.erase(k)
	iframe_t = maxf(iframe_t - dt, 0.0)
	knock_safe_t = maxf(knock_safe_t - dt, 0.0)
	stagger_safe_t = maxf(stagger_safe_t - dt, 0.0)
	run_age = 0.0 if vel.length_squared() > 1.0 else run_age + dt   # 앞 장면에 달렸나(석궁 표식 번짐·줄달음)
	brace_t = maxf(brace_t - dt, 0.0)
	_kill_t += dt
	if _kill_t >= 1.0:
		_kill_t = 0.0
		_kill_healed = 0.0
	undying_t = maxf(undying_t - dt, 0.0)
	undying_cd = maxf(undying_cd - dt, 0.0)
	riposte_t = maxf(riposte_t - dt, 0.0)
	hurt_flash += dt
	_attack_buf -= dt
	_dash_buf -= dt
	if act == Act.DOWN:
		down_t += dt
		return
	since_fight += dt
	block_t += dt
	_still_t = 0.0 if act != Act.FREE or cur_speed > 0.2 else _still_t + dt
	if act == Act.ATTACK or act == Act.SKILL:
		since_fight = 0.0
	if embers > 0:   # 불씨가 식음: 싸움을 멈추면 잠시 뒤 하나씩
		_ember_idle += dt
		if _ember_idle >= ember_decay_wait + ember_decay:
			_ember_idle = ember_decay_wait
			embers -= 1
	var calm := calm_mul if since_fight >= calm_time else 1.0
	if hp < hp_max and not regen_blocked:
		hp = minf(hp + hp_regen_per_sec() * calm * dt, hp_max)
	if rune < rune_max:
		rune = minf(rune + rune_regen_per_sec() * calm * dt, rune_max)
	if ward_max > 0.0:
		_ward_wait = maxf(_ward_wait - dt * ward_k, 0.0)
		if _ward_wait <= 0.0 and ward < ward_max:
			ward = minf(ward + ward_max * ward_rate * ward_k * dt, ward_max)
	if _heal_left > 0.0:
		var h := minf(_heal_rate * dt, _heal_left)
		hp = minf(hp + h, hp_max)
		_heal_left -= h
	boon_t = maxf(boon_t - dt, 0.0)
	pour_wait = maxf(pour_wait - dt, 0.0)
	pour_hurt_t = maxf(pour_hurt_t - dt, 0.0)
	variety_t = maxf(variety_t - dt, 0.0)
	light = minf(light + maxf(float(_light_cfg.get("trickle", 0.0)) + growth.lamp("trickle"), 0.0) * dt, light_cap)
	if cmd.pressed(&"flask"):
		if pour() and w != null:
			if growth.lamp("boon_push") > 0.0:
				_lamp_push(w)
			if growth.lamp("pool") > 0.0:   # 자리를 지키는 심지(유물): 부은 자리에 빛 웅덩이
				w.add_lamp_pool(pos, growth.lamp("pool"))
			if w.tree != null:
				w.tree.on_pour()   # 타오르는 숨등(체력 18 나)
	_late_t = maxf(_late_t - dt, 0.0)
	if cmd.attack_pressed:
		_late_t = 0.0
		_move_last = false
		_attack_buf = buffer
		_press_target = cmd.target_id   # 누른 순간 커서 아래 적(이 적에게만 다가감, g1.3.193)
	if cmd.move_pressed:
		_move_last = true
	elif not cmd.move_held:
		_move_last = false
	if cmd.move_pressed or (_late_t > 0.0 and cmd.move_held):
		if act != Act.FREE or held_kind != "":
			_late_goal = cmd.cursor   # 쥐고 있는 동안은 커서를 따라가고, 뗀 자리가 마지막 목표
			_late_t = LATE_T
	if cmd.pressed(&"dash"):
		_dash_buf = buffer
		_late_t = 0.0
	for k: StringName in SKILL_KEYS:
		press_age[k] = float(press_age.get(k, 99.0)) + dt
		if cmd.pressed(k):
			_skill_buf = buffer
			_skill_buf_key = k
			_late_t = 0.0
			press_age[k] = 0.0
	if held_kind != "" and _tick_held(cmd, dt):
		return
	match act:
		Act.DASH:
			_tick_dash(dt, w)
			return
		Act.ATTACK:
			_tick_attack(cmd, act_dt, w)
			if act != Act.FREE:   # 마무리에서 이어 쓴 기술·대시를 바로 아래 평타 시작이 덮어쓰지 않게(g1.3.220)
				return
		Act.SKILL:
			_tick_skill(cmd, dt)
			if act != Act.FREE:
				return
	# 자유(이동·공격 시작)
	if _dash_buf > 0.0 and dash_cd_t <= 0.0:
		_start_dash(cmd)
		return
	if _skill_buf > 0.0 and _try_skill(cmd):
		return
	if _wants_swing(cmd):
		if run_shooting(cmd):
			var rt := _run_target(w)
			if rt != null:
				attack_target = -1
				_start_swing((rt.pos - pos).normalized())
				return
		elif _try_attack(cmd, w):
			return
	elif cmd.move_held or cmd.move_pressed:
		attack_target = -1
	if attack_target >= 0 and w != null and not _wants_swing(cmd):
		attack_target = -1   # g1.3.193(성훈 님 「좌클릭이 맘대로 이동」): 손을 떼면 쫓기를 바로 멈춘다
		_approach_best = INF
		_approach_stall = 0.0
		stop()
	if attack_target >= 0 and w != null:
		_approach_target(w, dt)
		return
	if _late_t > 0.0 and not cmd.move_held and not cmd.move_pressed:   # 바쁠 때 눌러 둔 곳으로
		var late := PlayerCmd.new()
		late.cursor = _late_goal
		late.move_pressed = true
		_read_move(late)
	else:
		_read_move(cmd)
	_late_t = 0.0
	_move(dt)


## 지금 평타를 치려 하나. 왼쪽을 쥔 채 오른쪽을 나중에 누르면 이동이 이긴다(달리며 쏘는 길잡이는 둘 다).
func _wants_swing(cmd: PlayerCmd) -> bool:
	if _move_last and cmd.move_held and not run_shooting(cmd):
		return false
	return _attack_buf > 0.0 or cmd.attack_held


## 공격 입력: 커서 아래 적이 있으면 그 적, 사거리 밖이면 다가간다. 없으면 그 자리에서 커서 쪽으로 벤다.
func _try_attack(cmd: PlayerCmd, w: World) -> bool:
	var hit_def: Dictionary = combo_hits[_next_combo()]
	if cmd.target_id >= 0 and w != null:
		var e := w.enemy_by_id(cmd.target_id)
		if e != null and e.targetable():
			var gap := pos.distance_to(e.pos) - radius - e.radius
			if gap > float(hit_def["range"]) * approach or not _shot_open(e, hit_def, gap):
				# g1.3.193: 누른 채 끄는 동안 커서가 지나간 먼 적에게 걸어가지 않는다 — 적을 새로 눌렀을 때만 다가감
				if attack_target != e.id and e.id != _press_target:
					var dn := e.pos - pos
					_start_swing(dn.normalized() if dn.length_squared() > 0.01 else Vector2.from_angle(facing))
					return true
				if attack_target != e.id:
					_approach_best = INF
					_approach_stall = 0.0
				attack_target = e.id
				return false
			_start_swing((e.pos - pos).normalized())
			return true
	if cmd.stand_held or cmd.target_id < 0 or w == null:
		var d := cmd.cursor - pos
		_start_swing(d.normalized() if d.length_squared() > 0.01 else Vector2.from_angle(facing))
		return true
	return false


## 집은 적에게 다가가다 사거리 안이면 벤다(디아블로·로아: 적 클릭 = 다가가 공격).
func _approach_target(w: World, dt: float) -> void:
	var e := w.enemy_by_id(attack_target)
	if e == null or not e.targetable():
		attack_target = -1
		stop()
		return
	var hit_def: Dictionary = combo_hits[_next_combo()]
	var gap := pos.distance_to(e.pos) - radius - e.radius
	# 좁은 틈·소품에 막혀 더 못 다가가면(0.3초 동안 거의 안 가까워짐) 그 자리에서 적 쪽으로 벤다 — 지적 4번.
	if gap < _approach_best - 0.05:
		_approach_best = gap
		_approach_stall = 0.0
	elif pos.distance_to(_approach_pos) < 0.05:
		_approach_stall += dt   # 내가 실제로 막혀 서 있을 때만(적이 물러나는 건 쫓는다)
	_approach_pos = pos
	var stalled := _approach_stall >= APPROACH_STALL and gap <= float(hit_def["range"]) * approach + 2.5
	if (gap <= float(hit_def["range"]) * approach and _shot_open(e, hit_def, gap)) or stalled:
		attack_target = -1
		_approach_best = INF
		_approach_stall = 0.0
		_start_swing((e.pos - pos).normalized())
		return
	if nav.line_clear(pos, e.pos):
		path.clear()
		path.append(e.pos)
	elif path.is_empty() or (_repath_cd <= 0.0 and e.pos.distance_to(_chase_at) > maxf(0.5, 0.15 * path.size() + 0.1 * pos.distance_to(e.pos))):
		# 길은 적이 옮겨 갔을 때만 다시 찾는다(g1.3.402): 담 너머 가만히 선 적을 눌러도 0.2초마다 먼 길을 새로 찾아 화면이 뚝뚝 끊겼다
		if path.is_empty() and _repath_cd > 0.0 and e.pos.distance_to(_chase_at) < 0.5:
			_move(dt)   # 방금 찾아 봤는데 갈 길이 없다 → 제자리
			return
		set_path(nav.find_path(pos, e.pos))
		_chase_at = e.pos
		_repath_cd = hold_repath * (2.0 if not path.is_empty() else 6.0)
	_move(dt)


## 쏘는 평타(길잡이·점등사): 사이에 벽이 있으면 사거리 안이라도 벽에 대고 쏘지 않고 길 따라 다가간다(합친 판 g1.3.217 점검에서 찾음).
func _shot_open(e: Enemy, hit_def: Dictionary, gap: float) -> bool:
	return not hit_def.has("proj") or gap < 2.0 or nav == null or nav.line_clear(pos, e.pos)


func _next_combo() -> int:
	return (combo_i + 1) % combo_hits.size() if _since_combo <= chain_window else 0


func _start_swing(dir: Vector2) -> void:
	combo_i = _next_combo()
	act = Act.ATTACK
	act_t = 0.0
	swing_dir = dir
	_attack_buf = -1.0
	path.clear()
	vel = Vector2.ZERO
	cur_speed = 0.0


## 길잡이: 달리면서 쏜다(combo.run_shoot {on, k, back_k, range}) — 이동을 누른 채 공격을 누르고 있으면 커서 쪽으로 달리며
## 사냥감(표식, 없으면 가장 가까운 적)에게 저절로 겨눠 쏜다. 마우스가 하나라 달리는 쪽과 겨누는 쪽을 함께 가리킬 수 없어서다.
func run_shooting(cmd: PlayerCmd) -> bool:
	return bool(_run_shoot.get("on", false)) and cmd.move_held and cmd.attack_held


func _run_target(w: World) -> Enemy:
	if w == null:
		return null
	var far := float(_run_shoot.get("range", 12.0))
	var me := w.enemy_by_id(w.combat.mark_id) if w.combat.mark_id >= 0 else null
	if me != null and me.targetable() and me.pos.distance_to(pos) <= far and nav.line_clear(pos, me.pos):
		return me
	var best: Enemy = null
	for e in w.enemies:
		if not e.targetable():
			continue
		var d := e.pos.distance_to(pos)
		if d < far and (d < 2.0 or nav.line_clear(pos, e.pos)):
			far = d
			best = e
	return best


## 준비(windup) → 타격 순간(strike) → 판정 시간(active) → 마무리(recovery). 마무리 중 chain_at이 지나면
## 기억한 공격 입력·누르고 있음으로 다음 타, 이동·대시는 마무리를 끊는다.
func _tick_attack(cmd: PlayerCmd, dt: float, w: World = null) -> void:
	# 회피는 휘두르는 도중 어디서든 끊는다(g1.3.544, 기술과 같은 규칙). 예전엔 판정이 끝날 때까지 막혀 대검은 최대 0.55초를 못 피했다.
	if _dash_buf > 0.0 and dash_cd_t <= 0.0:
		_end_attack()
		_start_dash(cmd)
		return
	var h: Dictionary = combo_hits[combo_i]
	var wu := float(h["windup"])
	var act_end := wu + float(h["active"])
	var rec_end := act_end + float(h["recovery"])
	var running := run_shooting(cmd)
	if running and act_t < wu:   # 달리는 동안은 쏠 때까지 사냥감을 따라 겨눔
		var rt := _run_target(w)
		if rt != null and rt.pos.distance_squared_to(pos) > 0.01:
			swing_dir = (rt.pos - pos).normalized()
	# 몸 돌리기: 0.05초에 걸쳐 커서 쪽으로, 그 뒤로는 그 방향 유지(Q3 1-5)
	_turn_toward(swing_dir.angle(), dt)
	# 내딛기(g1.3.107): 준비 40%부터 판정까지 앞으로 step m — 대검 무게를 몸이 싣는다(제자리 팔 휘두름 = '파리채')
	var step := float(h.get("step", 0.0))
	if act_t <= dt + 0.0001:
		# 이번 타에 내딛나를 타 처음에 정한다(g1.3.275) — 보기가 내딛는 동작(앞발 들어 내딛고 뒷발 끌어 붙임)과
		# 디딘 채 베는 동작 중 하나를 고른다(ActorView.COMBO_CLIPS step_anim). 중간에 적이 붙으면 아래에서 그대로 멈춘다.
		# g1.3.193: 앞에 적이 없으면(빈 땅 휘두르기) 내딛지 않는다 — 누르고 있으면 걸어가는 것처럼 보였다
		step_on = step > 0.0 and not (w != null and (_blocked_ahead(w) or not _foe_near(w, 6.0)))
	if not step_on or (step > 0.0 and w != null and _blocked_ahead(w)):
		step = 0.0   # 앞에 적 몸이 칼끝 거리 안에 있으면 그 자리에서 벤다(지나쳐 뒤를 베지 않게)
	if step > 0.0 and act_t > wu * 0.4 and act_t - dt < wu:
		var span := minf(act_t, wu) - maxf(act_t - dt, wu * 0.4)
		var spd := step / maxf(wu * 0.6, 0.01)
		_slide(swing_dir * spd * span)
		vel = swing_dir * spd
		cur_speed = spd
	elif running and cmd.cursor.distance_to(pos) > 0.4:
		var rd := (cmd.cursor - pos).normalized()
		# 뒤로 가며 쏠 때(겨눈 쪽과 118° 넘게 벌어짐)는 뒷걸음이라 느리다 — 빠르면 발이 헛도는 것처럼 보임
		var rk := float(_run_shoot.get("k", 0.8)) if rd.dot(swing_dir) > -0.47 else float(_run_shoot.get("back_k", 0.6))
		cur_speed = speed * (1.0 + move_extra()) * rk * _drag_k()
		vel = rd * cur_speed
		_slide(vel * dt)
	else:
		vel = Vector2.ZERO
		cur_speed = 0.0
	if act_t - dt < wu - TRIG_EPS and act_t >= wu - TRIG_EPS:   # 눈금 오차로 안 빠지게(판정 시각 아래 참고)
		strike = combo_i
	if act_t < act_end:
		return
	var in_rec := act_t - act_end
	var wants_attack := _wants_swing(cmd) and _late_t <= 0.0
	if in_rec >= float(h["chain_at"]) and wants_attack and combo_i < combo_hits.size() - 1:
		var d := cmd.cursor - pos
		var dir := d.normalized() if d.length_squared() > 0.01 else swing_dir
		if running:
			var rt := _run_target(w)
			if rt == null:
				_end_attack()
				return
			dir = (rt.pos - pos).normalized()
		combo_i += 1
		act_t = 0.0
		swing_dir = dir
		_attack_buf = -1.0
		return
	if _skill_buf > 0.0 and _skill_ready(_skill_buf_key):
		_end_attack()
		_try_skill(cmd)
		return
	if not running and (cmd.move_pressed or ((cmd.move_held or _late_t > 0.0) and in_rec > 0.02)):
		_end_attack()
		return
	if act_t >= rec_end:
		_end_attack()


## 내딛기 멈춤(g1.3.107): 휘두르는 쪽 ±60° 안, 몸 가장자리끼리 1.2m 안에 적이 있나.
## reach m 안에 싸울 적이 있나(내딛기는 싸움 중에만 — 빈 땅 휘두르기는 제자리, g1.3.193).
func _foe_near(w: World, reach: float) -> bool:
	for e in w.enemies:
		if e.targetable() and e.pos.distance_to(pos) - e.radius - radius <= reach:
			return true
	return false


func _blocked_ahead(w: World) -> bool:
	for e in w.enemies:
		if not e.targetable():
			continue
		var d := e.pos - pos
		if d.length() - e.radius - radius > 1.2:
			continue
		if d.length_squared() < 0.01 or absf(angle_difference(swing_dir.angle(), d.angle())) < deg_to_rad(60.0):
			return true
	return false


func _end_attack() -> void:
	act = Act.FREE
	act_t = 0.0
	_since_combo = 0.0 if combo_i < combo_hits.size() - 1 else chain_window + 1.0


func _start_dash(cmd: PlayerCmd) -> void:
	var d := cmd.cursor - pos
	dash_dir = d.normalized() if d.length_squared() > 0.04 else Vector2.from_angle(facing)
	act = Act.DASH
	act_t = 0.0
	snare_t = 0.0
	if dash_spare > 0:   # 두 번째 회피: 모아 둔 것을 먼저 씀(지금 회피는 그대로 준비) — 비었던 칸이 이제 참
		dash_spare -= 1
		if _dash_refill <= 0.0:
			_dash_refill = dash_cd_full()
			_dash_cut_sum = 0.0
	elif _dash_refill > 0.0:   # 모아 둘 회피가 차던 중이면 그 남은 몫이 지금 회피의 대기(한 시계처럼), 다음 칸은 처음부터
		dash_cd_t = _dash_refill
		_dash_refill = dash_cd_full()
	else:
		dash_cd_t = dash_cd_full()
		_dash_cut_sum = 0.0
		if dash_max() > 1:
			_dash_refill = dash_cd_full()
	iframe_t = dash_iframe
	_dash_buf = -1.0
	var ad := growth.tree_node("agi.after_dodge")
	if not ad.is_empty():   # 가벼운 발: 회피가 끝난 뒤 t초
		after_dodge_t = dash_time + float(ad.get("t", 2.0))
	if growth.gear("after_dash_dmg") > 0.0:
		riposte_t = AFTER_T
	attack_target = -1
	path.clear()
	facing = dash_dir.angle()
	dash_from = pos
	dash_n += 1
	_dash_is_blink = dash_blink or wind_blink   # 줄달음 셋째 단계: 회피가 짧은 번개 이동
	if _dash_is_blink:
		_blink(dash_dir, minf(dash_dist, maxf(d.length(), 1.5)))


## 회피 한 번의 대기: 장비 「가벼움」 · 민첩 길(1점마다 −0.4%), 끝 50%.
func dash_cd_full() -> float:
	return dash_cd * maxf(1.0 - growth.gear("dash_cd") + growth.tree_stat("dash_cd"), 0.5)


## 모아 둘 수 있는 회피 수(두 번째 회피 = 2).
func dash_max() -> int:
	return maxi(int(growth.tree_node("agi.dodge2").get("n", 1)), 1)


## 모아 둔 회피 = 지금 회피(dash_cd_t가 0) + dash_spare.
func dash_stock() -> int:
	return (1 if dash_cd_t <= 0.0 else 0) + dash_spare


func _tick_dash_spare(dt: float) -> void:
	var mx := dash_max()
	if mx <= 1:
		dash_spare = 0
		_dash_refill = 0.0
		return
	if dash_spare >= mx - 1 or dash_cd_t > 0.0:   # 꽉 찼거나 지금 회피가 먼저 차는 중(대기는 하나씩)
		return
	if _dash_refill <= 0.0:   # 차는 중인 것이 없는데 모자람 = 칸을 막 얻음(또는 판 처음) → 바로 채움
		dash_spare = mx - 1
		return
	_dash_refill -= dt
	if _dash_refill <= 0.0:
		dash_spare += 1
		_dash_cut_sum = 0.0
		_dash_refill = dash_cd_full() if dash_spare < mx - 1 else 0.0


## 이어 달리기(민첩 9 가): 지금 차는 회피 대기를 c초 줄임 — 한 번 차는 대기에서 모두 mx초까지.
func dash_cut(c: float, mx: float) -> void:
	var left := maxf(mx - _dash_cut_sum, 0.0)
	var v := minf(c, left)
	if v <= 0.0:
		return
	if dash_cd_t > 0.0:
		var used := minf(v, dash_cd_t)
		dash_cd_t -= used
		_dash_cut_sum += used
	elif _dash_refill > 0.0 and dash_spare < dash_max() - 1:
		var used2 := minf(v, _dash_refill)
		_dash_refill -= used2
		_dash_cut_sum += used2


## 멈추지 않는 칼(민첩 40 가): 그 기술 대기를 풀고 window초 안 한 번은 룬빛 없이.
func free_recast(k: StringName, window: float) -> void:
	skill_cd[k] = 0.0
	free_t[k] = window


## 점멸(마법사): 앞으로 dist m 안에서 곧게 닿는 가장 먼 걸을 수 있는 자리로 순간이동(벽 너머로는 안 넘음).
func _blink(dir: Vector2, dist: float) -> void:
	var best := pos
	var k := dist
	while k > 0.4:
		var to := pos + dir * k
		if nav == null or (nav.walkable(to) and nav.line_clear(pos, to)):
			best = to
			break
		k -= 0.4
	teleport(best)
	prev_facing = facing


func _tick_dash(dt: float, _w: World) -> void:
	if _dash_is_blink:
		vel = Vector2.ZERO
		cur_speed = 0.0
		if act_t >= dash_time:
			act = Act.FREE
		return
	# g1.3.217(성훈 님 12-22 「대쉬기도 모션 짜침」): 같은 빠르기로 미끄러지던 것을 박참 → 미끄러짐 → 디뎌 멈춤으로.
	# 간 거리 = dash_dist · DASH_EASE(u), u = 지난 비율. 처음 빠르기 = 평균 × (1 + DASH_EASE_K), 끝 = × (1 − K).
	# 다 간 거리는 그대로(dash_dist) — 판정·무적 시간도 그대로.
	var u1 := clampf(act_t / dash_time, 0.0, 1.0)
	var u0 := clampf((act_t - dt) / dash_time, 0.0, 1.0)
	var step := dash_dist * (_dash_ease(u1) - _dash_ease(u0))
	_slide(dash_dir * step)
	var spd := dash_dist / dash_time * (1.0 + DASH_EASE_K * (1.0 - 2.0 * u1))
	vel = dash_dir * spd
	cur_speed = spd
	if act_t >= dash_time:
		act = Act.FREE
		vel = Vector2.ZERO
		cur_speed = 0.0


## 대시로 간 거리 비율(0~1): u + K·u·(1−u) — 처음엔 세게 박차고 끝에선 디뎌 늦춤.
static func _dash_ease(u: float) -> float:
	return u + DASH_EASE_K * u * (1.0 - u)


## 한 칸 이동(벽에 닿으면 벽을 따라 미끄러진다) — 대시·돌진 베기.
## 도약이 실제로 닿는 자리(g1.3.294): 벽·닫힌 문을 넘지 않게, 가장자리를 비껴가며 갈 수 있는 데까지.
## 예전엔 벽 너머를 내릴 자리로 잡아 두고 벽에 걸렸다가 2m쯤 건너뛰었다.
func _leap_reach(to: Vector2) -> Vector2:
	var from := pos
	var dir := (to - from).normalized()
	for i in ceili(from.distance_to(to) / 0.25):
		var was := pos
		_slide((to - pos).limit_length(0.25))
		if (pos - was).dot(dir) < 0.04:   # 더는 앞으로 못 감
			break
	var out := pos
	pos = from
	return out


func _slide(step: Vector2) -> void:
	var to := pos + step
	if nav.walkable(to):
		pos = to
		return
	# g1.3.195(성훈 님 「사물을 자연스럽게 옆으로 지나가게」): 비스듬히 닿으면 멈추지 말고 가장자리를 따라 미끄러진다 —
	# 가던 쪽에서 가까운 각부터(±20°…±80°) 그 각의 cos만큼 줄인 걸음으로. 예전엔 x·z 축 둘만 봐서 45° 쿼터뷰에서 자주 섰다.
	for deg: float in [20.0, -20.0, 40.0, -40.0, 60.0, -60.0, 80.0, -80.0]:
		var a := deg_to_rad(deg)
		var t := pos + step.rotated(a) * cos(a)
		if nav.walkable(t):
			pos = t
			return
	var sx := pos + Vector2(step.x, 0)
	var sy := pos + Vector2(0, step.y)
	if nav.walkable(sx):
		pos = sx
	elif nav.walkable(sy):
		pos = sy


## 떠밀림: dist m를 부드럽게 밀려난다(벽에서는 멈춤, 움직임은 막지 않음).
const SHOVE_K := 6.0
var shove := Vector2.ZERO


func push(dir: Vector2, dist: float) -> void:
	shove = dir * dist * SHOVE_K


## 스킬을 지금 쓸 수 있나(재사용 대기·룬빛).
func _skill_ready(k: StringName) -> bool:
	if not skill_usable(k):
		return false
	var def: Dictionary = skills[k]
	return float(skill_cd[k]) <= 0.0 and (recast_ready(k) or free_t.has(k) or rune >= float(def.get("cost", 0.0)) or blood_cost(float(def.get("cost", 0.0))) >= 0.0)


## 다시 쓰기 창 닫기: 재사용 대기를 건다(남은 다시 쓰기는 버림).
func _close_recast(k: StringName) -> void:
	recast_n[k] = 0
	recast_t[k] = 0.0
	skill_cd[k] = maxf(float(skill_cd.get(k, 0.0)), float(_recast_cd.get(k, 0.0)))


func _tick_recast(dt: float) -> void:
	for k: StringName in recast_t:
		if float(recast_t[k]) > 0.0:
			recast_t[k] = maxf(float(recast_t[k]) - dt, 0.0)
			if float(recast_t[k]) <= 0.0 and int(recast_n.get(k, 0)) > 0:
				_close_recast(k)
	for k: StringName in _recast_base.keys():
		if not (act == Act.SKILL and skill_key == k):   # 마지막 다시 쓰기가 끝나면 원래 정의로
			skills[k] = _recast_base[k]
			_recast_base.erase(k)


## 다시 쓰기를 기다리는 중인가(행동 막대가 칸을 밝힘).
func recast_ready(k: StringName) -> bool:
	return int(recast_n.get(k, 0)) > 0 and float(recast_t.get(k, 0.0)) > 0.0


## 패시브 나무가 기술을 쓸 때 하는 일(지능 9 가 번갈아 쓰기 · 40 가 세 번째는 두 번). 다시 쓰기(again)는 같은 기술의 이음이라 안 셈.
func _tree_on_cast(k: StringName, def: Dictionary, again: bool) -> void:
	twin_now = false
	if again:
		return
	var vr := growth.tree_node("int.variety")
	if not vr.is_empty():
		var sid := StringName(str(def.get("id", k)))
		variety_n = variety_n + 1 if variety_t > 0.0 and sid != _variety_last else 0   # 같은 기술 되풀이·t초 넘음 = 처음부터
		_variety_last = sid
		variety_t = float(vr.get("t", 5.0))
	else:
		variety_n = 0
	var tw := growth.tree_node("int.third_twice")
	if not tw.is_empty() and k != &"ult":   # 맺음 기술은 빼고, 둘째(늦은 한 번)는 셈에 안 듦
		twin_count += 1
		twin_now = twin_count % maxi(int(tw.get("nth", 3)), 1) == 0


## 번갈아 쓰기의 넓이 몫(이번 기술): step × 이어 쓴 수(끝 max), 장비 「넓힘」·지능 길과 더해 area_cap까지만.
func variety_area() -> float:
	var vr := growth.tree_node("int.variety")
	if vr.is_empty() or variety_n <= 0:
		return 0.0
	var vb := minf(float(vr.get("step", 0.1)) * float(variety_n), float(vr.get("max", 0.3)))
	var base := growth.gear("area") + tree_area()
	return clampf(vb, 0.0, maxf(float(growth.tree_cfg.get("area_cap", 0.6)) - base, 0.0))


## 기억해 둔 스킬 입력을 쓴다. 룬빛이 모자라면 skill_fail로 알리고 입력을 버린다. 재사용 대기 중이면 입력을 잠깐 기억해 둔다.
func _try_skill(cmd: PlayerCmd) -> bool:
	var k := _skill_buf_key
	if not skill_usable(k):
		_skill_buf = -1.0
		return false
	var def: Dictionary = skills[k]
	if float(skill_cd[k]) > 0.0:
		return false
	var again := int(recast_n.get(k, 0)) > 0 and float(recast_t.get(k, 0.0)) > 0.0   # 다시 쓰기(룬빛 안 씀)
	var free := not again and free_t.has(k) and k != &"ult"   # 멈추지 않는 칼: 룬빛 없이 한 번
	var cost := 0.0 if again or free else float(def.get("cost", 0.0))
	var blood := blood_cost(cost) if rune < cost else 0.0
	if rune < cost and blood < 0.0:
		skill_fail = k
		skill_fail_n += 1
		_skill_buf = -1.0
		return false
	var fl := growth.tree_node("int.full_light")
	if not fl.is_empty():   # 넘치는 룬빛: 누르는 순간의 룬빛
		full_cast[k] = rune_max > 0.0 and rune >= rune_max * float(fl.get("full", 0.9)) - 1e-4
	if blood > 0.0:   # 생명으로 쓰는 기술: 모자란 몫을 생명으로(피해 줄임 없이, 쓰러지지 않음)
		hp = maxf(hp - blood, 1.0)
		w_blood_n += 1
	var paid := minf(rune, cost)
	rune -= paid
	rune_spent += paid
	var rf := growth.tree_node("int.refill")
	if not rf.is_empty() and not again:   # 채우는 손: 다시 써도 세 대로만
		refill_n = int(rf.get("hits", 3))
	cast_free = free
	if free:
		free_t.erase(k)
	if k == &"ult" and not again:
		ult_n += 1
	var cut := growth.oath("cd") + growth.gear("cd") + (growth.oath("ult_cd") if k == &"ult" else 0.0)
	if k == &"ult":   # 빠른 맺음(패시브 지능 28 가): 맺음 기술 대기 −cd — 나무 몫은 다른 대기 줄임과 더해 cd_cap(40%)까지만
		var uc := growth.tree_node("int.ult_cd")
		if not uc.is_empty():
			cut += clampf(float(uc.get("cd", 0.2)), 0.0, maxf(float(growth.tree_cfg.get("cd_cap", 0.4)) - cut, 0.0))
	var cd_full := float(def.get("cd", 1.0)) * maxf(1.0 - Gear.capped("cd", cut), 0.3)
	cast_recast = again
	cast_final = false
	if again:
		recast_n[k] = int(recast_n[k]) - 1
		if int(recast_n[k]) <= 0:
			var rc0: Dictionary = def.get("recast", {})
			if rc0.get("final") is Dictionary:   # 마지막 다시 쓰기는 다른 꼴(치달음 b2 = 뛰어올라 내리찍기)
				var fin: Dictionary = def.duplicate(true)
				ArtForge.merge_def(fin, rc0["final"])
				fin.erase("recast")
				_recast_base[k] = def
				skills[k] = fin
				cast_final = true
			_close_recast(k)
	elif def.get("recast") is Dictionary:
		# 다시 쓰기(치달음 b·b2): window초 안에 n번 더 쓸 수 있고(룬빛 안 씀), 다 쓰거나 시간이 지나면 재사용 대기가 시작
		var rc: Dictionary = def["recast"]
		recast_n[k] = int(rc.get("n", 1))
		recast_t[k] = float(rc.get("window", 3.0))
		_recast_cd[k] = cd_full
		skill_cd[k] = 0.25
	else:
		skill_cd[k] = cd_full
	_skill_buf = -1.0
	if again:
		def = skills[k]
	cast_still = cur_speed < 0.5
	act = Act.SKILL
	act_t = 0.0
	skill_key = k
	skill_id = StringName(str(def.get("id", k)))
	cast_n += 1
	cast_hits = 0
	cast_kills = 0
	charge_t = 0.0
	skill_ext = 0.0
	spin_end_done = false
	skill_tick_n = 0
	burn_k = 1.0
	burned = 0
	guard_hits = 0
	trail_t = 0.0
	beat_ok = false
	beat_miss = false
	area_k = 1.0
	_tree_on_cast(k, def, again)
	if not _ember_area.is_empty() and str(def.get("kind", "")) == "art":   # 양손도끼: 가진 불씨만큼 찍는 자리가 넓어짐(태우기 전 수)
		# 진화·커짐 돌로 넓힌 배와 곱해 max(1.6)배를 넘지 않음(밸런스 12-23) — 이미 그 위로 넓힌 기술은 불씨로 더 안 넓어짐
		var cap := float(_ember_area.get("max", 1.6)) / maxf(float(def.get("size_k", 1.0)), 0.01)
		area_k = clampf(1.0 + (float(_ember_area.get("k", 0.06)) + growth.gear("ember_wide")) * float(embers), 1.0, maxf(cap, 1.0))
	else:
		area_k *= ember_reach()
	var vba := variety_area()
	if vba > 0.0:   # 번갈아 쓰기: 정의에 이미 든 넓이(장비·지능 길) 위에 더함 — (1 + 그것 + 이것) / (1 + 그것)
		var base_a := growth.gear("area") + tree_area()
		area_k *= (1.0 + base_a + vba) / (1.0 + base_a)
	if bool(def.get("burn", false)) and embers > 0:   # 무거운 기술: 불씨를 다 태워 이 기술 피해를 키움
		burned = embers
		burn_n += 1
		burn_k = 1.0 + (ember_dmg + growth.gear("burn_up")) * float(embers)   # 대검 옵션 「태움」
		embers = 0
	elif not _after_block.is_empty() and str(def.get("kind", "")) == "art" and block_t <= float(_after_block.get("window", 2.0)) and embers > 0:
		burned = embers   # 검과 방패: 막은 직후의 몸 기술은 불씨를 다 태워 크게
		burn_n += 1
		burn_k = float(_after_block.get("k", 1.5)) + growth.gear("payback")   # 검과 방패 옵션 「되갚음」
		embers = 0
		block_t = 99.0
	zig_pts.clear()
	zig_on = false
	ghost_on = false
	turn_n = 0
	if def.get("trance") is Dictionary:   # 쌍도끼 신바람: 무아지경(대기가 빨리 돌고 다른 기술에 잔상)
		var tr: Dictionary = def["trance"]
		trance_t = float(tr.get("t", 7.0))
		trance_cd = float(tr.get("cd_k", 2.0))
		trance_echo = float(tr.get("echo", 0.35))
		trance_key = k
		trance_n = int(tr.get("n", 1))
		trance_ext = float(tr.get("kill_ext", 0.0))
		trance_ext_max = float(tr.get("ext_max", 0.0))
		trance_ext_sum = 0.0
		trance_trail = tr.get("trail", {})
	var d := cmd.cursor - pos
	skill_dir = d.normalized() if d.length_squared() > 0.04 else Vector2.from_angle(facing)
	skill_from = pos
	skill_to = pos
	skill_cursor = cmd.cursor
	skill_spot = pos
	if def.has("spot"):   # 판정 spot: true인 칸이 떨어질 커서 자리(최대 spot m, 막힌 곳이면 가장 가까운 걸을 수 있는 곳)
		var to_spot := pos + skill_dir * minf(d.length(), float(def["spot"]))
		if nav != null and not nav.walkable(to_spot):
			var near_spot := nav.nearest_walkable(to_spot, 3.0)
			to_spot = near_spot if near_spot != Vector2.INF else pos
		skill_spot = to_spot
	meet_k = 1.0
	if def.get("meet") is Dictionary:
		var mt: Dictionary = def["meet"]
		meet_k = clampf(d.length(), float(mt.get("min", 3.0)), float(mt.get("max", 6.0))) / maxf(float(mt.get("ref", 6.0)), 0.1)
	if def.has("aim"):
		# 커서 자리(최대 aim m) — 신호 화살·문자·대일몰처럼 그 자리에 떨어뜨리는 기술. 막힌 곳이면 가장 가까운 걸을 수 있는 곳
		var to_aim := pos + skill_dir * minf(d.length(), float(def["aim"]))
		if nav != null and not nav.walkable(to_aim):
			var near_aim := nav.nearest_walkable(to_aim, 3.0)
			to_aim = near_aim if near_aim != Vector2.INF else pos
		skill_to = to_aim
	if def.has("leap"):
		# 도약: 커서까지(최소~최대 거리), 내릴 자리가 막혔으면 걸을 수 있는 가장 가까운 곳
		var dist := clampf(d.length(), float(def.get("leap_min", 2.0)), float(def["leap"]))
		var to := pos + skill_dir * dist
		if nav != null and not nav.walkable(to):
			var near := nav.nearest_walkable(to, 3.0)
			to = near if near != Vector2.INF else pos
		if nav != null and not nav.line_clear(pos, to):
			to = _leap_reach(to)
		skill_to = to
	attack_target = -1
	path.clear()
	vel = Vector2.ZERO
	cur_speed = 0.0
	if def.has("iframe"):
		iframe_t = maxf(iframe_t, float(def["iframe"]))
	if def.has("dash") or def.has("leap") or def.has("aim") or str(def.get("fx", "")) != "":
		facing = skill_dir.angle()   # 돌진·도약·쏘기는 바로 그쪽으로
	return true


## 도약을 지금 자리에서 다시 잡음(역천 강하: 뒤로 솟아 멈춘 뒤 커서 쪽으로 몸을 날림 — 최소~최대 거리).
func _leap_from_here(def: Dictionary, cmd: PlayerCmd) -> void:
	var d := cmd.cursor - pos
	var dir := d.normalized() if d.length_squared() > 0.04 else skill_dir
	var to := pos + dir * clampf(d.length(), float(def.get("leap_min", 2.0)), float(def["leap"]))
	if nav != null and not nav.walkable(to):
		var near := nav.nearest_walkable(to, 3.0)
		to = near if near != Vector2.INF else pos
	skill_from = pos
	skill_to = to
	if nav != null and not nav.line_clear(pos, to):
		skill_to = _leap_reach(to)
	skill_dir = dir


## 평타 빠르기 배(쌍도끼: 쥔 불씨 하나마다 +ember_speed.k).
func attack_speed() -> float:
	var k := 1.0 + gear_aspd() + (drum_k if drum_t > 0.0 else 0.0)
	if not _ember_speed.is_empty():
		k += float(_ember_speed.get("k", 0.04)) * float(embers)
	if spree_t > 0.0:   # 휩쓰는 기세(힘 28 가): 공격 빠르기 끝 +speed_cap에 함께 셈
		k = minf(k + spree_k, maxf(k, 1.0 + gear_aspd() + float(growth.tree_cfg.get("speed_cap", 0.5))))
	return 1.0 + Gear.capped("aspd_all", k - 1.0)


## 장비 공격 속도(판 10): 기본 공격과 스킬 동작이 함께 빨라진다. 상한 caps.aspd, 잠깐 켜지는 것까지 더하면 caps.aspd_all.
func gear_aspd() -> float:
	return Gear.capped("aspd", growth.gear("aspd"))


## 가진 불씨만큼 길어진 칼끝(평타·기술 넓이 배). 양손도끼는 제 배(ember_area)를 따로 씀.
func ember_reach() -> float:
	return 1.0 + ember_reach_k * float(embers)


## 불씨 하나 더(맞혔을 때).
func add_ember(n := 1) -> void:
	if ember_max <= 0:
		return
	embers = mini(embers + n, ember_max)
	_ember_idle = 0.0


## 잿빛 방벽으로 버티는 중인가(E를 누르고 guard초 안).
func guarding() -> bool:
	if act != Act.SKILL or not skills.has(skill_key):
		return false
	var def: Dictionary = skills[skill_key]
	return def.has("guard") and act_t < float(def["guard"])


## 이 공격을 막는가: 버티는 중이고, 방패 막기(기술의 guard_arc 도)면 공격이 그 앞쪽 각 안에서 와야 한다(기획 앞 180°).
## from = 공격이 온 자리. INF면 온 쪽이 없는 피해, 내 몸과 겹친 자리(머리 위로 떨어짐)면 방패로 받은 것으로 친다.
func blocks(from: Vector2) -> bool:
	if not guarding():
		return false
	var arc := float((skills[skill_key] as Dictionary).get("guard_arc", 360.0))
	if arc >= 360.0 or from == Vector2.INF or from.distance_to(pos) < 0.05:
		return true
	return absf(angle_difference(facing, (from - pos).angle())) <= deg_to_rad(arc) * 0.5 + 1e-4


## 판정 목록(balance skills.*.strikes): [{t, shape, …}] — 판정마다 모양·배수·밀침이 다르다.
## 지금 쓰는 스킬의 빠르기(ArtForge speed — 룬 변형 빨라짐·진화). 스킬 밖이면 1.
func skill_speed() -> float:
	if act != Act.SKILL or not skills.has(skill_key):
		return 1.0
	var sd: Dictionary = skills[skill_key]
	return float(sd.get("speed", 1.0)) + (float(sd.get("still_speed", 0.0)) if cast_still else 0.0) + gear_aspd()


## 화면이 이펙트를 고를 이름: 기술이 「다른 기술」로 바뀌었으면(진화 def.form) 그 이름, 아니면 끼운 기술 id.
func look_id() -> StringName:
	var f := str((skills.get(skill_key, {}) as Dictionary).get("form", ""))
	return StringName("form_" + f) if f != "" else StringName(str(skill_id))


func skill_strikes(def: Dictionary) -> Array:
	return def.get("strikes", [])


## 스킬 진행: 커서 쪽으로 몸 돌림 → (돌진·도약) → 판정 순간들 → cancel 뒤로는 이동·대시·다른 스킬로 끊김 → time에 끝.
## 회오리(spin, g1.3.80): 한 번 누르면 time초 동안 돌며 tick마다 판정, 커서 쪽으로 제 빠르기로 걸음(룬빛은 처음 cost만).
func _tick_skill(cmd: PlayerCmd, dt: float) -> void:
	var def: Dictionary = skills[skill_key]
	vel = Vector2.ZERO
	cur_speed = 0.0
	if str(def.get("shape", "")) == "spin":
		_tick_spin(cmd, def, dt)
		return
	# 회피는 스킬 어디서든 끊는다(QA 12-21 「가까이 있는 장판은 그냥 맞게 됨」 — 로스트아크·D4 회피처럼, 재사용 대기는 그대로 씀).
	# 예전엔 cancel초 전엔 막혀 있어 느린 스킬(R·F) 도중 장판을 못 피했다. no_dodge인 스킬만 예외.
	if _dash_buf > 0.0 and dash_cd_t <= 0.0 and not bool(def.get("no_dodge", false)):
		_end_skill()
		_start_dash(cmd)
		return
	if def.get("charge") is Dictionary:   # 끝까지 당긴 활(매눈 b): at초부터 키를 누르고 있으면 동작이 멈춘 채 더 당긴다(최대 max초)
		var ch: Dictionary = def["charge"]
		if act_t >= float(ch.get("at", 0.0)) and charge_t < float(ch.get("max", 1.0)) and cmd.held(skill_key):
			act_t -= act_dt
			charge_t += dt
			var cd2 := cmd.cursor - pos
			if cd2.length_squared() > 0.04:
				skill_dir = cd2.normalized()
			_turn_toward(skill_dir.angle(), dt)
			return
	_turn_toward(skill_dir.angle(), dt)
	if def.get("beat") is Dictionary and cmd.pressed(skill_key) and not beat_ok and not beat_miss and act_t > 0.1:
		var bt: Dictionary = def["beat"]   # 천둥의 삼박: 박자에 맞춰 다시 누름(누른 것은 다음 쓰기로 남기지 않음)
		_skill_buf = -1.0
		if act_t >= float(bt.get("from", 0.9)) and act_t <= float(bt.get("to", 1.3)):
			beat_ok = true   # 화면·소리는 beat_ok가 켜진 칸을 읽음
		elif act_t < float(bt.get("from", 0.9)):
			beat_miss = true
	if def.has("dash"):
		var t0 := float(def.get("dash_from", 0.0))
		var t1 := float(def.get("dash_to", 0.2))
		ghost_on = bool(def.get("dash_ghost", false)) and act_t > t0 and act_t - act_dt < t1
		if act_t > t0 and act_t - act_dt < t1:
			var span := minf(act_t, t1) - maxf(act_t - act_dt, t0)
			var spd := float(def["dash"]) / maxf(t1 - t0, 0.01)
			var ddir := -skill_dir if bool(def.get("dash_back", false)) else skill_dir   # 물러서며 쏘기: 바라보는 쪽은 그대로, 몸은 뒤로
			_slide(ddir * spd * span)
			vel = ddir * spd
			cur_speed = spd
	if def.get("hop") is Dictionary or def.get("hop") is Array:   # 뛰어올라 한 번 더 나아감(성문 돌진 b2 문을 박차고): from~to초 동안 dist m
		var hops: Array = def["hop"] if def["hop"] is Array else [def["hop"]]   # 여러 번 튐(유성 도약 a 연달아 뛰는 별)
		for hv: Variant in hops:
			var hp: Dictionary = hv
			var h0 := float(hp.get("from", 0.5))
			var h1 := float(hp.get("to", 0.8))
			if act_t > h0 and act_t - act_dt < h1:
				var hs := minf(act_t, h1) - maxf(act_t - act_dt, h0)
				_slide(skill_dir * float(hp.get("dist", 4.0)) / maxf(h1 - h0, 0.01) * hs)
	if def.get("zig") is Dictionary:
		_tick_zig(def["zig"])
	if def.has("leap"):
		# 도약: leap_from~leap_to 동안 출발점 → 내릴 자리(가속 없이 곧게, 높이는 화면이 그림)
		var t0 := float(def.get("leap_from", 0.1))
		var t1 := float(def.get("leap_to", 0.5))
		if bool(def.get("leap_here", false)) and act_t > t0 and act_t - act_dt <= t0:   # 역천 강하: 물러선 자리에서 다시 커서 쪽으로
			_leap_from_here(def, cmd)
		if act_t > t0 and act_t - act_dt < t1:
			var u := clampf((act_t - t0) / maxf(t1 - t0, 0.01), 0.0, 1.0)
			var goal := skill_from.lerp(skill_to, u)
			# 물건을 비껴가느라 뒤처졌을 때 한 프레임에 몰아 따라잡으면 몸이 순간 이동한 듯 보인다 → 도약 빠르기의 1.6배까지만
			var step := (goal - pos).limit_length(skill_from.distance_to(skill_to) / maxf(t1 - t0, 0.01) * dt * 1.6)
			vel = step / maxf(dt, 1e-4)
			cur_speed = vel.length()
			_slide(step)
	if def.get("walk_k") is float and (cmd.move_held or cmd.move_pressed):   # 걸으면서 쏨(소나기 a): 커서 쪽으로 걸음을 늦춰 걷는다
		var wto := cmd.cursor - pos
		if wto.length() > 0.6:
			var wspd := speed * float(def["walk_k"])
			_slide(wto.normalized() * minf(wspd * dt, wto.length() - 0.5))
			vel = wto.normalized() * wspd
			cur_speed = wspd
	var t_end := skill_time(def)
	var strikes := skill_strikes(def)
	for i in strikes.size():
		var sp: Dictionary = strikes[i]
		var t := float(sp.get("t", 0.0))
		if sp.has("at_end"):   # 늘어난 끝에 나가는 판정(소나기 b2 끝 화살)
			t = maxf(t, t_end - float(sp["at_end"]))
		if t > t_end:   # 늘어나지 않은 동안은 나가지 않는 판정(맞힌 만큼만)
			continue
		# g1.3.347: 시각을 TRIG_EPS만큼 당겨 견줌 — 1/60초씩 더한 act_t는 0.25초(15칸)에서 한 칸은 0.2499…, 다음 칸에서 뺀 값은
		# 0.2500…1이 되어 두 칸 다 안 맞았다(대검 칼바람 첫 검기가 한 번도 안 나감). 당긴 시각은 칸 값과 겹치지 않아 늘 한 칸에서만 맞음.
		if act_t - act_dt < t - TRIG_EPS and act_t >= t - TRIG_EPS:
			if skill_strike < 0:
				skill_strike = i
			else:
				skill_strike_more.append(i)
	var walking := def.has("walk_k") and (cmd.move_held or cmd.move_pressed)
	if act_t >= float(def.get("cancel", def.get("time", 0.5))) + skill_ext and not walking:
		if _dash_buf > 0.0 and dash_cd_t <= 0.0:
			_end_skill()
			_start_dash(cmd)
			return
		if _skill_buf > 0.0 and _skill_ready(_skill_buf_key):
			_end_skill()
			_try_skill(cmd)
			return
		if cmd.move_pressed or cmd.move_held or _late_t > 0.0 or _attack_buf > 0.0:
			_end_skill()
			return
	if act_t >= t_end:
		_end_skill()


## 꺾어 달리기(검과 방패 삼연 돌파, 12-23): zig {n, len, turn°, from, seg} — from초부터 seg초마다 한 마디씩 len m를 달리고,
## 마디마다 바라보는 쪽에서 ±turn/2°로 번갈아 꺾는다(앞으로 나아가는 번개 모양). 꺾인 자리를 zig_pts에(World의 zig 판정이 씀).
func _tick_zig(zg: Dictionary) -> void:
	var t0 := float(zg.get("from", 0.1))
	var seg := maxf(float(zg.get("seg", 0.2)), 0.02)
	var n := int(zg.get("n", 3))
	var a := act_t - act_dt
	zig_on = act_t > t0 and a < t0 + seg * n
	if not zig_on:
		return
	if zig_pts.is_empty():
		zig_pts.append(pos)
	var k := clampi(int(floorf((maxf(a, t0) - t0) / seg)), 0, n - 1)
	var half := deg_to_rad(float(zg.get("turn", 50.0))) * 0.5
	# 첫 마디는 겨눈 쪽으로 곧게: 처음부터 꺾으면 바로 앞 3~11m에 있는, 겨눈 적을 비껴 지나갔다. 그 뒤 좌우로 꺾어 겨눈 줄로 돌아온다.
	var ddir := skill_dir if k == 0 else skill_dir.rotated(half if k % 2 == 1 else -half)
	var span := minf(act_t, t0 + seg * float(k + 1)) - maxf(a, t0 + seg * float(k))
	var spd := float(zg.get("len", 9.0)) / seg
	_slide(ddir * spd * maxf(span, 0.0))
	vel = ddir * spd
	cur_speed = spd
	facing = ddir.angle()
	var done := int(floorf((act_t - t0) / seg))
	while zig_pts.size() < mini(done, n) + 1:   # 마디가 끝날 때마다 꺾인 자리
		zig_pts.append(pos)


## 이번 쓰기의 끝 시각: time + 맞힌 만큼 늘어난 시간(def.extend {need, per_hit, max} — 맞힌 수가 need 이상이면 per_hit초씩, 최대 max).
func skill_time(def: Dictionary) -> float:
	var t := float(def.get("time", 0.5))
	if def.get("extend") is Dictionary:
		var ex: Dictionary = def["extend"]
		var need := int(ex.get("need", 1))
		var n := cast_kills if str(ex.get("on", "hit")) == "kill" else cast_hits   # on = kill: 쓰러뜨린 만큼(쌍탄 폭주 a2)
		skill_ext = 0.0 if n < need else minf(float(ex.get("max", 0.5)), float(ex.get("per_hit", 0.1)) * float(n - need + 1))
		t += skill_ext
	return t


## 성훈 님 12-17 18:02 「휠윈드는 한 번만 누르면 2초 돌게 — 코스트를 계속 쓰는 게 아니야. 너무 느리고 캐릭터도 느려져,
## 빠르게 도는 느낌으로」 → 누르고 있기·초당 룬빛을 빼고, 도는 동안 걸음 늦춤(0.55배)도 뺌(move_k 1.0).
func _tick_spin(cmd: PlayerCmd, def: Dictionary, dt: float) -> void:
	var min_t := float(def.get("min_time", 0.3))
	if _dash_buf > 0.0 and dash_cd_t <= 0.0 and act_t >= min_t:
		_end_skill()
		_start_dash(cmd)
		return
	var spin_t := float(def.get("time", 2.0))
	if def.get("spin_end") is Dictionary:   # 끝 내리찍기(회리 b2 폭풍의 눈): 돌기가 끝나면 솟구쳐 올라 내리찍고 끝
		var se: Dictionary = def["spin_end"]
		if act_t >= spin_t:
			if float(se.get("leap", 0.0)) > 0.0 and not spin_end_done:   # 유성 방패(빛길 활강 b2): 높이 뛰어 앞으로 떨어짐
				var lt := maxf(float(se.get("hit", 0.32)), 0.05)
				_slide(skill_dir * float(se["leap"]) / lt * minf(act_dt, maxf(spin_t + lt - (act_t - act_dt), 0.0)))
			if not spin_end_done and act_t >= spin_t + float(se.get("hit", 0.32)):
				spin_end_done = true
				skill_strike = _spin_end_i(def)
			if act_t >= spin_t + float(se.get("total", 0.55)):
				_end_skill()
			return
	if act_t >= spin_t:
		_end_skill()
		return
	# 커서 쪽으로(돌면서 끌고 다니는 회오리 — D4·로아 휠윈드). 커서가 발밑이면 제자리에서 돈다
	var to := cmd.cursor - pos
	if to.length() > 0.6:
		var spd := speed * float(def.get("move_k", 1.0))
		var step := to.normalized() * minf(spd * dt, to.length() - 0.5)
		_slide(step)
		vel = to.normalized() * spd
		cur_speed = spd
		skill_dir = to.normalized()
		facing = skill_dir.angle()
	if def.get("loop") is Dictionary and (zig_pts.is_empty() or (zig_pts[zig_pts.size() - 1] as Vector2).distance_to(pos) >= 0.5):
		zig_pts.append(pos)   # 도는 빛길: 달린 길(고리 찾기)
	var period := float(def.get("tick", 0.2))
	var first := float(def.get("first", 0.08))
	var n := int(floorf((act_t - first) / period)) + 1 if act_t >= first else 0
	if n > skill_tick_n:
		skill_tick_n = n
		skill_strike = 0


func _spin_end_i(def: Dictionary) -> int:
	var st: Array = def.get("strikes", [])
	for i in st.size():
		if bool((st[i] as Dictionary).get("spin_end", false)):
			return i
	return 0


func _end_skill() -> void:
	if act == Act.SKILL and skills.has(skill_key):
		skill_end_n += 1
		skill_end_id = Gear.skill_id(skills[skill_key])
	act = Act.FREE
	act_t = 0.0
	zig_on = false
	ghost_on = false
	vel = Vector2.ZERO
	cur_speed = 0.0


## 공격력 배수(전쟁 함성 강화 중이면 더 셈).
func dmg_mul() -> float:
	return (1.0 + (buff_dmg if buff_t > 0.0 else 0.0)) * growth.prime_k() * (1.0 + growth.oath("dmg") + growth.gear("dmg")) * (1.0 + growth.gear("wdmg"))


## 초당 생명·룬빛 회복(싸움 밖 배수 전). 정보 창·툴팁이 같은 값을 읽는다.
func hp_regen_per_sec() -> float:
	return regen + hp_max * (regen_pct + growth.oath("regen")) + regen_bonus + growth.gear("regen")


func rune_regen_per_sec() -> float:
	return (rune_regen + rune_regen_bonus) * (1.0 + Gear.capped("rune_regen", growth.gear("rune_regen")))


## 싸움 밖(회복 배수 적용 중)인가.
func is_calm() -> bool:
	return since_fight >= calm_time


## 방어력이 막는 몫(판 10): 방어력 ÷ (방어력 + c0 + c1 × 적 레벨), 상한 caps.armor. 적 레벨을 모르면 내 레벨로 셈.
func armor_cut(foe_lv := -1) -> float:
	var a := growth.gear("armor")
	if a <= 0.0 or Gear.opt10.is_empty():
		return 0.0
	var c: Array = Gear.opt10.get("armor_c", [100.0, 6.0])
	return Gear.capped("armor", a / (a + float(c[0]) + float(c[1]) * float(foe_lv if foe_lv > 0 else level)))


## 행동 불가 시간 감소(판 10): 휘청거림·넘어짐·속박 시간과 밀려나는 거리에 곱하는 배.
func tenacity_k() -> float:
	return 1.0 - Gear.capped("tenacity", growth.gear("tenacity"))


## 맞음. foe_lv = 친 적의 레벨(방어력 셈), from = 공격이 온 자리(방패 막기가 앞·뒤를 가림). 돌려주는 것: 실제로 맞았나(무적·쓰러짐이면 false).
func take_hit(amount: float, foe_lv := -1, from := Vector2.INF) -> bool:
	if act == Act.DOWN or iframe_t > 0.0:
		return false
	if _still_t < STILL_T:   # 초반에 받는 피해 줄임은 싸우거나 움직이는 동안만 — 손 놓고 서 있으면 제값(성훈 님 12-22 15:37)
		amount *= growth.early_hurt_k()
	var g0 := Gear.capped("guard", growth.oath("guard") + growth.gear("guard") + (growth.gear("after_hit_guard") if brace_t > 0.0 else 0.0))
	var tg := clampf(tree_guard(), 0.0, maxf(float(growth.tree_cfg.get("guard_cap", 0.6)) - g0, 0.0))   # 패시브 나무 몫은 함께 60%까지
	amount *= maxf((1.0 - g0 - tg) * (1.0 - armor_cut(foe_lv)), 1.0 - Gear.capped("hurt_all", 0.9))   # 수호의 맹세 · 장비 성벽 · 버팀 룬 · 나무(둘러싸여도·물러서지 않기·버티는 자세)
	if growth.gear("after_hit_guard") > 0.0:
		brace_t = AFTER_T
	if boon_t > 0.0:
		amount *= 1.0 - float(boon.get("guard", 0.0))
	amount *= device_hurt
	if pour_hurt_t > 0.0:   # 유물 심지: 붓는 동안 더 아픔(대신 더 나음)
		amount *= 1.0 + growth.lamp("pour_hurt")
	if blocks(from):   # 잿빛 방벽(파수꾼 E): 받는 피해를 줄이고, 버티는 만큼 불씨가 가득 찬다(받아치기 세짐)
		amount *= 1.0 - float(skills[skill_key].get("guard_reduce", 0.7))
		guard_hits += 1
		block_t = 0.0
		embers = ember_max
	if embers > 0:   # 불씨가 있는 동안 받는 피해 줄어듦(성채의 불 — 공격이자 방어)
		amount *= 1.0 - (ember_guard + growth.gear("ember_guard")) * float(embers)
	if ward_max > 0.0:
		_ward_wait = ward_delay
		if ward > 0.0:
			var soak := minf(ward, amount)
			ward -= soak
			amount -= soak
			if ward <= 0.0:
				ward_broke_n += 1
	if hp - amount <= 0.0 and _try_undying():
		amount = maxf(hp - 1.0, 0.0)
	if hp - amount <= 0.0 and cheat_cd <= 0.0:   # 꺼지지 않는 숨(체력 40 가): 쓰러질 공격을 한 번 버팀 — 생명 left로, safe초 무적
		var cd := growth.tree_node("vit.cheat_death")
		if not cd.is_empty():
			amount = 0.0
			hp = hp_max * float(cd.get("left", 0.2))
			iframe_t = maxf(iframe_t, float(cd.get("safe", 1.0)))
			cheat_cd = float(cd.get("cd", 120.0))
			cheat_n += 1
	hit_taken_n += 1
	last_hit = amount
	hp -= amount
	since_fight = 0.0
	hurt_flash = 0.0
	if hp <= 0.0:
		hp = 0.0
		act = Act.DOWN
		down_t = 0.0
		path.clear()
		vel = Vector2.ZERO
		cur_speed = 0.0
	return true


## 맞은 뒤 몸이 묶이나(World가 맞은 다음에 부름, g1.3.390). rank = 친 적 등급, move·fx = 보스·네임드 기술 이름과 그 판정의 모양
## (보통 공격·남는 장판은 ""). 넘어짐은 balance knock.moves(찍기·도약·돌진)의 fx slam·rush·cart 판정만 — 같은 기술의 고리·금은 안 넘어뜨림.
## 돌려주는 것: "knock" | "stagger" | "".
func hurt_react(rank: String, fx: String, from: Vector2, move := "") -> String:
	if act == Act.DOWN or not alive:
		return ""
	var kn: Dictionary = _hurt_cfg.get("knock", {})
	if bool(kn.get("on", false)) and rank in (kn.get("ranks", []) as Array) and move in (kn.get("moves", []) as Array) and fx in (kn.get("fx", []) as Array) \
			and held_kind != "knock" and held_kind != "rise" and knock_safe_t <= 0.0 \
			and (last_hit > 0.0 or not bool(kn.get("ward_saves", false))):   # 보호막이 다 막아 낸 한 방에는 안 넘어짐
		_hold("knock", float(kn.get("time", 1.2)) * tenacity_k(), from)
		knock_safe_t = float(kn.get("time", 1.2)) + float(kn.get("again", 10.0))
		knock_n += 1
		var d := pos - from
		push(d.normalized() if d.length_squared() > 1e-4 else Vector2.from_angle(facing + PI), float(kn.get("push", 1.2)) * tenacity_k())
		return "knock"
	var st: Dictionary = _hurt_cfg.get("stagger", {})
	if bool(st.get("on", false)) and rank in (st.get("ranks", []) as Array) and last_hit >= hp_max * float((st.get("frac_class", {}) as Dictionary).get(class_id, st.get("frac", 0.15))) \
			and held_kind == "" and stagger_safe_t <= 0.0 and not (bool(st.get("skill_armor", false)) and act == Act.SKILL):   # 기술을 쓰는 동안은 비틀지 않음(g1.3.401)
		_hold("stagger", float(st.get("time", 0.4)) * tenacity_k(), from)
		stagger_safe_t = float(st.get("again", 2.0))
		stagger_n += 1
		return "stagger"
	return ""


## 하던 평타·기술을 끊고 묶음(넘어짐은 친 쪽을 보며 — 뒤로 넘어짐).
func _hold(kind: String, t: float, from: Vector2) -> void:
	if act == Act.ATTACK:
		_end_attack()
	elif act == Act.SKILL:
		_end_skill()
	elif act == Act.DASH:
		act = Act.FREE
	attack_target = -1
	stop()
	held_kind = kind
	held_t = t
	held_age = 0.0
	var d := from - pos
	if kind == "knock" and d.length_squared() > 1e-4:
		facing = d.angle()


## 묶인 동안: 움직이지 못함(떠밀림은 tick 앞에서 그대로). 누운 채 대시 = 구르며 일어남. 묶여 있으면 true.
func _tick_held(cmd: PlayerCmd, dt: float) -> bool:
	held_age += dt
	held_t -= dt
	vel = Vector2.ZERO
	cur_speed = 0.0
	var kn: Dictionary = _hurt_cfg.get("knock", {})
	if held_kind == "knock" and _dash_buf > 0.0 and dash_cd_t <= 0.0 and held_age >= float(kn.get("roll_after", 0.25)):
		held_kind = ""
		held_t = 0.0
		_dash_buf = 0.0
		rise_roll_n += 1
		_start_dash(cmd)
		iframe_t = maxf(iframe_t, float(kn.get("rise_iframe", 1.0)))
		return true
	if held_kind == "rise":   # 일어나며 몸이 옮겨 감(g1.3.394 길잡이 = 뒤로 짚고 넘어 구름): [거리 m, 시작 초, 끝 초] — 동작(forge/hurt.py ROLL_H)과 같은 박자
		var mv: Array = (kn.get("rise_move", {}) as Dictionary).get(class_id, [])
		if mv.size() == 3 and float(mv[2]) > float(mv[1]):
			var span := float(mv[2]) - float(mv[1])
			var u0 := clampf((held_age - dt - float(mv[1])) / span, 0.0, 1.0)
			var u1 := clampf((held_age - float(mv[1])) / span, 0.0, 1.0)
			var step := float(mv[0]) * (u1 * u1 * (3.0 - 2.0 * u1) - u0 * u0 * (3.0 - 2.0 * u0))
			if step > 0.0:
				_slide(Vector2.from_angle(facing + PI) * step)
	if held_t > 0.0:
		return true
	if held_kind == "knock":   # 다 누웠음 → 일어남(일어나는 동안 무적)
		held_kind = "rise"
		held_age = 0.0
		held_t = float(kn.get("rise", 1.0))
		iframe_t = maxf(iframe_t, held_t)
		return true
	held_kind = ""
	held_t = 0.0
	return false


## 패시브 나무가 줄이는 받는 피해(합, 끝은 take_hit에서 guard_cap): 둘러싸여도 · 물러서지 않기 · 버티는 자세.
func tree_guard() -> float:
	var t := 0.0
	var ts := growth.tree_node("vit.thick_skin")
	if not ts.is_empty():
		t += minf(float(ts.get("per", 0.02)) * float(tree_near), float(ts.get("max", 0.16)))
	var ls := growth.tree_node("vit.last_stand")
	if not ls.is_empty() and hp < hp_max * float(ls.get("below", 0.5)):
		t += float(ls.get("cut", 0.15))
	var st := growth.tree_node("vit.steady")
	if not st.is_empty() and act == Act.SKILL:
		t += float(st.get("cut", 0.1))
	return t


## 생명으로 쓰는 기술(지능 28 나): 룬빛 cost가 모자랄 때 쓸 생명(모자란 룬빛 1마다 최대 생명 × per). 못 쓰면 −1(칸 없음 · 쓰고 나면 생명이 floor 아래).
func blood_cost(cost: float) -> float:
	var bc := growth.tree_node("int.blood_cast")
	if bc.is_empty() or rune >= cost:
		return -1.0 if bc.is_empty() else 0.0
	var life := (cost - rune) * float(bc.get("per", 0.005)) * hp_max
	return life if hp - life >= hp_max * float(bc.get("floor", 0.2)) - 1e-4 else -1.0


## 채우는 손(지능 4 나): 이 평타가 채우는 룬빛 배(남은 수를 하나 씀).
func refill_k() -> float:
	if refill_n <= 0:
		return 1.0
	refill_n -= 1
	return float(growth.tree_node("int.refill").get("k", 2.0))


## 걷는 빠르기에 더하는 몫: 기술 덤·숨등 덤·바람길 + 가벼운 발(민첩 4 나, 함께 move_cap까지 — 앞의 것이 이미 넘으면 그대로).
func move_extra() -> float:
	var x := (buff_speed if buff_t > 0.0 else 0.0) + (float(boon.get("speed", 0.0)) if boon_t > 0.0 else 0.0) + haste_k + device_speed
	if after_dodge_t > 0.0:
		var ad := growth.tree_node("agi.after_dodge")
		if not ad.is_empty():
			x = minf(x + float(ad.get("speed", 0.2)), maxf(x, float(growth.tree_cfg.get("move_cap", 0.4))))
	var top: Dictionary = Gear.opt10.get("caps", {})   # 잠깐 켜지는 것까지 더한 이동 속도의 끝(판 10)
	if top.has("speed_all") and speed > 0.0:
		x = minf(x, maxf(_speed_base * (1.0 + float(top["speed_all"])) / speed - 1.0, 0.0))
	return x


## 치명 배: 장비 치명 피해 + 급소 거리(민첩 28 나 — 직업 제 거리에서 맞힌 적이면 crit_mul만큼 더).
func crit_k(e: Enemy) -> float:
	var fc := growth.tree_node("agi.far_crit")
	if fc.is_empty() or e == null:
		return crit_mul
	var dr: Array = (fc.get("dist", {}) as Dictionary).get(class_id, [])
	if dr.size() < 2:
		return crit_mul
	var d := pos.distance_to(e.pos) - e.radius
	return Gear.capped("crit_mul", crit_mul + (float(fc.get("crit_mul", 0.15)) if d >= float(dr[0]) and d <= float(dr[1]) else 0.0))


## 넓은 마무리(힘 4 나): 평타 마지막 타 넓이 배 — 장비 넓힘·지능 길과 더해 area_cap(60%)까지만.
func combo_wide_k() -> float:
	var wl := growth.tree_node("str.wide_last")
	if wl.is_empty():
		return 1.0
	var base := growth.gear("area") + tree_area()
	return 1.0 + clampf(float(wl.get("wide", 0.4)), 0.0, maxf(float(growth.tree_cfg.get("area_cap", 0.6)) - base, 0.0))


## 몸이 곧 힘(체력 28 가): 장비·맹세·나무로 늘어난 최대 생명(레벨 몫 뺌) 1배마다 피해 +per, 끝 max.
func life_power_k() -> float:
	var lp := growth.tree_node("vit.life_power")
	if lp.is_empty():
		return 0.0
	var lv_hp := _hp_base * growth.life_k()
	var extra := maxf(hp_max / maxf(lv_hp, 1.0) - 1.0, 0.0)
	return minf(float(lp.get("per", 0.06)) * extra, float(lp.get("max", 0.18)))


## 쓰러질 피해: 버티는 중이면 생명 1, 아니면 낀 고유 룬 가운데 on = lethal인 것이 준비됐으면 버티기 시작.
func _try_undying() -> bool:
	if undying_t > 0.0:
		return true
	if undying_cd > 0.0 or growth == null:
		return false
	for id: String in growth.unique_ids():
		var u := growth.unique_on(id)
		var pr: Dictionary = u.get("proc", {})
		if str(pr.get("on", "")) != "lethal":
			continue
		var d: Dictionary = (pr.get("do", {}) as Dictionary).get("undying", {})
		undying_t = float(d.get("time", 3.0))
		undying_leech = float(d.get("leech", 0.0))
		undying_cd = float(pr.get("cd", 90.0))
		undying_n += 1
		undying_id = id
		return true
	return false


func revive_at(p: Vector2) -> void:
	hp = hp_max
	ward = ward_max
	_heal_left = 0.0
	refill_flask()
	act = Act.FREE
	down_t = 0.0
	held_kind = ""
	held_t = 0.0
	iframe_t = 1.5
	place(p)


## 숨등의 빛을 붓는다: 한 번 붓는 양까지(모자라면 있는 만큼). 앞몫(burst)은 바로, 나머지는 flask_time초에 걸쳐. 행동을 끊지 않음.
## 숨등 심지(growth.lamp, 12-23): 붓는 양·바로 낫는 몫·다시 붓기·덤 시간을 바탕 값에 더함. 낫는 양은 「붓는 빛 ÷ 바탕 sip」이라
## 한 번에 더 붓는 심지는 한 번에 더 낫고 그만큼 빛을 더 씀(빛 하나당 회복은 같음). 유물 둘: pour_hurt · low_full.
func pour() -> bool:
	if act == Act.DOWN or hp >= hp_max or pour_wait > 0.0:
		return false
	var lc: Dictionary = _light_cfg.get("lamp", {})
	var low_full := growth.lamp("low_full") > 0.0
	if light < float(_light_cfg.get("min_pour", 5.0)) or (low_full and hp > hp_max * float(lc.get("low_full_at", 0.3))):
		dry_n += 1   # 빈 소리(빛이 모자람 · 「낮을 때만」 심지인데 아직 생명이 많음)
		return false
	var used := minf(light, maxf(light_sip + growth.lamp("sip"), 5.0))
	light -= used
	var share := used / light_sip
	var heal := hp_max * flask_heal * share * (1.0 + Gear.capped("flask", growth.gear("flask")) + float(growth.tree_node("vit.lamp_heal").get("heal", 0.0)))   # 장비 「머금음」 · 밝은 숨등(체력 4 나)
	if growth.lamp("pour_hurt") > 0.0:
		heal *= 1.0 + float(lc.get("pour_hurt_heal", 0.2))
		pour_hurt_t = flask_time
	var now := heal * (1.0 if low_full else clampf(float(_light_cfg.get("burst", 0.0)) + growth.lamp("burst"), 0.0, 1.0))
	hp = minf(hp + now, hp_max)
	_heal_left += heal - now
	_heal_rate = _heal_left / maxf(flask_time, 0.05)
	var lw := growth.lamp("wait")
	pour_wait = maxf(float(_light_cfg.get("wait", 0.0)) + lw, 0.1) if lw != 0.0 else float(_light_cfg.get("wait", 0.0))
	pour_n += 1
	drink_n += 1
	pour_amount = share
	if not boon.is_empty():   # 직업 덤: 파수꾼 = 덜 아픔, 길잡이 = 빨라짐, 점등사 = 룬빛
		boon_t = (float(boon.get("time", 0.0)) + growth.lamp("boon_t")) * share
		add_rune(float(boon.get("rune", 0.0)) * share)
	add_rune(growth.lamp("boon_rune") * share)   # 심지 「덤 하나 더: 룬빛」
	return true


## 심지 「덤 하나 더: 둘레 적 밀침」: 부은 순간 lamp.push_r m 안 적을 바깥으로(버티는 적 poise는 그대로).
func _lamp_push(w: World) -> void:
	var r := float((_light_cfg.get("lamp", {}) as Dictionary).get("push_r", 3.0))
	for e: Enemy in w.active:   # 한 번 붓는 순간뿐이라 깨어 있는 적을 다 봄(칸 나눔표는 적 차례에 새로 짜여 첫 칸엔 비어 있음)
		if not e.alive or e.state == Enemy.State.DEAD:
			continue
		var d := e.pos - pos
		if d.length() > r + e.radius or e.poise:
			continue
		e.knock_v = (d.normalized() if d.length() > 0.05 else Vector2.from_angle(facing)) * growth.lamp("boon_push") * Enemy.KNOCK_DECAY
	lamp_push_n += 1
	w.events.push(&"lamp_push", {"pos": pos, "r": r})


## 빛을 담는다. 돌려주는 것: 정말 담긴 양(가득이면 0).
func add_light(v: float) -> float:
	var was := light
	light = clampf(light + v, 0.0, light_cap)
	return light - was


## 켠 등불 수가 바뀌었다: 담는 양이 는다(늘어난 몫은 채워 준다).
func set_lamps(n: int) -> void:
	var was := light_cap
	lamps_lit = n
	growth.lantern.lamps = n
	refresh_light_cap()
	light = clampf(light + maxf(light_cap - was, 0.0), 0.0, light_cap)


func refresh_light_cap() -> void:
	var base := float(_light_cfg.get("cap", 100)) + float(_light_cfg.get("cap_lamp", 0)) * lamps_lit
	light_cap = minf(base, float(_light_cfg.get("cap_max", base))) * (1.0 + growth.perk_cap) + growth.oath("flask") * light_sip   # 연금술의 맹세 = 한 번 더
	light = minf(light, light_cap)


## 처치 하나마다 숨등에 빛이 담긴다(강한 적일수록 많이). 돌려주는 것: 담긴 양.
## share = 큰 무리에 더 세운 적의 몫(Enemy.share).
func on_kill(rank := "", share := 1.0) -> float:
	if growth.gear("kill_hp") > 0.0 and act != Act.DOWN:
		var heal := growth.gear("kill_hp") * share
		var top := float((Gear.opt10.get("caps", {}) as Dictionary).get("kill_hp_s", 0.0)) * hp_max
		if top > 0.0:   # 1초에 최대 생명력의 kill_hp_s까지만(판 10): 무리를 쓸 때 안 죽는 몸이 되지 않게
			heal = clampf(heal, 0.0, maxf(top - _kill_healed, 0.0))
			_kill_healed += heal
		hp = minf(hp + heal, hp_max)   # 장비 「처치 시 생명력 회복」
	var g: Dictionary = _light_cfg.get("gain", {})
	return add_light(float(g.get(rank, g.get("normal", 0.0))) * maxf(1.0 + growth.lamp("gain_k"), 0.0) * share)   # 심지 「처치 때 담김」


## 다음 레벨까지 필요한 경험치(이번 레벨 기준).
func xp_next() -> float:
	return growth.xp_need()


## 성장 상태를 통째로 바꿔 끼운다(직업 바꾸기·저장 불러오기). 능력치를 다시 얹고 체력을 채운다.
func set_growth(g: Growth) -> void:
	var changed := g.class_id != class_id
	growth = g
	if _data != null:
		growth.tree_cfg = _data.balance.get("passive", {})
		growth.lantern.cfg = _data.balance.get("lantern", {})
		growth.lantern.lamps = lamps_lit
	growth.set_class(class_id)
	if changed:   # 다른 직업의 칸은 새 직업 기본 칸으로(배운 글자·기술 랭크는 캐릭터 것이라 남음)
		growth.skill_slots = {}
	growth.art_weapon = _data.art_weapons(class_id) if _data != null else {}
	growth.set_default_slots(_data.loadout(class_id) if _data != null else {})
	var ok := str(_data.kit(class_id).get("offhand", "")) if _data != null else ""
	if ok != growth.offhand_kind:   # 쥔 무기가 보조를 쓰나(12-23 장비 12칸) — 양손 무기면 낀 보조는 잠김
		growth.offhand_kind = ok
		growth._recount_gear()
	rebuild_skills()
	refresh_stats(true)


## 칸(skill_q…ult) → 끼운 기술 정의를 다시 만든다(g1.3.178). F = E·R 두 글자의 낱말(짝 없으면 기본 낱말 그대로).
func rebuild_skills() -> void:
	if _data == null:
		return
	var pool := _data.skill_pool(class_id)
	var e := str(growth.skill_slots.get("skill_e", ""))
	var r := str(growth.skill_slots.get("skill_r", ""))
	var w := _data.word_for(e, r)
	if w != "" and pool.has(w):
		growth.skill_slots["ult"] = w
	skills.clear()
	_skills_src.clear()
	_recast_base.clear()
	var mods_cfg: Dictionary = _data.balance.get("mods", {})
	for k: StringName in SKILL_KEYS:
		var id := str(growth.skill_slots.get(str(k), ""))
		if pool.has(id):   # g1.3.194 기술 진화·룬 변형을 입힌 정의(ArtForge — 원래 정의는 그대로)
			skills[k] = ArtForge.build(pool[id], growth.evo_keys(id, pool[id]), growth.mods_of(id), mods_cfg)
			_skills_src[k] = skills[k]
			if not skill_cd.has(k):
				skill_cd[k] = 0.0
	apply_gear()


## 칸에 기술 끼우기(스킬 창). 스킬을 쓰는 중이면 안 된다. 성공하면 true.
func equip_skill(k: StringName, id: String) -> bool:
	if act == Act.SKILL or _data == null:
		return false
	var pool := _data.skill_pool(class_id)
	if not pool.has(id) or not growth.slot_skill(k, pool[id]):
		return false
	rebuild_skills()
	return true


## 레벨을 바로 정한다(시험·캡처 도구). 단련 점은 새 레벨 기준으로 남는다.
func set_level(lv: int, xp_left: float) -> void:
	growth.level = clampi(lv, 1, growth.max_level())
	growth.xp = xp_left
	growth.set_open_all(growth.open_all)
	refresh_stats(true)


## 경험치를 더한다. 돌려주는 값 = 오른 레벨 수(0이면 그대로). 오르면 능력치가 다시 얹히고 체력이 가득 찬다.
func add_xp(v: float) -> int:
	var ups := growth.add_xp(v)
	if ups > 0:
		refresh_stats(act != Act.DOWN)
	return ups


func refill_flask() -> void:
	light = light_cap


func add_rune(v: float) -> void:
	rune = clampf(rune + v, 0.0, rune_max)


## 이동 명령: 새로 누르면 바로 길을 정하고, 누르고 있으면 커서를 따라간다.
## 곧게 갈 수 있으면 매 칸 바로 갱신(가벼움), 벽을 돌아가야 하면 hold_repath 간격으로만 길을 다시 찾는다.
## g1.3.113: 바위·건물 쪽으로 누르고 있어 고른 곳이 바로 발밑이면(벽에 비비며 제자리) 커서 둘레의 가장 가까운
## 걸을 곳으로 미끄러져 간다(디아블로4·POE식 — 벽을 따라 커서 쪽으로). 너무 빙 도는 길이면 그대로 선다.
func _read_move(cmd: PlayerCmd) -> void:
	if not (cmd.move_held or cmd.move_pressed):
		return
	# 누르고 있는 커서가 발밑 가까이면(몸 위) 그 자리에서 빙글빙글 떨지 않게 움직이지 않는다.
	if not cmd.move_pressed and cmd.cursor.distance_squared_to(pos) < HOLD_DEAD * HOLD_DEAD:
		return
	var goal := nav.resolve_target(cmd.cursor, pos, snap)
	if goal == Vector2.INF:
		return
	if slide_reach > 0.0 and goal.distance_squared_to(pos) < 0.09 and cmd.cursor.distance_squared_to(pos) > 1.0:
		goal = _slide_goal(cmd.cursor, goal)
	if nav.line_clear(pos, goal):
		path.clear()
		path.append(goal)
		_last_goal = goal
		return
	# 길을 잃었나: 싸우거나 맞아 멈추면 길이 지워진다. 커서가 그대로라고 다시 안 찾으면 누르고 있어도 제자리에 선다(g1.3.336, 수도원 봇이 찾음)
	var lost := path.is_empty() and goal.distance_squared_to(pos) > 0.25
	var moved_goal := _last_goal == Vector2.INF or goal.distance_squared_to(_last_goal) > 0.25
	if cmd.move_pressed or (_repath_cd <= 0.0 and (moved_goal or lost)):
		set_path(nav.find_path(pos, goal))
		_stay_near_side(cmd.cursor)
		_last_goal = goal
		_repath_cd = hold_repath if not path.is_empty() else hold_repath * 6.0   # 갈 수 없는 곳이면 드문드문


## 막힌 곳(바위·담·집)을 눌렀는데 붙인 자리가 그 너머라 빙 돌아가게 되면, 돌지 않고 누른 쪽 바로 앞까지만 간다(g1.3.548).
## 사람 손 돌아다니기에서 딴 쪽으로 달린 69번 가운데 48번이 이것이었다. 작은 바위처럼 조금만 도는 길은 그대로 돈다.
func _stay_near_side(cursor: Vector2) -> void:
	if path.is_empty() or nav.walkable(cursor):
		return
	var length := 0.0
	var prev := pos
	for q in path:
		length += prev.distance_to(q)
		prev = q
	if length <= pos.distance_to(prev) * 1.5 + 1.5:
		return
	var front := nav.front_of(cursor, pos)
	if front == Vector2.INF or front.distance_squared_to(pos) < 1.0:
		return   # 이미 그 앞에 서 있다: 또 누른 것은 돌아서라도 가겠다는 뜻(그대로 세우면 헛누름이 는다)
	path.clear()
	path.append(front)


## 막혔을 때 미끄러질 곳: 커서에서 가장 가까운 걸을 곳(slide_reach 안). 길이가 곧은 거리 × slide_detour를 넘으면 원래 자리.
func _slide_goal(cursor: Vector2, fallback: Vector2) -> Vector2:
	var near := nav.nearest_walkable(cursor, minf(slide_reach, cursor.distance_to(pos)))
	if near == Vector2.INF or near.distance_squared_to(pos) < 0.25:
		return fallback
	if near.distance_to(cursor) >= cursor.distance_to(pos) - 0.3:
		return fallback   # 커서 쪽으로 더 가까워지지 않으면 의미 없음
	if nav.line_clear(pos, near):
		return near
	if _repath_cd > 0.0 and _last_goal != Vector2.INF:
		return _last_goal
	var p := nav.find_path(pos, near)
	path_searches += 1
	if p.is_empty() or p[p.size() - 1].distance_squared_to(near) > 0.25:
		return fallback
	var length := 0.0
	var prev := pos
	for q in p:
		length += prev.distance_to(q)
		prev = q
	if length > pos.distance_to(near) * slide_detour + 1.0:
		return fallback
	return near


func set_path(p: PackedVector2Array) -> void:
	path = p
	path_searches += 1


func _move(dt: float) -> void:
	if path.is_empty():
		vel = Vector2.ZERO
		cur_speed = 0.0  # 즉시 멈춤(Q2 1-7)
		return
	# 속도 크기는 시간 상수 accel_tau로 붙고(프레임 수와 무관), 방향은 바로 다음 점 쪽(디아블로·로아식 반응).
	var k := 1.0 - exp(-dt / accel_tau) if accel_tau > 0.0 else 1.0
	cur_speed = lerpf(cur_speed, speed * (1.0 + move_extra()) * _drag_k(), k)
	var budget := cur_speed * dt
	var start := pos
	# 한 칸 안에서 여러 꺾임점을 지나도 속도를 잃지 않게 남은 거리만큼 이어서 간다.
	# g1.3.113 꺾임점 둥글게: 꺾임점 corner_look 앞부터는 길을 따라 그만큼 앞선 점(당근)을 보고 가서
	# 꺾임점에서 몸이 '딱' 꺾이지 않고 짧은 호를 그린다. 당근까지 곧게 갈 수 없으면(벽 모서리) 꺾임점 그대로.
	var guard := 8
	while budget > 1e-6 and not path.is_empty() and guard > 0:
		guard -= 1
		_pop_passed()
		var tgt := path[0]
		var carrot := false
		if corner_look > 0.0 and path.size() >= 2 and pos.distance_squared_to(path[0]) < corner_look * corner_look:
			var c := _carrot(corner_look)
			if nav.line_clear(pos, c):
				tgt = c
				carrot = true
		var seg := tgt - pos
		var dist := seg.length()
		if dist <= maxf(budget, 1e-6):
			pos = tgt
			budget -= dist
			if not carrot:
				path.remove_at(0)
		else:
			var go := seg / dist * budget
			if nav.walkable(pos + go) or not nav.walkable(pos):
				pos += go
			else:
				_slide(go)   # 모서리를 스치며 막힌 칸으로 들어가지 않게(g1.3.273)
			budget = 0.0
	var step := pos - start
	walked += step.length()
	if step.length_squared() > 1e-10:
		vel = step / dt
		_turn_toward(step.angle(), dt)
	if path.is_empty():
		vel = Vector2.ZERO
		cur_speed = 0.0


## 지나간 꺾임점 버리기: 꺾임점 가까이(corner_look 안)이고 다음 점이 곧게 보이면 이미 돈 것.
func _pop_passed() -> void:
	if corner_look <= 0.0:
		return
	var r2 := corner_look * corner_look
	while path.size() >= 2 and pos.distance_squared_to(path[0]) < r2 * 0.25 and nav.line_clear(pos, path[1]):
		path.remove_at(0)


## 지금 자리에서 길을 따라 look만큼 앞선 점.
func _carrot(look: float) -> Vector2:
	var cur := pos
	var left := look
	for q in path:
		var d := cur.distance_to(q)
		if d >= left:
			return cur + (q - cur) / d * left
		left -= d
		cur = q
	return cur


func _turn_toward(target_angle: float, dt: float) -> void:
	facing = rotate_toward(facing, target_angle, turn_rate * dt)
