#!/usr/bin/env bash
# 단위 시험을 파일마다 따로 돌린다(g1.3.332). 한 번에 다 돌리면 지도가 쌓여 자동 검사 기계의 메모리가 모자라고
# 15분 제한도 넘는다. 빠뜨리는 시험은 없다: 끝맺음 줄(시험 N개 … 실패 0)이 없는 파일은 실패로 본다.
# 사용: GODOT=<godot 실행 파일> JOBS=2 bash game/tools/tests_ci.sh
set -uo pipefail
cd "$(dirname "$0")/.."
export G="${GODOT:-godot}"
LOG="$(mktemp -d)"; export LOG
one() {
  local s=$SECONDS
  timeout 600 "$G" --headless -s res://tests/run_tests.gd -- --only="$1.gd" >"$LOG/$1.txt" 2>&1
  local code=$?
  if [ $code -eq 0 ] && grep -qE '^시험 [1-9][0-9]*개 .*실패 0 ' "$LOG/$1.txt"; then
    echo "통과 $1 $((SECONDS - s))초"
  else
    echo "$1" >>"$LOG/failed"
    echo "실패 $1 (종료 $code, $((SECONDS - s))초)"; grep -E '^실패|SCRIPT ERROR|Parse Error|시간 초과' "$LOG/$1.txt" | head -20
  fi
}
export -f one
if [ $# -eq 0 ]; then set -- $(ls tests/unit/test_*.gd | xargs -n1 basename -s .gd); fi   # 이름을 적으면 그 파일만
printf "%s\n" "$@" | xargs -P "${JOBS:-2}" -I{} bash -c 'one {}'
if [ -s "$LOG/failed" ]; then echo "시험 실패한 파일 $(wc -l <"$LOG/failed")개"; exit 1; fi
echo "시험 파일 모두 통과"
