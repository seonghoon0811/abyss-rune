extends SceneTree
## 부탁(q_l01~)을 사람 손 하나로 처음부터 끝까지 해 보는 봇. 진짜 지도에 진짜 무리를 세우고, 부탁을 듣고 · 걸어가고 · 싸우고 · 열고 읽고 · 끝말을 듣는다.
##   godot --headless --path game -s res://tests/favor_bot.gd -- [--only=q_l02,q_l04] [--class=hunter] [--seeds=2] [--lv=0(지도 레벨)] [--log(5초마다)] [--ahead(만날 사람을 돌아가 싸움 먼저)] [--script(나온 말)] [--walk(부탁한 곳에서 걸어서)] [--lazy(피하지 않음)] [--troop(1초마다 병사들의 몸짓)]
## 들판의 다른 장으로는 걸어서 넘어가고(--walk), 던전은 문으로 들어간 자리에서 시작한다. 쓰러지면 게임 규칙대로 가장 가까운 등불에서 일어나 다시 걸어간다.
## 결과: 할 일마다 든 초 · 쓰러진 수 · 가장 적던 생명 · 이름 있는 적과 싸운 초 · 8초 넘게 제자리에 선 곳.

const Hand := preload("res://tests/human_hand.gd")
const Habit := preload("res://tests/human_habit.gd")
const Arena := preload("res://tests/balance_arena.gd")
var _limit := 900.0
const BEFORE := {"q_l01": ["pro_woke", "q_m04"], "q_l02": ["pro_woke", "q_m04", "q_l01"], "q_l03": ["pro_woke", "q_m03b", "q_m04", "q_l01", "abbey_ember", "monastery_01/m_pilgrim_cage"],
	"q_l04": ["pro_woke", "q_m03b", "q_m04", "q_l01", "q_l02"],
	"q_m05a": ["pro_woke", "z8", "z9", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b"], "q_s27": ["pro_woke", "z8", "z9", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "m05a_dove", "m05a_iben", "m05a_woke", "m05a_mother", "rub_root", "q_m05a", "later:q_m05a", "later:m05a_iben"],
	"q_m05d": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c"],
	"q_m05e": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d"],
	"q_m05f": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e"],
	"q_m06": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f"],
	"q_m07": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key"],
	"q_m07b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read"],
	"q_m08": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b"],
	"q_m09": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08"],
	"q_m10a": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09"],
	"q_m10b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a"],
	"q_m10c": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b"],
	"q_m11": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a"],
	"q_m12a": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell"],
	"q_m12b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell"],
	"q_m13": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell"],
	"q_m14": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell"],
	"q_s16": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell"],
	"q_s10b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell"],
	"q_s06b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell"],
	"q_s11b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell"],
	"q_m14b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14"],
	"q_m15": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b"],
	"q_m16a": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15"],
	"q_m16c": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a"],
	"q_m16b": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c"],
	"q_m16d": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b"],
	"q_s19": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b"],
	"q_m17": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b", "m16d_ask", "m16d_city", "m16d_gate", "m16d_kas", "m16d_queen", "m16d_sera", "m16d_well", "q_m16d", "later:q_m16d"],
	"q_s26": ["pro_woke", "s23_ask", "s23_bowl", "hanui_tower", "q_s23", "later:q_s23", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b", "m16d_ask", "m16d_city", "m16d_gate", "m16d_kas", "m16d_queen", "m16d_sera", "m16d_well", "q_m16d", "later:q_m16d"],
	"q_m18": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b", "m16d_ask", "m16d_city", "m16d_gate", "m16d_kas", "m16d_queen", "m16d_sera", "m16d_well", "q_m16d", "later:q_m16d", "m17_ask", "m17_ten", "m17_near", "m17_sleep", "m17_tell", "m17_g1", "m17_swarm", "m17_cut", "m17_gate", "q_m17", "later:q_m17"],
	"q_s10c": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b", "m16d_ask", "m16d_city", "m16d_gate", "m16d_kas", "m16d_queen", "m16d_sera", "m16d_well", "q_m16d", "later:q_m16d", "m17_ask", "m17_ten", "m17_near", "m17_sleep", "m17_tell", "m17_g1", "m17_swarm", "m17_cut", "m17_gate", "q_m17", "later:q_m17"],
	"q_s20": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b", "m16d_ask", "m16d_city", "m16d_gate", "m16d_kas", "m16d_queen", "m16d_sera", "m16d_well", "q_m16d", "later:q_m16d", "m17_ask", "m17_ten", "m17_near", "m17_sleep", "m17_tell", "m17_g1", "m17_swarm", "m17_cut", "m17_gate", "q_m17", "later:q_m17"],
	"q_m19": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "m16a_ask", "m16a_lamp", "m16a_b1", "m16a_b2", "m16a_pred", "m16a_seal", "m16a_tell", "q_m16a", "later:q_m16a", "m16c_ask", "m16c_met", "m16c_end", "m16c_jail", "m16c_rope", "m16c_bells", "m16c_s1", "m16c_s2", "m16c_s3", "m16c_captain", "m16c_cut", "q_m16c", "later:q_m16c", "m16b_ask", "m16b_near", "m16b_tell", "m16b_l1", "m16b_l2", "m16b_g2", "m16b_l3", "m16b_boss", "m16b_last", "q_m16b", "later:q_m16b", "m16d_ask", "m16d_city", "m16d_gate", "m16d_kas", "m16d_queen", "m16d_sera", "m16d_well", "q_m16d", "later:q_m16d", "m17_ask", "m17_ten", "m17_near", "m17_sleep", "m17_tell", "m17_g1", "m17_swarm", "m17_cut", "m17_gate", "q_m17", "later:q_m17", "m18_ask", "m18_sera", "m18_rope", "m18_gear", "m18_o1", "m18_o2", "m18_o3", "m18_dark", "q_m18", "later:q_m18"],
	"q_s06c": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15", "s06b_ask", "s06b_wall", "q_s06b", "later:q_s06b"],
	"q_s17": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15"],
	"q_s18": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15"],
	"q_s25": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c", "q_s11a", "q_s06a", "q_s10a", "q_m11", "m11_ask", "m11_g1", "m11_first", "m11_molds", "m11_g2", "m11_near", "m11_hand", "m11_last", "m11_tell", "q_m12a", "m12a_ask", "m12a_g1", "m12a_board", "m12a_hands", "m12a_g2", "m12a_v1", "m12a_v2", "m12a_boss", "m12a_latch", "m12a_tell", "q_m12b", "m12b_ask", "m12b_g1", "m12b_p1", "m12b_f1", "m12b_f2", "m12b_wall", "m12b_met", "m12b_boss", "m12b_end", "m12b_open", "cog_lift", "m12b_tell", "q_m13", "m13_ask", "m13_helmet", "m13_oath", "m13_door", "m13_king", "m13_fall", "m13_will", "m13_tell", "m14_ask", "m14_arin", "m14_k1", "m14_k2", "m14_k3", "m14_kinan", "m14_road", "m14_haron", "m14_home", "q_m14", "later:q_m14", "m14b_ask", "m14b_rope", "m14b_c1", "m14b_c2", "m14b_names", "m14b_seen", "m14b_fire", "m14b_tell", "q_m14b", "later:q_m14b", "m15_ask", "m15_still", "m15_call", "m15_false", "m15_near", "m15_mother", "m15_hush", "m15_ear", "m15_tell", "q_m15", "later:q_m15"],
	"q_s14": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c"],
	"q_s15": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c"],
	"q_s24": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07b_clapper", "m07b_ice", "m07b_sera", "m07b_bell", "m07b_meet", "q_m07b", "m08_lamp", "m08_dark", "m08_gate", "m08_l1", "m08_l2", "m08_well", "q_m08", "m09_p1", "m09_relief", "m09_r1", "m09_r2", "m09_lord", "m09_roll", "m09_tell", "m09_ask", "q_m09", "m10a_s1", "m10a_boots", "m10a_s2", "m10a_lord", "m10a_chart", "m10a_tell", "m10a_ask", "m10a_dim", "q_m10a", "m10b_c1", "m10b_c2", "m10b_c3", "m10b_bel", "m10b_w1", "m10b_w2", "m10b_priest", "m10b_down", "m10b_chart", "m10b_tell", "m10b_ask", "m10b_h1", "m10b_h2", "q_m10b", "m10c_l1", "m10c_l2", "m10c_l3", "m10c_lord", "m10c_pups", "m10c_pipe", "m10c_cup", "m10c_ask", "q_m10c", "later:q_m10c"],
	"q_s23": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "m05e_ask", "m05e_band", "m05e_guard", "m05e_up", "m05e_wait", "m05e_rest", "later:q_m05e"],
	"q_l05": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "m05e_ask", "m05e_band", "m05e_guard", "m05e_up", "m05e_wait", "m05e_rest", "later:q_m05e", "q_l04"],
	"q_s30": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "m05e_ask", "m05e_band", "m05e_guard", "m05e_up", "m05e_wait", "m05e_rest", "later:q_m05e"],
	"q_s31": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "m05e_ask", "m05e_band", "m05e_guard", "m05e_up", "m05e_wait", "m05e_rest", "later:q_m05e", "hama_tower_1"],
	"q_s32": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "m05e_ask", "m05e_band", "m05e_guard", "m05e_up", "m05e_wait", "m05e_rest", "later:q_m05e", "q_m05f", "q_m06", "m06_ask", "m06_run", "m06_hold", "m06_out", "m06_key", "q_m07", "m07_ask", "m07_read", "m07_guard"],
	"q_c01": ["pro_woke", "z8", "z9", "q_m01", "q_m02", "q_m02b", "w_lost_guard", "settled:lost_guard", "q_l01", "q_l02", "c1_ber"],
	"q_c02": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "m05e_ask", "m05e_band", "m05e_guard", "m05e_up", "m05e_wait", "m05e_rest", "later:q_m05e", "c1_hun"],
	"q_s28": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "m05c_ask", "m05c_rope", "m05c_gate", "m05c_meet", "m05c_gard", "m05c_read", "m05c_burn", "m05c_back", "q_m05c", "later:q_m05c"],
	"q_s29": ["pro_woke", "z8", "z9", "z10", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b", "m05c_ask", "m05c_rope", "m05c_gate", "m05c_meet", "m05c_gard", "m05c_read", "m05c_burn", "m05c_back", "q_m05c", "later:q_m05c", "settled:singer_rian"],
	"q_m05c": ["pro_woke", "z8", "z9", "bren_down", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a", "q_m05b"],
	"q_m05b": ["pro_woke", "z8", "z9", "q_m01", "q_m02", "q_m02b", "q_m03", "q_m03b", "q_m04", "q_m04b", "q_m05a"],
	"q_s04": ["pro_woke", "z8", "z9", "q_m04", "q_m04b", "m05b_ask", "q_m05b", "item_bottle", "m05b_told", "m05b_third", "m05b_mork"],
	"q_s05": ["pro_woke", "z8", "z9", "z10", "q_m04", "q_m04b", "q_m05b"], "q_c03": ["pro_woke", "q_m04", "q_m04b", "q_s21", "c1_mag", "q_m05b"]}
const LEVEL := {"q_m16b": 60, "q_m16d": 62, "q_m17": 65, "q_m18": 68, "q_m19": 70, "q_s19": 61, "q_s26": 63, "q_s10c": 66, "q_s20": 66, "q_m14b": 51, "q_m15": 53, "q_m16a": 55, "q_m16c": 58, "q_s06c": 54, "q_s17": 54, "q_s18": 53, "q_s25": 54, "q_m11": 44, "q_m12a": 45, "q_m12b": 46, "q_m13": 48, "q_m14": 50, "q_s16": 45, "q_s10b": 45, "q_s06b": 48, "q_s11b": 48, "q_m08": 36, "q_m09": 38, "q_m10a": 40, "q_m10b": 41, "q_m10c": 43, "q_s14": 44, "q_s15": 44, "q_s24": 44, "q_s23": 31, "q_l05": 31, "q_s30": 29, "q_s31": 31, "q_s32": 34, "q_c02": 35, "q_c01": 17, "q_s28": 27, "q_s29": 27, "q_s27": 24, "q_l01": 12, "q_l02": 14, "q_l03": 13, "q_l04": 17, "q_m05a": 23, "q_m05b": 22, "q_m05c": 26, "q_m05d": 27, "q_m05e": 28, "q_m05f": 30, "q_m06": 33, "q_m07": 34, "q_m07b": 35, "q_s04": 22, "q_s05": 30, "q_c03": 30}

var _only: PackedStringArray = []
var _cls: PackedStringArray = ["berserker", "hunter", "mage"]
var _seeds := 1
var _lv := 0
var _log := false
var _ahead := false
var _script := false
var _walk := false
var _troop := false            # 곁의 병사들이 1초마다 무엇을 하나
var _lazy := false             # 피하지 않고 때리기만
var _skip: Dictionary = {}     # 못 닿는 적: 잠깐 두고 간다
var _path := PackedVector2Array()
var _path_t := 0.0
var _path_to := Vector2.INF


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		var v := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"only": _only = v.split(",")
			"class": _cls = v.split(",")
			"seeds": _seeds = v.to_int()
			"lv": _lv = v.to_int()
			"limit": _limit = v.to_float()
			"log": _log = true
			"ahead": _ahead = true
			"script": _script = true
			"walk": _walk = true
			"lazy": _lazy = true
			"troop": _troop = true
	World.spawn_default = true
	Growth.open_all_default = false
	var ids: Array[String] = []
	for f: Dictionary in GameData.load_default().quests["favors"]:
		ids.append(str(f["flag"]))
	ids.append_array(["q_m05a", "q_m05b", "q_m05c", "q_m05d", "q_m05e", "q_m05f", "q_m06", "q_m07", "q_m07b", "q_m08", "q_m09", "q_m10a", "q_m10b", "q_m10c", "q_m11", "q_m12a", "q_m12b", "q_m13", "q_m14", "q_m14b", "q_m15", "q_m16a", "q_m16c", "q_m16b", "q_m16d", "q_m17", "q_m18", "q_m19"])   # 메인 이야기도 같은 봇으로
	for id: String in ids:
		if not BEFORE.has(id) or (not _only.is_empty() and not _only.has(id)):
			continue
		for c in _cls:
			for s in _seeds:
				_run(id, c, 100 + s)
	quit()


func _run(id: String, cls: String, sd: int) -> void:
	var data := GameData.load_default()
	data.class_id = cls
	var f: Dictionary = {}
	for x: Dictionary in data.quests["favors"]:
		if str(x["flag"]) == id:
			f = x
	var scenes: Dictionary = data.quests["scenes"]
	var main: bool = (data.quests["quests"] as Dictionary).has(id)
	if main:
		var of: Dictionary = data.quests["quests"][id]["offer"]
		f = {"flag": id, "open": of["scene"], "giver": of["who"], "steps": []}
	var ask_map := str((scenes[str(f["open"])] as Dictionary)["map"])
	var w := World.new(data, sd, ask_map)
	var pl := w.player
	for sid: String in scenes:   # 메인 이야기의 말은 다 들은 셈
		if (data.quests["quests"] as Dictionary).has(str(scenes[sid]["quest"])) and str(scenes[sid]["quest"]) != id:
			w.quests.said[sid] = true
	w.quests.cur = ""
	for k: String in BEFORE[id]:
		if k.begins_with("z"):
			w.freed["ash_07/" + k] = true
		elif k.begins_with("q_m"):
			w.quests.done[k] = true
	if main:
		w.quests.cur = id
		w.quests.step = 0
	for k: String in BEFORE[id]:
		w.flags[k] = true
	for o: Dictionary in data.quests["favors"]:   # 앞 부탁의 할 일도 끝난 것으로
		if (BEFORE[id] as Array).has(str(o["flag"])):
			for st: Dictionary in (o.get("steps", []) as Array):
				if str(st["done"]).begins_with("flag:"):
					w.flags[str(st["done"]).substr(5)] = true
			w.flags[str(o.get("open", "x"))] = true
			for sid: String in scenes:
				if str(scenes[sid]["quest"]) == str(o["flag"]):
					w.quests.said[sid] = true
	for sid: String in scenes:   # 직업 장면도 이미 들은 것
		if str(scenes[sid].get("set", "-")) in BEFORE[id]:
			w.quests.said[sid] = true
	pl.growth.flags["sera_gift"] = true
	Arena.dress(w, _lv if _lv > 0 else int(LEVEL[id]), true, 6, false, sd)
	pl.refresh_stats(true)
	pl.light = pl.light_cap
	w.load_map(ask_map)
	var ask := w.quests.spot(str(f["giver"]))
	var near := w.nav.nearest_walkable(ask + Vector2(5, 4), 6.0)
	if near != Vector2.INF:
		pl.place(near)
	var hand := Hand.new(sd)
	var habit := Habit.new(sd, 1.3 if cls == "berserker" else 7.0)
	var sk := 4.0 if cls == "berserker" else 10.0
	_skip = {}
	_path_to = Vector2.INF
	var step := "부탁 듣기"
	var step_t := 0.0
	var steps: Array[String] = []
	var said: Array[String] = []
	var odd: Array[String] = []     # 이상한 것
	var fights := {}                # 이름 있는 적 → [처음 맞은 때, 쓰러진 때]
	var downs: Array[String] = []
	var low := 1.0
	var kills := 0
	var hurts := {}                 # 할 일 → [맞은 수, 든 피해]
	var was_down := false
	var held_at := pl.pos
	var held_t := 0.0
	var foe_hp := 0.0
	var foe_t := 0.0
	var foe_id := -1
	var go := Vector2.INF
	var shun_id := ""
	var detour: Array[Vector2] = []
	var go_t := 0.0
	var sip := float(data.balance["flask"]["sip"])
	while w.time < _limit and not w.flags.has(id):
		var st := (w.quests.step_now() if main and w.quests.cur == id else w.quests._favor_step(f)) if w.happened(str(f["open"])) else {"text": "부탁 듣기", "map": ask_map, "target": f["giver"], "done": ""}
		if _ahead and main and w.quests.cur == id and str(st.get("kind", "")) == "scene":   # 만날 사람을 지나쳐 그 뒤의 싸움·손쓰기부터
			for later: Dictionary in (data.quests["quests"][id]["steps"] as Array).slice(w.quests.step + 1):
				if str(later["kind"]) == "flag" and str(data.quests["scenes"][str(st["scene"])]["need"]).contains("!flag:"):
					if not w.flags.has(str(later["flag"])):
						if w.map.id == str(st["map"]) and shun_id != str(st["scene"]):   # 그 사람 둘레를 멀찍이 돌아간다
							shun_id = str(st["scene"])
							detour = _around(w, pl.pos, w.quests.spot(w.quests.aim_of(st)), w.quests.spot(w.quests.aim_of(later)), float(data.quests["scenes"][shun_id].get("r", 9.0)))
						st = later
						break
		if str(st["text"]) != step:
			steps.append("%s %.0f초" % [step, w.time - step_t])
			step = str(st["text"])
			step_t = w.time
		var to_map := str(st["map"])
		if to_map != w.map.id and w.quests.scene == "":
			var out := FieldWalk.toward(w.map.id, pl.pos, to_map, Vector2.ZERO) if _walk else Vector2.INF
			if out == Vector2.INF:
				w.load_map(to_map)
				held_t = 0.0
				continue
		if str(st.get("done", "")) == "flag:c03_hot3":   # 도관 셋: 글판을 읽고 찬 것부터(지도에는 글판만 표시된다)
			st = st.duplicate()
			st["target"] = "c03_plate" if not w.inter.done.has("dungeon_03_f2/c03_plate") else ("c03_a" if not w.flags.has("c03_hot1") else ("c03_b" if not w.flags.has("c03_hot2") else "c03_c"))
		if not str(st["target"]).begins_with("c03_"):   # 화살표가 가리키는 곳(여럿이면 남은 것, 지키는 무리가 있으면 무리 먼저)
			st = st.duplicate()
			st["target"] = w.quests.aim_of(st)
		var goal := w.quests.spot(str(st["target"])) if to_map == w.map.id else FieldWalk.toward(w.map.id, pl.pos, to_map, Vector2.ZERO)
		if to_map != w.map.id and goal != Vector2.INF:   # 넘어가는 선은 밟는 게 아니라 지나야 바뀐다
			for mk in w.map.markers_of("walk"):
				if MapDef.marker_pos(mk).distance_to(goal) < 1.0:
					goal += Vector2(float(mk["dir"][0]), float(mk["dir"][1])) * 5.0
					break
		while not detour.is_empty() and pl.pos.distance_to(detour[0]) < 1.5:
			detour.remove_at(0)
		if not detour.is_empty():
			goal = detour[0]
		var cmd := PlayerCmd.new()
		var foe := _foe(w, pl, str(st["target"]))
		# 피하기
		var danger := 99.0
		for pd: Dictionary in w._enemy_pending:
			var o: Dictionary = pd["o"]
			if not o.has("seen"):
				o["seen"] = w.time
			if w.time - float(o["seen"]) >= 0.2 and World.order_hits(o, pl.pos, pl.radius + 0.15):
				danger = minf(danger, float(pd["left"]))
		if danger < 99.0 and not _lazy:
			go = _safe(w, pl)
			go_t = 0.25
		go_t -= w.dt
		if pl.hp < pl.hp_max * 0.5 and pl.light >= sip:
			cmd.presses[&"flask"] = true
		if go_t > 0.0 and go != Vector2.INF and pl.pos.distance_to(go) > 0.2:
			cmd.cursor = go
			cmd.move_held = true
			cmd.move_pressed = true
			if danger < 99.0 and pl.pos.distance_to(go) > danger * 4.6:
				cmd.presses[&"dash"] = true
		elif foe != null:
			if foe.id != foe_id or foe.hp < foe_hp - 0.01:
				foe_t = 0.0
			foe_id = foe.id
			foe_hp = foe.hp
			foe_t += w.dt
			if foe_t > 8.0:
				_skip[foe.id] = w.time + 6.0
				foe_t = 0.0
				odd.append("%.0f초 %s(%s)을 8초 동안 못 침 (%.0f, %.0f)" % [w.time, foe.kind, Enemy.State.keys()[foe.state], foe.pos.x, foe.pos.y])
			cmd.cursor = foe.pos
			cmd.target_id = foe.id
			cmd.attack_held = true
			cmd.attack_pressed = pl.attack_target != foe.id
			if pl.pos.distance_to(foe.pos) < sk + foe.radius:
				for k: StringName in Player.SKILL_KEYS:
					if pl._skill_ready(k):
						cmd.presses[k] = true
						break
		elif w.quests.scene != "" and w.quests.quiet():
			pass   # 말이 나오는 동안 서서 듣는다
		elif goal != Vector2.INF:
			var ui := w.inter.index_of(str(st["target"])) if to_map == w.map.id else -1
			if str(st.get("kind", "")) == "light" and pl.pos.distance_to(goal) < 2.0:
				cmd.presses[&"interact"] = true
			if ui >= 0 and pl.pos.distance_to(goal) < maxf(3.0, 1.8 + float(w.inter.items[ui].get("wide", 0.0))) and str(w.inter.items[ui]["what"]) != "npc":
				if w.inter.use_i != ui and w.inter.want != ui and w.places.vigil.is_empty() and fmod(w.time, 1.0) < 0.3:   # 누른 채로 있으면 손은 한 번만 누른 것이 된다
					cmd.cursor = goal
					cmd.use_id = ui
					cmd.presses[&"interact"] = true
			elif pl.pos.distance_to(goal) > (0.5 if not detour.is_empty() else 2.4):
				cmd.cursor = _next(w, pl, goal)
				cmd.move_held = true
				cmd.move_pressed = true
		if w.talking != "" and foe == null:   # 부탁과 상관없는 말 창이 열렸으면 사람처럼 닫는다(열려 있으면 이야기가 안 이어진다)
			w.end_talk("bot")
		# 진짜 규칙
		var map0 := w.map.id
		w.step(hand.act(w, habit.want(w, cmd)))
		low = minf(low, pl.hp / pl.hp_max)
		if pl.act == Player.Act.DOWN and not was_down:
			downs.append("%.0f초 「%s」 (%.0f, %.0f)" % [w.time, step, pl.pos.x, pl.pos.y])
		was_down = pl.act == Player.Act.DOWN
		if pl.pos.distance_to(held_at) > 1.5 or w.quests.scene != "" or was_down or foe != null or map0 != w.map.id:
			held_at = pl.pos
			held_t = 0.0
		held_t += w.dt
		if held_t > 8.0:
			held_t = -20.0
			odd.append("%.0f초 「%s」 제자리 %s (%.0f, %.0f) → (%.0f, %.0f)" % [w.time, step, w.map.id, pl.pos.x, pl.pos.y, goal.x, goal.y])
		for ev: Dictionary in w.events.drain():
			match ev["kind"]:
				&"player_hurt":
					var hu: Array = hurts.get(step, [0, 0.0])
					hurts[step] = [int(hu[0]) + 1, float(hu[1]) + float(ev.get("dmg", 0.0))]
				&"quest_line":
					said.append("  %.0f초 %s: %s" % [w.time, ev["who"], ev["text"]])
				&"hit":
					var e := w.enemy_by_id(int(ev.get("id", -1)))
					if e != null and e.rank in ["named", "boss"]:
						if not fights.has((e.named_id if e.named_id != "" else e.kind)):
							fights[(e.named_id if e.named_id != "" else e.kind)] = [w.time, 0.0]
						if bool(ev.get("died", false)):
							fights[(e.named_id if e.named_id != "" else e.kind)][1] = w.time
					if bool(ev.get("died", false)):
						kills += 1
		if _troop and int(w.time) != int(w.time - w.dt):
			var line := ""
			for e in w.active:
				if e.alive and e.post != "" and e.state != Enemy.State.DEAD and e.pos.distance_to(pl.pos) < 22.0:
					line += " %s/%s%s/%.0f/%.0fm" % [e.post, Enemy.State.keys()[e.state], ("·" + e.duty) if e.duty != "" else "", 100.0 * e.hp / e.hp_max, e.pos.distance_to(pl.pos)]
			if line != "":
				print("  %3.0f초%s" % [w.time, line])
		if _log and int(w.time / 5.0) != int((w.time - w.dt) / 5.0):
			var mine := 0
			if w.quests.scene != "":
				print("        장면 ", w.quests.scene)
			for e in w.active:
				if e.alive and e.pos.distance_to(pl.pos) < 14.0 and not e.has_meta("shown"):
					e.set_meta("shown", true)
					print("        %s %s 레벨 %d 생명 %.0f 피해 %.0f (내 생명 %.0f)" % [e.kind, e.rank, e.level, e.hp_max, e.dmg, pl.hp_max])
				mine += 1 if e.alive and e.state != Enemy.State.IDLE and e.pos.distance_to(pl.pos) < 25.0 else 0
			print("  %4.0f초 %s (%.0f, %.0f) 생명 %.0f%% 「%s」 깬 적 %d %s" % [w.time, w.map.id, pl.pos.x, pl.pos.y, 100.0 * pl.hp / pl.hp_max, step, mine, "→ " + foe.kind if foe != null else ""])
	steps.append("%s %.0f초" % [step, w.time - step_t])
	var ft: Array[String] = []
	for k: Variant in fights:
		ft.append("%s %s" % [k, ("%.0f초" % (float(fights[k][1]) - float(fights[k][0]))) if float(fights[k][1]) > 0.0 else "못 잡음"])
	print("%s %s 시드 %d · 레벨 %d · %s %.0f초 · 잡음 %d · 가장 적은 생명 %.0f%% · 쓰러짐 %d" % [id, cls, sd, pl.level, "끝" if w.flags.has(id) else "못 끝냄", w.time, kills, low * 100.0, downs.size()])
	print("   할 일: " + " | ".join(steps))
	if not ft.is_empty():
		print("   이름 있는 적: " + ", ".join(ft))
	for k: String in hurts:
		print("   맞음 「%s」 %d번, 피해 합 = 내 생명의 %.0f%%" % [k, hurts[k][0], 100.0 * float(hurts[k][1]) / pl.hp_max])
	for s: String in downs:
		print("   쓰러짐 " + s)
	for s: String in odd.slice(0, 8):
		print("   이상 " + s)
	if _script:
		print("\n".join(said))
	if not w.flags.has(id) and not main:   # 못 끝냈으면 그 무리에 누가 남았나
		var at := w.quests.spot(str(w.quests._favor_step(f)["target"]))
		for e in w.enemies:
			if e.alive and e.pos.distance_to(at) < 60.0 and e.kind.begins_with("levy"):
				if e.pos.distance_to(pl.pos) < 20.0:
					var sq := w.troops.squad_of(e)
					print("   남음 %s %s %s (%.0f, %.0f) 생명 %.0f%% 무리 %d 나와 %.1fm · 알아챔 %.0f 안전한 곳 %s(적 %s) 깨어날 수 있음 %s 보임 %s · 조 %s 임무 「%s」" % [e.kind, e.named_id, Enemy.State.keys()[e.state], e.pos.x, e.pos.y, 100.0 * e.hp / e.hp_max, e.pack,
						e.pos.distance_to(pl.pos), e.aggro, w.in_safe(pl.pos), w.in_safe(e.pos), w.can_wake(e.pack), w.nav.line_clear(e.pos, pl.pos), Troops.Phase.keys()[sq.phase] if sq != null else "-", e.duty])
	w.release_made()


## 칠 적: 깨어 있는 가장 가까운 적. 없고 할 일이 무리면 그 무리에서 가장 가까운 자.
func _foe(w: World, pl: Player, target: String) -> Enemy:
	var best: Enemy = null
	var bd := 14.0
	for e in w.active:
		if not e.targetable() or w.time < float(_skip.get(e.id, 0.0)):
			continue
		var d := e.pos.distance_to(pl.pos)
		var awake: bool = not e.state in [Enemy.State.IDLE, Enemy.State.RETURN]
		if (awake or d < 6.0) and d < bd:
			bd = d
			best = e
	return best


# 말하는 사람 둘레(말이 시작되는 거리)를 안 밟고 to까지 가는 길. 그런 길이 없으면 빈 것
func _around(w: World, from: Vector2, who: Vector2, to: Vector2, r: float) -> Array[Vector2]:
	var a := w.nav.cell_of(from)
	var b := w.nav.cell_of(w.nav.nearest_walkable(to, 8.0))
	var back := {a: a}
	var q: Array[Vector2i] = [a]
	var i := 0
	while i < q.size() and not back.has(b):
		var c := q[i]
		i += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if not back.has(n) and w.nav.walkable_cell(n) and w.nav.center_of(n).distance_to(who) > r + 1.0:
				back[n] = c
				q.append(n)
	var out: Array[Vector2] = []
	if back.has(b):
		var c := b
		while c != a:
			if out.is_empty() or w.nav.center_of(c).distance_to(out[-1]) > 2.5:
				out.append(w.nav.center_of(c))
			c = back[c]
		out.reverse()
	print("        말하는 자리 (%.0f, %.0f) %s" % [who.x, who.y, "돌아가는 길 있음" if back.has(b) else "꼭 지나는 길목"])
	return out

func _next(w: World, pl: Player, to: Vector2) -> Vector2:
	_path_t -= w.dt
	if _path_t <= 0.0 or _path_to.distance_to(to) > 1.0:
		_path_t = 0.6
		_path_to = to
		var near := w.nav.nearest_walkable(to, 6.0)
		_path = w.nav.find_path(pl.pos, near if near != Vector2.INF else to)
	var at := to
	for p in _path:
		at = p
		if p.distance_to(pl.pos) > 2.5:
			break
	return pl.pos + (at - pl.pos).limit_length(8.0)


func _hot(w: World, p: Vector2) -> bool:
	for pd: Dictionary in w._enemy_pending:
		if World.order_hits(pd["o"], p, w.player.radius + 0.15):
			return true
	return false


func _safe(w: World, pl: Player) -> Vector2:
	for ri in 12:
		var r := 0.6 + ri * 0.6
		for a in 16:
			var p := pl.pos + Vector2.from_angle(TAU * a / 16.0) * r
			if w.nav.walkable(p) and not _hot(w, p) and w.nav.line_clear(pl.pos, p):
				return p
	return Vector2.INF
