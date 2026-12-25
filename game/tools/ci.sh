#!/usr/bin/env bash
# 본 게임(Godot) 자동 검사 + 내보내기. 자동 배포와 Claude 작업 공간에서 같은 순서로 쓴다.
#   1 가져오기(import) → 2 단위 시험 → 3 봇 판 → 4 웹 내보내기 → 5 윈도우 내보내기
# 사용: GODOT=<godot 실행 파일> TEMPLATES=<틀 폴더> bash game/tools/ci.sh <결과 폴더>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mkdir -p "${1:-$ROOT/../build}" && cd "${1:-$ROOT/../build}" && pwd)"
G="${GODOT:-godot}"
VER_DIR="$("$G" --headless --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)\.stable.*/\1.stable/')"

if [ -n "${TEMPLATES:-}" ]; then
  mkdir -p "$HOME/.local/share/godot/export_templates/$VER_DIR"
  cp -n "$TEMPLATES"/* "$HOME/.local/share/godot/export_templates/$VER_DIR/" || true
fi

cd "$ROOT"
echo "== 1 가져오기"
GODOT="$G" bash tools/plain_resources.sh
timeout 600 "$G" --headless --import >/dev/null 2>&1 || true
# 가져오기 중 스크립트 오류가 있으면 아래 시험에서 잡힌다.

echo "== 2 단위 시험"
GODOT="$G" bash tools/tests_ci.sh

echo "== 3 봇 판"
timeout 900 "$G" --headless -s res://tests/bot.gd -- --seeds=3 --seconds=60 --out="$OUT/bot.json" >/dev/null
python3 -c "import json,sys;r=json.load(open(sys.argv[1]));print('봇', [(x['seed'],x['errors'],x['walked_m']) for x in r['runs']])" "$OUT/bot.json"

echo "== 4 웹 내보내기"
mkdir -p "$OUT/g1-web"
"$G" --headless --export-release "Web" "$OUT/g1-web/index.html" 2>&1 | grep -iE "error" && exit 1 || true
test -s "$OUT/g1-web/index.wasm" && test -s "$OUT/g1-web/index.pck"

echo "== 5 윈도우 내보내기"
mkdir -p "$OUT/g1-windows"
"$G" --headless --export-release "Windows" "$OUT/g1-windows/AbyssRune.exe" 2>&1 | grep -iE "error" && exit 1 || true
test -s "$OUT/g1-windows/AbyssRune.exe"
# g1.3.57: PC판은 고급 그리기(Forward+). 내장 그래픽(회사 PC UHD 630 등)이 느리면 이 파일로 웹과 같은 가벼운 그리기로 켠다.
printf '@echo off\r\nstart "" "%%~dp0AbyssRune.exe" --rendering-method gl_compatibility\r\n' > "$OUT/g1-windows/가벼운 그래픽으로 실행.bat"
echo "== 통과"
