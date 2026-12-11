/* ===== 07 화면(HTML 오버레이)·설정·테스트 훅·시작 ===== */
const SCR=['title','pause','dead','clear'];
function showScreen(id){for(const s of SCR){const el=$('s_'+s);if(el)el.classList.toggle('on',s===id);}if(id==='pause')renderSettings();if(id==='title')renderKeys();if(id==='clear')renderResult();if(id==='dead')renderDead();}
function ctrlLabel(){return '조작: '+(SET.ctrl==='mouse'?'마우스 (좌클릭 이동·공격)':'WASD 이동');}
function renderKeys(){const K=KEYNAME(),M=SET.ctrl==='mouse',k=s=>s.split(' ').map(x=>'<kbd>'+x+'</kbd>').join(''),Sk=D.skills;
 const common=[['가르기 · 룬빛 '+Sk.cleave.cost,k(K.cleave)+' (누르고 있기)','회오리 · 룬빛 '+Sk.whirl.costPerSec+'/초',k(K.whirl)+' (누르고 있기)'],['돌진 베기 · '+Sk.rush.cd+'초',k(K.rush),'대지 분쇄 · '+Sk.smash.cd+'초',k(K.smash)],['룬 해방 · 게이지',k(K.ult),'대시 · '+D.player.dash.cd+'초 · 무적',k('Space')],['빛 플라스크',k(K.flask),'자동 칸 4 ↔ 2',k('T')]];
 const rows=M?[['이동',k('좌클릭')+' 땅 (누르고 있기)','내려베기 · 룬빛 +',k('좌클릭')+' 적'],['제자리 공격',k('Shift')+' + '+k('좌클릭'),'일시정지·설정',k('Esc')],...common]
  :[['이동',k('W A S D'),'조준','마우스'],['내려베기 · 룬빛 +',k(K.basic)+' (누르고 있기)','일시정지·설정',k('Esc')],...common];
 const t=$('keyTbl');if(t)t.innerHTML=rows.map(r=>`<tr><th>${r[0]}</th><td>${r[1]}</td><th>${r[2]}</th><td>${r[3]}</td></tr>`).join('');const b=$('setCtrl2');if(b)b.textContent=ctrlLabel()+' ⇄';}
function renderSettings(){$('setCtrl').textContent=ctrlLabel()+' ⇄';$('setShake').textContent='화면 흔들림: '+['끄기','약하게','보통'][SET.shake];$('setStop').textContent='타격 멈춤: '+(SET.hitstop?'켜기':'끄기');$('setVol').textContent='효과음: '+Math.round(SET.vol*100)+'%';}
function renderDead(){const z=MAP.zones[G.zi];$('deadTxt').innerHTML=`<table><tr><th>쓰러뜨린 것</th><td>${G.stats.lastHit||'-'}</td></tr><tr><th>다시 시작</th><td>${z.boss!==undefined?'보스방 앞':z.name+' 입구'}</td></tr><tr><th>적</th><td>제자리 · 체력 회복</td></tr><tr><th>유지</th><td>레벨 ${G.P.lv}</td></tr></table>`;}
function renderResult(){const S=G.stats,C=S.casts,n=k=>C[k]||0,at=S.autoT,pct=S.dealt?Math.round(S.autoDealt/S.dealt*100):0;
 const rows=[['클리어 시간',fmtT(S.time)],['사망',S.deaths+'회'+(S.deathsBy.length?' ('+S.deathsBy.join(', ')+')':'')],['레벨 · 처치',G.P.lv+' · '+S.kills],
  ['조작 방식',SET.ctrl==='mouse'?'마우스 이동':'WASD'],['내려베기 · 가르기',n('basic')+' · '+n('cleave')],['회오리 · 돌진 · 분쇄 · 룬 해방',n('whirl')+' · '+n('rush')+' · '+n('smash')+' · '+n('ult')],['무력화',S.groggy+'회'],['대시',S.dashes+'회'],['플라스크 사용 · 빈 채로 누름',S.flaskUsed+' · '+S.flaskEmpty],['빛 방울 주움',S.orbs],
  ['자동 4칸 · 2칸 시간',fmtT(at[4]||0)+' · '+fmtT(at[2]||0)],['자동 칸 피해 비율',pct+'%'],['피한 패턴',S.dodged+' / '+S.patterns],['룬빛 채움 · 부족 표시',Math.round(S.runeGain)+' · '+S.noRune+'회'],['회오리 시간',Math.round(S.whirlT)+'초'],['빈손 걷기 최장 · 평균',S.walkMax.toFixed(1)+'초 · '+(S.walkN?(S.walkSum/S.walkN).toFixed(1):'0')+'초'],['구역별 시간(초)',S.zoneTimes.join(' · ')]];
 $('resTxt').innerHTML=`<table>${rows.map(r=>`<tr><th>${r[0]}</th><td>${r[1]}</td></tr>`).join('')}</table>`;}
document.addEventListener('click',e=>{const b=e.target.closest('[data-act]');if(!b)return;auInit();b.blur();/* Enter가 버튼을 한 번 더 누르지 않게 */const a=b.dataset.act;
 if(a==='start')newGame();
 else if(a==='resume'){G.state='play';showScreen(null);}
 else if(a==='restart')newGame();
 else if(a==='retry')respawn();
 else if(a==='ctrl'){SET.ctrl=SET.ctrl==='mouse'?'wasd':'mouse';MOVE_T=null;ATK_T=null;saveSet();if($('setCtrl'))renderSettings();renderKeys();}
 else if(a==='shake'){SET.shake=(SET.shake+1)%3;saveSet();renderSettings();}
 else if(a==='stop'){SET.hitstop=!SET.hitstop;saveSet();renderSettings();}
 else if(a==='vol'){SET.vol=SET.vol>=1?0:Math.round((SET.vol+.25)*100)/100;if(AU.g)AU.g.gain.value=SET.vol;saveSet();renderSettings();}
 else if(a==='title'){G=null;showScreen('title');}});
/* 창이 가려지면 자동 일시정지 */
document.addEventListener('visibilitychange',()=>{if(document.hidden&&G&&G.state==='play'){G.state='pause';showScreen('pause');}});
/* 테스트 훅: 봇·자동 검사용 */
window.__q1=window.__p1={newGame,update,respawn,get G(){return G},set bot(b){BOT=b},get MAP(){return MAP},D,inLine,inCone,dist2,pathDir,inWalk,lineClear,walkPoint,w2s,screenToWorld,spawnMob,readInput,get MOVE_T(){return MOVE_T},get ATK_T(){return ATK_T},KEYS,MOUSE,TAP,SET,onLeftDown,render};
const vt=$('verTag');if(vt)vt.textContent=D.version;
init3d();showScreen('title');requestAnimationFrame(frame);
