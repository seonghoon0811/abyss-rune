class_name GiantClips
extends RefCounted
## 보스 걸음 동작이 1배로 재생될 때 실제 빠르기(m/s, 몸 배율 1) = 한 바퀴 거리 ÷ 한 바퀴 시간.
## 값은 tools/anim/giant_clips.gd의 GAITS와 같아야 한다(시험 test_boss_manner가 맞춰 봄).
const SPEED := {"wd_walk": 0.948, "wd_run": 2.375, "wo_walk": 0.893, "wo_run": 2.568, "wd_back": 0.655, "wd_side_l": 0.555, "wd_side_r": 0.555, "wo_back": 0.647, "wo_side_l": 0.549, "wo_side_r": 0.549,
	"g_walk": 0.754, "g_run": 2.035, "g_back": 0.593, "g_side_l": 0.496, "g_side_r": 0.496,
	"gf_walk": 1.1, "gf_back": 0.857, "gf_side_l": 0.758, "gf_side_r": 0.758,
	"mr_walk": 0.833, "mr_run": 2.134, "mr_back": 0.64, "mr_side_l": 0.574, "mr_side_r": 0.574,
	"mf_walk": 1.25, "mf_back": 0.918, "mf_side_l": 0.822, "mf_side_r": 0.822,
	"cl_walk": 0.708, "cl_run": 1.63, "cl_back": 0.585, "cl_side_l": 0.533, "cl_side_r": 0.533,
	"fl_walk": 0.725, "fl_run": 2.0, "fl_back": 0.617, "fl_side_l": 0.543, "fl_side_r": 0.543, "fh_walk": 0.673, "fh_run": 1.912, "fh_back": 0.574, "fh_side_l": 0.522, "fh_side_r": 0.522,
	"rk_walk": 0.588, "rk_run": 1.388, "rk_back": 0.538, "rk_side_l": 0.483, "rk_side_r": 0.483,
	"pr_walk": 0.635, "pr_run": 1.771, "pr_back": 0.563, "pr_side_l": 0.511, "pr_side_r": 0.511, "ps_walk": 0.696, "ps_run": 1.879, "ps_back": 0.578, "ps_side_l": 0.523, "ps_side_r": 0.523,
	"ae_walk": 0.939, "ae_run": 2.681, "ae_back": 0.794, "ae_side_l": 0.807, "ae_side_r": 0.807,
	"rm_walk": 0.896, "rm_run": 2.96, "rm_back": 0.789, "rm_side_l": 0.958, "rm_side_r": 0.958,
	"cp_walk": 1.039, "cp_run": 2.947, "cp_back": 0.788, "cp_side_l": 0.741, "cp_side_r": 0.741,
	"ro_walk": 0.833, "ro_run": 2.505, "ro_back": 0.657, "ro_side_l": 0.618, "ro_side_r": 0.618,
	"lk_walk": 0.694, "lk_run": 1.905, "lk_back": 0.556, "lk_side_l": 0.536, "lk_side_r": 0.536, "lf_walk": 1.222, "lf_back": 0.957, "lf_side_l": 0.884, "lf_side_r": 0.884,
	"gt_walk": 0.893, "gt_run": 2.25, "gt_back": 0.69, "gt_side_l": 0.673, "gt_side_r": 0.673, "gb_walk": 1.261, "gb_back": 0.979, "gb_side_l": 0.909, "gb_side_r": 0.909,
	"ie_walk": 0.962, "ie_run": 3.226, "ie_back": 0.8, "ie_side_l": 0.745, "ie_side_r": 0.745,
	"ha_walk": 1.160, "ha_run": 3.538, "hb_walk": 0.944, "hb_run": 3.106, "hc_walk": 1.154, "hc_run": 3.409, "hd_walk": 1.143, "hd_run": 3.594,
	"hr_walk": 1.463, "hr_run": 5.091, "hu_walk": 0.948, "hu_run": 2.375, "eg_walk": 1.294, "eg_run": 4.286, "es_walk": 1.107, "es_run": 2.917,
	"ep_walk": 1.224, "ep_run": 3.538, "eh_walk": 1.078, "eh_run": 3.015, "ew_walk": 1.091, "ew_run": 2.566, "ex_walk": 1.220, "ex_run": 3.968,
	"el_walk": 0.945, "el_run": 3.000, "ez_walk": 0.893, "ez_run": 3.162,
	"ra_walk": 0.893, "ra_run": 3.162, "rx_walk": 1.476, "rx_run": 4.231, "rd_walk": 1.667, "rd_run": 5.600, "rp_walk": 1.075, "rp_run": 3.015, "ry_walk": 0.960, "ry_run": 2.879,
	"rs_walk": 1.289, "rs_run": 4.630, "rc_walk": 0.960, "rc_run": 4.600, "rh_walk": 1.233, "rh_run": 4.259, "rb_walk": 0.883, "rb_run": 2.312, "rw_walk": 0.914, "rw_run": 2.436,
	"vs_walk": 1.200, "vs_run": 3.387, "vb_walk": 1.268, "vb_run": 4.167, "vc_walk": 1.447, "vc_run": 4.643, "vd_walk": 1.020, "vd_run": 3.065, "vh_walk": 1.319, "vh_run": 4.194, "vn_walk": 1.061, "vn_run": 4.400,
	"vsm_walk": 1.354, "vbm_walk": 1.354, "vcm_walk": 1.354, "vhm_walk": 1.354,
	"mq_walk": 1.109, "mq_back": 0.913, "mq_side_l": 0.886, "mq_side_r": 0.886, "mq_run": 3.333,
	"gd_walk": 1.094, "gd_run": 3.182, "gd_back": 0.808, "gd_side_l": 0.740, "gd_side_r": 0.740,
	"os_walk": 0.946, "os_run": 2.794, "os_back": 0.741, "os_side_l": 0.673, "os_side_r": 0.673,
	"kd_walk": 1.054, "kd_run": 3.148, "ks_walk": 1.357, "ks_run": 4.310, "kb_walk": 1.436, "kb_run": 4.483,
	"go_mion_walk": 0.848, "go_mion_back": 0.833, "go_mion_side_l": 0.759, "go_mion_side_r": 0.759, "go_mion_run": 2.480, "go_odan_walk": 0.718,
	"go_odan_back": 0.529, "go_odan_side_l": 0.532, "go_odan_side_r": 0.532, "go_odan_run": 2.214, "go_yurie_walk": 0.796, "go_yurie_back": 0.692,
	"go_yurie_side_l": 0.625, "go_yurie_side_r": 0.625, "go_yurie_run": 2.429, "go_morte_walk": 0.617, "go_morte_back": 0.518, "go_morte_side_l": 0.481,
	"go_morte_side_r": 0.481, "go_morte_run": 2.027, "go_seon_walk": 0.961, "go_seon_back": 0.714, "go_seon_side_l": 0.622, "go_seon_side_r": 0.622,
	"go_seon_run": 2.839, "go_kaz_walk": 1.512, "go_kaz_back": 1.351, "go_kaz_side_l": 1.438, "go_kaz_side_r": 1.438, "go_kaz_run": 3.929,
	"go_hagen_walk": 0.925, "go_hagen_back": 0.769, "go_hagen_side_l": 0.723, "go_hagen_side_r": 0.723, "go_hagen_run": 2.500, "go_ember_walk": 0.980,
	"go_ember_back": 0.760, "go_ember_side_l": 0.696, "go_ember_side_r": 0.696, "go_ember_run": 2.714, "go_emberb_walk": 1.889, "go_emberb_back": 1.351,
	"go_emberb_side_l": 1.235, "go_emberb_side_r": 1.235, "go_many_walk": 0.724, "go_many_back": 0.552, "go_many_side_l": 0.519, "go_many_side_r": 0.519,
	"go_many_run": 2.237, "go_manyb_walk": 1.364, "go_manyb_back": 1.000, "go_manyb_side_l": 0.902, "go_manyb_side_r": 0.902, "go_elda_walk": 0.729,
	"go_elda_back": 0.750, "go_elda_side_l": 0.581, "go_elda_side_r": 0.581, "go_elda_run": 2.333, "go_ned_walk": 0.959, "go_ned_back": 0.930,
	"go_ned_side_l": 0.786, "go_ned_side_r": 0.786, "go_ned_run": 2.515, "go_oth_walk": 0.975, "go_oth_back": 0.825, "go_oth_side_l": 0.806,
	"go_oth_side_r": 0.806, "go_oth_run": 2.903, "go_lian_walk": 1.019, "go_lian_back": 1.000, "go_lian_side_l": 0.929, "go_lian_side_r": 0.929,
	"go_lian_run": 3.161, "go_wind_walk": 0.655, "go_wind_back": 0.545, "go_wind_side_l": 0.520, "go_wind_side_r": 0.520, "go_wind_run": 2.323}


static func gait_speed(nm: String) -> float:
	return float(SPEED.get(nm, 1.0))
