/**
 * 심연의 룬 플레이 기록 수신 웹앱 (v0.10.7~)
 * 게임이 판이 끝날 때 보내는 기록을 받아 이 시트에 저장한다. 이 웹앱은 받기만 하고 데이터를 내보내지 않는다.
 *  - runs     : 판별 요약 1줄 (같은 판을 다시 보내면 그 줄을 덮어씀) + 성능·오류·별점
 *  - picks    : 레벨업마다 제시된 카드 3장과 고른 카드 (선택률·승률 분석)
 *  - bosses   : 보스 등장·처치 (처치 시간·남은 체력)
 *  - feedback : 결과 화면 별점·한 줄 의견
 *  - 드라이브 'abyss-rune-playlog' 폴더 : 판 전체 기록(JSON)
 * 이름·연락처는 받지 않고 테스터는 무작위 ID(T-XXXXXX)로만 구분한다.
 *
 * 배포: script.new(독립 스크립트) > 붙여넣기 > SHEET_ID 확인 > setup 실행(권한 승인) >
 *       배포 > 새 배포 > 웹 앱 (실행: 나 / 액세스: 모든 사용자) > /exec 주소를 게임 PLOG_URL에 넣는다.
 * 코드 수정 후: 배포 > 배포 관리 > 연필 > 버전 '새 버전' > 배포 (주소 유지)
 */
const SHEET_ID = '1pFWh6WGiBP0J7vSeGYHbemxLzCYiyHOBoT2BMJFenR0'; // 「심연의 룬 플레이 기록」 시트 (다른 시트로 바꾸려면 주소의 /d/ 뒤 ID)
const FOLDER_NAME = 'abyss-rune-playlog';
const MAX_BYTES = 600000;
const TABS = {
  runs: ['받은 시각', '테스터', '판 ID', '버전', '날짜', '직업', '무기', '입력', '화면', '그래픽',
    '영구 강화', '결과', '시간(초)', '처치', '막', '스테이지', '레벨', '레벨업 수', '사망 원인', '최종 스킬',
    '평균 FPS', '최저 FPS', '30fps 미만 비율(%)', '갱신 ms', '그리기 ms', '최대 적 수', '오류 수', '오류 내용',
    '별점', '의견', '사건 수', '잘림', '종료 횟수', '원본 기록'],
  picks: ['받은 시각', '테스터', '판 ID', '버전', '직업', '무기', '시간(초)', '막', '스테이지', '레벨',
    '제시 1', '제시 2', '제시 3', '고른 카드', '건너뜀'],
  bosses: ['받은 시각', '테스터', '판 ID', '버전', '직업', '무기', '사건', '보스', '종류', '시간(초)', '막', '레벨',
    '처치 시간(초)', '남은 체력(%)'],
  feedback: ['받은 시각', '테스터', '판 ID', '버전', '직업', '무기', '결과', '시간(초)', '별점', '의견']
};
const C_EV = TABS.runs.indexOf('사건 수') + 1;   // 지난번에 처리한 사건 수(이후 사건만 picks·bosses에 추가)
const C_RATE = TABS.runs.indexOf('별점') + 1;  // 별점·의견이 이미 있으면 feedback 탭에 다시 넣지 않음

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
      const now = new Date();
      const url = saveRaw_(tid + '_' + id + '.json', body);
      const runs = sheet_('runs');
      const at = findRun_(runs, tid, id);
      let prevEv = 0, prevFb = false;
      if (at > 0) {
        prevEv = Number(runs.getRange(at, C_EV).getValue()) || 0;
        const fv = runs.getRange(at, C_RATE, 1, 2).getValues()[0];
        prevFb = fv[0] !== '' || fv[1] !== '';
      }
      const S = summary_(now, tid, id, R, url);
      if (at > 0) runs.getRange(at, 1, 1, S.row.length).setValues([S.row]);
      else runs.appendRow(S.row);

      const base = [now, tid, id, s_(R.v), s_(R.cls), s_(R.wt)];
      const newEv = R.ev.slice(prevEv);
      const picks = newEv.filter(x => x.ev === 'levelup').map(x => {
        const o = Array.isArray(x.offer) ? x.offer : [];
        return base.concat([num_(x.t), num_(x.act), num_(x.st), num_(x.lv),
          s_(o[0]), s_(o[1]), s_(o[2]), x.pick === 'skip' ? '' : s_(x.pick), x.pick === 'skip' ? 'Y' : '']);
      });
      appendRows_('picks', picks);
      const bosses = newEv.filter(x => x.ev === 'boss_spawn' || x.ev === 'boss').map(x =>
        base.concat([x.ev === 'boss' ? '처치' : '등장', s_(x.name), kindName_(x.kind), num_(x.t), num_(x.act), num_(x.lv),
          x.ev === 'boss' ? num_(x.sec) : '', x.ev === 'boss' ? num_(x.hp) : '']));
      appendRows_('bosses', bosses);
      if (R.fb && (R.fb.r || R.fb.t) && !prevFb) {
        appendRows_('feedback', [base.concat([S.result, S.sec, num_(R.fb.r) || '', s_(R.fb.t)])]);
      }
    } finally {
      lock.releaseLock();
    }
    return out_({ ok: true });
  } catch (err) {
    return out_({ ok: false, err: String(err && err.message || err).slice(0, 200) });
  }
}

/** 주소를 브라우저로 열었을 때 살아 있는지만 알려 준다(데이터는 돌려주지 않음) */
function doGet() {
  return out_({ ok: true, msg: '심연의 룬 플레이 기록 수신 중' });
}

function summary_(now, tid, id, R, url) {
  const ev = R.ev;
  const last = ev[ev.length - 1] || {};
  const ends = ev.filter(x => x.ev === 'run_end');
  const end = ends[ends.length - 1] || {};
  const deaths = ev.filter(x => x.ev === 'death');
  const death = deaths[deaths.length - 1];
  const result = end.quit ? '포기' : (death && !end.win) ? '사망' : end.win ? '클리어' : '진행 중 끊김';
  const sec = num_(end.sec != null ? end.sec : last.t);
  const p = R.perf || {};
  const n = p.n || 0;
  const err = Array.isArray(R.err) ? R.err : [];
  const fb = R.fb || {};
  const row = [
    now, tid, id, s_(R.v), s_(R.date), s_(R.cls), s_(R.wt), s_(R.input), s_(R.screen), ['낮음', '보통', '높음'][R.q] || '',
    num_(R.metaUp), result, sec, num_(end.kills), num_(last.act), num_(last.st), num_(last.lv),
    ev.filter(x => x.ev === 'levelup').length, death ? s_(death.src) : '',
    Array.isArray(end.skills) ? s_(end.skills.join(', ')) : '',
    n ? round_(p.fs / n) : '', n ? round_(p.min) : '', n ? round_(p.low / n * 100) : '',
    n ? round_(p.u / n) : '', n ? round_(p.r / n) : '', n ? num_(p.maxE) : '',
    err.length, s_(err.join(' | ')),
    fb.r ? num_(fb.r) : '', s_(fb.t || ''),
    ev.length, R.cut ? 'Y' : '', Math.max(R.endK || 0, ends.length), url
  ];
  return { row: row, result: result, sec: sec };
}

function findRun_(sh, tid, id) {
  const n = sh.getLastRow() - 1;
  if (n <= 0) return -1;
  const keys = sh.getRange(2, 2, n, 2).getValues(); // 테스터, 판 ID
  for (let i = n - 1; i >= 0; i--) if (keys[i][0] === tid && String(keys[i][1]) === id) return i + 2;
  return -1;
}

function sheet_(name) {
  const ss = SpreadsheetApp.openById(SHEET_ID);
  let sh = ss.getSheetByName(name);
  if (!sh) sh = ss.insertSheet(name);
  if (sh.getLastRow() === 0) {
    const head = TABS[name];
    sh.appendRow(head);
    sh.setFrozenRows(1);
    sh.getRange(1, 1, 1, head.length).setFontWeight('bold').setBackground('#2b1d1d').setFontColor('#f1e4cf');
  }
  return sh;
}

function appendRows_(name, rows) {
  if (!rows.length) return;
  const sh = sheet_(name);
  sh.getRange(sh.getLastRow() + 1, 1, rows.length, rows[0].length).setValues(rows);
}

function saveRaw_(name, body) {
  const it = DriveApp.getFoldersByName(FOLDER_NAME);
  const folder = it.hasNext() ? it.next() : DriveApp.createFolder(FOLDER_NAME);
  const fs = folder.getFilesByName(name);
  const f = fs.hasNext() ? fs.next() : null;
  if (f) { f.setContent(body); return f.getUrl(); }
  return folder.createFile(name, body, 'application/json').getUrl();
}

function kindName_(k) { return k === 'mid' ? '중간' : k === 'guard' ? '수호자' : k === 'final' ? '최종' : s_(k); }
/** 시트 수식으로 해석되지 않게 (=, +, -, @ 로 시작하는 문자열 앞에 ' ) */
function s_(v) {
  const t = v == null ? '' : String(v).slice(0, 500);
  return /^[=+\-@]/.test(t) ? "'" + t : t;
}
function num_(v) { const n = Number(v); return v !== '' && v != null && isFinite(n) ? n : ''; }
function round_(v) { return Math.round(Number(v) * 10) / 10; }

function out_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}

/** 배포 전에 편집기에서 한 번 실행: 권한 승인 + 탭 4개·드라이브 폴더 생성 + 테스트 1판(T-SETUP) */
function setup() {
  Object.keys(TABS).forEach(sheet_);
  const ss = SpreadsheetApp.openById(SHEET_ID);
  const def = ss.getSheetByName('시트1') || ss.getSheetByName('Sheet1');
  if (def && def.getLastRow() === 0 && ss.getSheets().length > 1) ss.deleteSheet(def);
  const id = 'setup' + Date.now().toString(36);
  const fake = { game: 'abyss-rune', tid: 'T-SETUP', run: { id: id, v: 'setup', date: '', cls: 'warrior', wt: 'gsword', ev: [
    { ev: 'run_start', t: 0, act: 1, st: 1, lv: 1 },
    { ev: 'levelup', t: 5, act: 1, st: 1, lv: 2, offer: ['w:a', 'w:b', 'p:c'], pick: 'w:a' },
    { ev: 'boss_spawn', t: 60, act: 1, st: 3, lv: 8, name: '테스트 보스', kind: 'mid' },
    { ev: 'boss', t: 90, act: 1, st: 3, lv: 9, name: '테스트 보스', kind: 'mid', sec: 30, hp: 70 },
    { ev: 'run_end', t: 100, act: 1, st: 3, lv: 9, quit: true, kills: 10, sec: 100, skills: ['a'] }],
    fb: { r: 5, t: '설치 확인' } } };
  const r = doPost({ postData: { contents: JSON.stringify(fake) } });
  Logger.log(r.getContent());
}
