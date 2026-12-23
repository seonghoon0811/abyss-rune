class_name LifeMoves
## 마을 사람·길동무가 살아가는 몸짓 고르기(성훈 님 12-23 「몇 개 없는 모션으로 덕지덕지」).
## 동작은 tools/assets/life_moves.py가 여러 곳의 자료(CMU 몸짓 기록·Mesh2Motion)를 깎아 구운 l_ 묶음.
## 여기서는 사람마다 걸음새와 서 있는 버릇을 정한다: 같은 사람은 늘 같은 걸음, 옆 사람과는 다른 걸음.

## 걸음새: 느린 것 → 빠른 것. 속도에 맞는 것을 골라 재생 빠르기를 조금만 맞춘다(많이 늦추면 겅중거린다).
const GAITS := {
	"man": [["l_walk_slow", "l_walk_plain", "l_walk_brisk", "l_trot", "l_run_a", "l_run_fast", "l_dash_b"],
		["l_walk_low", "l_walk_easy", "l_walk_brisk_b", "l_trot", "l_run_b", "l_run_fast", "l_dash_b"],
		["l_walk_stroll", "l_walk_relax", "l_walk_firm", "l_walk_stern", "l_trot", "l_run_a", "l_run_fast", "l_dash_b"],
		["l_walk_relax", "l_walk_b", "l_walk_quick", "l_walk_brisk", "l_trot", "l_run_b", "l_dash_b"],
		["l_walk_pocket", "l_walk_plain", "l_walk_brisk", "l_trot", "l_run_a", "l_run_fast", "l_dash_b"],
		["l_walk_behind", "l_walk_proud", "l_walk_firm", "l_walk_rush", "l_trot", "l_run_b", "l_dash_b"],
		["l_walk_folded", "l_walk_neutral", "l_walk_firm", "l_walk_cross", "l_trot", "l_run_a", "l_run_fast", "l_dash_b"],
		["l_walk_strut", "l_walk_akimbo", "l_walk_b", "l_walk_brisk_b", "l_trot", "l_run_b", "l_run_fast", "l_dash_b"]],
	"young": [["l_walk_slow", "l_walk_casual", "l_walk_quick", "l_walk_brisk_b", "l_trot", "l_run_b", "l_dash_b"],
		["l_walk_wary", "l_walk_happy", "l_walk_brisk", "l_trot", "l_run_a", "l_run_fast", "l_dash_b"],
		["l_walk_crowd", "l_walk_tail", "l_walk_quick", "l_walk_rush", "l_trot", "l_run_b", "l_dash_b"],
		["l_walk_pocket", "l_walk_casual", "l_walk_joy", "l_walk_brisk", "l_trot", "l_run_a", "l_run_fast", "l_dash_b"]],
	"woman": [["l_walk_f_b", "l_walk_f", "l_walk_quick", "l_walk_brisk", "l_run_f", "l_dash_f"],
		["l_walk_shy", "l_walk_g", "l_walk_happy", "l_walk_quick", "l_run_f", "l_dash_f"],
		["l_walk_formal", "l_walk_f_c", "l_walk_f", "l_walk_quick", "l_run_f", "l_dash_f"],
		["l_walk_akimbo", "l_walk_proud", "l_walk_quick", "l_walk_brisk", "l_run_f", "l_dash_f"],
		["l_walk_folded", "l_walk_neutral", "l_walk_happy", "l_walk_rush", "l_run_f", "l_dash_f"],
		["l_walk_monk", "l_walk_crowd", "l_walk_f", "l_walk_quick", "l_walk_brisk", "l_run_f", "l_dash_f"]],
	"old": [["l_walk_old", "l_walk_ache", "l_walk_slow", "l_walk_plain", "l_walk_quick", "l_trot"],
		["l_walk_ache", "l_walk_sad", "l_walk_down", "l_walk_easy", "l_walk_quick", "l_trot"],
		["l_walk_aged", "l_run_aged", "l_walk_behind", "l_walk_easy", "l_walk_quick", "l_trot"],
		["l_walk_monk", "l_walk_gloom", "l_walk_behind", "l_walk_plain", "l_walk_quick", "l_trot"]],
	"big": [["l_walk_strong", "l_walk_easy", "l_walk_firm", "l_walk_stern", "l_trot", "l_run_a", "l_dash_b"],
		["l_walk_stout", "l_walk_firm", "l_walk_stern", "l_trot", "l_run_a", "l_dash_b"]],
	"hurt": [["l_walk_limp", "l_walk_hurt", "l_walk_belly", "l_walk_down", "l_walk_quick", "l_trot"],
		["l_walk_lame_l", "l_walk_gloom", "l_walk_down", "l_walk_quick", "l_trot"],
		["l_walk_drag", "l_walk_lame_r", "l_walk_belly", "l_walk_quick", "l_trot"]],
	"child": [["l_walk_casual", "l_walk_happy", "l_walk_quick", "l_trot", "l_run_a", "l_run_fast", "l_dash_b"],
		["l_walk_casual", "l_walk_happy", "l_walk_quick", "l_run_f", "l_run_fast", "l_dash_f"],
		["l_play_march", "l_skip", "l_run_joy", "l_run_f", "l_run_fast", "l_dash_f"],
		["l_play_beast", "l_walk_joy", "l_play_super", "l_run_a", "l_run_fast", "l_dash_b"],
		["l_walk_happy", "l_play_plane", "l_walk_joy", "l_trot", "l_run_f", "l_dash_f"]],
}
const KEEP := [0.74, 1.3]     ## 지금 걸음의 재생 빠르기가 이 안이면 걸음을 바꾸지 않는다

## 서 있는 바탕 자세(사람마다 하나)와 그 사이에 하는 몸짓(사람마다 넷)
const STAND := {
	"man": ["idle", "l_idle_b", "l_wait_big", "l_stand_calm", "l_stand_shift", "l_wait", "l_listen", "l_idle_a", "l_wait_pocket", "l_wait_akimbo", "l_wait_behind", "l_wait_folded", "l_wait_neutral", "l_wait_proud", "l_wait_crowd", "l_wait_strut"],
	"young": ["l_wait_young", "l_idle_b", "l_stand_shift", "l_listen", "l_idle_a", "l_wait_pocket", "l_wait_crowd", "l_wait_rush", "l_wait_neutral"],
	"woman": ["idle", "l_wait_f", "l_stand_calm", "l_listen", "l_idle_b", "l_stand_hip", "l_wait_akimbo", "l_wait_folded", "l_wait_neutral", "l_wait_monk", "l_wait_crowd"],
	"old": ["l_wait_old", "tired", "idle", "l_stand_calm", "l_wait_aged", "l_wait_behind", "l_wait_monk"],
	"big": ["l_wait_big", "l_stand_shift", "fold_arms", "l_idle_a", "l_wait_stout", "l_wait_akimbo", "l_wait_proud", "l_wait_folded"],
	"hurt": ["l_hurt", "l_cold", "tired", "l_wait_gloom"],
	"child": ["idle", "l_wait_young", "l_idle_b", "l_wait_joy", "l_wait_sky", "l_wait_rush"],
}
const FIDGET := ["look_around", "fold_arms", "l_stretch", "l_yawn", "l_cold_b", "l_shrug", "l_shake", "l_drink", "l_stand_hip", "l_wait", "l_scared",
	"l_eat", "l_sew", "l_nod", "l_confused", "l_pay", "l_wipe", "l_search", "l_wait_watch", "l_wait_sky", "l_sip", "l_sip_b", "l_chug", "l_squat_pick"]
const TALK := ["talk", "l_talk_a", "l_talk_b", "l_talk_argue", "l_talk_point", "l_yes", "l_refuse", "l_laugh", "l_upset", "l_confused", "l_nod"]
const WEARY := ["tired", "l_hurt", "l_cold", "l_cold_b", "l_cry_b", "l_yawn", "l_shiver", "l_wait_gloom", "l_wait_drunk"]
## 무릎 꿇고 일하는 사람: 바탕 일(사람마다 하나)과 그 사이 손일. 일어나서 하는 일은 l_kneel_up으로 일어선 뒤에(NpcReact.stand_for)
const KNEEL := ["kneel_fix", "l_kn_tidy", "l_kn_search", "l_kn_tap", "l_kn_knead", "l_kn_sew", "l_kn_slice", "l_kn_wipe"]
const KNEEL_MORE := ["l_kn_tidy", "l_kn_search", "l_kn_tap", "l_kn_scoop", "l_kn_look", "l_kn_rest", "l_kn_mix", "l_kn_wash", "l_kn_eat", "l_kn_knead"]
const WORK := ["l_stretch", "l_wipe", "l_wait_akimbo", "l_pry", "l_tidy", "l_sip", "l_yawn", "l_stand_hip"]
const GROUND := ["sit_ground", "l_sg_rest", "l_sg_sew", "l_sg_gloom", "l_meditate", "l_sg_cold"]
const GROUND_MORE := ["l_sg_talk", "l_sg_eat", "l_sg_look", "l_sg_rest", "l_sg_slice", "l_sg_cold", "l_sg_talk_b", "l_sg_laugh"]
const CHAIR := ["sit_idle", "l_si_think", "l_si_weep", "l_si_sew"]
const CHAIR_MORE := ["l_si_look", "l_si_eat", "l_si_talk", "l_si_think", "l_si_talk_b", "sit_nod", "l_si_mix", "l_si_laugh"]
const SAT := ["l_cry_sit", "l_meditate", "l_cower", "l_cower_b"]
## 인사: 주인공이 다가오면 한 번. 다친 사람은 고개만 든다
const GREET := {"man": ["l_nod", "l_greet", "l_yes"], "young": ["l_greet", "l_nod"], "woman": ["l_bow", "l_nod", "l_greet"], "old": ["l_bow", "l_nod"],
	"big": ["l_nod", "l_yes"], "child": ["l_greet", "l_clap"], "hurt": []}
const LEANING := ["l_stand_calm", "l_stand_shift"]   ## 연장을 짚고 쉬는 몸짓
const HOLDING := ["idle", "l_stand_calm", "l_idle_b", "look_around", "l_nod"]   ## 손에 든 것이 있으면 팔을 크게 쓰지 않는 것만


## 몸을 낮춘 모양: stand 섬 · kneel 한 무릎 · ground 바닥에 앉음 · chair 걸터앉음 · crouch 웅크림
static func posture(clip: String) -> String:
	if clip.begins_with("l_cower"):
		return "crouch"
	if clip.begins_with("kneel") or clip.begins_with("l_kn_"):
		return "kneel"
	if clip == "sit_ground" or clip.begins_with("l_sg_") or clip in ["l_cry_sit", "l_meditate"]:
		return "ground"
	return "chair" if clip.begins_with("sit") or clip.begins_with("l_si_") else "stand"


static func kind(pr: Dictionary) -> String:
	if pr.has("gait"):
		return str(pr["gait"])
	var body := str(pr.get("body", "npc_m"))
	if body.begins_with("npc_child"):
		return "child"
	if body == "npc_elder":
		return "old"
	if body.begins_with("npc_f") or body == "npc_coat_f":
		return "woman"
	if body == "npc_smith" or float(pr.get("size", 1.0)) > 1.07:
		return "big"
	return "young" if body in ["npc_m2", "npc_dig"] else "man"


static func seed_of(pr: Dictionary) -> int:
	return absi(hash(str(pr.get("at", "")) + str(pr.get("name", "")))) % 9973


## 속도 v(m/s, 몸 크기로 나눈 값)에 맞는 [동작, 재생 빠르기]. now = 지금 하는 동작(자주 바꾸지 않게).
static func gait(who: String, pick: int, v: float, now: String) -> Array:
	var sets: Array = GAITS[who]
	var mine: Array = sets[pick % sets.size()]
	var k := v / maxf(CharacterModel.stride(now), 0.01)
	if now in mine and k >= KEEP[0] and k <= KEEP[1]:
		return [now, k]
	var best := ""
	var gap := INF
	for a: String in mine:
		var d := absf(log(v / CharacterModel.stride(a)))
		if d < gap:
			gap = d
			best = a
	return [best, clampf(v / CharacterModel.stride(best), 0.55, 1.6)]


## 선 사람이 want 쪽으로 돈다. 많이 돌 때는 몸이 굳은 채 미끄러지듯 돌지 않게 발을 옮긴다(그동안 true).
## 한 번 발을 떼면 다 돌 때까지 옮긴다.
const TURN_FROM := 0.35   ## 이보다 적게(라디안) 돌 때는 발을 안 옮긴다
const TURN_RATE := 3.4    ## 가장 빠르게 도는 빠르기(라디안/초)


static func turn(cm: CharacterModel, who: String, pick: int, want: float, dt: float) -> bool:
	var off := absf(angle_difference(cm.rotation.y, want))
	var stepping := CharacterModel.stride(cm.current) > 0.0
	cm.rotation.y = rotate_toward(cm.rotation.y, want, dt * minf(TURN_RATE, 0.5 + off * 4.0))
	if off < (0.08 if stepping else TURN_FROM):
		return false
	var g := gait(who, pick, 0.55, cm.current)
	cm.play_gait(g[0], 0.2, g[1], 0.0, stepping)
	cm.pace(g[1])
	return true


## 지도에 적힌 할 일(바탕 동작 + 곁들임)을 이 사람의 것으로 푼다. [0] = 바탕, 나머지 = 이따금 하는 몸짓.
static func routine(pr: Dictionary, given: PackedStringArray) -> PackedStringArray:
	var base := given[0]
	if pr.has("loop") or pr.has("set"):   # set = 이 동작 그대로(이야기 장면)
		return given
	var n := seed_of(pr)
	var who := kind(pr)
	var out := PackedStringArray()
	var pool: Array = []
	if WorkTool.has_kind(str(pr.get("hold", ""))):   # 연장을 든 사람: 일하다 이따금 짚고 쉰다
		out.append_array(PackedStringArray(WorkTool.KINDS[pr["hold"]]["work"]))
		out.append_array(PackedStringArray(LEANING))
		return out
	if pr.has("hold"):
		pool = HOLDING if base in ["idle", "look_around"] else (["l_stretch", "l_nod"] if base == "l_forge" else [])
		out.append(base)
	elif base in ["idle", "look_around"]:
		var stands: Array = STAND[who]
		out.append(stands[n % stands.size()])
		pool = FIDGET
	elif base == "fold_arms":
		out.append(base)
		pool = FIDGET
	elif base == "talk":
		out.append(TALK[n % 4])
		pool = TALK
	elif base == "tired":
		out.append(WEARY[n % 3])
		pool = WEARY
	elif base == "kneel_fix":
		out.append(str(KNEEL[n % KNEEL.size()]))
		out.append(str(WORK[(n / 5) % WORK.size()]))
		pool = KNEEL_MORE
	elif base == "sit_ground":
		out.append(str(GROUND[n % GROUND.size()]))
		pool = GROUND_MORE
	elif base == "sit_idle":
		out.append(str(CHAIR[n % CHAIR.size()]))
		pool = CHAIR_MORE
	else:
		out.append(base)
	for i in range(1, given.size()):
		if not out.has(given[i]):
			out.append(given[i])
	var step := 1 + n % 5      # 옆 사람과 다른 순서로 넷을 뽑는다
	for i in mini(4, pool.size()):
		var a := str(pool[(n / 7 + i * step) % pool.size()])
		if not out.has(a):
			out.append(a)
	return out
