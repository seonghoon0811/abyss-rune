/* ===== 07 화면(HTML 오버레이)·설정·테스트 훅·시작 ===== */
const SCR=['title','pause','dead','clear'];
function showScreen(id){for(const s of SCR){const el=$('s_'+s);if(el)el.classList.toggle('on',s===id);}if(id==='pause')renderSettings();if(id==='clear')renderResult();if(id==='dead')renderDead();}
function renderSettings(){$('setShake').textContent='화면 흔들림: '+['끄기','약하게','보통'][SET.shake];$('setStop').textContent='타격 멈춤: '+(SET.hitstop?'켜기':'끄기');$('setVol').textContent='효과음: '+Math.round(SET.vol*100)+'%';}
function renderDead(){const z=MAP.zones[G.zi];$('deadTxt').textContent=(z.boss?'보스 앞에서':'"'+z.name+'" 처음부터')+' 다시 시작합니다. 레벨 '+G.P.lv+'은 그대로 유지됩니다.';}
function renderResult(){const S=G.stats,c=Object.entries(S.casts).map(([k,v])=>D.skills[k].name+' '+v).join(' · ');
 $('resTxt').innerHTML=`<table>${[['클리어 시간',fmtT(S.time)],['사망',S.deaths+'회'],['보스 도전',S.bossTries+'회'],['레벨',G.P.lv],['처치',S.kills],['피한 패턴',S.dodged+' / '+S.patterns],['구역별 시간(초)',S.zoneTimes.join(' · ')],['스킬 사용',c||'-']].map(r=>`<tr><th>${r[0]}</th><td>${r[1]}</td></tr>`).join('')}</table>`;}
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
