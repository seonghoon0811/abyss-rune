# 구글 시트와 게임 데이터 맞추기

기획 원본은 구글 시트 [심연의 룬 데이터 테이블](https://docs.google.com/spreadsheets/d/1X-wmKNythrIekcVF1Q7jDeR28GtxNqQ4seEWDPagfiA/edit)이고,
게임이 읽는 것은 `game/data/*.json`이다. 이 폴더의 도구가 둘을 견주고 시트에서 바뀐 값을 게임에 넣는다.

## 쓰는 법

1. 시트를 xlsx로 받는다(구글 시트 메뉴 「파일 > 다운로드」 또는 드라이브 커넥터).
2. `python3 tools/gdd/sync.py 시트.xlsx`: 다른 곳만 알려 준다. 아무것도 바꾸지 않는다.
3. `python3 tools/gdd/sync.py 시트.xlsx --apply --mark`: 시트에서 바뀐 값을 json에 넣고 맞춘 기록을 적는다.
4. 게임 시험(`game/tools/ci.sh`)을 돌리고 json과 `last_sync.json`을 함께 커밋한다.

`openpyxl`이 필요하다(`pip install openpyxl`).

## 규칙

| 바뀐 곳 | 하는 일 |
| --- | --- |
| 시트만 | 게임에 넣는다 |
| 게임만 | 목록을 보고 사람이 시트에 옮긴다(도구는 시트를 못 고친다) |
| 둘 다 | 시트 값을 쓰고 목록으로 알린다 |

- 시트 1행은 한글 이름, 2행은 게임 데이터 칸 이름, 자료는 3행부터다. 2행이 `#`으로 시작하면 게임과 맞추지 않는다. `=`이면 「게임 위치」가 가리키는 값 자체다.
- 「게임 위치」는 `파일:점 경로`다. 예: `balance:enemies.husk.hp`, `world:nodes.@r1`(`@`는 목록에서 id로 찾기).
- 게임에 아직 없는 줄(기획, 합치기 전)은 「아직 게임에 없는 칸」으로 세고 넣지 않는다. 새 줄은 코드 작업과 함께 json에 직접 만든 뒤 맞춘다.
- json의 줄바꿈과 다른 값은 건드리지 않고 그 숫자 자리만 바꾼다.
