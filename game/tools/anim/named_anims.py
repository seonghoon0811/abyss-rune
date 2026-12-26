#!/usr/bin/env python3
"""이름 있는 적의 몸가짐과 기술 동작을 balance.json named.foes에 넣는다(g1.3.302).

보스 몸마다 짠 동작(boss_moves.res) 가운데 그 사람이 지닌 물건과 몸에 맞는 것을 고르고, 동작이 닿는 순간을 기술의 판정 순간에 맞춘다.
  python3 tools/anim/named_anims.py        # game 폴더에서
HIT = 동작마다 몸이 닿는 순간(초, boss.moves의 판정과 같음).
MOVES = 사람마다 {기술: [(동작, 닿는 순간 번호, 판정 초)…]}.
"""
import json
import re
from pathlib import Path

BAL = Path(__file__).resolve().parents[2] / "data" / "balance.json"

HIT = {
    "g_sweep": [0.96, 1.76, 3.0], "g_slab": [1.46, 1.95], "g_throw": [1.95], "g_knock": [1.1, 2.0, 2.9], "g_stomp": [0.95],
    "g_leap": [1.55], "g_hammer": [1.25, 2.05, 2.9], "g_break": [1.62], "gf_flail": [0.85, 1.4, 1.95, 2.85], "gf_push": [0.97],
    "mr_swing": [1.0, 1.75, 2.65], "mr_pick": [1.3, 2.9], "mr_chain": [1.05], "mr_ram": [1.2, 1.62], "mr_quake": [1.25, 1.95, 2.6],
    "mr_whirl": [1.25], "mr_order": [3.6], "mf_rage": [0.85, 1.5, 2.15, 3.1],
    "cl_vent": [1.2, 2.2, 3.1], "cl_over": [1.3, 2.0, 2.7], "cl_press": [1.0, 1.75, 2.9],
    "lk_swing": [0.95, 1.7, 2.75], "lk_hook": [1.0, 1.8], "lk_plant": [1.1, 2.1], "lk_spark": [2.0, 2.55, 3.1], "lk_shine": [1.7, 2.6],
    "lk_call": [2.6], "lk_pour": [1.5, 2.3, 3.1], "lf_flurry": [0.8, 1.4, 2.0, 3.0], "lf_dash": [1.2],
    # 손에 쥔 것마다 짠 공격(tools/anim/weapon_clips.gd): 닿는 때가 기술의 판정 때와 같아 제 빠르기로 튼다
    "wc_sweep": [1.0], "wc_call": [1.1], "wc_rain": [0.95, 1.4, 1.85, 2.3], "wk_swing2": [0.8, 1.35], "wk_splash": [1.0], "wk_spin": [0.95, 1.45, 1.95],
    "ws_lash3": [0.85, 1.25, 1.78], "ws_row": [0.95, 1.59, 2.3], "ws_toss": [1.1, 1.75], "ws_wake": [1.1],
    # 외성 보루의 아홉 사람(tools/anim/own_clips.gd)
    "nr_chop": [0.95, 1.55], "nr_toss": [1.2], "nh_yank": [1.05, 1.8], "nh_pry": [1.1, 1.4, 1.7], "nb_haul": [1.1, 1.95], "nb_rain": [1.2, 1.6, 2.0], "nb_smash": [1.1],
    "nd_plate": [1.05], "nd_slam": [1.1], "ng_spade": [1.0, 1.75], "ng_dig": [1.1, 1.6, 2.1], "nw_thrust": [1.05], "nw_spin": [1.2], "nt_log": [1.2],
    "nt_drag": [1.1, 1.45, 1.8], "nk_turn": [1.05, 1.85], "nk_roll": [1.1, 1.7, 2.3], "nk_press": [1.35], "nk_all": [1.3], "nk_bell": [1.3, 2.0, 2.7], "nf_seal": [1.2],
    "nf_guard": [1.3], "nf_hug": [1.3], "ns_call": [2.6], "nf_edge": [1.0, 1.75], "nf_pages": [1.2], "nf_list": [1.2, 1.8, 2.8],
    # 수도원과 들판의 다섯 사람
    "pd_swing2": [0.8, 1.35], "pd_roll": [0.95], "pd_drop": [1.0, 1.55], "pm_chisel3": [0.95, 1.65, 2.45], "pm_boulder": [1.2], "pm_split": [1.1, 1.7, 2.2], "pm_ring": [1.1, 2.5],
    "pm_fall": [1.0, 3.0], "pm_lash3": [0.85, 1.25, 1.78], "pm_roar": [1.05], "pb_chain": [1.2], "pb_lash3": [0.85, 1.25, 1.78], "pb_smash": [1.1], "pb_whistle": [1.3],
    "px_line": [1.2], "px_candle": [1.3, 1.8, 2.3], "px_pray": [1.8], "po_pot": [1.7, 2.45], "po_rake": [0.95, 1.7], "po_three": [1.4], "po_two": [3.6],
    # 던전과 균열 깊은 곳의 넷(tools/anim/own_clips_c.gd)
    "qt_pick": [1.0, 1.55, 2.4], "qt_dig": [1.05, 1.95], "qt_shove": [0.95, 1.75], "qt_hear": [2.0, 2.6, 3.2, 3.8], "qu_fuse": [1.3], "qu_pocket": [1.7], "qu_wall": [1.55], "qu_ram": [0.95, 1.35, 2.0], "qd_ghost": [2.05], "qd_slam": [1.25], "qd_split": [2.85], "qd_rise": [2.1, 2.75], "qs_rope": [1.05, 1.9], "qs_turn": [1.0, 1.8], "qs_line": [1.35, 2.25], "qs_call": [1.2], "qs_bells": [1.05, 3.2], "qs_lamp": [1.6, 2.2],
    # 떠도는 사람 아홉(tools/anim/own_clips_b.gd)
    "qp_ask": [1.2, 2.0], "qp_bar": [1.1, 1.9], "qp_shut": [1.5], "qh_dust": [1.0, 1.8], "qh_debt": [1.15, 1.5, 1.85], "qh_spike": [0.85, 1.2, 1.55, 2.15], "qc_swing": [1.2, 2.05], "qc_drop": [1.3], "qc_fall": [1.5],
    "qi_write": [1.0, 1.55, 2.2], "qi_ink": [1.2], "qi_strike": [0.95, 1.85], "qa_rake": [1.0, 1.7], "qa_pour": [1.2, 1.4, 1.6, 1.8], "qa_stoke": [1.15, 1.5, 1.85], "qm_two": [1.15, 1.95], "qm_wheel": [0.95], "qm_golf": [1.65],
    "qr_thrust": [0.95, 1.45, 2.1], "qr_knock": [1.2, 1.8, 2.4], "qr_bar": [1.0, 1.7], "qo_row": [0.95, 1.6, 2.3], "qo_net": [1.25, 2.15], "qo_tide": [1.3], "qk_burst": [1.2, 2.1], "qk_ball": [1.1, 1.85], "qk_roll": [1.25],
    # 셋뿐이던 이들의 넷째 기술(tools/anim/own_clips_e.gd)
    "pd_grind": [0.8, 1.5, 2.1, 2.7], "wk_tip": [1.3], "mi_rule": [1.2, 2.1], "kz_over": [1.22, 2.05], "od_feed": [1.5], "el_choke": [1.3, 1.8, 2.5],
    "nr_whirl": [1.25, 1.95, 2.7], "nh_rows": [1.2, 1.95], "nw_draw": [1.2, 1.8, 2.4], "nd_shed": [1.2, 1.85, 2.6], "se_parade": [1.55, 2.6], "nt_split": [1.15, 2.35],
    "ng_cave": [1.2], "qp_press": [1.3, 2.2], "qh_triple": [0.95, 1.6, 2.45], "qc_slide": [1.25, 2.55], "qi_cross": [1.2, 2.15], "qa_cross": [1.25, 2.15],
    "qm_cave": [1.25, 1.65, 2.05, 3.0], "qr_shell": [1.4, 2.0, 2.9], "qo_vault": [1.3, 1.95], "qk_noose": [1.25, 2.25], "pk_spill": [1.2, 2.55], "px_three": [1.35, 2.45],
    # 빌린 동작을 버린 수도원 사람들(tools/anim/own_clips_f.gd)
    "hg_head": [0.9, 1.5, 2.25], "hg_throw": [1.0, 2.0], "hg_dance": [1.0, 1.7, 2.4], "hg_ram": [0.82],
    "em_tear": [0.9, 1.4, 2.05], "em_retch": [1.15, 1.45, 1.75], "em_breath": [1.0, 1.45, 1.9, 2.6], "em_steps": [0.95], "em_core": [1.0, 1.5, 2.0, 2.9],
    "mh_sway": [0.95, 1.65], "mh_hands": [1.05, 1.6], "mh_chorus": [1.0, 1.8, 2.7], "mh_call": [1.2], "mh_hush": [1.3, 2.4], "mh_two": [1.8, 2.6, 3.6], "mh_last": [1.2, 2.0, 3.0],
    # 같은 사람들 둘째 묶음(tools/anim/own_clips_g.gd)
    "ir_beam": [1.0, 2.28], "ir_step": [1.15, 1.6], "ir_flash": [1.1, 2.0], "ir_shove": [0.95, 1.65],
    "mt_mold": [1.1], "mt_pool": [1.0, 1.3, 1.6, 1.9], "mt_wall": [1.0, 1.9], "mt_yoke": [0.95, 1.65],
    "ir_wheel": [1.3, 2.0, 2.7], "mt_three": [1.6, 2.15, 2.7, 3.3], "li_sky": [1.75, 2.55],   # own_clips_i.gd(li_sky = 화살이 떨어지는 때)
    "hg_fall": [1.75, 2.75], "yr_spiral": [1.2], "xn_ledger": [1.2, 2.6], "px_tide": [1.3, 2.6], "nu_board": [1.4, 2.45], "qu_count": [1.6, 2.1, 2.6, 3.1],   # own_clips_j.gd
    "nb_saw": [1.15, 2.35], "po_hand": [1.4], "sx_half": [1.5, 2.65], "qt_cross": [1.4, 2.3], "qd_meet": [1.75, 2.45], "qg_pack": [1.5, 3.6], "qf_column": [1.6, 2.7], "ie_spot": [1.6, 2.8],   # own_clips_k.gd
    "mi_tally": [0.9, 1.4, 1.8, 2.1, 2.35, 3.0], "mi_fan": [1.0, 1.6], "mi_back": [1.25], "yr_net": [1.0, 1.35, 1.7], "yr_pull": [1.0], "yr_knot": [1.0, 1.6], "yr_burn": [0.9, 1.2, 1.5, 2.2],
    "kz_pounce": [1.3], "kz_onto": [1.3, 1.8], "kz_rake": [0.8, 1.1, 1.55], "ed_glass": [1.1, 1.4], "ed_stumble": [1.0, 1.75, 2.5],
    # 보루 사람들 둘째 묶음(tools/anim/own_clips_h.gd)
    "li_count": [1.0, 1.5, 2.0, 3.0], "li_nock": [1.1, 1.5], "li_gap": [1.35], "ho_pair": [1.1, 1.55], "ho_heel": [1.2, 1.75], "ho_dogs": [1.4],
    "nx_step": [1.3, 1.95, 2.6], "nx_pin": [1.0, 1.4, 1.8], "nx_long": [1.9], "nu_fold": [1.05, 1.8], "nu_sweep": [1.1], "nu_call": [1.2],
    "se_front": [1.0, 1.6], "se_salute": [1.7], "nz_spring": [1.2, 2.0], "nz_crank": [1.2, 2.0], "nz_drop": [1.15, 1.9],
    # 외성 보루 사람들의 새 공격(tools/anim/own_clips_d.gd)
    "nw_spill": [1.1], "nh_push": [1.2, 2.0], "nt_ember": [1.1], "nr_scale": [1.15, 2.05], "nb_cart": [1.35, 2.2], "nd_hunch": [2.1], "nk_butt": [1.05, 1.9], "ng_spit": [1.15], "nf_shelf": [1.4, 2.4],
    "ne_turn": [1.6], "nu_unfold": [1.2, 2.0, 2.9], "nz_hand": [1.1, 1.4, 1.7, 2.0, 2.3], "nz_gear": [1.2, 1.9, 2.8], "nz_dial": [1.4, 2.15, 2.8, 3.35], "nl_pull": [1.1, 1.45, 1.8, 2.15],
    "ho_whistle": [1.6], "ho_lane": [1.4, 2.3, 3.1], "sx_cans": [1.1, 1.5, 1.9], "bk_scab": [0.95, 1.8], "xn_twice": [1.05, 2.1],
    # 새 땅의 이름 있는 적(tools/anim/land_clips.gd)
    "qg_leash": [1.05, 1.95], "qg_three": [0.9, 1.45, 2.15], "qg_slam": [1.2, 2.0], "qg_loose": [1.25],
    "qx_whip": [0.95, 1.75], "qx_price": [1.1, 1.7, 2.3], "qx_snare": [1.15], "qx_fence": [1.5], "qx_ledger": [1.3, 2.2, 3.1], "qx_tag": [1.1, 1.95],
    "pk_throw": [1.35], "pk_lamp": [1.1, 1.95], "pk_stagger": [1.15, 2.0], "ln_step": [1.1, 1.8, 2.5], "ln_edge": [0.95, 1.65], "ln_cut": [0.9, 1.4, 2.1], "ln_brace": [1.15, 2.1], "ln_call": [1.3, 2.2], "hz_palm": [1.4, 2.2], "hz_rake": [1.3, 2.3], "hz_sweep": [1.45], "hz_haul": [1.3, 2.3], "hz_core": [1.5, 1.75, 2.0, 2.25, 2.5], "hz_sway": [1.3, 2.3], "hz_elbow": [1.2, 1.95], "hz_rise": [2.0, 2.7],
    "fz_hop": [1.1, 1.85, 2.6], "fz_ring": [1.3], "fz_beam": [1.3, 1.7, 2.1], "iz_holes": [1.1, 1.45, 1.8, 2.15], "iz_hook": [1.2, 2.0], "iz_wait": [2.3], "iz_slab": [1.3, 2.0], "iz_lamp": [1.55],
    "pz_spore": [1.3], "gz_cross": [1.2, 1.75, 2.6], "fz_drop": [1.3, 1.8, 2.3, 2.85],   # 803
    "gz_arc": [1.2, 2.1], "gz_slip": [1.3], "gz_spark": [1.7], "rz_wave": [0.9, 1.5, 2.1], "rz_tongue": [0.85, 1.6], "rz_brood": [1.1, 1.8, 2.5, 3.2], "rz_dive": [2.0], "rz_hop": [1.15, 2.05, 2.95], "pz_swell": [1.2], "pz_drift": [1.15], "pz_blink": [1.75],   # glim_clips.gd
    "qf_plant": [1.0, 1.95], "qf_sweep": [1.2, 2.0], "qf_call": [1.2, 1.75, 2.3, 3.0], "qf_march": [1.05, 1.85, 2.75],   # hama_clips.gd
    "qe_wall": [1.2], "qe_edge": [0.95, 1.6], "qe_plant": [1.3], "qe_bar": [1.05, 1.9], "qn_oath": [1.35, 2.25, 3.1], "qn_rush": [0.85, 1.3, 2.05], "qn_shards": [1.15, 1.5, 1.85], "qn_cross": [1.1, 1.7],
    "ns_line": [1.15], "ns_sweep": [0.95, 1.65], "ns_stamp": [1.25, 1.95], "ns_rule": [1.2, 2.0, 2.8],   # 공방의 제7호
    "gd_whip": [0.95, 1.75], "gd_tag": [1.1, 1.45], "gd_snare": [0.95, 1.45, 1.95], "gd_price": [1.0, 1.5, 2.0, 2.5], "gd_fence": [1.2] * 4 + [2.2] * 4, "gd_ledger": [1.2, 2.1, 3.0],   # 사슬 왕 가르드(tools/anim/chain_clips.gd)
    "os_bar": [1.0, 1.9], "os_knock": [1.0, 1.55, 2.15], "os_bow": [1.3, 2.2], "os_gates": [1.3] * 4 + [2.5] * 4, "os_toll": [1.2, 1.95, 2.7, 3.45],   # 잿빛 왕 오슬란(tools/anim/crown_clips.gd)
    "mq_rake": [1.0, 1.75], "mq_skin": [1.0, 1.55, 2.1], "mq_log": [1.0, 1.15, 1.3, 1.45, 1.6], "mq_ash": [0.95, 1.85], "mq_burst": [1.2, 1.9, 2.6],   # 불 끄는 마딘(tools/anim/quench_clips.gd)
    "ie_herd": [1.2, 1.2, 1.2, 2.1, 2.1], "ie_lull": [1.1, 1.7, 2.3], "ie_hop": [1.1], "ie_call": [1.4],   # 피리 부는 이벤(tools/anim/forest_clips.gd)
    # 같은 자리의 나머지 다섯(tools/anim/hold_clips.gd)
    "oz_rake": [1.0, 1.65, 2.5], "oz_twice": [1.1, 1.7, 2.5, 3.1], "oz_out": [1.3, 2.1, 2.9], "oz_sink": [2.0, 2.85, 2.85, 2.85, 2.85], "oz_many": [1.4, 1.4, 1.4, 2.4],
    "ov_arrow": [1.15, 1.9, 2.1, 2.3], "ov_hawk": [1.3, 1.9, 2.5], "ov_trap": [1.2, 1.2, 1.2], "ov_bow": [0.95, 2.0], "ov_fall": [1.6, 1.95, 2.3, 2.65, 3.0],
    "oj_sting": [0.95, 1.5, 2.25], "oj_comb": [1.3, 1.3, 1.3, 2.1, 2.1, 2.1, 2.1], "oj_egg": [1.15, 1.65, 2.15, 2.65], "oj_wing": [1.2, 2.0], "oj_hive": [1.4, 1.4, 1.4, 1.4, 1.4, 1.4, 1.4, 2.2, 2.2, 2.2, 2.2, 2.2, 2.2, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0],
    "ol_rod": [1.0, 1.8], "ol_four": [1.2, 1.85, 2.5, 3.15], "ol_lane": [1.35, 1.35, 1.35, 2.2, 2.2], "ol_tag": [1.1, 1.6500000000000001, 2.2, 3.0], "ol_all": [1.4, 1.4, 2.2, 2.2, 3.05],
    "oi_sweep": [1.1, 2.0], "oi_shrug": [1.2, 1.7, 2.2, 2.7], "oi_ram": [1.35, 2.2], "oi_down": [1.55, 2.4, 2.4, 2.4], "oi_roof": [1.9, 2.95],
    # 이름만 빌려 서 있던 자리의 셋(tools/anim/post_clips.gd)
    "vw_swing": [1.0, 1.75, 2.5], "vw_drop": [1.3, 1.9, 2.6], "vw_toll": [1.15, 1.95], "vw_sink": [1.3, 2.15], "vw_rows": [1.4] * 5 + [2.4] * 5,
    "oq_line": [1.0, 1.4, 2.35, 2.35], "oq_swing": [0.95, 1.7], "oq_dish": [1.05, 1.65, 2.25], "oq_moat": [1.3, 2.35], "oq_cross": [1.3] * 4 + [2.3] * 4 + [3.3] * 4,
    "cq_stamp": [1.1, 1.75, 2.5], "cq_vent": [1.2, 1.2, 2.1, 2.1], "cq_align": [1.3] * 4 + [2.25] * 4, "cq_go": [1.6, 2.05], "cq_again": [1.2, 1.65, 2.1, 2.55, 3.3],
}

CLIPS = {"oz": "lk", "ov": "mr", "oj": "lk", "ol": "gt", "oi": "g", "vw": "g", "oq": "lk", "cq": "gt", "os": "os", "mq": "mq", "gd": "gd", "ie": "ie", "fz": "fz", "iz": "mr", "hz": "hz", "gz": "gz", "rz": "rz", "pz": "pz", "qg": "mr", "pk": "mr", "ln": "mr", "qf": "mr", "qe": "mr", "qn": "mr", "qx": "mr", "ns": "gt", "qt": "mr", "qu": "lk", "qd": "g", "qs": "lk", "qp": "gt", "qh": "mr", "qc": "g", "qi": "lk", "qa": "lk", "qm": "mr", "qr": "gt", "qo": "lk", "qk": "g",
         "pd": "g", "pm": "mr", "pb": "mr", "px": "lk", "po": "lk", "nr": "mr", "nh": "mr", "nb": "mr", "nd": "gt", "ng": "mr", "nw": "lk", "nt": "lk", "nk": "gt", "nf": "gt",
         "g": "g", "gf": "g", "mr": "mr", "mf": "mr", "lk": "lk", "lf": "lk", "wd": "g", "wo": "mr"}
RUNS = {"oz": "oz_run", "ov": "ov_run", "oj": "oj_run", "ol": "ol_run", "oi": "oi_run", "vw": "vw_run", "oq": "oq_run", "cq": "cq_run", "os": "os_run", "mq": "mq_run", "gd": "gd_run", "ie": "ie_run", "fz": "fz_run", "iz": "iz_run", "hz": "hz_run", "gz": "gz_run", "rz": "rz_run", "pz": "pz_run", "qg": "qg_run", "pk": "pk_run", "ln": "ln_run", "qf": "qf_run", "qe": "qe_run", "qn": "qn_run", "qx": "qx_run", "ns": "ns_run", "qt": "qt_run", "qu": "qu_run", "qd": "qd_run", "qs": "qs_run", "qp": "qp_run", "qh": "qh_run", "qc": "qc_run", "qi": "qi_run", "qa": "qa_run", "qm": "qm_run", "qr": "qr_run", "qo": "qo_run", "qk": "qk_run",
        "pd": "pd_run", "pm": "pm_run", "pb": "pb_run", "px": "px_run", "po": "po_run", "nr": "nr_run", "nh": "nh_run", "nb": "nb_run", "nd": "nd_run", "ng": "ng_run", "nw": "nw_run", "nt": "nt_run", "nk": "nk_run", "nf": "nf_run",
        "wd": "wd_run", "wo": "wo_run"}   # 맞고 쓰러지는 몸짓은 빌리고 달리기는 제 것

# 걸음 묶음 · 빠르기 · 기술 사이에 하는 일. look/stare = 그 사람의 버릇.
EXTRA = {"even": {"breath": "ie_breath"}, "oslan": {"kneel": "os_bow", "shut": "os_shut"}, "post_lift": {"rope": "vw_rope"}, "post_order": {"wait": "cq_wait"}, "hama_halb": {"break": "qe_break"}, "glim_row": {"beside": "ln_row"}, "rust_mother": {"pop": "rz_pop"}, "cog_half": {"spare": "hz_spare"}, "cog_grease": {"stuck": "gz_stuck"}, "cis_frost": {"slip": "fz_slip"}, "cis_angler": {"bite": "iz_bite"}}   # 규칙이 만드는 틈의 몸짓(FoeRules → Enemy.daze)
MANNER = {
    "abbey_dor": [("pd", 1.4, "press3 circle2 stare2", {"stare": "pd_look"})],                  # 맷돌이 무거워 느리게 밀고 들어옴
    "abbey_boos": [("wo", 1.5, "press3 circle2 look2", {"look": "mr_bark"})],                 # 줄을 서라고 부름
    "abbey_mion": [("lk", 1.6, "back3 circle3 stare2", {"stare": "lk_cup"})],                 # 물러나 손에 든 것을 셈
    "abbey_kaz": [("gf", 2.4, "circle4 back2 press2", {})],                                   # 담을 넘던 사람: 쉬지 않고 돎
    "abbey_odan": [("lk", 1.5, "circle3 back2 look3", {"look": "lk_look"})],                  # 까마귀를 올려다봄
    "abbey_ben": [("wd", 1.6, "press3 circle2 look2", {"look": "g_look"})],                    # 묏자리를 돌아봄
    "abbey_hagen": [("gf", 1.7, "circle3 press2 stare2", {})],                                # 고리등이 기울지 않게 꼿꼿이
    "abbey_yurie": [("lk", 1.5, "back3 circle2 stare3", {"stare": "lk_cup"})],                # 손에서 심지를 꼼
    "abbey_ire": [("lf", 1.8, "circle3 look2 back2", {"look": "lf_look"})],                   # 난간 너머를 살핌
    "abbey_morte": [("lk", 1.5, "back3 circle2 stare3", {"stare": "lk_cup"})],                # 재를 뭉침
    "abbey_ember": [("gf", 1.8, "press3 circle2 back2", {}), ("mf", 2.4, "press4 circle3", {})],   # 배 속의 불을 못 견뎌 갈수록 달려듦
    "abbey_moog": [("pm", 1.6, "press3 stare3 circle2", {"stare": "pm_look"}), ("pm", 2.2, "press4 circle2", {})],   # 돌결을 두드려 봄
    "abbey_26": [("g", 1.6, "press2 stare3 circle2", {"stare": "g_look"}), ("gf", 2.1, "press3 circle3", {})],
    "elda": [("mf", 1.7, "press3 back2 circle2", {})],                                        # 등을 보이려고 다가왔다 비틀거리며 물러남
    "bren": [("pb", 1.8, "circle3 look2 back2 press1", {"look": "pb_look"})],                 # 사람들 쪽에 대고 소리침
    "wax_priest": [("px", 1.3, "back2 circle2 stare3", {"stare": "px_look"})],                 # 촛불을 손으로 가림
    "orban": [("po", 1.6, "circle3 press2 stare3", {"stare": "po_look"}), ("po", 2.0, "press3 circle3 look2", {"look": "po_look"})],   # 제가 올린 불빛을 올려다보며 셈
    "xbow_ned": [("mr", 2.0, "back4 circle3 look1", {"look": "mr_bark"})],                    # 거리를 벌리며 빚을 부름
    "bw_rok": [("nr", 1.8, "press3 circle3 look1", {"look": "nr_look"})],   # 추를 들어 값을 매김
    "bw_hana": [("nh", 1.8, "press3 circle3 look1", {"look": "nh_look"})],   # 지렛대를 어깨에 걸치고 옴
    "bw_berka": [("nb", 1.6, "press3 circle2 look1", {"look": "nb_look"})],   # 톱날을 바닥에 끌며 옴
    "bw_scrap": [("nd", 1.4, "press4 circle2 stare1", {"stare": "nd_look"})],   # 방패 갓 밑으로 숙이고 밀고 들어옴
    "bw_gnaw": [("ng", 1.7, "press3 circle3 look2", {"look": "ng_look"})],   # 쪼그린 채 종종걸음
    "bw_well": [("nw", 1.5, "press3 circle2 stare2", {"stare": "nw_look"})],   # 장대를 세우고 꼿꼿이 걸음
    "bw_torv": [("nt", 1.5, "press3 circle2 stare2", {"stare": "nt_look"})],   # 도끼를 어깨에 메고 옴
    "bw_harok": [("nk", 1.5, "press3 circle2 stare2", {"stare": "nk_look"})],   # 문짝을 두드려 점호를 셈
    "bw_deed": [("nf", 1.4, "press2 circle2 stare3", {"stare": "nf_look"})],   # 문서함을 가리고 섬
    "wall_palm": [("qp", 1.3, "press3 stare2 circle1", {"stare": "qp_look"})],   # 손바닥을 내민 채 뚝뚝 다가옴
    "debt_hard": [("qh", 2.0, "circle3 back2 look2 press1", {"look": "qh_look"})],   # 옆걸음으로 돌며 쪽지를 넘김
    "coffin_man": [("qc", 1.4, "press3 circle2 stare2", {"stare": "qc_look"})],   # 관 무게로 비틀거리며 밀고 들어옴
    "tower_ion": [("qi", 1.5, "back2 circle3 stare2", {"stare": "qi_look"})],   # 물러서며 명부를 뒤짐
    "ash_har": [("qa", 1.5, "press3 circle2 stare2", {"stare": "qa_look"})],   # 재를 끌며 옴
    "last_miner": [("qm", 1.6, "press3 circle2 look2", {"look": "qm_look"})],   # 꺼진 등을 두드림
    "fort_roen": [("qr", 1.8, "press3 circle3 stare1", {"stare": "qr_look"})],   # 허공의 문을 두드림
    "net_ferry": [("qo", 1.6, "circle3 press2 look2", {"look": "qo_look"})],   # 물살을 타듯 흔들리며 돎
    "mn_tol": [("qt", 1.6, "press3 circle1 stare3", {"stare": "qt_look"})],   # 벽 두드리는 소리를 들음
    "fuse_odd": [("qu", 1.7, "circle4 press2 back2 look1", {"look": "qu_look"})],   # 둘레를 돌다 심지에 귀를 댐
    "twice_dead": [("qd", 1.5, "press3 circle2 stare2", {"stare": "qd_look"})],   # 고개가 꺾였다 돌아옴
    "survey_chief": [("qs", 1.7, "circle3 press2 stare3", {"stare": "qs_look"}), ("qs", 2.0, "press3 circle3 stare1", {"stare": "qs_look"})],   # 가늠 고리로 자리를 잼
    "link_eater": [("qk", 1.5, "press3 circle2 stare2", {"stare": "qk_look"})],   # 사슬을 씹음
    "chain_gas": [("qg", 2.0, "circle4 look2 back1 press1", {"look": "qg_look"})],   # 개들 틈에서 돌며 장대로 짚어 부름
    "glim_pack": [("pk", 1.3, "press2 stare3 circle2", {"stare": "pk_look"})],   # 짐에 눌려 비척이다 등을 들어 길을 찾음
    "cis_frost": [("fz", 1.7, "circle4 press3 stare1", {"stare": "fz_look"})],   # 통통 뛰며 둘레를 돈다
    "cis_angler": [("iz", 1.4, "press3 stare3 circle2", {"stare": "iz_look"})],   # 송곳을 짚고 다가서다 바닥에 귀를 댄다
    "cog_half": [("hz", 1.1, "press4 circle2 stare2", {"stare": "hz_look"})],   # 두 손으로 짚고 제 몸을 끌어 다가온다
    "cog_grease": [("gz", 1.7, "circle4 press3 stare1", {"stare": "gz_look"})],   # 얼음 지치듯 둘레를 미끄러진다
    "rust_mother": [("rz", 1.5, "press3 circle3 stare2", {"stare": "rz_look"})],   # 배를 끌며 돌다 몸을 떨어 물알을 흔듦
    "glow_puff": [("pz", 1.7, "circle5 press2 stare1", {"stare": "pz_look"})],   # 숨 쉬듯 오므리며 둘레를 떠돎
    "glim_row": [("ln", 1.5, "press3 stare2 circle1", {"stare": "ln_look"})],   # 박자를 맞춰 다가서다 빈 왼쪽을 돌아봄
    "hama_flagless": [("qf", 1.8, "press3 stare2 circle3", {"stare": "qf_look"})],   # 줄을 맞춰 걷다가 빈 깃대 끝을 올려다봄
    "hama_halb": [("qe", 1.4, "press3 stare2 circle1", {"stare": "qe_look"}), ("qn", 2.4, "press3 circle3 stare1", {"stare": "qn_look"})],   # 방패를 앞세워 다가서고, 깨진 뒤엔 빠르게 돎
    "chain_tally": [("qx", 1.5, "press2 stare3 circle2", {"stare": "qx_look"}), ("qx", 2.0, "press3 circle2 stare1", {"stare": "qx_look"})],   # 훑어보고 값을 적음
    "vt_seven": [("ns", 1.3, "press3 circle1 stare3", {"stare": "ns_look"})],   # 문 앞을 비우지 않고 막아 서서 손을 내밂
    "gard": [("gd", 1.5, "press3 circle2 stare2", {"stare": "gd_look"}), ("gd", 1.9, "press4 circle2 stare1", {"stare": "gd_look"})],   # 뒷짐 지듯 버티고 와서 손가락으로 값을 셈
    "oslan": [("os", 1.4, "press3 circle2 stare2", {"stare": "os_look"}), ("os", 1.8, "press4 circle2 stare1", {"stare": "os_look"})],   # 빗장을 가로질러 들고 문을 막듯 다가온다
    "madin": [("mq", 1.8, "circle3 press3 back1 stare1", {"stare": "mq_look"}), ("mq", 2.2, "press4 circle2 stare1", {"stare": "mq_look"})],   # 화톳불 둘레를 옆걸음으로 막아 서고 물자루를 추스른다
    "hold_shade": [("oz", 1.5, "circle3 back1 stare2 press2", {"stare": "oz_look"}), ("oz", 1.9, "press3 circle3 stare1", {"stare": "oz_look"})],   # 비스듬히 둘레를 돌다 제 발밑을 갈고리로 더듬는다
    "hold_hunter": [("ov", 1.6, "back3 circle3 stare2", {"stare": "ov_look"}), ("ov", 1.9, "back2 circle4 press1", {"stare": "ov_look"})],   # 거리를 벌리며 돌고, 매에게 귀를 기울인다
    "hold_queen": [("oj", 1.6, "press2 circle3 stare2", {"stare": "oj_look"}), ("oj", 2.0, "press4 circle2 stare1", {"stare": "oj_look"})],   # 배를 끌며 기웃기웃 다가온다
    "hold_number": [("ol", 1.5, "press3 stare3 circle1", {"stare": "ol_look"}), ("ol", 1.8, "press4 circle1 stare1", {"stare": "ol_look"})],   # 명부를 보며 곧장 걸어온다
    "hold_prop": [("oi", 1.3, "press4 stare2", {"stare": "oi_look"}), ("oi", 1.6, "press4 stare1", {"stare": "oi_look"})],   # 돌에 눌려 느리게 밀고 들어온다. 옆으로 돌지 않는다
    "post_lift": [("vw", 1.5, "press3 circle2 stare2", {"stare": "vw_look"}), ("vw", 1.8, "press4 circle2 stare1", {"stare": "vw_look"})],   # 추의 무게에 흔들리며 밀고 들어오다 위의 줄을 당겨 본다
    "post_oil": [("oq", 1.5, "circle3 back2 stare2 press1", {"stare": "oq_look"}), ("oq", 1.9, "press3 circle3 stare1", {"stare": "oq_look"})],   # 둘레를 돌며 허공의 등잔에 기름을 붓는다
    "post_order": [("cq", 1.4, "press3 stare3", {"stare": "cq_look"}), ("cq", 1.8, "press4 stare1", {"stare": "cq_look"})],   # 곧장 다가서거나 멈춰 귀를 기울인다. 돌지 않는다
    "even": [("ie", 1.5, "back3 circle3 stare2", {"stare": "ie_look"})],   # 짐승 뒤로 물러나며 조용히 하라고 한다
}

OWN_GAIT = {"hold_shade", "hold_hunter", "hold_queen", "hold_number", "hold_prop", "post_lift", "post_oil", "post_order", "oslan", "madin", "gard", "even", "cis_frost", "cis_angler", "cog_half", "cog_grease", "rust_mother", "glow_puff", "glim_pack", "glim_row", "hama_flagless", "hama_halb", "chain_gas", "chain_tally", "mn_tol", "fuse_odd", "twice_dead", "survey_chief", "wall_palm", "debt_hard", "coffin_man", "tower_ion", "ash_har", "last_miner", "fort_roen", "net_ferry", "link_eater",
            "abbey_dor", "abbey_moog", "bren", "wax_priest", "orban", "bw_rok", "bw_hana", "bw_berka", "bw_scrap", "bw_gnaw", "bw_well", "bw_torv", "bw_harok", "bw_deed", "vt_seven"}   # 서기와 걸음도 제 것
F4 = "gf_flail"


def own(**clips):
    """기술마다 제 동작 하나: 닿는 때가 판정 때와 같아 제 빠르기로 끝까지 튼다."""
    return {m: [(c, i, t) for i, t in enumerate(HIT[c])] for m, c in clips.items()}


MOVES = {
    "abbey_dor": own(peel_flip="pd_swing2", mill_roll="pd_roll", mill_drop="pd_drop", mill_grind="pd_grind"),
    "abbey_boos": {"ladle_crown": [("wk_swing2", 0, 0.8), ("wk_swing2", 1, 1.35)],
                  "ladle_splash": [("wk_splash", 0, 1.0)],
                  "pot_spin": [("wk_spin", 0, 0.95), ("wk_spin", 1, 1.45), ("wk_spin", 2, 1.95)]} | own(pot_tip="wk_tip"),
    "abbey_mion": own(tally="mi_tally", page_fan="mi_fan", step_back="mi_back", mion_rule="mi_rule"),
    "abbey_kaz": own(pounce="kz_pounce", pounce_on="kz_onto", hook_rake="kz_rake", kaz_over="kz_over"),
    "abbey_odan": {"pole_sweep": [("wc_sweep", 0, 1.0)],
                  "crow_call": [("wc_call", 0, 1.1)],
                  "feather_rain": [("wc_rain", 0, 0.95), ("wc_rain", 1, 1.4), ("wc_rain", 2, 1.85), ("wc_rain", 3, 2.3)]} | own(odan_feed="od_feed"),
    "abbey_ben": {"spade_grave": [("ws_lash3", 0, 0.85), ("ws_lash3", 1, 1.25), ("ws_lash3", 2, 1.78)],
                  "grave_row": [("ws_row", 0, 0.95), ("ws_row", 1, 1.59), ("ws_row", 2, 2.3)],
                  "stone_toss": [("ws_toss", 0, 1.1), ("ws_toss", 1, 1.75)],
                  "grave_wake": [("ws_wake", 0, 1.1)]},
    "abbey_hagen": own(ring_head="hg_head", ring_throw="hg_throw", ring_dance="hg_dance", ring_ram="hg_ram", ring_fall="hg_fall"),
    "abbey_yurie": own(wick_net="yr_net", wick_pull="yr_pull", wick_knot="yr_knot", wick_burn="yr_burn", wick_spiral="yr_spiral"),
    "abbey_ire": own(beam_sweep="ir_beam", light_step="ir_step", lamp_flash="ir_flash", rail_shove="ir_shove", ir_wheel="ir_wheel"),
    "abbey_morte": own(ash_mold="mt_mold", ash_pool="mt_pool", ash_wall="mt_wall", yoke_turn="mt_yoke", ash_three="mt_three"),
    "abbey_ember": {"ember_rain": [("cl_over", 0, 1.0), ("cl_over", 1, 1.8), ("cl_over", 2, 2.6)]}
                   | own(ember_tear="em_tear", ember_retch="em_retch", ember_breath="em_breath", ember_steps="em_steps", ember_core="em_core"),
    "abbey_moog": own(chisel3="pm_chisel3", boulder="pm_boulder", grain_split="pm_split", stone_ring="pm_ring", quarry_fall="pm_fall", chisel_turn="pm_lash3"),
    "abbey_26": own(many_sway="mh_sway", many_hands="mh_hands", chorus="mh_chorus", name_call="mh_call", hush="mh_hush", nm_two="mh_two", last_name="mh_last"),
    "elda": own(elda_glass="ed_glass", elda_stumble="ed_stumble", elda_choke="el_choke"),
    "orban": own(orban_pot="po_pot", orban_rake="po_rake", orban_three="po_three", orban_two="po_two", beacon_hand="po_hand"),
    "bren": own(bren_chain="pb_chain", bren_ankle="pb_lash3", bren_gouge="pb_smash", bren_whistle="pb_whistle"),
    "wax_priest": own(wax_line="px_line", wax_candle="px_candle", wax_pray="px_pray", wax_three="px_three", wax_tide="px_tide"),
    "bw_rok": own(bw_chop="nr_chop", bw_weight="nr_toss", rok_scale="nr_scale", rok_whirl="nr_whirl"),
    "bw_hana": own(bw_yank="nh_yank", bw_pry="nh_pry", hana_push="nh_push", hana_rows="nh_rows"),
    "bw_berka": own(bw_haul="nb_haul", bw_scrap_rain="nb_rain", berka_cleave="nb_smash", berka_cart="nb_cart", saw_back="nb_saw"),
    "bw_scrap": own(bw_plate="nd_plate", bw_plate_slam="nd_slam", scrap_hunch="nd_hunch", scrap_shed="nd_shed"),
    "bw_gnaw": own(gnaw_spade="ng_spade", bw_dig_out="ng_dig", gnaw_spit="ng_spit", gnaw_cave="ng_cave"),
    "bw_well": own(well_thrust="nw_thrust", well_bucket="nw_spin", well_spill="nw_spill", well_draw="nw_draw"),
    "bw_torv": own(bw_log="nt_log", torv_drag="nt_drag", torv_ember="nt_ember", torv_split="nt_split"),
    "bw_harok": own(harok_turn="nk_turn", bw_roll="nk_roll", harok_press="nk_press", harok_all="nk_all", bw_last_bell="nk_bell", harok_butt="nk_butt"),
    "bw_deed": own(deed_seal="nf_seal", deed_guard="nf_guard", halb_edge="nf_edge", deed_pages="nf_pages", deed_list="nf_list", deed_shelf="nf_shelf", deed_hug="nf_hug"),
    "wall_palm": own(palm_ask="qp_ask", palm_bar="qp_bar", palm_shut="qp_shut", palm_press="qp_press"),
    "debt_hard": own(hard_dust="qh_dust", hard_spike="qh_spike", hard_debt="qh_debt", hard_triple="qh_triple"),
    "coffin_man": own(coffin_swing="qc_swing", coffin_drop="qc_drop", coffin_fall="qc_fall", coffin_slide="qc_slide"),
    "tower_ion": own(ion_write="qi_write", ion_strike="qi_strike", ion_ink="qi_ink", ion_cross="qi_cross"),
    "ash_har": own(har_rake="qa_rake", har_stoke="qa_stoke", har_pour="qa_pour", har_cross="qa_cross"),
    "last_miner": own(rail_two="qm_two", rail_golf="qm_golf", rail_wheel="qm_wheel", rail_cave="qm_cave"),
    "fort_roen": own(roen_thrust="qr_thrust", roen_bar="qr_bar", roen_knock="qr_knock", roen_shell="qr_shell"),
    "net_ferry": own(ferry_row="qo_row", ferry_net="qo_net", ferry_tide="qo_tide", ferry_vault="qo_vault"),
    "mn_tol": own(tol_pick="qt_pick", tol_dig="qt_dig", tol_shove="qt_shove", tol_hear="qt_hear", tol_cross="qt_cross"),
    "fuse_odd": own(odd_fuse="qu_fuse", odd_pocket="qu_pocket", odd_wall="qu_wall", odd_ram="qu_ram", odd_count="qu_count"),
    "twice_dead": own(twice_ghost="qd_ghost", twice_slam="qd_slam", twice_split="qd_split", twice_rise="qd_rise", twice_meet="qd_meet"),
    "survey_chief": own(rope_ward="qs_rope", surv_turn="qs_turn", surv_line="qs_line", surv_call="qs_call", bells_six="qs_bells", surv_lamp="qs_lamp"),
    "bw_seon": own(seon_front="se_front", bw_salute="se_salute", seon_turn="ne_turn", seon_parade="se_parade"), "bw_lian": own(bw_count="li_count", bw_nock="li_nock", lian_gap="li_gap", lian_pull="nl_pull", lian_sky="li_sky"), "bw_oth": own(bw_pair="ho_pair", oth_heel="ho_heel", bw_dogs="ho_dogs", oth_whistle="ho_whistle", oth_lane="ho_lane"), "bw_order": own(capt_sweep="nu_sweep", order_fold="nu_fold", bw_call_up="nu_call", order_unfold="nu_unfold", order_board="nu_board"),
    "bw_wind": own(wind_drop="nz_drop", bw_crank="nz_crank", bw_spring="nz_spring", wind_hand="nz_hand", wind_gear="nz_gear", wind_dial="nz_dial"), "lv_sien": own(sn_cans="sx_cans", sn_half="sx_half"), "lv_berhan": own(bh_scabbard="bk_scab"), "xbow_ned": own(ned_step="nx_step", ned_pin="nx_pin", ned_long="nx_long", ned_interest="xn_twice", ned_ledger="xn_ledger"),
    "link_eater": own(link_ball="qk_ball", link_roll="qk_roll", link_burst="qk_burst", link_noose="qk_noose"),
    "chain_gas": own(gas_leash="qg_leash", gas_three="qg_three", gas_slam="qg_slam", gas_hounds="qg_loose", gas_square="qg_pack"),
    "glim_pack": own(pack_throw="pk_throw", pack_lamp="pk_lamp", pack_stagger="pk_stagger", pack_spill="pk_spill"),
    "cis_frost": own(frost_hop="fz_hop", frost_ring="fz_ring", frost_beam="fz_beam", frost_drop="fz_drop"),
    "cis_angler": own(hole_line="iz_holes", hole_hook="iz_hook", hole_wait="iz_wait", angler_slab="iz_slab", angler_lamp="iz_lamp"),
    "cog_half": own(half_palm="hz_palm", half_rake="hz_rake", half_sweep="hz_sweep", half_haul="hz_haul", half_core="hz_core", half_sway="hz_sway", half_elbow="hz_elbow", half_rise="hz_rise"),
    "cog_grease": own(grease_arc="gz_arc", grease_slip="gz_slip", grease_spark="gz_spark", grease_cross="gz_cross"),
    "rust_mother": own(rust_wave="rz_wave", rust_tongue="rz_tongue", rust_brood="rz_brood", rust_dive="rz_dive", rust_hop="rz_hop"),
    "glow_puff": own(glow_swell="pz_swell", glow_drift="pz_drift", glow_blink="pz_blink", glow_spore="pz_spore"),
    "glim_row": own(row_step="ln_step", row_edge="ln_edge", row_cut="ln_cut", row_brace="ln_brace", row_call="ln_call"),
    "hama_flagless": own(flag_plant="qf_plant", flag_sweep="qf_sweep", flag_call="qf_call", flag_march="qf_march", flag_column="qf_column"),
    "hama_halb": own(halb_wall="qe_wall", halb_ram="qe_edge", halb_plant="qe_plant", halb_bar="qe_bar", halb_oath="qn_oath", halb_rush="qn_rush", halb_shards="qn_shards", halb_cross="qn_cross"),
    "chain_tally": own(tally_whip="qx_whip", tally_price="qx_price", tally_snare="qx_snare", tally_tag="qx_tag", tally_fence="qx_fence", tally_ledger="qx_ledger"),
    "vt_seven": own(seven_line="ns_line", seven_sweep="ns_sweep", seven_stamp="ns_stamp", seven_rule="ns_rule", seven_ticket="ns_call"),
    "gard": own(gard_whip="gd_whip", gard_tag="gd_tag", gard_snare="gd_snare", gard_price="gd_price", gard_fence="gd_fence", gard_ledger="gd_ledger"),
    "oslan": own(oslan_bar="os_bar", oslan_knock="os_knock", oslan_kneel="os_bow", oslan_gates="os_gates", oslan_toll="os_toll"),
    "madin": own(madin_rake="mq_rake", madin_skin="mq_skin", madin_log="mq_log", madin_ash="mq_ash", madin_burst="mq_burst"),
    "hold_shade": own(shade_rake="oz_rake", shade_twice="oz_twice", shade_out="oz_out", shade_sink="oz_sink", shade_many="oz_many"),
    "hold_hunter": own(hunt_arrow="ov_arrow", hunt_hawk="ov_hawk", hunt_trap="ov_trap", hunt_bow="ov_bow", hunt_fall="ov_fall"),
    "hold_queen": own(hive_sting="oj_sting", hive_comb="oj_comb", hive_egg="oj_egg", hive_wing="oj_wing", hive_full="oj_hive"),
    "hold_number": own(name_rod="ol_rod", name_four="ol_four", name_lane="ol_lane", name_tag="ol_tag", name_all="ol_all"),
    "hold_prop": own(prop_sweep="oi_sweep", prop_shrug="oi_shrug", prop_ram="oi_ram", prop_down="oi_down", prop_roof="oi_roof"),
    "post_lift": own(lift_swing="vw_swing", lift_drop="vw_drop", lift_toll="vw_toll", lift_sink="vw_sink", lift_rows="vw_rows"),
    "post_oil": own(oil_line="oq_line", oil_swing="oq_swing", oil_dish="oq_dish", oil_moat="oq_moat", oil_cross="oq_cross"),
    "post_order": own(order_stamp="cq_stamp", order_vent="cq_vent", order_align="cq_align", order_go="cq_go", order_again="cq_again"),
    "even": own(even_lull="ie_lull", even_back="ie_hop", even_call="ie_call", even_spot="ie_spot"),
}


# 이름 있는 짐승 열둘: 기술 하나를 처음부터 끝까지 한 동작으로 친다(tools/anim/own_beasts.gd). 시작이 0이 아닌 것은 앞 동작에 잇는 마무리다.
BEAST = {
    "nh_circle": ["nh_ring"], "nh_snap": ["nh_nip"], "nh_cut": ["nh_slip"], "nh_howl": ["nh_howl"], "nh_dark": ["nh_unseen"],
    "gm_charge": ["gm_ram"], "gm_shake": ["gm_ragdoll"], "gm_drive": ["gm_herd"], "gm_twice": ["gm_again"],
    "fh_gnash": ["fh_starve"], "fh_burst": ["fh_spring"], "fh_gorge": ["fh_devour"], "fh_bone": ["fh_dig", (2.45, "fh_chase")],
    "rd_jaw": ["rd_sickle"], "rd_mud": ["rd_mud"], "rd_roll": ["rd_burrow"],
    "cv_hops": ["cv_three"], "cv_horn": ["cv_axe"], "cv_leap": ["cv_drop"],
    "cn_graze": ["cn_scorch"], "cn_shed": ["cn_shed", (2.1, "cn_cool")], "cn_spit": ["cn_lick", (1.72, "cn_cool")],
    "er_dig": ["er_dig", (1.75, "er_flick")], "er_heel": ["er_nip"], "er_twice": ["er_pass"],
    "bq_pack": ["bq_call"], "bq_rush": ["bq_leap"], "de_charge": ["de_joust"], "de_leap": ["de_vault"],
    "cr_drop": ["mc_drop"], "cr_flock": ["mc_flock"], "cr_plume": ["mc_plume"], "cr_wing": ["mc_wing"], "cr_ring": ["mc_ring"],   # 까마귀 뼈대(crow_moves.gd)
    "dn_drive": ["dn_rout"], "dn_press": ["dn_crush"], "bo_plow": ["bo_furrow"], "bo_zig": ["bo_zig"], "st_wall": ["st_again"],
    "dn_burrow": ["dn_burrow"], "gm_quill": ["gm_quill"], "cn_ring": ["cn_ring"], "de_herd": ["de_herd"], "st_pillar": ["st_pillar"], "rd_tide": ["rd_tide"], "cv_sky": ["cv_sky"],   # 다섯째 기술(own_beasts_b.gd)
}


def fit(seq):
    """동작의 닿는 순간을 판정 순간에 맞춘 [[시작, 동작, 빠르기, 처음 자리]]. 같은 동작이 이어지면 빠르기만 바꾼다."""
    out, prev_t, prev_clip, prev_hit = [], 0.0, "", 0.0
    for clip, i, t in seq:
        hit = HIT[clip][i]
        if clip == prev_clip and hit > prev_hit and 0.55 <= (hit - prev_hit) / (t - prev_t) <= 2.2:
            out.append([round(prev_t + 0.02, 2), clip, round((hit - prev_hit) / (t - prev_t), 2), -1])
        else:
            start = 0.0 if not out else prev_t + 0.16   # 앞 타격이 닿고 잠깐 뒤에 다음 준비로 넘어간다
            span = t - start
            rate = min(max(hit / span, 0.7), 1.3)
            out.append([round(start, 2), clip, round(rate, 2), round(max(hit - span * rate, 0.0), 2)])
        prev_t, prev_clip, prev_hit = t, clip, hit
    out.append([round(prev_t + 0.02, 2), prev_clip, 1.0, -1])   # 거두는 몸짓은 제 빠르기로
    return out


def manner(foe):
    ph = []
    for loco, speed, acts, gest in MANNER[foe]:
        ph.append({"loco": loco, "speed": speed, "time": [0.7, 1.3], "acts": [[a[:-1], int(a[-1])] for a in acts.split()], "gest": gest})
    own = ph[0]["loco"]
    c = CLIPS[own]
    return {"turn": 3.4, "walk_in": 4.5, "gest_t": 1.2, "reel": {"at": 0.09, "win": 1.6, "cd": 6.0, "t": 0.8, "back": 1.2, "gest": c + "_reel"},
            "clips": {k: RUNS.get(own, c + "_run") if k == "run" else f"{c}_{k}" for k in ("run", "fall", "kneel", "end")} | EXTRA.get(foe, {}), "phases": ph}


# 여기 MANNER에 없는 이의 규칙이 만드는 틈의 몸짓(EXTRA와 같다)
LATE = {"bw_wind": {"wound": "nz_wound"}, "mn_tol": {"hush": "qt_hush"}, "madin": {"steam": "mq_steam"}}


# 저마다의 걸음(tools/anim/gait_clips.gd, g1.3.787): 이름, 절반 아래에서 달라지는 걸음
GAIT = {"abbey_mion": ("go_mion",), "abbey_odan": ("go_odan",), "abbey_yurie": ("go_yurie",), "abbey_morte": ("go_morte",), "bw_seon": ("go_seon",),
        "abbey_kaz": ("go_kaz",), "abbey_hagen": ("go_hagen",), "abbey_ember": ("go_ember", "go_emberb"), "abbey_26": ("go_many", "go_manyb"), "elda": ("go_elda",),
        "xbow_ned": ("go_ned",), "bw_oth": ("go_oth",), "bw_lian": ("go_lian",), "bw_wind": ("go_wind",)}


def own_gait(m, names):
    """걸음 묶음과 달리기를 제 것으로 바꾸고, 쳐다보거나 둘러보는 틈에 제 버릇을 넣는다."""
    for i, p in enumerate(m["phases"]):
        p["loco"] = names[min(i, len(names) - 1)]
        if not any(a in ("look", "stare") for a, _ in p["acts"]):
            p["acts"].append(["look", 1])
        p["gest"] = {a: names[0] + "_look" for a, _ in p["acts"] if a in ("look", "stare")}
    m["clips"]["run"] = names[0] + "_run"


def pressed(p):
    """체력 절반 아래의 몸가짐: 쳐다보고 뜸 들이던 것이 줄고, 다가오던 이는 더 바짝, 물러나던 이는 더 바삐 움직인다."""
    acts = [[a, n + 2 if a in ("press", "back") else max(n - 1, 1) if a in ("stare", "look") else n] for a, n in p["acts"]]
    return {**p, "speed": round(p["speed"] * 1.22, 2), "time": [0.5, 1.0], "acts": acts}


def main():
    bal = json.loads(BAL.read_text())
    foes = bal["named"]["foes"]
    for foe in MANNER:
        foes[foe]["manner"] = manner(foe)
        if foe in OWN_GAIT:
            foes[foe]["gaits"] = [MANNER[foe][0][0]]
    for foe, own_moves in MOVES.items():   # 몸가짐을 다른 데서 받는 이(보루 사람들)도 제 동작으로 친다. MANNER 안에 두었더니 그 다섯은 말없이 빠져 있었다(g1.3.811)
        foes[foe]["anims"] = {m: fit(s) for m, s in own_moves.items()}
    for move, clips in BEAST.items():
        bal["named"]["moves"][move]["anim"] = [[c[0], c[1], 1.0, 0] if isinstance(c, tuple) else [0, c, 1.0, 0] for c in clips]
    for m in bal["named"]["moves"].values():   # 사람 아닌 몸은 anim_claw를 먼저 본다. 처음의 돌려쓰던 동작이 거기 남아 제 동작을 가리고 있었다(g1.3.855)
        m.pop("anim_claw", None)
    for f in foes.values():   # 등불지기 망자의 몸을 빌린 이는 동료를 빠르게 하는 둘레를 물려받지 않는다: 혼자 싸우는데 파란 고리만 끌고 다녔다
        if isinstance(f, dict) and f.get("kind") == "lamp_husk":
            f["aura"] = {}
    foes["beast_crow"] |= {"body": "crow_mother", "loco": ["mc_idle", "mc_walk", "mc_run"]}
    dazed = set(re.findall(r'"(lf_\w+)"', Path(__file__).with_name("last_clips.gd").read_text()))   # 저마다의 멍해짐(g1.3.785)
    hurt = 0
    for foe, f in foes.items():
        ph = f.get("manner", {}).get("phases", []) if isinstance(f, dict) else []
        if len(f.get("seq", {}).get("phases", [])) >= 2 and len(ph) == 1:
            ph.append(pressed(ph[0]))
            hurt += 1
        if foe in GAIT:
            own_gait(f["manner"], GAIT[foe])
        if foe in LATE:
            f["manner"]["clips"].update(LATE[foe])
        if f"lf_{foe}" in dazed:
            f["manner"]["clips"] |= {"fall": f"lf_{foe}", "kneel": f"ln_{foe}"}
            f["manner"]["reel"]["gest"] = f"re_{foe}"   # 크게 맞고 휘청이는 것도 저마다(g1.3.787)
    print(hurt, "명은 절반 아래에서 걸음이 바뀐다")
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(MANNER), "명 몸가짐 ·", sum(len(v) for v in MOVES.values()), "기술 동작")


if __name__ == "__main__":
    main()
