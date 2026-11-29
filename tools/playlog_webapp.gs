/**
 * 심연의 룬 플레이 기록 수신 웹앱 (v0.10.6~)
 * 게임이 판이 끝날 때 보내는 기록을 받아
 *  - 이 시트의 'runs' 탭에 판별 요약 1줄 (같은 판을 다시 보내면 그 줄을 덮어씀)
 *  - 드라이브 'abyss-rune-playlog' 폴더에 판 전체 기록(JSON) 1파일
 * 로 저장한다. 이름·연락처는 받지 않고 테스터는 무작위 ID(T-XXXXXX)로만 구분한다.
 *
 * 배포: 시트 > 확장 프로그램 > Apps Script > 이 코드 붙여넣기 > 배포 > 새 배포 > 웹 앱
 *       (다음 사용자 인증 정보로 실행: 나 / 액세스 권한: 모든 사용자) > /exec 주소를 게임 PLOG_URL에 넣는다.
 */
const SHEET_NAME = 'runs';
const FOLDER_NAME = 'abyss-rune-playlog';
const MAX_BYTES = 600000; // 판당 사건 1,000개 기준 여유 있게
const HEAD = ['받은 시각', '테스터', '판 ID', '버전', '날짜', '직업', '무기', '입력', '화면', '그래픽',
  '영구 강화', '결과', '시간(초)', '처치', '막', '스테이지', '레벨', '레벨업 수', '사망 원인', '최종 스킬',
  '사건 수', '잘림', '종료 횟수', '원본 기록'];

function doPost(e) {
  try {
    const body = (e && e.postData && e.postData.contents) || '';
    if (!body || body.length > MAX_BYTES) return out_({ ok: false, err: 'size' });
    const d = JSON.parse(body), R = d && d.run;
    if (!d || d.game !== 'abyss-rune' || !R || !R.id || !Array.isArray(R.ev)) return out_({ ok: false, err: 'format' });
    const tid = String(d.tid || '').replace(/[^A-Za-z0-9-]/g, '').slice(0, 12) || 'unknown';
    const id = String(R.id).replace(/[^A-Za-z0-9]/g, '').slice(0, 16);

    const lock = LockService.getScriptLock();
    lock.waitLock(20000);
    try {
      const url = saveRaw_(tid + '_' + id + '.json', body);
      const row = summary_(tid, id, R, url);
      const sh = sheet_();
      const n = sh.getLastRow() - 1;
      let at = -1;
      if (n > 0) {
        const keys = sh.getRange(2, 2, n, 2).getValues(); // 테스터, 판 ID
        for (let i = 0; i < n; i++) if (keys[i][0] === tid && String(keys[i][1]) === id) { at = i + 2; break; }
      }
      if (at > 0) sh.getRange(at, 1, 1, row.length).setValues([row]);
      else sh.appendRow(row);
    } finally {
      lock.releaseLock();
    }
    return out_({ ok: true });
  } catch (err) {
    return out_({ ok: false, err: String(err && err.message || err).slice(0, 200) });
  }
}

/** 주소를 브라우저로 열었을 때 살아 있는지 확인용 */
function doGet() {
  return out_({ ok: true, msg: '심연의 룬 플레이 기록 수신 중' });
}

function summary_(tid, id, R, url) {
  const ev = R.ev;
  const last = ev[ev.length - 1] || {};
  const ends = ev.filter(x => x.ev === 'run_end');
  const end = ends[ends.length - 1] || {};
  const deaths = ev.filter(x => x.ev === 'death');
  const death = deaths[deaths.length - 1];
  const result = end.quit ? '포기' : (death && !end.win) ? '사망' : end.win ? '클리어' : '진행 중 끊김';
  const q = ['낮음', '보통', '높음'][R.q];
  return [
    new Date(), tid, id, s_(R.v), s_(R.date), s_(R.cls), s_(R.wt), s_(R.input), s_(R.screen), q || '',
    num_(R.metaUp), result, num_(end.sec != null ? end.sec : last.t), num_(end.kills), num_(last.act), num_(last.st), num_(last.lv),
    ev.filter(x => x.ev === 'levelup').length, death ? s_(death.src) : '',
    Array.isArray(end.skills) ? s_(end.skills.join(', ')) : '',
    ev.length, R.cut ? 'Y' : '', Math.max(R.endK || 0, ends.length), url
  ];
}

function sheet_() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  let sh = ss.getSheetByName(SHEET_NAME);
  if (!sh) sh = ss.insertSheet(SHEET_NAME);
  if (sh.getLastRow() === 0) {
    sh.appendRow(HEAD);
    sh.setFrozenRows(1);
    sh.getRange(1, 1, 1, HEAD.length).setFontWeight('bold');
  }
  return sh;
}

function saveRaw_(name, body) {
  const it = DriveApp.getFoldersByName(FOLDER_NAME);
  const folder = it.hasNext() ? it.next() : DriveApp.createFolder(FOLDER_NAME);
  const fs = folder.getFilesByName(name);
  const f = fs.hasNext() ? fs.next() : null;
  if (f) { f.setContent(body); return f.getUrl(); }
  return folder.createFile(name, body, 'application/json').getUrl();
}

/** 시트 수식으로 해석되지 않게 (=, +, -, @ 로 시작하는 문자열 앞에 ' ) */
function s_(v) {
  const t = v == null ? '' : String(v).slice(0, 300);
  return /^[=+\-@]/.test(t) ? "'" + t : t;
}
function num_(v) { const n = Number(v); return isFinite(n) ? n : ''; }

function out_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}

/** 배포 전에 편집기에서 한 번 실행하면 권한 승인 + 시트 머리글·드라이브 폴더가 만들어진다 */
function setup() {
  sheet_();
  const id = 'setup' + Date.now().toString(36);
  const fake = { game: 'abyss-rune', tid: 'T-SETUP', run: { id: id, v: 'setup', date: '', ev: [{ ev: 'run_start', t: 0 }] } };
  const r = doPost({ postData: { contents: JSON.stringify(fake) } });
  Logger.log(r.getContent());
}
