class_name DataSchema
extends RefCounted
## 데이터 파일 검사 기준. 숫자를 데이터로 빼면 오타·빠진 칸이 조용히 0이 되는 위험이 생기므로,
## 불러올 때 이 기준으로 모두 검사해서 시험(그리고 배포)을 멈춘다.
##
## 기준 표기
##   "num"            아무 숫자          "num:0..1"   0 이상 1 이하
##   "num:>0"         0 초과             "num:>=0"    0 이상
##   "int:1..20"      정수 + 범위         "str" "bool"
##   "vec2"           [x, y] 숫자 2개
##   { ... }          같은 이름 칸을 가진 사전(모르는 칸은 경고, "_"로 시작하는 칸은 메모라 무시, 이름 끝 "?" = 없어도 됨)
##   [ 기준 ]         목록, 모든 항목이 기준을 만족
##   "list:str"       글자 목록

const BALANCE: Dictionary = {
	"version": "str",
	"sim": {
		"hz": "int:30..240",
		"max_steps_per_frame": "int:1..20",
	},
	"world": {
		"start_map": "str",
		"maps": "list:str",
		"nav_cell": "num:0.1..2",
		"clearance": "num:0..2",
		"snap": "num:0..20",
		"reveal": "num:1..200",
	},
	"controls": {
		"buffer": "num:0..1",
		"accel_tau": "num:0..0.5",
		"turn_time": "num:0..0.5",
		"arrive_dist": "num:0..2",
		"hold_repath": "num:0..1",
		"corner_look": "num:0..3",
		"slide_reach": "num:0..10",
		"slide_detour": "num:1..10",
	},
	"player": {
		"name": "str",
		"radius": "num:0.1..2",
		"height": "num:0.5..4",
		"hp": "num:>0",
		"speed": "num:>0",
		"regen": "num:>=0",
		"regen_pct": "num:0..0.2",
		"rune_regen": "num:>=0",
		"calm_time": "num:0..60",
		"calm_mul": "num:1..20",
		"dmg": "num:>0",
		"crit": "num:0..1",
		"crit_mul": "num:1..10",
		"rune_max": "num:>0",
		"rune_start": "num:>=0",
		"hurt?": {"stagger": {"on": "bool", "ranks": "list:str", "frac": "num:0..1", "frac_class?": "dict:num:0..1", "time": "num:0..3", "again": "num:0..60", "skill_armor?": "bool"},
			"knock": {"on": "bool", "ranks": "list:str", "moves": "list:str", "fx": "list:str", "time": "num:0..5", "rise": "num:0..5",
				"push": "num:0..10", "ward_saves?": "bool", "again": "num:0..60", "roll_after": "num:0..5", "rise_iframe": "num:0..3",
				"rise_move?": "dict"}},   # g1.3.394 직업 id → [거리 m, 시작 초, 끝 초](일어나며 뒤로 옮겨 감)
	},
	"dash": {
		"dist": "num:0..30",
		"time": "num:0.01..2",
		"iframe": "num:0..3",
		"cd": "num:0..60",
		"blink?": "bool",    # 점등사 점멸(g1.3.113)
	},
	"flask": {
		"cap": "num:1..1000",
		"cap_lamp": "num:0..100",
		"cap_max": "num:1..1000",
		"sip": "num:1..1000",
		"min_pour": "num:0..100",
		"heal": "num:0..1",
		"burst": "num:0..1",
		"time": "num:0..10",
		"wait": "num:0..10",
		"trickle": "num:0..50",
		"gain": "dict",
		"boss_step": "num:0.01..1",
		"boss_spill": "num:0..100",
		"boon": "dict",
		"lamp?": {   # 숨등 심지 접사가 쓰는 고정 값(g1.3.354, Player.pour)
			"push_r": "num:0..20",
			"pour_hurt_heal": "num:0..5",
			"low_full_at": "num:0..1",
			"pool_r?": "num:0..20", "pool_t?": "num:0..60", "pool_rune?": "num:0..100",   # 자리를 지키는 심지 빛 웅덩이(g1.3.368)
			"affix?": "dict",   # 접사 값 폭 lo~hi · boon_one · relic · relic_ids(g1.3.364·368)
		},
	},
	"growth": {   # 5단계 성장 v2(g1.3.13x) — 칸 뜻은 balance.json growth._note, 규칙은 src/sim/growth.gd
		"xp_k": "num:>0",
		"xp_pow": "num:1..3",
		"max_level": "int:1..200",
		"reso?": {"need": "list:int:1..10", "val": "list:num:0..5", "fam": "dict"},   # 자동 룬 공명(g1.3.369)
		"early_xp": "num:0..1",
		"early_xp_until": "int:1..200",
		"late_xp": "num:1..10",
		"late_xp_from": "int:1..200",
		"late_xp_to": "int:1..200",
		"enemy_xp_lv": "num:0..1",
		"kill_xp_k": "num:>0",
		"named_xp": "num:>=0",
		"elite_xp": "num:>=0",
		"boss_xp": "num:>=0",
		"enemy_hp_lv": "num:1..1.5",
		"mob_hp_lv": "num:1..1.5",
		"enemy_dmg_lv": "num:1..1.5",
		"early_hurt?": "num:0.05..1",
		"early_elite?": "num:>0", "early_named?": "num:0.05..1",
		"early_hurt_from?": "int:1..100",
		"early_hurt_until?": "int:2..100",
		"named_lv": "int:0..10",
		"boss_lv": "int:0..10",
		"diff_k": "num:0..0.2",
		"diff_cap": "num:0..0.9",
		"stats": "dict:dict",
		"prime": "dict:str",
		"prime_k": "num:0..0.1",
		"life_lv": "num:1..1.2",
		"agi_crit": "num:0..0.01",
		"aff_rune": "num:0..5",
		"aff_vessel": "num:0..0.1",
		"unlock": "dict:int:1..200",
		"rank_max": "int:1..10",
		"rank_k": "num:0..1",
		"mod_slots": "list:int:1..200",   # 룬 변형 칸이 열리는 레벨(g1.3.194)
		"vessel": "list:int:1..200",
		"rune_gift_lv": "int:1..200",
		"dup_shards": "int:0..10000",
		"shard_kill": "int:0..1000",
		"named_shards": "num:>=0",
		"boss_shards": "num:>=0",
		"camp_light": "list:int:1..1000000",
		"oath_base": "int:0..10",
		"bag_size": "int:1..500",
		"oaths": "dict:dict",
		"paths?": "dict:dict",   # 전직 24갈래(g1.3.289, 시트 02 전직) — 규칙은 Growth.path_blocked
		"path_trial?": "bool",
		"wip_on?": "bool",   # 연출 전 기술(정의에 wip true)을 게임에 넣나 — 끄면 GameData가 뺀다(12-23)
		"kit_gift_lv?": "int:>=1",   # 이 레벨부터 직업의 다른 무기를 하나씩 받음(12-24) — World._kit_gift
		"swap_time?": "num:>=0",   # 무기 바꿔 쥐는 초(12-23, 기획서 03 2-2) — 규칙은 World.request_weapon
	},
	"gear?": {   # 장비(g1.3.186) — 칸 뜻은 balance.json gear._note, 규칙은 src/sim/gear.gd
		"drop": "dict:num:0..1",
		"named_drop": "dict",
		"boss_drop": "dict",
		"cache_drop": "dict:list:int:0..10",
		"grade_w": "list:num:>=0",
		"grade_w_by?": "list:dict",   # 깊이마다 등급 무게 [{lv, w}] — lv 오름차순(시트 04 파밍_단계)
		"unique_lv": "int:1..200",
		"own_weapon": "num:0..1",
		"held_weapon?": "num:0..1",   # 내 직업 무기 가운데 지금 쥔 종류의 몫(12-24)
		"slot_w": "dict:num:>=0",
		"slot_empty_k?": "num:1..10",   # 비어 있는 부위가 나올 무게 배
		"tier_lv": "list:int:1..200",
		"tier_w?": "list:num:>=0",   # 단계 무게(가장 높은 열린 단계부터 아래로)
		"pickup_r": "num:0.3..5",
		"despawn": "num:>0",
		"salvage": "list:int:0..10000",
		"lines": "dict:dict",
		"bases": "dict:dict",
		"name_bands": "list:int:1..200",
		"names": "dict:list:str",
		"uniques": "dict:list:dict",
		"titles": "dict",
		"forge": {"reroll": "list:int:0..100000", "upgrade": "list:int:0..100000", "upgrade_max": "int:0..10"},
		"stash_size": "int:1..1000",
		"families?": "dict:list:dict",
		"uniques_drop?": {"named": "num:0..1", "boss": "num:0..1", "pity_step": "dict:num:0..1", "pity_max": "dict:num:0..1",
			"boss_first": "bool", "own_cls": "num:0..1"},
		"vault?": {"tabs_start": "int:1..20", "tabs_max": "int:1..20", "tab_size": "int:1..500", "tab_price": "list:int:0..1000000"},
		"craft?": {"_note?": "str", "salvage": "list:dict", "pour": {"max": "int:1..30", "base_k": "num:0..1", "light": "int:0..100000", "awaken": "list:int:1..30", "refund": "num:0..1"}, "fuse": {"n": "int:2..6", "max_grade": "int:2..5", "dust": "list:int:0..100000", "slot_light": "int:0..100000"}, "reread?": {"dust": "list:int:0..100000", "grow": "num:1..5", "grow_max?": "int:0..99", "offers": "int:1..6"}},
		"score_w": "dict:num",
		"opt10?": "dict",   # 장비 옵션 판 10(Gear.overlay·use_opt10, 원본 = 기획 options-v10/spec.py)
	},
	"combo": {
		"chain_window": "num:0..3",
		"approach": "num:0.3..1",
		"rune_gain": "num:>=0",
		"rune_extra": "num:>=0",
		"rune_max": "num:>=0",
		"run_shoot?": "dict",   # 달리며 쏘기(길잡이, ClassDevice)
		"hits": [{
			"name": "str",
			"windup": "num:0..2",
			"active": "num:0.01..1",
			"recovery": "num:0..3",
			"chain_at": "num:0..3",
			"range": "num:0.5..20",
			"arc": "num:1..360",
			"mul": "num:>=0",
			"knock": "num:>=0",
			"step?": "num:0..3",
			"proj?": "dict",     # 활·지팡이 평타(g1.3.113) — 칸은 test_classes.gd가 확인
		}],
	},
	"skills": "dict:dict",   # 손 스킬(g1.3.53) — strikes 판정 목록은 test_skills.gd가 모양별로 확인
	"auto": {                # 자동 스킬 4종(g1.3.54)
		"afterimage": {"type": "str", "name": "str", "delay": "num:0..2", "mul_k": "num:>=0", "knock": "num:>=0", "desc": "str"},
		"blades": {"type": "str", "name": "str", "count": "int:1..8", "radius": "num:0.5..6", "spin": "num:0..20", "on": "num:0..30",
			"off": "num:0..30", "hit_r": "num:0.1..3", "mul": "num:>=0", "rehit": "num:0.05..5", "knock": "num:>=0", "desc": "str"},
		"wave": {"type": "str", "name": "str", "period": "num:0.2..60", "seek": "num:1..30", "range": "num:1..40", "speed": "num:1..60",
			"width": "num:0.2..10", "mul": "num:>=0", "knock": "num:>=0", "desc": "str"},
		"burst": {"type": "str", "name": "str", "chance": "num:0..1", "delay": "num:0..2", "radius": "num:0.3..10", "mul": "num:>=0",
			"knock": "num:>=0", "desc": "str"},
	},
	"boss": {                # 보스·네임드 기술 패턴(g1.3.110) — moves 안은 test_boss.gd가 확인
		"boss_cfg": {"phase2_at": "num:0..1", "gap": "vec2", "stagger": "num:0..2", "groggy": "num:0..10", "tempo": "num:0.5..2", "min_lead": "num:0..2", "phase2_gap": "num:0..2", "phase2_tempo": "num:0.5..1.5", "_note": "str"},
		"named_cfg": {"phase2_at": "num:0..1", "gap": "vec2", "stagger": "num:0..2", "groggy": "num:0..10", "tempo": "num:0.5..2", "min_lead": "num:0..2", "phase2_gap": "num:0..2", "phase2_tempo": "num:0.5..1.5", "_note": "str"},
		"kits": "dict:list:str",
		"kits_by_map": "dict:list:str",   # 지도마다 그 보스만의 기술(g1.3.129)
		"named_kit": "list:str",
		"named_kits": "dict:list:str",   # 몸마다 네임드 기술(g1.3.168)
		"tempo_by_kind": "dict:num:0.3..3",
		"moves": "dict:dict",
		"seqs": "dict:dict",     # 몸마다 네 칸 차례와 단계(g1.3.230) — test_boss_rules가 확인
		"manners": "dict:dict",  # 기술 사이의 몸가짐(BossManner, g1.3.241) — test_boss_manner가 확인
		"rules": "dict:dict",    # 그 싸움에만 있는 규칙(BossRules)
	},
	"enemies": "dict:dict",
	"named": "dict:dict",
	"classes": "dict",       # 직업 3종(g1.3.113) — 직업마다 player·combo·dash·skills·auto·직업 장치. GameData.section이 지금 직업 칸을 먼저 본다
	"troops": {              # 징발군의 조(Troops, g1.3.434)
		"_note": "str", "share": "num:0..1", "wary": "num:0..60", "march": "num:0.3..5", "patrol": "num:0..60", "halt": "num:0..30", "form": "num:0..5", "wheel": "num:0.1..6", "push": "num:0..6",
		"keep": "num:0.5..10", "loose": "num:3..40", "chase": "num:0..10", "rush": "num:0.5..10", "join": "num:2..40", "horn": "num:0.3..10",
		"horn_after": "num:0..60", "horn_break": "num:0..1", "horn_cd": "num:0..60", "call_r": "num:0..120", "break_at": "num:0..1", "fall_r": "num:0..120",
		"draw": "num:0.2..10", "draw_r": "num:1..40", "draw_hp": "num:0.05..1", "keep_body": "num:0..60", "story_hp": "num:0.5..12", "story_hp_led": "num:0.5..12", "story_dmg": "num:0.5..6",
	},
	"watch": {               # 교대 나팔(외성 보루, Watch)
		"march": "num:1..60",
		"march_long": "num:1..60",
		"pace": "num:0.5..10",
		"horn_cd": "num:0..300",
		"twice": "num:0..30",
		"tangle": "num:0..60",
		"call_base": "int:0..20",
		"call_max": "int:0..40",
		"call_cap": "int:0..60",
		"truce": "num:0..600",
		"brace": "num:0..20",
		"feud_r": "num:0..40",
		"feud_break": "num:0..60",
		"feud_dmg": "num:0..1",
		"fallen_max": "int:0..60",
		"_note": "str",
	},
	"recall": {
		"time": "num:0..20",
		"cd": "num:0..120",
		"portal_r": "num:0.3..5",
		"portal_off": "vec2",
	},
	"spawn": {
		"mix?": "dict",          # 지도.구역 → 적 종류마다의 비율(12-24, Spawner)
		"min_gap": "num:1..200",
		"safe_r": "num:0..100",
		"spawn_clear": "num:0..200",
		"respawn_time": "num:1..3600",
		"respawn_far": "num:0..200",
		"npc_clear": "num:0..100",
		"npc_guard": "num:0..100",
		"per_zone": "num:0..50",
		"pack_k": "num:0..5",
		"gap_k": "num:0.1..5",
		"horde": "dict",         # 몰려오는 떼(g1.3.211, Hordes)
		"bells": {               # 묘소의 종(g1.3.336, CryptBells)
			"warn": "num:0..30",
			"bow": "num:0..10",
			"bow_dmg": "num:1..5",
			"bell_cd": "num:0..120",
			"cap": "int:1..60",
			"rise": "num:0.1..5",
			"leash": "num:5..200",
			"work_aggro": "num:0.5..30",
			"chime": "num:0..10",
		},
		"elite_base_hp?": "num:>=0", "elite_base_dmg?": "num:>=0", "elite_base_exp?": "int:>=0",   # 작은 몸을 정예로 세울 때의 바탕 값
		"elite_hp?": "num:>0",
		"elite_dmg?": "num:>0",
		"entrance_clear": "num:0..200",
		"entrance_near": "num:0..300",
		"reward_near": "num:0..400",
		"entrance_guard": "num:0..100",
		"near_max": "num:1..20",
		"near_hp_k": "num:0.05..1",
		"alpha_lv": "num:1..100",
		"pack_base": "num:1..20",
		"pack_per_lv": "num:0..10", "pack_low_lv?": "int:0..100", "pack_low_max?": "int:1..60",
		"max_awake": "num:1..50",
		"pack_grow?": {"from_lv": "num:1..999", "base": "num:1..40", "per_lv": "num:0..2", "cap": "num:1..60", "whole": "num:1..60", "awake": "num:1..80", "near": "num:1..200", "cap_by": "dict:num:1..60"},
		"faction_gap": "num:0..200",
		"near_grown": "num:0..200",
		"camp_calm_r": "num:0..400",
		"camp_calm_max": "num:1..20",
		"named_clear": "num:0..200",
		"camp_calm_gap": "num:0..200",
		"camp_calm_kinds": "list:str",
		"named_hp": "num:>0",
		"named_dmg": "num:>0",
		"boss_hp": "num:>0",
		"act_boss_hp": "num:>0",
		"boss_dmg": "num:>0",
		"boss_early": "num:>0",
		"boss_early_lv": "num:1..100",
		"boss_early_until": "num:1..100",
	},
	"turns": {               # 켜진 룬·빛 끊기(g1.3.216, RuneTurns)
		"zones": "dict:list:str",
		"tiers": [{"lv": "int:1..999", "all": "int:0..99", "melee": "int:0..99", "shot": "int:0..99", "bomb": "int:0..99", "elite": "int:0..99",
			"gap": "num:0..5", "settle": "num:0..5", "aggro_max": "num:1..60", "run_k": "num:0.1..3", "run_max": "num:0.5..20", "windup_k": "num:0.3..5", "named_tempo": "num:0.3..5"}],
		"notice": "num:0..5", "run_min": "num:0..20",
		"view": {"up": "num:1..40", "down": "num:1..40", "half_near": "num:1..40", "half_far": "num:1..40"},
		"lead_near": "int:0..30", "lead_ring": "num:3..14",
		"aggro_min": "num:0..60", "shot_range": "num:1..40",
		"break_on": "bool", "break_r": "num:0..20", "break_n": "int:0..40", "break_hp": "num:0..2",
		"break_r_elite": "num:0..20", "break_n_elite": "int:0..40",
		"spark_t": "num:0..2", "stun": "num:0..3", "dark": "num:0..10", "chain": "int:0..20",
	},
	"laws": "dict",          # 깊은 던전 넷의 규칙(DeepLaws)
	"kindle": {              # 타오름과 큰 무리(g1.3.218, Kindle)
		"zones": "dict:list:str",
		"kill": "num:0..100", "elite": "num:0..100", "rune": "num:0..10", "ult": "num:0..100",
		"steps": ["num:>0"], "hold": "num:0..60", "decay": "num:0..100", "scale": "num:0.01..10", "rest": "num:0..3600",
		"stare_r": "num:0..60", "calm_r": "num:0..100", "elite_r": "num:5..60", "elite_pack": "list:str",
		"hush": "num:0..10", "warn": "num:0..10", "ring": "vec2", "rise": "vec2", "stagger": "num:0..2",
		"waves": "list:list:str", "alive_max": "int:1..200", "next_left": "int:0..100", "next_t": "num:0..120",
		"leave_r": "num:5..200", "leave_t": "num:0..60", "faction": "str",
		"bank_r": "num:0.5..20", "bank": ["int:0..1000"], "win_shards": "int:0..1000",
	},
	"passive?": {            # 패시브 나무(12-23, 시트 03 패시브_나무·패시브_규칙 → tools/growth/passive_import.py, 규칙 PassiveTree·Growth.tree_*)
		"pts_lv": "int:0..5", "path_cap": "int:1..99", "steps": ["int:1..99"], "skill_pts_max": "int:0..200", "save2_lv": "int:1..100",
		"burst_fx": "int:0..100", "burst_fx_t": "num:0..5", "chain_gap": "num:0..2", "chain_per_s": "int:0..500",
		"heavy_cap_n": "num:0..50", "heavy_take": "num:0..1", "crowd_every": "num:0..5", "area_cap": "num:0..5", "speed_cap": "num:0..5",
		"cd_cap?": "num:0..1", "auto_gap?": "num:0..5", "relay_cap?": "int:0..60", "stain_v?": "num:0..2", "guard_cap?": "num:0..1", "fire_tick?": "num:0.05..5", "move_cap?": "num:0..5", "linger_r?": "num:0..20", "linger_tick?": "num:0.05..2",
		"paths": "dict:dict",
		"nodes": "dict:dict",   # 큰 칸 마흔 — 칸 이름은 test_passive_tree.gd가 확인
	},
	"lantern?": {            # 등불 성장(12-23, 규칙 Lantern, 시트 03 등불_룬) — 룬 열둘의 칸은 test_lantern.gd가 확인
		"on": "bool", "light_lv": ["int:1..100"], "light_every": "int:1..100", "lamps_per": "int:1..200", "lamps_max": "int:0..100",
		"cost": ["int:0..50"], "nodes": "dict:dict", "runes": "dict:dict",
	},
	"dark": {
		"fill_s": "num:0.1..600",
		"drain_s": "num:0.1..600",
		"hurt_every": "num:0.1..60",
		"hurt_frac": "num:0..1",
		"floor_frac": "num:0..1",
		"lamp_r": "num:0..100", "boss_r": "num:0..100",   # 보스와 싸우는 동안 그 둘레는 밝다(g1.3.763)
	},
	"threshold": {           # 레벨 문턱(g1.3.240, Threshold)
		"warn": "num:1..100",
		"close": "num:1..100",
		"confirm_s": "num:0..20",
		"confirm_keep": "num:1..600",
		"push_r": "num:1..60",
		"push_speed": "num:0..40",
		"fade_s": "num:0..20",
	},
	"interact": {            # 탐험 상호작용(g1.3.126, Interacts)
		"reach": "num:0.3..5",
		"key_r": "num:0.5..20",
		"talk_far": "num:1..30",
		"guard_r": "num:0..60",
		"time": "dict:num",
		"block_r": "dict:num",
		"break_hits": "dict:num",
		"reward": "dict:dict",
		"altar": {"time": "num:0..600", "dmg": "num:0..5", "per_stele": "num:0..5", "max": "num:0..5"},
	},
	"mods": "dict",          # 룬 변형 돌 16종(g1.3.194, 시트 03 룬변형) — ArtForge·Growth.roll_mod, 칸은 test_art_forge.gd가 확인
	"vendor": {              # 야영지 시설 숫자(g1.3.176, Vendor · TalkWindow)
		"rune_price": "list:int:0..1000000",
		"offer_step": "int:1..10000",
		"gear_n?": "int:0..20",
		"gear_price?": "list:int:0..1000000",
		"sell_price?": "list:int:0..1000000",
		"buy_per_lv?": "num:0..1",
		"sell_per_lv?": "num:0..1",
		"buyback_n?": "int:0..100",
		"mats?": "dict",
	},
	"camera": {
		"pitch": "num:10..89",
		"yaw": "num:-180..180",
		"distance": "num:2..200",
		"zoom_min": "num:0.3..1",
		"zoom_max": "num:1..3",
		"zoom_step": "num:0.01..0.5",
		"fov": "num:5..120",
		"follow_rate": "num:>=0",
	},
}

## 지도 파일 바깥 틀. 모양 하나하나는 MapShape.parse가 더 자세히 검사한다.
const MAP: Dictionary = {
	"id": "str",
	"name": "str",
	"kind": "str",
	"theme": "str",       # g1.3.61: 던전 성격(crypt·mine·vault·rift) · 들판은 field
	"faction": "str",     # 기본 적 집단(비면 구역 순서 규칙)
	"boss_name": "str",
	"depth": "str",       # 지상 · 지하 · 작은 심연 · 대심연
	"about": "str",       # 이 지도가 어떤 곳인지 한 줄
	"dark": "bool",       # g1.3.76: 빛 밖에서 잠식이 쌓이는 지도(작은 심연) — 지하 조리법은 DungeonGen이 채움
	"spawn": "vec2",
	"areas": "list:dict",
	"blocks": "list:dict",
	"landmarks": "list:dict",
	"markers": "list:dict",
	"zones": "list:dict",
	"props": "list:dict",
	"buildings?": "list:dict",   # g1.3.178 안팎이 한 지도인 지상 던전: 벽·지붕을 세울 건물
	"rivers?": "list:dict",      # 큰 들판의 강 {id, pts, w 폭, depth 바닥 깊이, water 물 폭} — 걷는 곳은 지도 도구가 이미 뺐다(그림·지도 표시용)
	"crops?": "list:dict",       # 큰 들판의 곡식밭 {pts 배미, deg 이랑 방향, kind grain·stubble·dead} — 그림만(길은 막지 않는다)
	"floods?": "list:dict",      # 땅을 덮은 켜 {kind water·salt·ash·furrow·trod, at, cell, deg, line, rows 두께} — 그림만(길은 막지 않는다)
	"lean?": "dict",             # 기운 쪽 {to 구멍 자리들, deg 가운데 각, far 닿는 거리 m} — 그림만(tools/maps/lean.py)
	"floors?": "list:dict",      # g1.3.178 지상 던전의 바닥 무늬(제단·고리)
	"groups?": "list:dict",      # g1.3.201 자리를 옮기는 무리(상단·떠돌이) {id, sites}
	"gates?": "list:dict",       # g1.3.201 부탁을 풀면 열리는 길 {id, at, r, open}
	"bells?": "dict",            # g1.3.336 묘소의 종·관·깨어나는 차례(CryptBells)
	"watch?": "dict",            # 외성 보루의 교대 나팔(Watch)
	"law?": "dict",              # 깊은 던전의 하나뿐인 규칙(DeepLaws)
	"doors?": "list:dict",       # g1.3.178 반대쪽에서 여는 문·조건 문
}

const INPUT: Dictionary = {
	"preset": "str",
	"actions": "dict:list:str",
}


## value가 spec을 만족하는지 검사해서 errors(멈춤)·warnings(알림)에 쌓는다.
static func validate(value: Variant, spec: Variant, path: String, errors: PackedStringArray, warnings: PackedStringArray) -> void:
	if spec is Dictionary:
		_validate_dict(value, spec as Dictionary, path, errors, warnings)
	elif spec is Array:
		_validate_list(value, spec as Array, path, errors, warnings)
	elif spec is String:
		_validate_leaf(value, spec as String, path, errors)
	else:
		errors.append("%s: 검사 기준이 잘못됨" % path)


static func _validate_dict(value: Variant, spec: Dictionary, path: String, errors: PackedStringArray, warnings: PackedStringArray) -> void:
	if not value is Dictionary:
		errors.append("%s: 사전({ })이어야 함" % _p(path))
		return
	var dict: Dictionary = value
	for skey: String in spec:
		var key := skey.trim_suffix("?")
		var sub := _join(path, key)
		if not dict.has(key):
			if not skey.ends_with("?"):
				errors.append("%s: 빠짐" % sub)
			continue
		validate(dict[key], spec[skey], sub, errors, warnings)
	for key: Variant in dict:
		var name := str(key)
		if name.begins_with("_"):
			continue
		if not spec.has(name) and not spec.has(name + "?"):
			warnings.append("%s: 모르는 칸(오타?)" % _join(path, name))


static func _validate_list(value: Variant, spec: Array, path: String, errors: PackedStringArray, warnings: PackedStringArray) -> void:
	if not value is Array:
		errors.append("%s: 목록([ ])이어야 함" % _p(path))
		return
	var items: Array = value
	for i in items.size():
		validate(items[i], spec[0], "%s[%d]" % [path, i], errors, warnings)


static func _validate_leaf(value: Variant, rule: String, path: String, errors: PackedStringArray) -> void:
	var kind := rule.get_slice(":", 0)
	var rest := rule.substr(kind.length() + 1) if rule.contains(":") else ""
	match kind:
		"num", "int":
			if not (value is float or value is int):
				errors.append("%s: 숫자여야 함" % _p(path))
				return
			var n := float(value)
			if kind == "int" and n != floorf(n):
				errors.append("%s: 정수여야 함 (%s)" % [_p(path), n])
				return
			if rest != "" and not _in_range(n, rest):
				errors.append("%s: 범위 밖 %s (기준 %s)" % [_p(path), n, rest])
		"str":
			if not value is String:
				errors.append("%s: 글자여야 함" % _p(path))
		"bool":
			if not value is bool:
				errors.append("%s: true/false여야 함" % _p(path))
		"vec2":
			if not (value is Array and (value as Array).size() == 2):
				errors.append("%s: [x, y]여야 함" % _p(path))
				return
			for c: Variant in value:
				if not (c is float or c is int):
					errors.append("%s: [x, y] 숫자여야 함" % _p(path))
		"list":
			if not value is Array:
				errors.append("%s: 목록이어야 함" % _p(path))
				return
			var items: Array = value
			for i in items.size():
				_validate_leaf(items[i], rest, "%s[%d]" % [path, i], errors)
		"dict":
			if not value is Dictionary:
				errors.append("%s: 사전이어야 함" % _p(path))
				return
			if rest == "":
				return
			var dict: Dictionary = value
			for key: Variant in dict:
				if str(key).begins_with("_"):
					continue
				_validate_leaf(dict[key], rest, _join(path, str(key)), errors)
		_:
			errors.append("%s: 모르는 검사 기준 '%s'" % [_p(path), rule])


static func _in_range(n: float, rest: String) -> bool:
	if rest.begins_with(">="):
		return n >= rest.substr(2).to_float()
	if rest.begins_with(">"):
		return n > rest.substr(1).to_float()
	if rest.contains(".."):
		var lo := rest.get_slice("..", 0).to_float()
		var hi := rest.get_slice("..", 1).to_float()
		return n >= lo and n <= hi
	return true


static func _join(path: String, key: String) -> String:
	return key if path.is_empty() else "%s.%s" % [path, key]


static func _p(path: String) -> String:
	return "(최상위)" if path.is_empty() else path
