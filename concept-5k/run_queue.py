# -*- coding: utf-8 -*-
"""ComfyUI 무인 대량 생성기 — 심연의 룬 컨셉 시안 5천 장.
쓰는 법 (집 PC, ComfyUI가 127.0.0.1:8188에서 켜져 있을 때):
  python run_queue.py catalog.jsonl OUTDIR [--steps 8] [--cfg 1.0] [--lora sdxl_lightning_8step_lora.safetensors]
                      [--scale 0.75] [--only "08 크리처"] [--limit N] [--bench]
- 이미 만든 id는 건너뜀(끊겼다 다시 켜도 이어서 함).
- 결과: OUTDIR/<분야>/<id>.jpg + OUTDIR/log.jsonl(시간·설정).
- 파이썬 표준 라이브러리만 씀(ComfyUI 포함 파이썬으로 실행 가능).
"""
import json, sys, os, time, urllib.request, urllib.parse, argparse, random, io

ap = argparse.ArgumentParser()
ap.add_argument("catalog"); ap.add_argument("outdir")
ap.add_argument("--host", default="http://127.0.0.1:8188")
ap.add_argument("--ckpt", default="sd_xl_base_1.0.safetensors")
ap.add_argument("--lora", default="sdxl_lightning_8step_lora.safetensors")
ap.add_argument("--steps", type=int, default=8)
ap.add_argument("--cfg", type=float, default=1.0)
ap.add_argument("--sampler", default="euler"); ap.add_argument("--scheduler", default="sgm_uniform")
ap.add_argument("--scale", type=float, default=0.75, help="1.0 = 약 1MP, 0.75 = 약 0.56MP")
ap.add_argument("--only", default=None); ap.add_argument("--skip", default="", help="쉼표로 뺄 분야(예: 00 시대 양식,16 전투·이펙트)"); ap.add_argument("--limit", type=int, default=0)
ap.add_argument("--bench", action="store_true", help="분야마다 N장씩만"); ap.add_argument("--bench-n", type=int, default=1)
ap.add_argument("--init", default=None, help="ComfyUI input 폴더의 참고 그림 파일 이름(img2img)"); ap.add_argument("--denoise", type=float, default=0.8)
ap.add_argument("--shuffle", action="store_true", help="분야를 섞어 고르게 진행")
a = ap.parse_args()

AR = {"LANDSCAPE_16_9": (1344, 768), "LANDSCAPE_4_3": (1152, 896), "SQUARE_1_1": (1024, 1024),
      "PORTRAIT_2_3": (832, 1216), "PORTRAIT_3_4": (896, 1152), "LANDSCAPE_2_1": (1408, 704)}

def size(ar):
    w, h = AR.get(ar, (1024, 1024))
    return int(w * a.scale) // 64 * 64, int(h * a.scale) // 64 * 64

def wf(it):
    w, h = size(it["ar"])
    g = {
      "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": a.ckpt}},
      "6": {"class_type": "CLIPTextEncode", "inputs": {"text": it["prompt"], "clip": ["1", 1]}},
      "7": {"class_type": "CLIPTextEncode", "inputs": {"text": it["negative"], "clip": ["1", 1]}},
      "5": {"class_type": "EmptyLatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
      "3": {"class_type": "KSampler", "inputs": {"seed": it["seed"], "steps": a.steps, "cfg": a.cfg,
             "sampler_name": a.sampler, "scheduler": a.scheduler, "denoise": 1.0,
             "model": ["1", 0], "positive": ["6", 0], "negative": ["7", 0], "latent_image": ["5", 0]}},
      "8": {"class_type": "VAEDecode", "inputs": {"samples": ["3", 0], "vae": ["1", 2]}},
      "9": {"class_type": "SaveImage", "inputs": {"images": ["8", 0], "filename_prefix": "c5k/" + it["id"]}},
    }
    if a.init:
        g["11"] = {"class_type": "LoadImage", "inputs": {"image": a.init}}
        g["12"] = {"class_type": "ImageScale", "inputs": {"image": ["11", 0], "upscale_method": "lanczos", "width": w, "height": h, "crop": "center"}}
        g["13"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["12", 0], "vae": ["1", 2]}}
        g["3"]["inputs"]["latent_image"] = ["13", 0]; g["3"]["inputs"]["denoise"] = a.denoise
    if a.lora:
        g["10"] = {"class_type": "LoraLoader", "inputs": {"lora_name": a.lora, "strength_model": 1.0, "strength_clip": 1.0,
                   "model": ["1", 0], "clip": ["1", 1]}}
        g["3"]["inputs"]["model"] = ["10", 0]
        g["6"]["inputs"]["clip"] = ["10", 1]; g["7"]["inputs"]["clip"] = ["10", 1]
    return g

def post(path, data):
    r = urllib.request.Request(a.host + path, data=json.dumps(data).encode(), headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(r, timeout=60).read())
def get(path, raw=False):
    b = urllib.request.urlopen(a.host + path, timeout=120).read()
    return b if raw else json.loads(b)

items = [json.loads(l) for l in open(a.catalog, encoding="utf-8")]
if a.only: items = [i for i in items if i["cat"] == a.only]
if a.skip: items = [i for i in items if i["cat"] not in set(x.strip() for x in a.skip.split(","))]
if a.shuffle:
    random.Random(7).shuffle(items)
if a.bench:
    from collections import defaultdict
    per = defaultdict(list)
    for i in items:
        if len(per[i["cat"]]) < a.bench_n: per[i["cat"]].append(i)
    items = [x for v in per.values() for x in v]
if a.limit: items = items[:a.limit]
os.makedirs(a.outdir, exist_ok=True)
log = open(os.path.join(a.outdir, "log.jsonl"), "a", encoding="utf-8")

def outpath(it):
    d = os.path.join(a.outdir, it["cat"]); os.makedirs(d, exist_ok=True)
    return os.path.join(d, it["id"] + ".png")

todo = [i for i in items if not os.path.exists(outpath(i))]
print(f"남은 것 {len(todo)} / {len(items)}", flush=True)
t_all = time.time()
for n, it in enumerate(todo, 1):
    t0 = time.time()
    try:
        pid = post("/prompt", {"prompt": wf(it)})["prompt_id"]
        while True:
            time.sleep(1.0)
            h = get(f"/history/{pid}")
            if pid in h and h[pid].get("outputs"): break
            if pid in h and h[pid].get("status", {}).get("status_str") == "error":
                raise RuntimeError(json.dumps(h[pid]["status"])[:400])
        img = h[pid]["outputs"]["9"]["images"][0]
        q = f"/view?filename={urllib.parse.quote(img['filename'])}&subfolder={urllib.parse.quote(img['subfolder'])}&type=output"
        open(outpath(it), "wb").write(get(q, raw=True))
        dt = time.time() - t0
        log.write(json.dumps({"id": it["id"], "cat": it["cat"], "sec": round(dt, 1), "steps": a.steps, "cfg": a.cfg,
                              "lora": a.lora, "scale": a.scale, "t": time.strftime("%Y-%m-%d %H:%M:%S")}, ensure_ascii=False) + "\n"); log.flush()
        avg = (time.time() - t_all) / n
        print(f"[{n}/{len(todo)}] {it['id']} {it['ko']} {dt:.1f}s  (평균 {avg:.1f}s, 남은 약 {avg*(len(todo)-n)/3600:.1f}시간)", flush=True)
    except Exception as e:
        print("실패", it["id"], e, flush=True)
        log.write(json.dumps({"id": it["id"], "error": str(e)[:300]}, ensure_ascii=False) + "\n"); log.flush()
        time.sleep(5)
