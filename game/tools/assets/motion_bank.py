#!/usr/bin/env python3
"""주인공·몬스터 작업에 쓸 모션 묶음(motion_bank.glb)을 굽는다 — 여러 곳의 자료를 우리 65뼈로 옮겨 놓은 재료 창고.

게임에는 넣지 않는다(저장소에도 올리지 않음). 쓸 동작만 골라 저마다의 굽는 도구에서 무기 쥔 팔·발·타이밍을 다듬어 쓴다:
  import life_moves as L, motion_bank as B
  clip = B.make(("b_kick_push_l", BVH, M2M))[1]        # motion_forge의 Clip — F.speed·F.cut·F.blend_loops를 바로 쓸 수 있다

  python3 tools/assets/motion_bank.py <bvh 폴더> <m2m 폴더> <나갈 glb> [이름 ...]     (환경 변수는 life_moves.py와 같다)

발이 옮겨 가는 동작(걷기 빼고)은 골반이 실제로 움직인다. 라이선스는 assets/LICENSES.md(ACCAD CC BY 3.0 · 100STYLE CC BY 4.0은 이름을 밝혀야 함).
"""
from __future__ import annotations

import os
import sys
from multiprocessing import Pool

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import life_moves as L  # noqa: E402
import mocap as M  # noqa: E402

A = "A:Male2_"
# 한 번 하는 동작: 이름 → (자료, 시작, 끝)
ONCE = {f"b_{k}": (A + v, 0, 99) for k, v in {
    # 맨손 치기
    "jab_l": "E1_JabLeft", "jab_r": "E2_JabRight", "cross_l": "E3_CrossLeft", "cross_r": "E4_CrossRight", "hook_l": "E5_HookLeft", "hook_r": "E6_HookRight",
    "upper_l": "E7_UppercutLeft", "upper_r": "E8_UppercutRight", "body_hook_l": "E9_BodyHookLeft", "body_hook_r": "E10_BodyHookRight",
    "backfist_l": "E11_BackfistLeft", "backfist_r": "E12_BackfistRight", "body_cross_l": "E13_BodyCrossLeft", "body_cross_r": "E14_BodyCrossRight",
    # 차기
    "kick_side_l": "G1_SidekickLeadingLeft", "kick_front": "G2_FrontKick", "kick_side_r": "G3_SidekickLeadingRight", "kick_spin_back": "G4_SpinningBackKick",
    "kick_back": "G5_BackKick", "kick_axe": "G6_AxeKick", "kick_capoeira": "G7_Capoeira", "kick_round_l": "G8_RoundhouseLeft", "kick_round_r": "G9_RoundhouseRight",
    "kick_crescent_l": "G12_CrescentLeft", "kick_crescent_r": "G13_CrescentRight", "kick_low_l": "G14_RoundhouseBodyLeft", "kick_low_r": "G15_RoundhouseBodyRight",
    "kick_double": "G16_DoubleKick", "kick_push_l": "G17_PushKickLeft", "kick_push_r": "G18_PushKickRight", "kick_spin_l": "G19_ReverseSpinCrescentLeft",
    "kick_spin_r": "G20_ReverseSpinCrescentRight",
    # 막기·피하기
    "block_high_l": "E11_BlockLeftHigh", "block_high_r": "E13_BlockRightHigh", "block_low_l": "E12_BlockLeftLow", "block_low_r": "E14_BlockRightLow",
    "block_mid_l": "E15_BlockLeftMiddle", "block_mid_r": "E16_BlockRightMiddle", "block_up": "E17_BlockMiddleHigh", "block_down": "E18_BlockMiddleLow",
    "dodge_l": "E19_DodgeLeft", "dodge_r": "E20_DodgeRight", "duck_l": "E21_DuckLeft", "duck_r": "E22_DuckRight",
    # 싸움 걸음
    "advance": "E3_Advance", "advance_quick": "E4_QuickAdvance", "advance_rush": "E7_SuperFastAdvance", "retreat": "E5_Retreat", "retreat_quick": "E6_QuickRetreat",
    "bounce": "E8_Bounce", "step_l": "E9_SideStepLeft", "step_r": "E10_SideStepRight", "turn_back_r": "E1_TurnAroundRight", "turn_back_l": "E2_TurnAroundLeft",
    "ready": "D1_StandToReady", "ready_run": "D3_RunToReady", "relax": "D4_ReadyToRelax", "ready_go": "D6_ReadyToRun", "switch": "D15_SwitchStance",
    "taunt": "D11_ReadyToTaunt1ToReady", "taunt_b": "D12_ReadyToTaunt1ToReady", "victory": "D9_Victory1", "victory_b": "D10_Victory2",
    # 달리다 꺾기·멈추기
    "run_turn_l90": "C11_RunTurnLeft90", "run_turn_r90": "C14_RunTurnRight90", "run_turn_l45": "C12_RunTurnLeft45", "run_turn_r45": "C15_RunTurnRight45",
    "run_turn_180": "C16_RunTurnAround", "run_crouch": "C26_RunToCrouch", "crouch_run": "C27_CrouchToRun", "walk_turn_180": "B15_WalkTurnAround",
    "hop_l": "C24_QuickSidestepLeft", "hop_r": "C25_QuickSidestepRight", "run_back_stop": "C8_RunBackwardsToStand",
    # 엎드리기·기기
    "crouch_lie": "A8_CrouchToLie", "lie_crouch": "A10_LieToCrouch", "crawl": "A11_Crawl", "crawl_back": "A12_CrawlBackwards"}.items()}
ONCE |= {
    # 쓰러졌다 일어나기(보스·우두머리·주인공)
    "b_up_floor": ("111_06", 0, 11), "b_up_face": ("140_01", 1, 4.6), "b_up_side": ("140_03", 0.4, 6.3), "b_up_back": ("140_08", 0.4, 5.6), "b_up_lie": ("113_08", 10, 14.5),
    "b_lie_down": ("113_08", 0.4, 5.5), "b_trip": ("22_12", 0, 99), "b_pull": ("18_03", 0, 99), "b_pull_b": ("19_03", 0, 99),
}
ONCE |= {f"b_{k}": (f"U{v}", 0, 99) for k, v in {
    # 작가 동작(무기)
    "sword_a": "2:Sword_Regular_A", "sword_a_rec": "2:Sword_Regular_A_Rec", "sword_b": "2:Sword_Regular_B", "sword_b_rec": "2:Sword_Regular_B_Rec", "sword_c": "2:Sword_Regular_C",
    "sword_combo": "2:Sword_Regular_Combo", "sword_heavy": "2:Sword_Heavy_Combo", "sword_dash": "2:Sword_Dash", "sword_block": "2:Sword_Block", "sword_one": "1:Sword_Attack",
    "shield_dash": "2:Shield_Dash", "shield_hit": "2:Shield_OneShot", "shield_break": "2:Idle_Shield_Break", "throw": "2:OverhandThrow", "knocked": "2:Hit_Knockback",
    "melee_hook": "2:Melee_Hook", "melee_hook_rec": "2:Melee_Hook_Rec", "claw": "2:Zombie_Scratch", "slide_in": "2:Slide_Start", "slide_out": "2:Slide_Exit",
    "leap": "2:NinjaJump_Start", "leap_land": "2:NinjaJump_Land", "climb": "2:ClimbUp_1m", "wake": "2:LayToIdle", "spell_in": "1:Spell_Simple_Enter",
    "spell_shoot": "1:Spell_Simple_Shoot", "spell_out": "1:Spell_Simple_Exit", "roll": "1:Roll", "hit_chest": "1:Hit_Chest", "hit_head": "1:Hit_Head", "death": "1:Death01"}.items()}
# 몸 상태마다 앞·뒤·옆·서기 한 벌: 이름 → 100STYLE
STYLES = {"zombie": "Zombie", "drag_l": "DragLeftLeg", "drag_r": "DragRightLeg", "limp_l": "LimpLeft", "limp_r": "LimpRight", "crouch": "Crouched", "bent": "BentForward",
          "toes": "OnToesCrouched", "beast": "Dinosaur", "wide": "WideLegs", "heavy": "Heavyset", "stride": "BigSteps", "cat": "Cat", "stiff": "Stiff", "jerk": "Robot",
          "flail": "WildArms", "lean": "LeanLeft", "arch": "LeanBack", "skid": "SlideFeet", "guard_l": "ShieldedLeft", "guard_r": "ShieldedRight", "raise_r": "RaisedRightArm",
          "raise_l": "RaisedLeftArm", "swagger": "SwingShoulders", "strut": "Strutting", "proud": "Proud", "angry": "Angry", "rush": "Rushed", "plain": "Neutral", "lunge": "Lunge",
          "swat": "Swat", "dark": "InTheDark", "drunk": "Drunk", "march": "March"}
WAYS = {"walk": ("FW", "f"), "run": ("FR", "f"), "back": ("BW", "b"), "runback": ("BR", "b"), "side": ("SW", "s"), "runside": ("SR", "s")}


def names() -> list[str]:
    return [*ONCE, *(f"b_{s}_{w}" for s in STYLES for w in (*WAYS, "stand"))]


def make(job) -> tuple | None:
    """(이름, Clip, 되풀이, 빠르기 m/s, 글) — 자료가 없거나 고리를 못 찾으면 None."""
    name, bvh, m2m = job
    M._FINGERS = L._m2m(m2m, "subtle")
    v = 0.0
    try:
        if name in ONCE:
            src, t0, t1 = ONCE[name]
            c = L._bvh(bvh, src, t0, t1)
            if not src.startswith("U"):
                c = M.pin(c)
            return name, c, False, v, f"{c.length:.2f}초 ← {src}"
        s, w = name[2:].rsplit("_", 1)
        if w == "stand":
            src = f"S:{STYLES[s]}_ID"
            c = M.stay(M.place(M.best_loop(L._bvh(bvh, src, 1, 30), 4, 10)))
        else:
            tag, way = WAYS[w]
            src = f"S:{STYLES[s]}_{tag}"
            c, v = M.cycle(L._bvh(bvh, src, 1, 20), way=way)
            if way != "s":
                c = L.from_pass(c)
        return name, c, True, v, f"{c.length:.2f}초 {v:.2f}m/s ← {src}"
    except (ValueError, FileNotFoundError) as e:
        print(f"  빠짐 {name}: {e}")
        return None


def main() -> None:
    bvh, m2m, out = sys.argv[1:4]
    only = sys.argv[4:]
    with Pool(min(4, os.cpu_count() or 1)) as p:
        clips = [c for c in p.map(make, [(n, bvh, m2m) for n in names() if not only or n in only], chunksize=4) if c]
    L.write(clips, out, table=False)
    with open(os.path.splitext(out)[0] + ".tsv", "w") as f:
        f.write("이름\t되풀이\t길이(초)\t빠르기(m/s)\t자료\n")
        for name, c, loop, v, note in clips:
            f.write(f"{name}\t{'O' if loop else ''}\t{c.length:.2f}\t{v:.2f}\t{note.split('← ')[1]}\n")


if __name__ == "__main__":
    main()
