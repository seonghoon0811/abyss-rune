#!/usr/bin/env python3
"""차례 없이 아무 기술이나 뽑아 쓰던 이름 있는 적 서른여덟의 공격 차례와 체력 절반 아래의 두 번째 차례(g1.3.761),
그 싸움에만 있는 규칙 셋(762).

쓰기: python3 tools/named_order.py (named_posts.py 뒤, anim/named_anims.py 앞)
한 칸 = 띄어 쓴 이름 가운데 하나를 고른다. 첫 줄은 배우는 차례(작은 것 → 그것을 비튼 것 → 큰 것), 둘째 줄은 배운 것을 짧은 틈으로 잇고 큰 것을 섞는다.
open = 체력이 절반이 된 순간 곧바로 쓰는 기술. 막대의 마지막 칸이 아닌 곳에 혼자 두지 않는다(그 기술만 되풀이된다).
먼 데서만 쓰는 기술은 붙어 있어도 쓸 것과 한 칸에 묶는다.
"""
from __future__ import annotations

import json
from pathlib import Path

BAL = Path(__file__).resolve().parent.parent / "data" / "balance.json"

# 이름: (처음 차례, 절반 아래 차례, 여는 기술)
ORDER = {
    # 수도원
    "abbey_dor": (["peel_flip", "mill_roll peel_flip", "mill_drop", "peel_flip mill_roll"], ["mill_drop peel_flip", "mill_roll peel_flip", "peel_flip mill_drop", "mill_grind"], "mill_grind"),
    "abbey_boos": (["ladle_crown", "ladle_splash", "pot_spin ladle_crown", "ladle_splash"], ["ladle_splash", "ladle_crown pot_spin", "pot_spin", "pot_tip"], "pot_tip"),
    "abbey_mion": (["tally", "page_fan step_back", "mion_rule", "step_back tally"], ["mion_rule page_fan", "step_back", "mion_rule step_back", "tally"], "tally"),
    "abbey_kaz": (["pounce hook_rake", "hook_rake", "kaz_over hook_rake"], ["hook_rake kaz_over", "pounce_on hook_rake", "kaz_over hook_rake", "pounce hook_rake"], "pounce_on"),
    "abbey_odan": (["pole_sweep", "feather_rain pole_sweep", "odan_feed pole_sweep", "crow_call"], ["odan_feed pole_sweep", "pole_sweep", "feather_rain odan_feed", "crow_call"], "crow_call"),
    "abbey_ben": (["spade_grave", "grave_row", "stone_toss spade_grave", "grave_wake"], ["grave_row", "stone_toss spade_grave", "grave_row spade_grave", "grave_wake"], "grave_wake"),
    "abbey_hagen": (["ring_head", "ring_throw ring_head", "ring_fall", "ring_ram ring_dance", "ring_dance"], ["ring_throw ring_ram", "ring_fall", "ring_head", "ring_throw ring_head", "ring_dance"], "ring_dance"),
    "abbey_yurie": (["wick_net wick_knot", "wick_knot", "wick_spiral", "wick_pull wick_knot", "wick_burn"], ["wick_burn wick_knot", "wick_spiral", "wick_pull wick_net", "wick_knot", "wick_burn"], "wick_burn"),
    "abbey_ire": (["rail_shove", "beam_sweep", "ir_wheel", "light_step rail_shove", "lamp_flash"], ["ir_wheel", "lamp_flash light_step", "rail_shove light_step", "beam_sweep"], "beam_sweep"),
    "abbey_morte": (["yoke_turn ash_pool", "ash_three", "ash_wall yoke_turn", "ash_pool", "ash_mold"], ["ash_pool", "ash_three", "yoke_turn ash_wall", "ash_wall ash_pool", "ash_mold"], "ash_mold"),
    "abbey_ember": (["ember_tear", "ember_breath", "ember_retch", "ember_steps ember_tear", "ember_breath ember_retch"], ["ember_rain", "ember_tear ember_retch", "ember_breath", "ember_steps ember_tear", "ember_core"], "ember_core"),
    "abbey_moog": (["chisel3", "grain_split chisel3", "boulder chisel_turn", "chisel_turn grain_split"], ["stone_ring", "chisel3 chisel_turn", "grain_split boulder", "chisel_turn", "quarry_fall"], "quarry_fall"),
    "abbey_26": (["many_sway", "many_hands", "name_call", "chorus", "many_sway many_hands"], ["hush", "nm_two many_hands", "chorus many_sway", "many_hands", "last_name"], "last_name"),
    "elda": (["elda_beg", "elda_glass", "elda_stumble", "elda_beg elda_choke"], ["elda_choke elda_stumble", "elda_beg elda_glass", "elda_stumble", "elda_choke"], "elda_choke"),   # 굶주림이 앞선 뒤로는 바닥의 유리까지 삼킨다
    # 보루
    "bw_rok": (["bw_chop", "rok_scale", "bw_weight bw_chop", "rok_whirl"], ["rok_scale bw_chop", "bw_chop rok_whirl", "bw_chop bw_weight", "rok_whirl"], "rok_whirl"),
    "bw_hana": (["bw_yank", "bw_pry", "hana_push bw_yank", "hana_rows"], ["bw_yank hana_push", "hana_rows bw_yank", "bw_yank bw_pry", "hana_rows"], "hana_rows"),
    "bw_berka": (["berka_cleave", "bw_haul berka_cleave", "saw_back", "berka_cart berka_cleave", "bw_scrap_rain"], ["saw_back", "bw_scrap_rain berka_cleave", "bw_haul berka_cart", "berka_cleave", "bw_scrap_rain"], "bw_scrap_rain"),
    "bw_well": (["well_thrust", "well_spill", "well_draw well_thrust", "well_bucket"], ["well_spill", "well_draw well_thrust", "well_thrust well_spill", "well_bucket"], "well_bucket"),
    "bw_oth": (["bw_pair", "oth_heel bw_pair", "oth_lane", "oth_whistle bw_pair", "bw_dogs"], ["oth_whistle oth_heel", "oth_lane", "bw_pair", "oth_heel bw_pair", "bw_dogs"], "bw_dogs"),
    "bw_scrap": (["bw_plate_slam", "bw_plate bw_plate_slam", "scrap_hunch"], ["bw_plate_slam", "bw_plate scrap_hunch", "bw_plate_slam scrap_hunch", "scrap_shed"], "scrap_shed"),
    "bw_deed": (["halb_edge", "deed_seal", "deed_pages halb_edge", "deed_guard"], ["deed_shelf", "halb_edge deed_seal", "deed_pages deed_guard", "deed_seal", "deed_list"], "deed_list"),
    "bw_seon": (["seon_front", "bw_salute", "seon_turn"], ["bw_salute", "seon_front bw_salute", "seon_turn seon_front", "seon_parade"], "seon_parade"),
    "bw_torv": (["torv_drag", "bw_log torv_drag", "torv_split", "torv_ember"], ["torv_split", "bw_log torv_drag", "torv_split torv_drag", "torv_ember"], "torv_ember"),
    "bw_lian": (["bw_count", "bw_nock", "lian_sky", "lian_gap bw_count", "lian_pull bw_nock"], ["bw_count", "lian_sky", "lian_gap lian_pull", "bw_count lian_gap", "lian_pull bw_nock"], "bw_nock"),
    "bw_order": (["capt_sweep", "order_fold", "bw_call_up", "order_board", "capt_sweep order_fold"], ["order_fold", "order_board", "order_unfold capt_sweep", "capt_sweep", "bw_call_up order_unfold"], "order_unfold"),
    "bw_harok": (["harok_turn", "harok_butt", "harok_press bw_roll", "bw_roll harok_butt", "harok_all"], ["bw_roll harok_turn", "harok_press harok_butt", "harok_turn", "harok_butt harok_all", "bw_last_bell"], "bw_last_bell"),
    "bw_gnaw": (["gnaw_spade", "gnaw_spit gnaw_spade", "gnaw_cave", "bw_dig_out gnaw_spade"], ["gnaw_spit gnaw_spade", "gnaw_cave gnaw_spade", "gnaw_spade gnaw_cave", "bw_dig_out"], "bw_dig_out"),
    "bw_wind": (["wind_drop", "bw_crank", "wind_hand", "bw_spring wind_gear", "wind_hand bw_crank"], ["wind_hand", "wind_gear wind_drop", "bw_crank", "bw_spring wind_hand", "wind_dial"], "wind_dial"),
    # 징발군
    "lv_berhan": (["bh_drill", "bh_step bh_scabbard", "bh_volley", "bh_scabbard bh_drill", "bh_horn"], ["bh_scabbard", "bh_step bh_drill", "bh_volley", "bh_drill bh_horn", "bh_ranks"], "bh_ranks"),
    "lv_sien": (["sn_needle", "sn_glass sn_needle", "sn_half", "sn_cans sn_needle", "sn_drain"], ["sn_glass sn_cans", "sn_half", "sn_needle", "sn_cans sn_glass", "sn_drain"], "sn_drain"),
    # 공방과 새 땅
    "vt_seven": (["seven_line", "seven_sweep", "seven_stamp", "seven_rule"], ["seven_stamp", "seven_line seven_sweep", "seven_rule", "seven_stamp seven_sweep", "seven_ticket"], "seven_ticket"),
    "glim_pack": (["pack_throw", "pack_lamp", "pack_stagger"], ["pack_lamp", "pack_throw pack_stagger", "pack_stagger pack_lamp", "pack_spill"], "pack_spill"),
    "beast_barq": (["bq_rush", "bq_weave bq_rush", "bq_plow", "bq_pack"], ["bq_weave bq_plow", "bq_rush", "bq_plow bq_weave", "bq_pack"], "bq_pack"),
    "beast_ear": (["er_heel", "er_dig", "er_mouse", "er_heel er_twice"], ["er_heel er_mouse", "er_dig er_twice", "er_heel", "er_mouse"], "er_twice"),
    "glow_puff": (["glow_swell", "glow_drift", "glow_spore", "glow_blink"], ["glow_drift glow_spore", "glow_swell", "glow_blink glow_spore"], "glow_blink"),
    "cog_grease": (["grease_arc", "grease_slip grease_arc", "grease_cross", "grease_spark"], ["grease_spark grease_slip", "grease_cross", "grease_arc grease_slip", "grease_spark"], "grease_spark"),
    "cis_frost": (["frost_hop", "frost_beam", "frost_drop", "frost_ring"], ["frost_beam frost_drop", "frost_hop", "frost_ring frost_beam"], "frost_ring"),
    # 떠도는 사람들(g1.3.802에 넷째 기술과 함께)
    "wall_palm": (["palm_ask", "palm_bar", "palm_ask palm_bar", "palm_shut"], ["palm_bar", "palm_ask palm_shut", "palm_bar palm_ask", "palm_press"], "palm_press"),
    "debt_hard": (["hard_dust", "hard_spike", "hard_dust hard_spike", "hard_debt"], ["hard_spike", "hard_dust hard_debt", "hard_spike hard_dust", "hard_triple"], "hard_triple"),
    "coffin_man": (["coffin_swing", "coffin_drop", "coffin_slide coffin_swing", "coffin_fall"], ["coffin_drop coffin_slide", "coffin_swing", "coffin_slide coffin_drop", "coffin_fall"], "coffin_fall"),
    "tower_ion": (["ion_write", "ion_strike", "ion_write ion_strike", "ion_ink"], ["ion_strike", "ion_write ion_ink", "ion_ink ion_strike", "ion_cross"], "ion_cross"),
    "ash_har": (["har_rake", "har_stoke", "har_rake har_stoke", "har_pour"], ["har_stoke", "har_rake", "har_pour har_stoke", "har_cross"], "har_cross"),
    "last_miner": (["rail_two", "rail_golf rail_two", "rail_two rail_golf", "rail_wheel rail_two"], ["rail_golf rail_two", "rail_two", "rail_wheel rail_two", "rail_cave"], "rail_cave"),
    "fort_roen": (["roen_thrust", "roen_bar", "roen_thrust roen_bar", "roen_knock"], ["roen_bar", "roen_thrust", "roen_knock roen_bar", "roen_shell"], "roen_shell"),
    "net_ferry": (["ferry_row", "ferry_net ferry_row", "ferry_vault ferry_row", "ferry_tide"], ["ferry_net ferry_row", "ferry_vault ferry_row", "ferry_row", "ferry_tide"], "ferry_tide"),
    "link_eater": (["link_ball", "link_roll link_ball", "link_noose link_ball", "link_burst"], ["link_roll link_ball", "link_ball", "link_noose link_ball", "link_burst"], "link_burst"),
    "wax_priest": (["wax_line", "wax_candle", "wax_tide", "wax_line wax_three", "wax_pray"], ["wax_candle", "wax_tide", "wax_three wax_line", "wax_pray wax_candle", "wax_three"], "wax_three"),
    # 대장
    "madin": (["madin_skin", "madin_log", "madin_rake madin_ash"], ["madin_skin", "madin_log", "madin_ash madin_rake", "madin_skin", "madin_log", "madin_burst"], "madin_burst"),
    "even": (["even_back even_lull", "even_spot", "even_herd even_lull", "even_lull", "even_call"], ["even_lull even_herd", "even_spot", "even_back even_herd", "even_herd even_lull", "even_call even_lull"], "even_call"),
    "gard": (["gard_whip", "gard_tag", "gard_snare gard_whip", "gard_price gard_tag", "gard_fence"], ["gard_whip gard_tag", "gard_fence", "gard_price gard_snare", "gard_tag gard_whip", "gard_ledger"], "gard_ledger"),
    "madin": (["madin_rake", "madin_skin madin_ash", "madin_ash", "madin_log madin_rake"], ["madin_ash", "madin_log madin_skin", "madin_rake", "madin_skin madin_log", "madin_burst"], "madin_burst"),
    "oslan": (["oslan_bar", "oslan_knock", "oslan_bar oslan_knock", "oslan_kneel"], ["oslan_gates", "oslan_bar oslan_knock", "oslan_kneel", "oslan_gates oslan_bar", "oslan_toll"], "oslan_toll"),
}

# 그 싸움에만 있는 규칙(src/sim/foe_rules.gd). 기획서 18 7.1 · 8.1
RULES = {
    # 싸움이 시작될 때 번호 하나를 받는다. 번호를 부르면 번호판 셋이 올라오고, 제 번호를 밟고 있으면 내리찍기가 비켜 간다
    "vt_seven": {"ticket": {"move": "seven_ticket", "r": 4.6, "near": 1.55, "deg": [-75, 0, 75], "words": ["하나", "둘", "셋"],
                            "give": "대기 번호 %s. 부를 때까지 물러나 주십시오.", "call": "%s 번. 번호판 위로 나와 주십시오."}},
    # 문서함에 손이 닿을 만큼 다가가면 달려와 감싼다. 막는 앞이 함을 보고 굳으니 돌아가 등을 친다. 절반 아래에서는 함이 넘어져 끝난다
    "bw_deed": {"case": {"at": [2.6, -4.0], "near": 2.0, "stand": 1.45, "go": 4.0, "move": "deed_hug", "first": 5.0, "again": 12.0, "max": 4,
                         "say": ["그 함에서 손 떼라!", "아직 한 사람이 빠졌다. 건드리지 마라!", "순서가 섞인다! 물러서!", "내가 찾는다. 내가 찾을 거다!"]}},
    # 열린 문 넷(보는 쪽 45도에는 두지 않는다: 문이 싸움을 가렸다). 문턱을 밟으면 그가 걸어가 빗장을 지르고, 그동안 등이 빈다. 둘째 단계에는 열린 문마다 빗장이 뻗어 나온다
    "oslan": {"doors": {"deg": [140, 195, 255, 310], "r": 7.5, "half": 1.4, "near": 1.4, "stand": 1.3, "go": 6.0, "shut": 2.6, "first": 4.0, "again": 9.0, "from": "oslan_gates", "reach": 13.0,
                        "say": ["그 문에서 떨어져라!", "또 열어 두었느냐!", "닫아라… 내가 닫으마.", "마지막 문이다. 이제 아무도 못 나간다."]}},
    # 맞을 때마다 빚이 한 줄. 다섯 줄이면 장부 덮기가 먼저 온다. 한 바퀴를 안 맞고 넘기거나 장부를 덮을 때 치면 줄이 준다
    "gard": {"debt": {"move": "gard_ledger", "full": 5, "off": 2, "max": 3, "again": 15.0, "tear": 4, "slow": 0.2}},
    # 피리를 세 번 불면 숨이 차 멈춘다
    "even": {"wait": {"every": 3, "t": 1.75, "cue": "breath", "only": ["even_herd", "even_lull", "even_call"], "say": ["숨이… 잠깐.", "헉… 물러서 있어라, 너희."]}},
    # 귀를 댄 동안 멈춰 서면 못 듣는다. 네 번 가운데 세 번 못 들으면 두드리는 소리 쪽에 엎드려 등이 빈다
    "mn_tol": {"ear": {"move": "tol_hear", "need": 3, "t": 2.8, "say": ["쉿. 발소리 내지 마. 저 안에서 두드려.", "조용히! 방금 또 두드렸어."], "found": "들었지? 여기야. 여기 있어."}},
    # 제가 적신 땅에서는 제 장작이 꺼진다. 물자루가 터진 자리를 사이에 두고 서면 김을 뒤집어쓰고 비틀거린다
    "madin": {"wet": {"from": "madin_skin", "on": "madin_log", "life": 9.0, "near": 1.7, "t": 2.4, "say": ["제길, 내가 부은 물에…!", "콜록, 눈이…!", "또 꺼졌어? 또?"]}},
    # 기술 여섯이면 태엽이 다 풀려 굳고, 제 손으로 다시 감는다
    "bw_wind": {"wait": {"every": 6, "t": 2.8, "cue": "wound", "say": ["태엽이… 풀렸…", "한 바퀴… 더…"]}},
}

# 차례표에는 없고 규칙이 부르는 기술: 쓰는 사람, 자료
LURED = {
    "deed_hug": ("bw_deed", {"name": "문서함 감싸기", "time": 3.2, "range": [0, 99], "weight": 0, "cd": 1, "turn": 0.0,
                             "strikes": [{"t": 1.3, "lead": 0.95, "shape": "circle", "r": 2.3, "dmg": 0.6, "fx": "rush"}],
                             "anim": [[0, "nf_hug", 1.0, 0]], "anim_claw": [[0, "nf_hug", 1.0, 0]]}),
}

# 차례표에 새로 드는 기술(둘째 단계에서만)
ADDED = {
    "seven_ticket": ("vt_seven", {"name": "번호 부르기", "time": 3.8, "range": [0, 99], "weight": 2, "cd": 13, "turn": 1.5, "phase": 2,
                                  "strikes": [{"t": 2.6, "lead": 1.25, "shape": "circle", "r": 9.0, "dmg": 1.3, "fx": "slam", "safe": True}],
                                  "anim": [[0, "ns_call", 1.0, 0]], "anim_claw": [[0, "ns_call", 1.0, 0]]}),
}


# 때린 땅이 무엇으로 변하나(화면만, g1.3.786 TelegraphFx.MATTER·SplatFx.KINDS): 그 사람이 지닌 것. 없으면 갈라지는 흙
GROUND = {
    "comb": ["hold_queen"],
    "wax": ["wax_priest", "abbey_hagen", "abbey_yurie"],
    "ink": ["xbow_ned", "tower_ion", "bw_deed", "bw_order", "hold_number", "abbey_mion", "chain_tally", "survey_chief", "debt_hard"],
    "mill": ["abbey_dor"],
    "ash": ["abbey_morte", "abbey_ember", "ash_har", "abbey_26", "beast_cinder", "oslan", "orban", "beast_stag", "madin", "abbey_boos"],
    "slab": ["abbey_moog", "abbey_ben", "bw_gnaw", "bw_hana", "mn_tol", "wall_palm", "hold_prop", "hama_halb", "last_miner", "post_order", "vt_seven", "cog_half", "glim_row", "fort_roen", "twice_dead"],
    "net": ["net_ferry", "cis_angler", "chain_gas"],
    "link": ["gard", "link_eater"],
    "plate": ["bw_berka", "bw_scrap", "post_lift", "bw_harok", "bw_rok", "cog_grease"],
    "oil": ["post_oil"],
    "glass": ["elda", "lv_sien", "abbey_ire"],
    "plume": ["abbey_odan"],
    "shade": ["hold_shade"],
    "plank": ["bw_torv", "coffin_man", "glim_pack"],
    "cog": ["bw_wind"],
    "spore": ["glow_puff"],
}


def bar(slots: list[str]) -> list:
    return [[[m, 1] for m in s.split()] for s in slots]


# 차례의 끝에 있어 한 바퀴가 다 돌기 전에 싸움이 끝나면 못 보던 큰 기술: (단계, 기술, 옮길 자리)
SOONER = {"beast_crow": (1, "cr_wing", 1), "beast_hunger": (1, "fh_gorge", 1), "survey_chief": (0, "surv_call", 2), "hama_halb": (1, "halb_oath", 2), "xbow_ned": (0, "ned_interest", 2)}


def main() -> None:
    bal = json.loads(BAL.read_text())
    foes = bal["named"]["foes"]
    for m, (who, d) in (LURED | ADDED).items():
        bal["named"]["moves"][m] = d
        if m not in foes[who]["moves"]:
            foes[who]["moves"].append(m)
    hear = bal["named"]["moves"]["tol_hear"]   # 듣는 틈을 벌린다: 멈춰 설 겨를이 있어야 규칙이 된다
    hear["time"] = 4.7
    for i, st in enumerate(hear["strikes"]):
        st |= {"t": round(2.0 + 0.6 * i, 2), "ear": 0.25}
    for k, (first, second, opener) in ORDER.items():
        f = foes[k]
        f["moves"] = [m for m in f["moves"] if m != "roar"]   # 단계는 이제 여는 기술이 알린다
        used = {m for s in first + second for m in s.split()}
        assert used == set(f["moves"]) - set(LURED), (k, used ^ set(f["moves"]))
        assert opener in f["moves"] and all(s != opener for s in second[:-1]), (k, opener)
        gap = [1.0, 1.9] if f["tier"] == "minor" else [1.0, 1.8]
        f["seq"] = {"gap": gap, "phases": [{"at": 1.0, "name": "", "bar": bar(first)}, {"at": 0.5, "name": "", "open": opener, "gap": [0.8, 1.4], "bar": bar(second)}]}
    for k, (ph, m, at) in SOONER.items():
        slots = foes[k]["seq"]["phases"][ph]["bar"]
        slots[:] = [s for s in slots if s != [[m, 1]]]
        slots.insert(at, [[m, 1]])
    ned = foes["xbow_ned"]["seq"]["phases"][0]["bar"]   # 단계가 하나뿐인 네드는 발 묶기와 길게 쏘기가 한 칸을 나눠 쓴다
    ned[:] = [s for s in ned if s not in ([["ned_pin", 1]], [["ned_long", 1]])]
    if [["ned_pin", 1], ["ned_long", 1]] not in ned:
        ned.append([["ned_pin", 1], ["ned_long", 1]])
    for matter, who in GROUND.items():
        for k in who:
            foes[k]["ground"] = matter
    bal["named"]["rules"].update(RULES)
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(ORDER), "명에게 차례 ·", len(RULES), "명에게 규칙")


if __name__ == "__main__":
    main()
