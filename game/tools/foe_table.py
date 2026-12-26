#!/usr/bin/env python3
"""모든 적의 공격이 그 몸에서 나오는지 한 장에 모은 표(g1.3.307). data/balance.json에서 뽑는다.
  python3 tools/foe_table.py out.csv [피하기.txt]
피하기.txt = tests/dodge_bot.gd 출력(걸어서만 피하는 봇). 없으면 그 칸은 비운다.
"""
import csv
import json
import re
import sys
from pathlib import Path

BAL = Path(__file__).resolve().parents[1] / "data" / "balance.json"

# 동작 이름 → 몸이 하는 일(읽는 사람용). 접두사는 어느 보스 몸에 처음 짠 동작인지일 뿐, 뜻은 여기 적힌 몸짓이다.
BODY = {
    "z_scratch": "손톱으로 할큄", "z_bite": "달려들어 묾", "ground_pound": "주먹으로 땅을 찍음", "beast_bite": "묾", "b_pounce": "웅크렸다 덮침",
    "tw_wrench": "목이 꺾인 채 찍어 묾", "tw_fling": "몸을 가로로 말며 날아듦", "hd_nip": "기어들어 발목을 챔", "hd_feint": "속이고 낮게 뜀", "ch_strain": "버둥대다 내리찍어 묾", "ch_yank": "사슬 끌고 어깨로 부딪침",
    "ch_clamp": "물고 뒤로 잡아챔", "br_butt": "굴레 쇠로 치받음", "br_rear": "곧추서서 앞발로 찍음", "br_flail": "고개를 후려 돌림", "al_crush": "목덜미를 물어 누름", "al_fall": "높이 솟아 찍어 눕힘", "al_shoulder": "어깨로 밀어붙임",
    "b_snap": "덥석 묾", "b_shake": "물고 흔듦", "b_swipe": "앞발로 후림", "b_throw": "등의 룬 조각을 뽑아 던짐", "b_hop": "옆으로 뜀",
    "b_stalk": "낮게 돎", "b_crouch": "웅크림", "b_run_low": "낮게 달림", "b_bristle": "갈기를 세움", "b_pant": "헐떡임(틈)", "z_howl": "울부짖음",
    "crow_dive": "내리꽂음", "atk_shoot": "핵을 겨눠 쏨", "atk_blast": "부풀다 터짐", "z_run": "뜬 채 지나감",
    "regular_a": "칼로 벰", "regular_b": "칼을 찌름", "heavy_a": "칼을 크게 벰", "h_sky": "하늘로 살을 쏨", "bow_aim": "활을 겨눠 쏨",
    "m_dodge_back": "뒤로 물러남", "power_burst": "두 손을 들어 룬을 올림", "crouch": "몸을 낮춤", "sword_dash": "등부터 밀고 나감", "drink": "손가락을 입에 묾",
    "g_sweep": "허리를 돌려 후림", "g_slab": "두 손으로 들어 찍음", "g_throw": "들어 던짐", "g_stomp": "발로 땅을 구름", "g_leap": "뛰어올라 덮침",
    "g_hammer": "두 주먹을 모아 내리침", "g_chain": "사슬을 던져 훑음", "g_shove": "어깨로 밀침", "g_knock": "석판을 두드림", "g_break": "석판을 부숨",
    "gf_flail": "두 팔을 마구 휘두름", "gf_push": "몸으로 밀어냄",
    "mr_swing": "옆으로 크게 후림", "mr_pick": "머리 위에서 내리찍음", "mr_chain": "낮게 휘돌려 던짐", "mr_cart": "광차를 밀어 보냄", "mr_ram": "어깨로 들이받음",
    "mr_powder": "화약을 던짐", "mr_quake": "몸을 숙여 땅을 침", "mr_whirl": "든 것을 휘돌림", "mr_order": "소리쳐 일꾼을 부림", "mr_strip": "갑옷을 벗어 던짐", "mf_rage": "몸을 던져 마구 침",
    "cl_press": "팔을 내리누름", "cl_spin": "윗몸을 돌림", "cl_beam": "눈을 켜고 훑음", "cl_vent": "몸을 젖혀 토해 냄", "cl_shot": "핵을 겨눠 쏨", "cl_march": "그대로 걸어 밀고 감",
    "cl_over": "가슴을 열고 떪", "cl_all": "모든 판을 엶",
    "lk_swing": "긴 것을 옆으로 휘두름", "lk_hook": "길게 내밀어 찌르고 당김", "lk_plant": "짚은 것을 땅에 내리꽂음", "lk_spark": "손끝으로 불씨를 띄움", "lk_shine": "등을 들어 비춤",
    "lk_snuff": "등불을 끔", "lk_call": "두 팔을 들어 부름", "lk_pour": "기울여 쏟음", "lk_break": "등을 깨뜨림", "lf_flurry": "빠르게 이어 후림", "lf_dash": "미끄러지듯 파고듦",
    "gt_shove": "앞을 막은 판으로 밀침", "gt_bar": "빗장을 휘두름", "gt_relay": "교대를 부름", "gt_rush": "문짝을 앞세워 달려듦", "gt_fall": "문짝을 쓰러뜨림", "gt_plant": "문짝을 세움",
    "gb_two": "빗장을 두 번 휘두름", "gb_hop": "빗장을 짚고 뜀", "gb_whirl": "빗장을 휘돌림",
    "cp_bite": "턱으로 묾", "cp_claw": "앞발로 할큄", "cp_quake": "앞발로 땅을 침", "cp_charge": "뿔을 낮추고 달려듦", "cp_tail": "꼬리로 후림", "cp_spit": "결정을 뱉음",
    "cp_shed": "몸을 털어 결정을 떨굼", "cp_eat": "기둥을 뜯어 먹음", "cp_bloom": "등의 결정을 돋움", "cp_break": "몸을 들이받아 깨뜨림",
    "rm_stab": "앞다리로 내리꽂음", "rm_rake": "앞다리로 긁음", "rm_drum": "다리들로 땅을 두드림", "rm_pounce": "땅 밑에서 솟아 덮침", "rm_rush": "여덟 다리로 밀고 감",
    "rm_spit": "입에서 뱉음", "rm_brood": "배의 알을 떨굼", "rm_call": "다친 사람 목소리를 흉내 냄", "rm_split": "앞다리로 바닥을 가름", "rm_burst": "빈 배를 터뜨림",
}
ATK = {
    "claw": "할퀴기", "grab_bite": "붙잡아 물기", "bite": "물기", "pounce": "덮치기", "swipe": "후리기", "leap": "뛰어 덮치기", "sweep": "크게 후리기", "slam": "내리찍기",
    "slash": "베기", "thrust": "찌르기", "heavy": "크게 베기", "lash": "길게 찌르기", "flail": "묶인 팔 휘두르기", "pick": "내리찍기", "shake": "물고 흔들기", "lunge": "달려들어 물기",
    "bristle": "갈기 세우고 물기", "dive": "내리꽂기", "기본": "기본 공격",
    "jab": "짧게 찌르기", "bash": "방패로 밀치기", "drop": "방패로 내리누르기", "hook": "걸어 당기기", "cut": "베어 내리기", "gap": "방패 틈으로 찌르기", "ram": "방패 들이받기", "pin": "내리꽂아 박기", "rake": "창날로 긁기", "bar": "창대로 가로막아 밀기",
}
SHAPE = {"cone": "부채꼴", "circle": "둥근 자리", "ring": "고리", "line": "길", "wall": "벽"}
TIER = {"minor": "떠돌이", "named": "네임드", "mid": "중간 보스"}


def body_text(anims):
    out = []
    for a in anims or []:
        nm = a if isinstance(a, str) else next(x for x in a if isinstance(x, str))
        t = BODY.get(nm, "?" + nm)
        if t not in out:
            out.append(t)
    return " · ".join(out)


def shape_text(strikes):
    out = []
    for s in strikes:
        k = s.get("shape", "")
        size = {"cone": f"{s.get('length', '')}m {s.get('angle', '')}도", "line": f"{s.get('length', '')}m", "wall": f"{s.get('length', '')}m"}.get(k, f"지름 {round(2 * float(s.get('r', 0)), 1)}m")
        t = SHAPE.get(k, k) + " " + size + (" (선 자리에)" if s.get("on") == "player" else "")
        if t not in out:
            out.append(t)
    return " · ".join(out[:3]) + (f" 외 {len(out) - 3}" if len(out) > 3 else "")


def read_dodge(path):
    """{묶음 이름: {"종류·공격": 맞은 수}} — DODGE husk*3 공격 n · 맞음 m (…) { "husk·claw": 1 }"""
    out = {}
    for ln in Path(path).read_text(encoding="utf-8").splitlines():
        m = re.match(r"DODGE (\S+)\s+공격.*?(\{.*\})", ln)
        if m:
            out[m[1].split("*")[0]] = json.loads(m[2])
    return out


def rows(b, dodge):
    def hit(key, kind, attack):
        return dodge[key].get(f"{kind}·{attack}", 0) if key in dodge else ""

    en, boss, named = b["enemies"], b["boss"], b["named"]
    moves = {**boss["moves"], **named["moves"]}

    def big(who, rank, kind, ids, anims, key):
        for i in ids:
            m = moves[i]
            st = m.get("strikes", [])
            lead = min((float(s["lead"]) for s in st), default=None)
            yield [who, rank, m["name"], body_text(anims.get(i) or m.get("anim_claw") or m.get("anim")), shape_text(st) or "때리지 않음",
                   len(st), "" if lead is None else f"{lead:.2f}", hit(key, kind, i), i]

    by_map = {"gatekeeper": "dungeon_01", "morc": "dungeon_02", "colossus": "dungeon_03", "rift_mother": "rift_01", "crystal_predator": "rift_02", "lampkeeper": "monastery_01",
              "gatebearer": "bastion_01", "gate_warden": "seal_01", "kinan_rope": "seal_01", "swarm_mother": "rift_04", "ember_eater": "rift_03", "root_mother": "spring_01", "cathedral_guardian": "cathedral_04", "fort_lord": "fort_01", "aque_eater": "aqueduct_01", "shrine_priest": "shrine_02", "lamp_eater": "glim_02", "colossus_41": "foundry_01", "ice_lord": "cistern_01", "bargon": "tomb_01"}
    for k, e in en.items():
        if k.startswith("_") or k == "dummy":
            continue
        if e.get("boss_body"):
            ids = boss["kits"][k] if k in boss["kits"] else boss["kits_by_map"][by_map[k]]
            yield from big(e["name"], "보스", k, ids, {}, f"boss:{k}@{by_map[k]}")
            continue
        base = [e["atk"][0]] if "atk" in e else ["z_scratch"]
        if "shot" in e:
            yield [e["name"], "보통", "쏘기", body_text(base), f"날아오는 것 {e['shot']['range']}m", 1, f"{e['windup']:.2f}", hit(k, k, "겨눔"), k]
        elif "blast" in e:
            yield [e["name"], "보통", "터짐", body_text(base), f"둥근 자리 지름 {2 * e['blast']}m", 1, f"{e['windup']:.2f}", hit(k, k, "기본"), k]
        else:
            for a in e.get("attacks") or [{"id": "기본", "reach": e["reach"], "arc": e["arc"], "windup": e["windup"], "anim": base}]:
                yield [e["name"], "정예" if e.get("rank") == "elite" else "보통", ATK[a["id"]], body_text([a["anim"][0]]), f"부채꼴 {a['reach']}m {a['arc']}도", 1, f"{a['windup']:.2f}", hit(k, k, a["id"]), k]
        if "lob" in e:
            st = e["lob"]["strikes"]
            yield [e["name"], "보통", "하늘에서 떨어뜨리기", body_text([e["lob"]["anim"][0]]), shape_text(st), len(st), f"{min(s['lead'] for s in st):.2f}", hit(k, k, "lob"), k]
    for nid, f in named["foes"].items():
        yield from big(f["name"], TIER[f["tier"]], f["kind"], f["moves"], f.get("anims", {}), "named:" + nid)


def main():
    b = json.loads(BAL.read_text(encoding="utf-8"))
    out = list(rows(b, read_dodge(sys.argv[2]) if len(sys.argv) > 2 else {}))
    with open(sys.argv[1], "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["적", "등급", "공격", "몸이 하는 일", "닿는 자리", "때리는 수", "예고(초)", "걸어서만 피하는 봇이 맞은 수", "id"])
        w.writerows(out)
    print(len(out), "줄 ·", len({r[0] for r in out}), "명 · 몸짓을 모르는 줄", [r[8] + ":" + r[3] for r in out if "?" in r[3] or not r[3]])


if __name__ == "__main__":
    main()
