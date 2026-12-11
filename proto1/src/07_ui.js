/* ===== 07 화면(HTML 오버레이)·설정·테스트 훅·시작 ===== */
const SCR=['title','pause','dead','clear'];
function showScreen(id){for(const s of SCR){const el=$('s_'+s);if(el)el.classList.toggle('on',s===id);}if(id==='pause')renderSettings();if(id==='clear')renderResult();if(id==='dead')renderDead();}
function renderSettings(){$('setShake').textContent='화면 흔들림: '+['끄기','약하게','보통'][SET.shake];$('setStop').textContent='타격 멈춤: '+(SET.hitstop?'켜기':'끄기');$('setVol').textContent='효과음: '+Math.round(SET.vol*100)+'%';}
function renderDead(){const z=MAP.zones[G.zi];$('deadTxt').innerHTML=`<table><tr><th>쓰러뜨린 것</th><td>${G.stats.lastHit||'-'}</td></tr><tr><th>다시 시작</th><td>${z.boss?'보스 앞':z.name+' 처음'}</td></tr><tr><th>유지</th><td>레벨 ${G.P.lv}</td></tr></table>`;}
function renderResult(){const S=G.stats,C=S.casts,n=k=>C[k]||0,at=S.autoT,pct=S.dealt?Math.round(S.autoDealt/S.dealt*100):0;
 const rows=[['클리어 시간',fmtT(S.time)],['사망',S.deaths+'회'+(S.deathsBy.length?' ('+S.deathsBy.join(', ')+')':'')],['레벨 · 처치',G.P.lv+' · '+S.kills],
  ['좌클릭 · 우클릭',n('basic')+' · '+n('cleave')],['Q · E',n('whirl')+' · '+n('rush')],['대시',S.dashes+'회'],['플라스크 사용 · 빈 채로 누름',S.flaskUsed+' · '+S.flaskEmpty],['빛 방울 주움',S.orbs],
  ['자동 2칸 · 4칸 시간',fmtT(at[2]||0)+' · '+fmtT(at[4]||0)],['자동 칸 피해 비율',pct+'%'],['피한 패턴',S.dodged+' / '+S.patterns],['구역별 시간(초)',S.zoneTimes.join(' · ')]];
 $('resTxt').innerHTML=`<table>${rows.map(r=>`<tr><th>${r[0]}</th><td>${r[1]}</td></tr>`).join('')}</table>`;}
document.addEventListener('click',e=>{const b=e.target.closest('[data-act]');if(!b)return;auInit();const a=b.dataset.act;
 if(a==='start')newGame();
 else if(a==='resume'){G.state='play';showScreen(null);}
 else if(a==='restart')newGame();
 else if(a==='retry')respawn();
 else if(a==='shake'){SET.shake=(SET.shake+1)%3;saveSet();renderSettings();}
 else if(a==='stop'){SET.hitstop=!SET.hitstop;saveSet();renderSettings();}
 else if(a==='vol'){SET.vol=SET.vol>=1?0:Math.round((SET.vol+.25)*100)/100;if(AU.g)AU.g.gain.value=SET.vol;saveSet();renderSettings();}
 else if(a==='title'){G=null;showScreen('title');}});
/* 창이 가려지면 자동 일시정지 */
document.addEventListener('visibilitychange',()=>{if(document.hidden&&G&&G.state==='play'){G.state='pause';showScreen('pause');}});
/* 테스트 훅: 봇·자동 검사용 */
window.__p1={newGame,update,respawn,get G(){return G},set bot(b){BOT=b},get MAP(){return MAP},D,inLine,inCone,dist2};
const vt=$('verTag');if(vt)vt.textContent=D.version;
showScreen('title');requestAnimationFrame(frame);
