"""UI·보상: 손에 닿는 재질(가죽 책·양피지·쇠 버클·돌판) + 룬빛 한 방울. 전자음·장난감 소리 금지."""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec


def _soft_tap(rng, semis=0.0):
    return lp(resample_pitch(pick("UIClick_WoodConfirm", rng) if rng.random() < 0.5 else pick("impactWood_light", rng), semis + rng.uniform(-1, 1)), 6000)


UI = dict(cat="ui", bus="UI", pos=False, max=2, pitch=0.02)


@snd("ui/hover", n=4, vol=-14, **UI, desc="단추 위에 올림(아주 작은 가죽 스침)")
def _hover(rng, i):
    return hp(resample_pitch(pick("cloth", rng), 6), 800)[: sec(0.12)] * 0.6


@snd("ui/click", n=4, vol=-6, **UI, desc="누름(나무 딸깍)")
def _click(rng, i):
    return _soft_tap(rng, 2)


@snd("ui/confirm", n=2, vol=-4, **UI, desc="확인(딸깍 + 작은 룬 음)")
def _confirm(rng, i):
    return mix((_soft_tap(rng, 0), 0, 1.0), (kit.rune_chime(rng, [69, 74], 0.6, 0.8, 0.04) * 0.3, 0.01, 1.0))


@snd("ui/back", n=2, vol=-7, **UI, desc="뒤로·취소(낮은 딸깍)")
def _back(rng, i):
    return _soft_tap(rng, -4)


@snd("ui/window_open", n=4, vol=-6, **UI, desc="창 열림(UI 기준서 「주워 든 고대 룬 기구」·잿빛 판화/돌판): 돌판이 짧게 밀리며 열리고 판 속 룬빛이 낮게 켜짐 — 책 소리(중세 느낌)를 뺌")
def _wopen(rng, i):
    slide = lp(kit.stone_scrape(rng, 0.16, rng.uniform(-2, 2)), 5000) * env_points(0.16, [(0, 0), (0.03, 1), (0.16, 0)])
    glow = kit.glass_hum(0.45, rng, dsp.mtof(62 + [0, 2, 5, 7][i % 4]), 0.2) * env_points(0.45, [(0, 0), (0.06, 1), (0.45, 0)])
    return mix((slide * 0.5, 0, 1.0), (pick("handleSmallLeather", rng) * 0.25, 0, 1.0), (glow * 0.25, 0.03, 1.0))


@snd("ui/window_close", n=4, vol=-7, **UI, desc="창 닫힘: 룬빛이 숨을 거두고 돌판이 가볍게 닫혀 앉음(톡)")
def _wclose(rng, i):
    tap = lp(resample_pitch(pick("impactPlank_light", rng) if dsp.names("impactPlank_light") else pick("handleSmallLeather", rng), -6), 3000)
    fade_glow = kit.glass_hum(0.25, rng, dsp.mtof(57), 0.2) * env_exp(0.25, 0.08, 0.005)
    return mix((fade_glow * 0.18, 0, 1.0), (tap * 0.45, 0.05, 1.0), (lp(kit.stone_scrape(rng, 0.08, -4), 3000) * 0.25, 0.04, 1.0))


@snd("ui/tab", n=3, vol=-8, **UI, desc="창 안 쪽 넘김(책장 한 장)")
def _tab(rng, i):
    return pick("bookFlip", rng)


@snd("ui/menu_open", n=1, vol=-4, **UI, desc="멈춤 메뉴 열림(바람이 잦아들며 낮은 음)")
def _menu_open(rng, i):
    return mix((kit.whoosh(0.5, rng, 1500, 300, 0.3, q=1.2) * 0.6, 0, 1.0), (kit.rune_chime(rng, [50, 57], 1.2, 0.4, 0.05) * 0.35, 0.05, 1.0))


@snd("ui/menu_close", n=1, vol=-5, **UI, desc="멈춤 메뉴 닫힘")
def _menu_close(rng, i):
    return mix((kit.whoosh(0.4, rng, 300, 1500, 0.6, q=1.2) * 0.5, 0, 1.0), (kit.rune_chime(rng, [57, 62], 0.8, 0.4, 0.04) * 0.3, 0.1, 1.0))


@snd("ui/map_open", n=2, vol=-4, **UI, desc="지도 펼침(양피지 펴는 소리)")
def _map_open(rng, i):
    x = pick("PAPRHndl_PaperCrumple", rng)
    return mix((dsp.fade(kit.cut(x, 0.1, 0.8), 0.02, 0.2), 0, 0.8), (pick("PAPRHndl_BookPageTurns", rng)[: sec(0.5)] * 0.6, 0.05, 1.0))


@snd("ui/map_close", n=2, vol=-5, **UI, desc="지도 접음")
def _map_close(rng, i):
    x = pick("PAPRHndl_PaperCrumple", rng)
    return dsp.fade(kit.cut(x, 1.2, 1.7), 0.02, 0.15)


@snd("ui/map_zoom", n=3, vol=-14, **UI, desc="지도 확대·축소(종이 스침)")
def _map_zoom(rng, i):
    return hp(pick("bookFlip", rng), 1500)[: sec(0.2)] * 0.6


@snd("ui/map_place", n=2, vol=-8, **UI, desc="세계 지도에서 지역 고름(핀 꽂음)")
def _map_place(rng, i):
    return mix((resample_pitch(pick("metalClick", rng), -2), 0, 0.6), (kit.rune_chime(rng, [62], 0.5, 0.6) * 0.3, 0, 1.0))


@snd("ui/tooltip", n=2, vol=-16, **UI, desc="설명 풍선 뜸(아주 작은 종이)")
def _tip(rng, i):
    return hp(resample_pitch(pick("bookFlip", rng), 5), 2000)[: sec(0.1)] * 0.5


@snd("ui/refuse", n=2, vol=-6, **UI, desc="안 됨(무딘 쇠 둔탁)")
def _err(rng, i):
    return mix((resample_pitch(pick("impactMetal_light", rng), -10) * 0.6, 0, 1.0), (resample_pitch(pick("impactWood_light", rng), -8) * 0.5, 0.08, 1.0))


@snd("ui/toggle", n=2, vol=-8, **UI, desc="설정 켬·끔(쇠 걸쇠)")
def _toggle(rng, i):
    return pick("metalLatch", rng) * 0.7 if i == 0 else resample_pitch(pick("metalClick", rng), -2)


@snd("ui/slider", n=3, vol=-14, **UI, desc="소리 크기 등 밀대 움직임")
def _slider(rng, i):
    return resample_pitch(pick("metalClick", rng), 6)[: sec(0.06)]


@snd("ui/banner", n=2, vol=-8, **UI, desc="화면 위 알림 글이 뜸(바람 한 번)")
def _banner(rng, i):
    return kit.whoosh(0.6, rng, 300, 1500, 0.35, q=1.2) * 0.5


@snd("ui/equip_metal", n=3, vol=-4, **UI, desc="쇠 장비 낌(버클·고리 철컥)")
def _eq_m(rng, i):
    return mix((pick("metalLatch", rng), 0, 0.8), (pick("beltHandle", rng), 0.05, 0.7), (pick("CLOTHMvmt_MovementWithGear", rng)[: sec(0.4)] * 0.4, 0, 1.0))


@snd("ui/equip_cloth", n=3, vol=-5, **UI, desc="가죽·천 장비 낌")
def _eq_c(rng, i):
    return mix((pick("clothBelt", rng), 0, 1.0), (pick("handleSmallLeather", rng) * 0.6, 0.05, 1.0))


@snd("ui/equip_weapon", n=3, vol=-3, **UI, desc="무기 쥠(칼집에서 뽑듯 쇠 쓸림)")
def _eq_w(rng, i):
    return mix((pick("drawKnife", rng), 0, 1.0), (resample_pitch(pick("WEAPSwrd_SwordScrape", rng), -2)[: sec(0.6)] * 0.5, 0, 1.0))


@snd("ui/item_move", n=3, vol=-10, **UI, desc="짐 칸에서 물건 옮김(가죽 주머니)")
def _move(rng, i):
    return pick("handleSmallLeather", rng)


@snd("ui/skill_assign", n=2, vol=-6, **UI, desc="스킬을 칸에 넣음(돌판에 룬 새김 딸깍)")
def _assign(rng, i):
    return mix((kit.stone_scrape(rng, 0.15, 6) * 0.5, 0, 1.0), (kit.rune_chime(rng, [dsp.PENTA_D[i % 5]], 0.5, 0.9) * 0.35, 0.08, 1.0))


@snd("ui/class_hover", n=3, vol=-10, **UI, desc="직업 고르기: 직업 위에 올림(그 직업 결 한 방울)")
def _cls_hover(rng, i):
    if i == 0:
        return kit.ember_burst(rng, 0.4) * 0.6          # 파수꾼: 불씨
    if i == 1:
        return kit.whoosh(0.4, rng, 1500, 4000, 0.5, q=3) * 0.6   # 길잡이: 바람
    return kit.glass_hum(0.6, rng, dsp.mtof(74), 0.8) * env_exp(0.6, 0.2) * 0.5   # 점등사: 등불 유리


@snd("ui/class_confirm", n=3, vol=0, **UI, desc="직업 정함(그 직업 무기 소리 + 화음)")
def _cls_ok(rng, i):
    from r_hero import _gs_swing, _bow_release
    w = [_gs_swing(rng, 0.6), _bow_release(rng, 1.4), kit.fire_whoosh(rng, 0.8, 0.1)][i]
    return mix((w, 0, 1.0), (kit.rune_chime(rng, [50, 57, 62, 69], 2.0, 0.7, 0.08) * 0.5, 0.25, 1.0))


@snd("ui/start_game", n=1, vol=0, **UI, desc="게임 시작(제목 화면 → 야영지): 깊은 숨 같은 바람 + 불이 붙음")
def _start(rng, i):
    return mix((kit.whoosh(2.0, rng, 100, 900, 0.6, q=0.8) * 0.7, 0, 1.0), (kit.fire_whoosh(rng, 1.6, 0.4) * 0.6, 0.8, 1.0),
               (dsp.thump(1.2, 70, 30, 0.4) * 0.6, 1.0, 1.0))


@snd("ui/level_up", n=1, cat="ui_big", bus="UI", pos=False, vol=0, max=1, desc="레벨 오름: 발밑에서 금빛 고리 — 현 + 룬 화음이 올라감")
def _lvl(rng, i):
    d = 2.6
    swell = dsp.drone(d, rng, 146.8, 0.2, 5) * env_points(d, [(0, 0), (0.4, 1), (d, 0)]) * 0.5
    ch = kit.rune_chime(rng, [62, 65, 69, 74, 77, 81], 2.0, 1.0, 0.07) * 0.6
    return mix((swell, 0, 1.0), (ch, 0.05, 1.0), (kit.fire_whoosh(rng, 1.0, 0.1) * 0.4, 0, 1.0), (dsp.thump(0.8, 90, 40, 0.2) * 0.5, 0, 1.0))


@snd("ui/xp_gain", n=3, vol=-18, **UI, desc="경험치가 참(아주 작은 불씨 톡)")
def _xp(rng, i):
    return kit.rune_chime(rng, [dsp.PENTA_D[i % 5] + 24], 0.25, 0.8) * 0.4


# ------------------------------------------------------------------ 보상(떨어짐·주움)

@snd("loot/drop_common", n=4, cat="loot", max=4, dist=20, desc="평범한 물건 떨어짐(가죽·나무 툭)")
def _drop_c(rng, i):
    return mix((pick("dropLeather", rng) if i % 2 else pick("OBJBag_CanvasCaseDrop", rng), 0, 1.0),)


@snd("loot/drop_metal", n=4, cat="loot", max=4, dist=20, desc="무기·쇠 장비 떨어짐(쇠 쨍그랑)")
def _drop_m(rng, i):
    return mix((pick("METLImpt_MetalObjDrop", rng), 0, 1.0), (resample_pitch(pick("impactMetal_light", rng), -2) * 0.4, 0.1, 1.0))


@snd("loot/drop_magic", n=3, cat="loot", vol=1, max=3, dist=24, desc="룬 깃든 물건(마법) 떨어짐: 툭 + 맑은 한 음")
def _drop_mg(rng, i):
    return mix((_drop_m(rng, i), 0, 0.8), (kit.rune_chime(rng, [69], 1.0, 0.8) * 0.4, 0.05, 1.0))


@snd("loot/drop_rare", n=3, cat="loot", vol=2, max=2, dist=30, desc="드문 물건 떨어짐: 두 음 화음 + 빛 기둥 쉿")
def _drop_r(rng, i):
    beam = bp(noise(1.5, rng), 3000, 9000) * env_points(1.5, [(0, 0), (0.05, 1), (1.5, 0)]) * 0.15
    return mix((_drop_m(rng, i), 0, 0.7), (kit.rune_chime(rng, [62, 69, 74], 1.6, 1.0, 0.06) * 0.5, 0.05, 1.0), (beam, 0.05, 1.0))


@snd("loot/drop_legendary", n=2, cat="loot", vol=4, max=1, dist=50, desc="전설(고대) 물건 떨어짐: 땅이 울리고 고대 기관 화음 + 빛 기둥")
def _drop_l(rng, i):
    d = 3.0
    return mix((dsp.thump(1.0, 80, 30, 0.35), 0, 1.0), (kit.ancient_hum(d, rng, 55, 1.0) * env_points(d, [(0, 0), (0.2, 1), (d, 0)]) * 0.5, 0, 1.0),
               (kit.rune_chime(rng, [50, 57, 62, 69, 74, 81], 2.5, 1.2, 0.1) * 0.6, 0.15, 1.0),
               (bp(noise(d, rng), 2500, 9000) * env_points(d, [(0, 0), (0.15, 1), (d, 0)]) * 0.2, 0.1, 1.0))


@snd("loot/pickup", n=8, cat="loot", vol=-4, pos=False, max=2, desc="물건 주움(가방에 넣음)")
def _pickup(rng, i):
    return mix((pick("handleSmallLeather", rng), 0, 1.0), (pick("OBJBag_KnapsackLeatherClose", rng)[: sec(0.4)] * 0.5, 0.05, 1.0))


@snd("loot/pickup_coin", n=6, cat="loot", vol=-4, pos=False, max=2, desc="잿불 동전 주움(무거운 옛 동전 짤랑)")
def _coin(rng, i):
    return mix((resample_pitch(pick("handleCoins", rng), -3), 0, 1.0), (resample_pitch(pick("OBJCoin_CoinDrop", rng), -2) * 0.4, 0, 1.0))


@snd("loot/pickup_rune", n=3, cat="loot", vol=-2, pos=False, max=2, desc="룬 조각·고대 물건 주움(빛이 손에 스며듦)")
def _pk_rune(rng, i):
    return mix((_pickup(rng, i) * 0.6, 0, 1.0), (kit.rune_chime(rng, [69, 74, 81], 1.0, 1.0, 0.05) * 0.5, 0.02, 1.0))
