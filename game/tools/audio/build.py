"""심연의 룬 소리 전체 굽기.

  bash game/tools/audio/fetch_sources.sh          # 원재료 받기(처음 한 번)
  /경로/python -I game/tools/audio/build.py        # 전부 굽기(numpy·scipy·soundfile·pedalboard 필요)
  ... build.py --only hero/                       # 접두로 일부만
  ... build.py --list                             # 목록만

결과: game/assets/audio/<id>/<i>.ogg, game/data/sound_bank.json
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import sys
import time
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bank  # noqa: E402

MODULES = [m for m in ["r_hero", "r_skills", "r_enemy", "r_world", "r_ui", "r_music", "r_foes", "r_abbey", "r_life", "r_reach", "r_bossrule", "r_place", "r_foe_body", "r_combat2", "r_events", "r_levy"] if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), m + ".py"))]


def load_all():
    for m in MODULES:
        __import__(m)


def _job(args):
    sid, i = args
    load_all()
    s = bank.REG[sid]
    t = time.time()
    try:
        p = bank.render_one(s, i)
        return sid, i, p, time.time() - t, None
    except Exception as e:  # 한 소리가 깨져도 나머지는 굽는다
        import traceback
        return sid, i, None, time.time() - t, traceback.format_exc()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    load_all()
    ids = [k for k in sorted(bank.REG) if any(k.startswith(o) for o in a.only.split(","))]   # 쉼표로 여러 접두
    if a.list:
        for k in ids:
            s = bank.REG[k]
            print(f"{k:44s} n={s.n:2d} {s.bus:8s} {s.desc}")
        print(len(ids), "종,", sum(bank.REG[k].n for k in ids), "파일")
        return
    if not a.only and os.path.isdir(bank.OUT_DIR):
        shutil.rmtree(bank.OUT_DIR)
    jobs = [(k, i) for k in ids for i in range(bank.REG[k].n)]
    files: dict[str, list] = {}
    errors = []
    t0 = time.time()
    with ProcessPoolExecutor(a.jobs) as ex:
        for sid, i, p, dt, err in ex.map(_job, jobs, chunksize=4):
            if err:
                errors.append((sid, i, err))
                continue
            files.setdefault(sid, []).append((i, p))
            if dt > 20:
                print(f"  느림 {sid}#{i} {dt:.1f}s", flush=True)
    # 목록(json): 일부만 구웠으면 기존 목록에 합친다
    old = {}
    if a.only and os.path.exists(bank.BANK_JSON):
        old = json.load(open(bank.BANK_JSON, encoding="utf-8")).get("sounds", {})
    for sid, lst in files.items():
        old[sid] = bank.bank_entry(bank.REG[sid], [p for _, p in sorted(lst)])
    out = {"_note": "소리 목록 — game/tools/audio/build.py가 만든다(손으로 고치지 말 것). 출처·라이선스: assets/LICENSES.md 「소리」.",
           "count": len(old), "files": sum(len(v["files"]) for v in old.values()), "sounds": dict(sorted(old.items()))}
    with open(bank.BANK_JSON, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    print(f"구움 {len(files)}종 {sum(len(v) for v in files.values())}파일 {time.time() - t0:.0f}초, 오류 {len(errors)}")
    for sid, i, err in errors[:20]:
        print("오류", sid, i, err.strip().splitlines()[-1])
    if errors:
        print(errors[0][2])
        sys.exit(1)
    if not a.only:   # 구운 소리를 엮어 만드는 것(외성 보루 공격) — 재료가 다 있어야 하니 맨 끝에
        import r_bulwark
        r_bulwark.main()


if __name__ == "__main__":
    main()
