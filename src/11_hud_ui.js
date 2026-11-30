/* ================= HUD ================= */
function drawPortalGuide(){
 if(!S.portal)return;const p=S.portal,[sx,sy]=W2S(p.x,p.y,40),dx=p.x-P.x,dy=p.y-P.y,d=Math.hypot(dx,dy),pu=Math.sin(S.t*6);
 ctx.textAlign='center';ctx.font=font(800,13);
 if(sx>30&&sx<VW-30&&sy>60&&sy<VH-30){const ay=sy-70+pu*6;ctx.fillStyle='#8fd0ff';ctx.beginPath();ctx.moveTo(sx,ay+14);ctx.lineTo(sx-11,ay);ctx.lineTo(sx+11,ay);ctx.fill();ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.8)';ctx.strokeText('포탈 · 다음 막',sx,ay-8);ctx.fillStyle='#e0f0ff';ctx.fillText('포탈 · 다음 막',sx,ay-8);return;}
 const a=Math.atan2(dy,dx),R=70+pu*4,ax=VW/2+Math.cos(a)*R,ay=VH/2+Math.sin(a)*R;
 ctx.save();ctx.translate(ax,ay);ctx.rotate(a);ctx.fillStyle='#8fd0ff';ctx.strokeStyle='rgba(0,0,0,.8)';ctx.lineWidth=2;ctx.beginPath();ctx.moveTo(16,0);ctx.lineTo(-6,-11);ctx.lineTo(-1,0);ctx.lineTo(-6,11);ctx.closePath();ctx.stroke();ctx.fill();ctx.restore();
 const tx=VW/2+Math.cos(a)*(R+52),ty=VH/2+Math.sin(a)*(R+44)+4,lb=`포탈 ${Math.round(d/10)}m`;
 ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.85)';ctx.strokeText(lb,tx,ty);ctx.fillStyle='#e0f0ff';ctx.fillText(lb,tx,ty);
 const ex=clamp(sx,26,VW-26),ey=clamp(sy,110,VH-150);ctx.save();ctx.translate(ex,ey);ctx.rotate(a);ctx.globalAlpha=.6+.3*pu;ctx.fillStyle='#8fd0ff';ctx.beginPath();ctx.moveTo(14,0);ctx.lineTo(-8,-10);ctx.lineTo(-8,10);ctx.fill();ctx.restore();ctx.globalAlpha=1;
}
const tipEl=$('tip');let tipCur=null,tipPin=0;
function hudHit(x,y){if(!S||!S.hud)return null;return S.hud.find(h=>x>=h.x&&x<=h.x+h.w&&y>=h.y&&y<=h.y+h.h)||null;}
function statLine(w,p,st){const a=[];if(p.dmg)a.push(`피해 ${Math.round(p.dmg*st.dmg)}`);if(p.cd)a.push(`재사용 ${(p.cd*st.cd).toFixed(2)}초`);if(p.tick)a.push(`${p.tick}초마다`);
 if(p.n!==undefined)a.push(`개수 ${w.type==='shot'&&p.mode==='radial'?p.n+st.proj*2:p.n+st.proj}`);if(p.pierce!==undefined)a.push(`관통 ${p.pierce>=99?'무한':p.pierce}`);if(p.chain)a.push(`연쇄 ${p.chain+st.proj}`);
 const R=p.rad||p.aoe||p.range||p.len;if(R)a.push(`범위 ${Math.round(R*st.area*clsAT(w.type))}`);if(p.freeze)a.push(`빙결 ${p.freeze}초`);if(p.heal)a.push(`적중 회복 ${p.heal}`);return`<div class="lv">${a.join(' · ')}</div>`;}
/* v0.9.70 진화·융합 안내를 쉬운 문장으로 (조사 자동) */
const jong=w=>{const c=(w||'').charCodeAt((w||'').length-1)-0xAC00;return c>=0&&c<=11171&&c%28!==0;};
const J=(w,a,b)=>`「${w}」`+(jong(w)?a:b);/* 이름은 꺾쇠 안, 조사는 밖 */
const NM=(w,col)=>`<span style="color:${col};font-weight:700">「${w.name}」</span>`;
function evoSentence(ev){const b=WEAPONS[ev.from],ps=PASSIVES[ev.req],l=P.weapons[ev.from]||0,has=!!P.passives[ev.req];
 return `${J(b.name,'을','를')} Lv.${b.max}(만렙)까지 올리고 패시브 ${J(ps?ps.name:'-','을','를')} 1단계 이상 배우면, 레벨업 때 금색 카드로 ${NM(ev,ev.col)}${jong(ev.name)?'이':'가'} 나와요. 고르면 ${b.name}${jong(b.name)?'이':'가'} 더 강한 진화 스킬로 바뀌어요.<br><span class="lv">지금: ${b.name} Lv.${l}/${b.max} · ${ps?ps.name:'-'} ${has?'있음 ✓':'없음'}</span>`;}
function evoShort(ev){const b=WEAPONS[ev.from],ps=PASSIVES[ev.req],l=P.weapons[ev.from]||0,has=!!P.passives[ev.req];return `<b>진화</b> 이 스킬 Lv.${b.max} + 패시브 「${ps?ps.name:'-'}」 → ${NM(ev,ev.col)} <span class="lv">(지금 Lv.${l}/${b.max} · ${ps?ps.name:'-'} ${has?'있음 ✓':'없음'})</span>`;}
function fusionShort(f,me){const o=WEAPONS[f.from.find(x=>x!==me)],fi=fusionInfo(f),lo=P.weapons[o.id]||0;return `<b>융합</b> 이 스킬 + 「${o.name}」 둘 다 Lv.${FUSE_LV} 이상 → ${NM(f,f.col)} <span class="lv">(두 칸이 한 칸으로 · 「${o.name}」 ${lo?'Lv.'+lo:'아직 안 배움'} · 남은 레벨업 ${fi.need}번 · 위험도 ${fi.need>=12?'높음':fi.need>=6?'보통':'낮음'})</span>`;}
function fusionSentence(f){const [a,b]=f.from.map(x=>WEAPONS[x]),la=P.weapons[a.id]||0,lb=P.weapons[b.id]||0,fi=fusionInfo(f);
 const risk=fi.need>=12?'높음 — 두 스킬에 레벨업을 몰아줘야 해서 그동안 다른 스킬·패시브가 약해요. 대신 완성되면 크게 강해져요':fi.need>=6?'보통 — 몇 번만 더 투자하면 완성돼요':'낮음 — 거의 다 왔어요';
 return `${J(a.name,'과','와')} ${J(b.name,'을','를')} 둘 다 Lv.${FUSE_LV} 이상으로 올리면(만렙 아니어도 됨), 레벨업 때 금색 카드로 ${NM(f,f.col)}${jong(f.name)?'이':'가'} 나와요. 고르면 두 스킬이 하나로 합쳐져 더 강해지고 스킬 칸이 1개 비어요.<br><span class="lv">지금: ${a.name} Lv.${la}/${FUSE_LV}${la?'':' (아직 안 배움)'} · ${b.name} Lv.${lb}/${FUSE_LV}${lb?'':' (아직 안 배움)'} · 남은 레벨업 ${fi.need}번</span><br><span class="lv">위험도 ${risk}</span>`;}
function skillTip(k,id){
 const st=P.stats;
 if(k==='w'){const w=WEAPONS[id],l=P.weapons[id],p=wp(id);
  let h=`<b style="color:${w.col}">${w.name}</b> <span class="lv">${w.tier==='evo'?'진화 스킬':w.tier==='fusion'?'융합 스킬':`${w.wt?WTYPES[w.wt].n:'공용'} 스킬 · Lv.${l}/${w.max}`}</span><div>${tagChips(w)}${wMul(id)>1?`<span class="lv"> 유형·원소 패시브 피해 ×${wMul(id).toFixed(2)}</span>`:''}</div><div class="lv">원소 효과 · ${ST_DESC[skillTags(w)[1]]}</div><div class="row2">${statLine(w,p,st)}</div>`;
  if(w.tier==='base'){h+='<div class="row2">'+w.desc.map((d,i)=>`<div class="${i<l?'done':i===l?'next':'lock'}">${i<l?'✓':i===l?'다음':'·'} Lv.${i+1} ${d}</div>`).join('')+'</div>';
   const ev=Object.values(WEAPONS).find(x=>x.tier==='evo'&&x.from===id);
   if(ev)h+=`<div class="row2"><b>진화</b> · ${evoSentence(ev)}</div>`;
   for(const x of Object.values(WEAPONS).filter(x=>x.tier==='fusion'&&x.from.includes(id)&&(!x.wt||x.wt===curWT())))h+=`<div class="row2"><b>융합</b> · ${fusionSentence(x)}</div>`;}
  else h+=`<div class="row2 now">${w.desc[0]}</div><div class="lv">${w.tier==='evo'?`${WEAPONS[w.from].name} + ${PASSIVES[w.req].name}`:w.from.map(f=>WEAPONS[f].name).join(' + ')}에서 탄생</div>`;
  return h;}
 const ps=PASSIVES[id],l=P.passives[id],mx=pmax(id);
 let h=`<b style="color:${ps.col}">${ps.name}</b> <span class="lv">패시브 · Lv.${l}/${mx}</span><div class="row2 now">단계마다 ${ps.desc}</div><div class="lv">현재 ${l}단계 적용 중${l<mx?` · 다음 단계에서 한 번 더`:' · 최대 단계'}</div>`;
 const ev=Object.values(WEAPONS).filter(x=>x.tier==='evo'&&x.req===id&&WEAPONS[x.from]&&(!WEAPONS[x.from].wt||WEAPONS[x.from].wt===curWT())).sort((a,b)=>(P.weapons[b.from]?1:0)-(P.weapons[a.from]?1:0));
 if(ev.length)h+='<div class="row2"><span class="lv">이 패시브가 있어야 진화하는 내 계열 스킬 (해당 스킬을 Lv.8까지 올리면 진화 카드가 나와요)</span>'+ev.map(x=>`<div>${WEAPONS[x.from].name} → <span style="color:${x.col}">${x.name}</span> <span class="lv">(${P.weapons[x.from]?'현재 Lv.'+P.weapons[x.from]:'미보유'})</span></div>`).join('')+'</div>';
 return h;
}
function tipHTML(h){
 if(h.k==='w'||h.k==='p')return skillTip(h.k,h.id);
 if(h.k==='ult'){const c=ultInfo();return`<b style="color:#ffd24a">${c.n}</b> <span class="lv">궁극기 · R키 · ${Math.floor(P.ult)}%</span><div class="row2 now">${c.d}</div><div class="lv">적을 처치하면 충전(초당 최대 2%) · 보스는 크게 충전 · 궁극기로 처치한 적은 충전 안 됨</div>`;}
 const D=DASH[P.cls];return`<b style="color:#8fb8ff">${D.n}</b> <span class="lv">이동기 · Space · 재사용 ${D.cd}초</span><div class="row2 now">${D.d}</div>`;
}
function showTip(h){tipCur=h.k+':'+(h.id||'');tipEl.innerHTML=tipHTML(h);tipEl.classList.add('on');const w=tipEl.offsetWidth||260,ht=tipEl.offsetHeight||120;tipEl.style.left=clamp(h.x+h.w/2-w/2,8,VW-w-8)+'px';tipEl.style.top=Math.max(8,h.y-ht-10)+'px';}
function hideTip(){tipCur=null;tipPin=0;tipEl.classList.remove('on');}

function orb(x,y,r,frac,col,label,sub){
 ctx.save();ctx.beginPath();ctx.arc(x,y,r,0,TAU);ctx.clip();ctx.fillStyle='#120c0d';ctx.fillRect(x-r,y-r,r*2,r*2);
 const h=r*2*clamp(frac,0,1);ctx.fillStyle=col;ctx.fillRect(x-r,y+r-h,r*2,h);
 ctx.fillStyle='rgba(255,255,255,.12)';ctx.beginPath();ctx.ellipse(x-r*.3,y-r*.45,r*.45,r*.25,-.5,0,TAU);ctx.fill();ctx.restore();
 ctx.strokeStyle='#5a4a40';ctx.lineWidth=3;ctx.beginPath();ctx.arc(x,y,r,0,TAU);ctx.stroke();
 ctx.textAlign='center';ctx.fillStyle='#fff';ctx.font=font(700,r>30?14:12);ctx.fillText(label,x,y+5);
 if(sub){ctx.font=font(500,12);ctx.fillStyle='#a39a8c';ctx.fillText(sub,x,y+r+15);}
}
function drawIcon(id,x,y,s,col){ctx.save();ctx.translate(x,y);ctx.scale(s/24,s/24);ctx.strokeStyle=col;ctx.lineWidth=2;ctx.lineCap='round';ctx.lineJoin='round';ctx.stroke(path(id));ctx.restore();}
function drawMinimap(R){
 const cx=12+R,cy=16+R,sc=R/950;
 ctx.save();ctx.beginPath();ctx.arc(cx,cy,R,0,TAU);ctx.clip();ctx.fillStyle='rgba(10,8,9,.82)';ctx.fillRect(cx-R,cy-R,R*2,R*2);
 const m=(x,y)=>[cx+(x-P.x)*sc,cy+(y-P.y)*sc];
 if(S.arena){const A=S.arena,[ax,ay]=m(A.x,A.y);ctx.save();ctx.beginPath();ctx.rect(cx-R,cy-R,R*2,R*2);ctx.arc(ax,ay,A.R*sc,0,TAU,true);ctx.fillStyle='#000';ctx.fill();ctx.strokeStyle='rgba(220,60,60,.7)';ctx.lineWidth=1.5;ctx.beginPath();ctx.arc(ax,ay,A.R*sc,0,TAU);ctx.stroke();ctx.restore();}
 for(const c of visChunks(500)){
  for(const h of c.haz){const [x,y]=m(h.x,h.y);ctx.fillStyle=actInfo().hazFx==='burn'?'rgba(255,100,30,.55)':'rgba(120,160,120,.35)';ctx.beginPath();ctx.arc(x,y,h.r*sc,0,TAU);ctx.fill();}
  ctx.fillStyle='#6a6058';for(const o of c.obs){if(o.t==='wall'){const [x,y]=m(o.x,o.y);ctx.fillRect(x,y,Math.max(1.5,o.w*sc),Math.max(1.5,o.h*sc));}else{const [x,y]=m(o.x,o.y);ctx.fillRect(x-1,y-1,2,2);}}
  for(const o of c.objs){if(o.done||o.t==='urn')continue;const [x,y]=m(o.x,o.y);if(o.t==='shrine'){circle(x,y,3,SHRINES[o.kind].col);}else if(o.t==='npc'){circle(x,y,3.5,'#ffd27a');}else if(o.t==='altar'){ctx.fillStyle='#c9a0ff';ctx.beginPath();ctx.moveTo(x,y-5);ctx.lineTo(x+4,y);ctx.lineTo(x,y+5);ctx.lineTo(x-4,y);ctx.closePath();ctx.fill();}else{ctx.fillStyle='#ffd24a';ctx.fillRect(x-2.5,y-2.5,5,5);}}
 }
 for(const g of S.pick)if(g.k==='item'){const [x,y]=m(g.x,g.y);circle(x,y,2.5,RARITY[g.it.rar].col);}
 ctx.fillStyle='#d04030';for(const e of S.enemies){if(e.elite||e.boss)continue;const [x,y]=m(e.x,e.y);ctx.fillRect(x-1,y-1,2,2);}
 for(const e of S.enemies){if(!e.elite&&!e.boss)continue;const [x,y]=m(e.x,e.y);circle(x,y,e.boss?5:3,e.boss?e.color:'#ffd24a');}
 if(S.portal){let [x,y]=m(S.portal.x,S.portal.y);const dx=x-cx,dy=y-cy,d=Math.hypot(dx,dy),lim=R-7;if(d>lim){x=cx+dx/d*lim;y=cy+dy/d*lim;}const pu=1+.25*Math.sin(S.t*6);ctx.strokeStyle='#8fd0ff';ctx.lineWidth=2.5;ctx.beginPath();ctx.arc(x,y,5*pu,0,TAU);ctx.stroke();circle(x,y,2.5,'#e0f0ff');}
 ctx.fillStyle='#fff';ctx.save();ctx.translate(cx,cy);ctx.rotate(Math.atan2(P.dy,P.dx));ctx.beginPath();ctx.moveTo(6,0);ctx.lineTo(-4,-4);ctx.lineTo(-4,4);ctx.fill();ctx.restore();
 ctx.restore();ctx.strokeStyle='#5a4a40';ctx.lineWidth=3;ctx.beginPath();ctx.arc(cx,cy,R,0,TAU);ctx.stroke();
}
function drawHUD(){
 const st=P.stats,narrow=VW<600;
 ctx.fillStyle='rgba(0,0,0,.65)';ctx.fillRect(0,0,VW,8);ctx.fillStyle='#4aa3ff';ctx.fillRect(0,0,P.lvl>=LVMAX?VW:VW*P.xp/P.need,8);
 const MR=narrow?48:70;drawMinimap(MR);
 ctx.textAlign='left';ctx.fillStyle='#e8dcc4';ctx.font=font(800,18);ctx.fillText('Lv.'+P.lvl,14,MR*2+42);
 ctx.font=font(500,12);ctx.fillStyle='#a39a8c';ctx.fillText(`처치 ${S.kills} · 영혼석 ${S.souls}`,14,MR*2+60);
 {let ay=MR*2+60;for(const a of (P.altar||[]))if(a&&a.t>0){ay+=16;const O=BALANCE.ALTAR.opts[a.k];ctx.fillStyle=a.t<10?'#ff8a7a':'#c9a0ff';const sc=Math.ceil(a.t);ctx.fillText(`◆ ${O.n} ${Math.floor(sc/60)}:${String(sc%60).padStart(2,'0')}`,14,ay);}}/* v0.10.35 제단 효과 남은 시간 */
 if(P.bag.length){ctx.fillStyle=S.newItems?'#7ae07a':'#a39a8c';ctx.fillText(`가방 ${P.bag.length}/${BAG}${S.newItems?` · 새 장비 ${S.newItems} (Tab)`:''}`,14,MR*2+76);}
 ctx.textAlign='center';ctx.font=font(700,narrow?13:15);ctx.fillStyle='#e8dcc4';ctx.fillText(actInfo().name+(S.act>ACT_N?` +${Math.floor((S.act-1)/ACT_N)}`:'')+` · 스테이지 ${S.stage}/${STAGES}`,VW/2,30);
 const rem=Math.max(0,stageLen()-S.stT),mm=Math.floor(rem/60),ss=String(Math.floor(rem%60)).padStart(2,'0');
 ctx.font=font(800,22);ctx.fillStyle=S.boss?'#e0483a':S.portal?'#8fb8ff':'#fff';ctx.fillText(S.boss?(S.boss.guard?'수호자전':S.boss.mid?'중간 보스전':'최종 보스전'):S.gather?'전리품 수집':S.portal?'포탈 개방':`${mm}:${ss}`,VW/2,56);
 if(!S.boss&&!S.portal){const w=Math.min(220,VW*.4);ctx.fillStyle='rgba(0,0,0,.6)';ctx.fillRect(VW/2-w/2,62,w,4);ctx.fillStyle='#b8322a';ctx.fillRect(VW/2-w/2,62,w*Math.min(1,S.stT/stageLen()),4);}
 if(S.boss){const b=S.boss,w=Math.min(520,VW-40),x=VW/2-w/2;ctx.fillStyle='rgba(0,0,0,.7)';ctx.fillRect(x,70,w,12);ctx.fillStyle=b.color;ctx.fillRect(x,70,w*Math.max(0,b.hp/b.maxHp),12);ctx.strokeStyle='#5a4a40';ctx.strokeRect(x,70,w,12);ctx.font=font(700,13);ctx.fillStyle='#e8dcc4';ctx.fillText(b.name,VW/2,98);}
 {const d=new Date(),hm=String(d.getHours()).padStart(2,'0')+':'+String(d.getMinutes()).padStart(2,'0');/* v0.10.12 화면 위 버전·현재 시각(캡처로 어느 버전인지 바로 알 수 있게) */
  ctx.textAlign='right';ctx.font=font(700,12);ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.75)';const vt=(S._ver||(S._ver=gameVer()||''))+' · '+hm;ctx.strokeText(vt,VW-14,16);ctx.fillStyle='rgba(232,220,196,.8)';ctx.fillText(vt,VW-14,16);}
 let by=30;ctx.textAlign='right';ctx.font=font(700,12);
 for(const k in P.buffs)if(P.buffs[k]>0){ctx.fillStyle=SHRINES[k].col;ctx.fillText(`${SHRINES[k].n} ${Math.ceil(P.buffs[k])}초`,VW-14,by);by+=17;}
 if(P.rage>0){ctx.fillStyle='#ff5040';ctx.fillText(`발할라의 격노 ${Math.ceil(P.rage)}초`,VW-14,by);}
 const R=narrow?36:44;
 orb(R+16,VH-R-28,R,P.hp/st.maxHp,'#b8322a',Math.ceil(P.hp)+'','체력 '+st.maxHp);
 if(!S.boss&&!S.portal&&!S.gather&&S.raidC!==undefined){const nx=RAID.first+(S.raidN||0)*RAID.every-S.raidC,wn=nx<=RAID.warn;/* v0.10.11 다음 습격까지 */
  ctx.textAlign='center';ctx.font=font(700,12);ctx.fillStyle=wn?'#ff6a5a':'#b8a890';ctx.fillText(wn?`습격 임박 · ${RAID_NM[S.raidK]||''} ${Math.ceil(nx)}`:`다음 습격 ${Math.floor(nx/60)}:${String(Math.floor(nx%60)).padStart(2,'0')}`,VW/2,82);
  if(wn&&S.raidK&&S.raidK!=='ring'){const pu=.6+.4*Math.sin(S.t*12),R=Math.min(VW,VH)*.42;for(const s2 of (S.raidK==='elite'?[0,Math.PI]:[0])){const a=S.raidA+s2,ax=VW/2+Math.cos(a)*R,ay=VH/2+Math.sin(a)*R;ctx.save();ctx.translate(ax,ay);ctx.rotate(a+Math.PI);ctx.globalAlpha=pu;ctx.fillStyle='#ff4a3a';ctx.strokeStyle='rgba(0,0,0,.8)';ctx.lineWidth=2;ctx.beginPath();ctx.moveTo(22,0);ctx.lineTo(-10,-16);ctx.lineTo(-3,0);ctx.lineTo(-10,16);ctx.closePath();ctx.fill();ctx.stroke();ctx.restore();ctx.globalAlpha=1;}}}
 {const pr=pressure();if(pr>0){ctx.textAlign='left';ctx.font=font(700,12);ctx.fillStyle='#c9a0ff';ctx.fillText(`심연의 압력 +${Math.round(pr*PRESS.hp*100)}%`,14,MR*2+94);}}/* v0.9.96 */
 if(P.shMax>0){const cx=R+16,cy=VH-R-28,f=P.sh/P.shMax;ctx.lineWidth=5;ctx.strokeStyle='rgba(127,200,255,.18)';ctx.beginPath();ctx.arc(cx,cy,R+6,0,TAU);ctx.stroke();ctx.strokeStyle='#7fc8ff';ctx.beginPath();ctx.arc(cx,cy,R+6,-Math.PI/2,-Math.PI/2+TAU*f);ctx.stroke();ctx.lineWidth=1;ctx.textAlign='center';ctx.font=font(700,12);ctx.fillStyle='#9fd8ff';ctx.fillText(P.shBrk!=null?'보호막 재생성 '+Math.max(0,Math.ceil(SHIELD.rebuild-(S.t-P.shBrk)))+'초':'보호막 '+Math.ceil(P.sh),cx,cy-R-12);}
 for(let i=0;i<P.potMax;i++){const x=R*2+34+i*16,y=VH-34,full=i<P.potions;ctx.fillStyle=full?'#d0302a':'rgba(255,255,255,.08)';ctx.beginPath();ctx.arc(x,y,6,0,TAU);ctx.fill();ctx.fillStyle=full?'#e8dcc4':'rgba(255,255,255,.08)';ctx.fillRect(x-2,y-12,4,5);}
 ctx.textAlign='left';ctx.font=font(500,12);ctx.fillStyle='#a39a8c';ctx.fillText('Q '+potTier().name,R*2+28,VH-52);
 const ur=IS_MOBILE?40:narrow?34:42,ux=VW-ur-16,uy=VH-ur-28,full=P.ult>=100;
 if(full){ctx.globalAlpha=.3+.2*Math.sin(S.t*6);circle(ux,uy,ur+8,'#ffd24a');ctx.globalAlpha=1;}
 orb(ux,uy,ur,P.ult/100,full?'#ffb020':'#8a5a10',full?'R':Math.floor(P.ult)+'%',ultInfo().n);
 const dr=IS_MOBILE?32:narrow?22:26,dx0=ux-ur-dr-14,dy0=VH-dr-30;orb(dx0,dy0,dr,1-Math.max(0,P.dashCd)/DASH[P.cls].cd,'#3a6fd0',DASH[P.cls].n.length>3?DASH[P.cls].n.slice(0,2):DASH[P.cls].n,narrow?'':'Space');
 S.hud=[{x:ux-ur,y:uy-ur,w:ur*2,h:ur*2,k:'ult'},{x:dx0-dr,y:dy0-dr,w:dr*2,h:dr*2,k:'dash'}];
 const wl=Object.keys(P.weapons).map(id=>({id,k:'w',ic:WEAPONS[id].icon,l:P.weapons[id],col:WEAPONS[id].col,mx:5,tier:WEAPONS[id].tier}));
 const pl=Object.keys(P.passives).map(id=>({id,k:'p',ic:id,l:P.passives[id],col:PASSIVES[id].col,mx:pmax(id),tier:'p'}));
 const nMax=Math.max(wl.length,pl.length,1),gap=narrow?3:5,sz=Math.max(20,Math.min(narrow?30:34,Math.floor((VW-16+gap)/nMax-gap))),baseY=VW<820?VH-sz*2-gap-128:VH-sz*2-gap-26;/* v0.9.95 12칸이 화면 폭에 들어가게 아이콘 크기 자동 */
 [wl,pl].forEach((list,row)=>{const tw=list.length*(sz+gap)-gap;let ix=VW/2-tw/2;const iy=baseY+row*(sz+gap);
  for(const it of list){const sp=it.tier==='evo'||it.tier==='fusion',hov=tipCur===it.k+':'+it.id;
   ctx.fillStyle='rgba(20,15,17,.9)';ctx.fillRect(ix,iy,sz,sz);ctx.strokeStyle=hov?'#e8dcc4':sp?'#ffd24a':'#3a2f2c';ctx.lineWidth=hov||sp?2:1;ctx.strokeRect(ix+.5,iy+.5,sz-1,sz-1);
   drawIcon(it.ic,ix+sz*.17,iy+sz*.14,sz*.62,it.col);
   if(!sp)for(let p=0;p<it.mx;p++){ctx.fillStyle=p<it.l?it.col:'rgba(255,255,255,.12)';ctx.fillRect(ix+3+p*((sz-6)/it.mx),iy+sz-4,(sz-6)/it.mx-1.5,2.5);}
   ctx.textAlign='right';ctx.font=font(800,sp?9:11);ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.9)';const lb=sp?(it.tier==='evo'?'진화':'융합'):String(it.l);ctx.strokeText(lb,ix+sz-2,iy+11);ctx.fillStyle=sp?'#ffd24a':'#fff';ctx.fillText(lb,ix+sz-2,iy+11);
   S.hud.push({x:ix,y:iy,w:sz,h:sz,k:it.k,id:it.id});ix+=sz+gap;}});
 if(S.banner&&S.banner.t>0){ctx.globalAlpha=Math.min(1,S.banner.t);ctx.textAlign='center';ctx.font=`800 ${narrow?22:32}px "Nanum Myeongjo",serif`;ctx.lineWidth=5;ctx.strokeStyle='rgba(0,0,0,.8)';ctx.strokeText(S.banner.text,VW/2,VH*.3);ctx.fillStyle='#e8dcc4';ctx.fillText(S.banner.text,VW/2,VH*.3);ctx.globalAlpha=1;}
}
const embers=Array.from({length:60},()=>({x:Math.random(),y:Math.random(),s:rand(.02,.06),r:rand(1,2.5)}));
function renderMenuBg(dt){if(Screens.frame(dt))return;/* v0.10.52 로그인·로비·선택·야영지 화면 */ctx.fillStyle='#121014';ctx.fillRect(0,0,VW,VH);for(const e of embers){e.y-=e.s*dt;if(e.y<0){e.y=1;e.x=Math.random();}ctx.globalAlpha=.25+e.y*.4;circle(e.x*VW,e.y*VH,e.r,'#e0483a');}ctx.globalAlpha=1;}

/* ================= UI ================= */
const show=id=>$(id).classList.add('on'),hide=id=>$(id).classList.remove('on');
function toast(html){const t=$('toasts');while(t.children.length>3)t.firstChild.remove();const d=document.createElement('div');d.className='toast';d.innerHTML=html;t.appendChild(d);setTimeout(()=>d.remove(),3000);}
const NUMN=['전체','치명타만','끄기'],SHKN=['끄기','약하게','보통'];
function shkLabels(){document.querySelectorAll('[data-fpsb]').forEach(b=>{b.textContent='성능 표시 '+(meta.set.fps?'켜짐':'꺼짐');});document.querySelectorAll('[data-q]').forEach(b=>{b.textContent='그래픽 · '+QN[meta.set.q];});document.querySelectorAll('[data-fls]').forEach(b=>{b.textContent='번쩍임 '+(meta.set.fls?'켜짐':'꺼짐');});document.querySelectorAll('[data-num]').forEach(b=>{b.textContent='피해 숫자 · '+NUMN[meta.set.num];});document.querySelectorAll('[data-bri]').forEach(b=>{b.textContent='밝기 · '+BRI[meta.set.bri].n;});document.querySelectorAll('[data-shk]').forEach(b=>{b.textContent='화면 흔들림 · '+SHKN[meta.set.shk|0];});document.querySelectorAll('[data-hst]').forEach(b=>{b.textContent='타격 멈춤 '+(meta.set.hst?'켜짐':'꺼짐');});document.querySelectorAll('[data-efa]').forEach(b=>{b.textContent='효과 투명도 · '+(meta.set.efa||100)+'%';});}
document.addEventListener('click',e=>{const f=e.target.closest('[data-fls]'),n=e.target.closest('[data-num]');if(f){meta.set.fls=!meta.set.fls;saveMeta();shkLabels();}if(n){meta.set.num=(meta.set.num+1)%3;saveMeta();shkLabels();}});
document.addEventListener('click',e=>{const b=e.target.closest('[data-fpsb]');if(!b)return;meta.set.fps=!meta.set.fps;saveMeta();shkLabels();});
document.addEventListener('click',e=>{const b=e.target.closest('[data-q]');if(!b)return;meta.set.q=(meta.set.q+1)%3;window.__abyssQ=meta.set.q;saveMeta();shkLabels();resize();LC=null;});
document.addEventListener('click',e=>{const b=e.target.closest('[data-bri]');if(!b)return;meta.set.bri=(meta.set.bri+1)%3;saveMeta();shkLabels();});
document.addEventListener('click',e=>{const b=e.target.closest('[data-shk],[data-hst],[data-efa]');if(!b)return;if(b.hasAttribute('data-shk'))meta.set.shk=((meta.set.shk|0)+1)%3;else if(b.hasAttribute('data-hst'))meta.set.hst=!meta.set.hst;else{const A=BALANCE.FXSET.efa,i=A.indexOf(meta.set.efa||100);meta.set.efa=A[(i+1)%A.length];}saveMeta();shkLabels();});/* v0.10.55 흔들림 3단계·타격 멈춤·효과 투명도 */
function sndLabels(){shkLabels();document.querySelectorAll('[data-snd]').forEach(b=>{const k=b.dataset.snd,on=meta.set.snd[k];b.textContent=(k==='music'?'배경음악 ':'효과음 ')+(on?'켜짐':'꺼짐');b.setAttribute('aria-pressed',on);});}
document.addEventListener('click',e=>{const b=e.target.closest('[data-snd]');if(!b)return;const k=b.dataset.snd;meta.set.snd[k]=!meta.set.snd[k];saveMeta();auInit();auVol();sndLabels();});
function renderMenu(){
 sndLabels();
 $('classes').innerHTML=Object.entries(CLASSES).map(([id,c])=>`<button type="button" class="card${id===selCls?' sel':''}" data-cls="${id}">${svg(c.w,c.color,'rgba(255,255,255,.05)')}<b style="color:${c.color}">${c.name}</b><small>${c.desc}</small><small>무기 계열 · ${CLS_WT[id].map(x=>WTYPES[x].n).join(' · ')} · 체력 ${c.hp}</small><small style="color:#8fb8ff">이동기 · ${DASH[id].n} — ${DASH[id].d}</small><small style="color:#ffd24a">궁극기 · 무기마다 다름(${CLS_WT[id].map(x=>ultInfo(x).n).join(' · ')})</small></button>`).join('');
 $('wtypes').innerHTML=CLS_WT[selCls].map(x=>{const W=WTYPES[x],st=WEAPONS[W.start];return`<button type="button" class="card${x===selWT?' sel':''}" data-wt="${x}">${svg(x,CLASSES[selCls].color,'rgba(255,255,255,.05)')}<b>${W.n}</b><small>기본 공격 · ${W.ba.n} — ${W.ba.d}</small><small>계열 효과 · ${W.bonus}</small><small style="color:#ffd24a">시작 스킬 · 원정을 시작하면 ${startPool(x).length}개 중 3개를 보고 하나 선택</small><small style="color:#ffb020">궁극기 · ${ultInfo(x).n} — ${ultInfo(x).d}</small><small style="color:#a39a8c">${wtTree(x).map(w=>w.name).join(' · ')}</small></button>`;}).join('');
 $('soulTxt').innerHTML=`보유 영혼석 <span class="soul">${meta.souls}</span>`;
 $('shop').innerHTML=META.map(m=>{const l=meta.up[m.id],c=m.cost(l),mx=l>=m.max;return`<div class="card"><div><b>${m.name} <span class="tag">${l}/${m.max}</span></b><small>${m.desc}</small></div><button type="button" class="btn ghost" data-buy="${m.id}" ${mx||meta.souls<c?'disabled':''}>${mx?'최대':c+' 영혼석'}</button></div>`;}).join('');
}
$('classes').addEventListener('click',e=>{const b=e.target.closest('[data-cls]');if(b){selCls=b.dataset.cls;if(!CLS_WT[selCls].includes(selWT))selWT=CLS_WT[selCls][0];renderMenu();}});
$('wtypes').addEventListener('click',e=>{const b=e.target.closest('[data-wt]');if(b){selWT=b.dataset.wt;renderMenu();}});
$('shop').addEventListener('click',e=>{const b=e.target.closest('[data-buy]');if(!b)return;const m=META.find(x=>x.id===b.dataset.buy),c=m.cost(meta.up[m.id]);if(meta.souls>=c&&meta.up[m.id]<m.max){meta.souls-=c;meta.up[m.id]++;saveMeta();renderMenu();}});
$('startBtn').addEventListener('click',()=>{newRun(selCls,selWT);hide('menu');$('touch').classList.add('show');state='play';openStartPick();});

function specials(){
 const o=[];
 for(const id in WEAPONS){const w=WEAPONS[id];if(P.weapons[id])continue;
  if(w.tier==='evo'&&P.weapons[w.from]>=WEAPONS[w.from].max&&P.passives[w.req]&&(!w.cls||w.cls===P.cls))o.push({k:'evo',id});
  if(w.tier==='fusion'&&(!w.cls||w.cls===P.cls)&&(!w.wt||w.wt===curWT())&&w.from.every(f=>P.weapons[f]>=FUSE_LV))o.push({k:'fuse',id});}
 return o;
}
const SLOT=BALANCE.SLOT;/* v0.9.66 스킬 칸 6→8, 패시브 칸 6→8 · v0.9.95 12·12 */
function makeChoices(){
 const sp=specials(),o=[],own=Object.keys(P.weapons),wc=own.length,pc=Object.keys(P.passives).length,cw=curWT();
 for(const id in WEAPONS){const w=WEAPONS[id];if(w.tier!=='base'||(w.cls&&w.cls!==P.cls))continue;const l=P.weapons[id]||0;
  if(l>=w.max||(S.ban&&S.ban['w:'+id])||(!l&&wc>=SLOT.w)||own.some(k=>WEAPONS[k].tier!=='base'&&[].concat(WEAPONS[k].from).includes(id)))continue;
  let n=l?2:w.wt===cw?3:w.wt?0:(Math.random()<.4?1:0);for(let k=0;k<n;k++)o.push({k:'w',id,l:l+1});}
 for(const id in PASSIVES){const l=P.passives[id]||0;if(S.ban&&S.ban['p:'+id])continue;if(PASSIVES[id].cls&&PASSIVES[id].cls!==P.cls)continue;if(!l&&id.startsWith('ch_'))continue;/* v0.10.16 연계 패시브 보류: 새로 등장하지 않음(이미 가진 것은 유지) */if(PASSIVES[id].tag&&!l&&!hasTag(PASSIVES[id].tag))continue;if(l<pmax(id)&&(l||pc<SLOT.p))o.push({k:'p',id,l:l+1});}
 for(let i=o.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[o[i],o[j]]=[o[j],o[i]];}
 const r=[];if(sp.length){r.push(sp.splice(Math.floor(Math.random()*sp.length),1)[0]);if(sp.length&&Math.random()<.5)r.push(sp[0]);}
 for(const c of o){if(r.length>=3)break;if(!r.some(x=>x.k===c.k&&x.id===c.id))r.push(c);}
 if(!r.length)r.push({k:'heal'},{k:'soul'});return r;
}
function choiceCard(c,i){
 if(c.k==='heal')return`<button type="button" class="card" data-i="${i}">${svg('heal','#ff6b6b','rgba(255,107,107,.12)')}<b>회복</b><small>최대 체력의 50% 회복</small></button>`;
 if(c.k==='soul')return`<button type="button" class="card" data-i="${i}">${svg('soul','#9fd6ff','rgba(159,214,255,.12)')}<b>영혼석</b><small>영혼석 +3</small></button>`;
 if(c.k==='evo'||c.k==='fuse'){const w=WEAPONS[c.id],src=c.k==='evo'?`조건 달성 · ${WEAPONS[w.from].name}${jong(WEAPONS[w.from].name)?'이':'가'} 이 스킬로 바뀌어요`:`조건 달성 · ${J(WEAPONS[w.from[0]].name,'과','와')} ${WEAPONS[w.from[1]].name} 두 스킬이 이 스킬 하나로 합쳐지고 칸이 1개 비어요`;
  return`<button type="button" class="card gold" data-i="${i}">${svg(w.icon,w.col,'rgba(255,210,74,.12)')}<b>${w.name} <span class="tag" style="color:#ffd24a">${c.k==='evo'?'진화':'융합'}</span></b><small>${src}</small><small style="color:#e8dcc4">${w.desc[0]}</small><small>선택 키 ${i+1}</small></button>`;}
 const D=c.k==='w'?WEAPONS[c.id]:PASSIVES[c.id],desc=c.k==='w'?D.desc[c.l-1]:D.desc+` (총 ${c.l}단계)`;
 const LK=cardLinks(c,i);const nxt=roadmap(c,LK);
 const lk=LK.some(x=>x.own)?`<small class="lkb">내 스킬과 연결됨 · ${LK.filter(x=>x.own).map(x=>NM(x.f,x.f.col)).join(', ')}</small>`:LK.length?`<small class="lkb dim">${LK.map(x=>x.html).join('<br>')}</small>`:'';
 const rc=S._rec&&S._rec.i===i?`<span class="rec">★ 추천 · ${S._rec.txt}</span>`:'';
 return`<button type="button" class="card${LK.some(x=>x.own)?' link':''}${rc?' recd':''}" data-i="${i}">${rc}${svg(c.k==='w'?D.icon:c.id,D.col,'rgba(255,255,255,.05)')}<b>${D.name} <span class="tag">${c.l===1?'신규':'Lv.'+c.l}</span></b>${c.k==='w'?`<span class="tgs2">${tagChips(D)}</span>`:''}<small>${c.k==='w'?(D.wt?WTYPES[D.wt].n+' 스킬':'공용 스킬'):'패시브'} · ${desc}</small>${lk}${nxt}<small>선택 키 ${i+1}</small></button>`;
}
/* v0.9.85 레벨업 카드의 진화·융합 안내를 '단계표'로: 각 단계에 ✓(됨)/○(아직), 이 카드를 고르면 어떻게 되는지, 마지막 줄에 결과 */
/* v0.10.36 진화·융합 대상이 무슨 스킬인지 한 줄(속성 칩 + 설명)로 항상 보여 주고, 단계별 조건은 'ⓘ 조건 보기'로 펼침(터치에서도 같음, 펼침 상태 기억) */
let RM_OPEN=!!store.get('abyss_rm_open',false);
const rmSum=(lab,w,extra)=>`<div class="rms"><b>${lab} → ${NM(w,w.col)}</b>${extra?` <span class="rmx">${extra}</span>`:''}<div class="rmi">${tagChips(w)} <span>${w.desc[0]}</span></div></div>`;
function roadmap(c,LK){const step=(ok,t,sub)=>`<li class="${ok?'ok':''}"><i>${ok?'✓':'○'}</i>${t}${sub?` <span>${sub}</span>`:''}</li>`,goal=t=>`<li class="goal"><i>→</i>${t}</li>`;
 const wt=curWT();let h='',sm='';
 if(c.k==='w'){const me=WEAPONS[c.id],mx=me.max||8,after=c.l,left=Math.max(0,mx-after);
  const lvStep=step(after>=mx,`이 스킬 Lv.${mx}`,after>=mx?'이걸 고르면 만렙':`고르면 Lv.${after} · ${left}번 더`);
  const ev=Object.values(WEAPONS).find(x=>x.tier==='evo'&&x.from===c.id);
  if(ev){const ps=PASSIVES[ev.req],has=!!P.passives[ev.req];sm+=rmSum('진화',ev,`패시브 「${ps?ps.name:'-'}」 필요`);h+=`<div class="rmh">진화하려면</div><ol>${lvStep}${step(has,`패시브 「${ps?ps.name:'-'}」`,has?'가지고 있음':'레벨업 카드에서 골라야 해요')}${goal(`금색 카드 ${NM(ev,ev.col)} 등장 → 이 스킬이 바뀜`)}</ol>`;}
  const fs=Object.values(WEAPONS).filter(x=>x.tier==='fusion'&&x.from.includes(c.id)&&(!x.wt||x.wt===wt));
  fs.sort((a,b)=>(P.weapons[b.from.find(x=>x!==c.id)]||0)-(P.weapons[a.from.find(x=>x!==c.id)]||0));
  const show=fs.slice(0,LK.some(x=>x.own)?2:1);
  const fStep=step(after>=FUSE_LV,`이 스킬 Lv.${FUSE_LV} 이상`,after>=FUSE_LV?'이걸 고르면 충족':`고르면 Lv.${after} · ${FUSE_LV-after}번 더`);
  for(const f of show){const o=WEAPONS[f.from.find(x=>x!==c.id)],lo=P.weapons[o.id]||0,om=FUSE_LV;sm+=rmSum('융합',f,`+ 「${o.name}」${lo?' (보유)':''}`);
   h+=`<div class="rmh">융합하려면${lo?' <span class="own">내 스킬과 연결</span>':''}</div><ol>${fStep}${step(lo>=om,`「${o.name}」 Lv.${om} 이상`,lo>=om?'충족':lo?`지금 Lv.${lo} · ${om-lo}번 더`:'아직 안 배움 · 카드에 나오면 고르기')}${goal(`금색 카드 ${NM(f,f.col)} 등장 → 두 스킬이 한 칸으로 합쳐짐`)}</ol>`;}
  if(fs.length>show.length)h+=`<div class="rmm">그 밖의 융합 ${fs.length-show.length}개 · 일시정지 → 스킬 탭에서 확인</div>`;
 }else{const evs=Object.values(WEAPONS).filter(x=>x.tier==='evo'&&x.req===c.id&&(x.wt===wt||!x.wt)&&WEAPONS[x.from]&&WEAPONS[x.from].tier==='base');
  const mine=evs.filter(x=>P.weapons[x.from]),rest=evs.filter(x=>!P.weapons[x.from]);
  for(const ev of mine.slice(0,2)){const b=WEAPONS[ev.from],l=P.weapons[ev.from],mx=b.max||8;sm+=rmSum('진화',ev,`「${b.name}」 재료`);h+=`<div class="rmh">내 스킬 진화 재료 <span class="own">내 스킬과 연결</span></div><ol>${step(true,'이 패시브','고르면 조건 충족')}${step(l>=mx,`「${b.name}」 Lv.${mx}`,l>=mx?'만렙 ✓':`지금 Lv.${l} · ${mx-l}번 더`)}${goal(`금색 카드 ${NM(ev,ev.col)} 등장`)}</ol>`;}
  if(rest.length)h+=`<div class="rmm">이 패시브로 진화하는 다른 스킬: ${rest.slice(0,3).map(x=>`「${WEAPONS[x.from].name}」`).join(', ')}</div>`;}
 if(!h)return'';
 return`<div class="rm">${sm}<span class="rmtog" role="button" tabindex="-1">ⓘ 조건 ${RM_OPEN?'접기':'보기'}</span><div class="rmd"${RM_OPEN?'':' style="display:none"'}>${h}</div></div>`;}
/* v0.9.72 레벨업 카드 ↔ 내 스킬 연결: 이 카드를 고르면 내가 가진 스킬(또는 다른 카드)과 융합·진화로 이어지는지 */
function cardLinks(c,i){const out=[],me=c.id;if(!c||!(c.k==='w'||c.k==='p'))return out;const wt=curWT();
 if(c.k==='w'){
  for(const f of Object.values(WEAPONS)){if(f.tier!=='fusion'||!f.from.includes(me)||(f.wt&&f.wt!==wt))continue;const oid=f.from.find(x=>x!==me),o=WEAPONS[oid],lo=P.weapons[oid]||0,fi=fusionInfo(f),need=fi.need-1;
   if(lo){out.push({own:1,f,oid,html:`<b>내 스킬과 융합</b> 이 카드 + 내 「${o.name}」(Lv.${lo}/${FUSE_LV}) → ${NM(f,f.col)} <span class="lv">둘 다 Lv.${FUSE_LV} 이상이면 금색 카드로 나와요 · 이걸 고르면 남은 레벨업 ${Math.max(0,need)}번</span>`});continue;}
   const j=S.choices.findIndex((x,k)=>k!==i&&x.k==='w'&&x.id===oid);
   if(j>=0)out.push({own:0,f,oid,html:`<span class="lkt">다른 카드와 짝 ·</span> 이 카드 + ${j+1}번 카드 「${o.name}」 → ${NM(f,f.col)} <span class="lv">지금은 하나만 고를 수 있어요 · 나중에 나머지도 배우면 융합 가능</span>`});}
  const ev=Object.values(WEAPONS).find(x=>x.tier==='evo'&&x.from===me);if(ev&&ev.req&&P.passives[ev.req]&&!out.length&&(P.weapons[me]||0)>0)out.push({own:1,f:ev,oid:ev.req,html:`<b>진화 준비됨</b> 내 패시브 「${PASSIVES[ev.req].name}」 있음 → 이 스킬 Lv.${WEAPONS[me].max}이면 ${NM(ev,ev.col)}`});
 }else{
  for(const ev of Object.values(WEAPONS)){if(ev.tier!=='evo'||ev.req!==me||!P.weapons[ev.from]||(ev.wt&&ev.wt!==wt))continue;const b=WEAPONS[ev.from],l=P.weapons[ev.from];
   out.push({own:1,f:ev,oid:ev.from,html:`<b>내 스킬 진화 재료</b> 내 ${J(b.name,'(Lv.'+l+'/'+b.max+')','(Lv.'+l+'/'+b.max+')')} + 이 패시브 → ${NM(ev,ev.col)} <span class="lv">${P.passives[me]?'이미 있음 ✓':l>=b.max?'고르면 다음 레벨업에 진화 카드가 나와요':'스킬을 Lv.'+b.max+'까지 올리면 진화'}</span>`});}
 }
 return out;}
/* v0.9.53 레벨업 화면 하단: 지금 가진 스킬·패시브와 만렙 후 가능한 진화·융합 · v0.9.72 화면 아래 고정 + 카드와 연결 표시 */
function ownedHtml(){const ws=Object.keys(P.weapons),ps=Object.keys(P.passives);
 const links=(S.choices||[]).map((c,i)=>({i,L:cardLinks(c,i).filter(x=>x.own)})).filter(x=>x.L.length);
 const tagOf=id=>{const n=links.filter(x=>x.L.some(l=>l.oid===id)).map(x=>x.i+1);return n.length?` <i class="cn">↔ ${n.join('·')}번 카드</i>`:'';};
 const W1=ws.map(id=>{const w=WEAPONS[id],l=P.weapons[id],mx=w.max||1,mxd=l>=mx&&w.tier==='base',t=tagOf(id);return `<span class="ow${mxd?' max':''}${t?' hit':''}" style="${mxd||t?'':'color:'+w.col}">${esc(w.name)} Lv.${l}${w.tier==='base'?'/'+mx:''}${t}</span>`;}).join('')||'<span class="ow">없음</span>';
 const P1=ps.map(id=>{const t=tagOf(id);return `<span class="ow${t?' hit':''}">${esc(PASSIVES[id].name)} ${P.passives[id]}단계${t}</span>`;}).join('')||'<span class="ow">없음</span>';
 const sum=links.length?`<div class="lsum">${links.map(x=>{const c=S.choices[x.i],D=c.k==='w'?WEAPONS[c.id]:PASSIVES[c.id];return x.L.map(l=>{const o=WEAPONS[l.oid]||PASSIVES[l.oid];return `<b>${x.i+1}번 「${esc(D.name)}」</b> + 내 「${esc(o?o.name:'')}」 → ${l.f.tier==='fusion'?'융합':'진화'} ${NM(l.f,l.f.col)}`;}).join('<br>');}).join('<br>')}</div>`:`<div class="lsum dim">이번 카드 중 내 스킬과 바로 이어지는 융합·진화는 없어요</div>`;
 return `<div class="ohd"><b>내 스킬 ${ws.length}/${SLOT.w}</b> · 패시브 ${ps.length}/${SLOT.p}</div>${sum}<div class="orow">${W1}</div><div class="orow">${P1}</div>`;}
/* v0.9.91 '추천' 표시: 이번 카드 중 진화·융합 완성에 가장 가까워지는 카드 하나(남은 레벨업이 적을수록 우선) */
function recPick(ch){let best=null;const wt=curWT();
 ch.forEach((c,i)=>{let need=null,txt='';
  if(c.k==='w'){const me=WEAPONS[c.id];if(!me||me.tier!=='base')return;
   for(const f of Object.values(WEAPONS)){if(f.tier!=='fusion'||!f.from.includes(c.id)||(f.wt&&f.wt!==wt)||P.weapons[f.id])continue;const oid=f.from.find(x=>x!==c.id);if(!P.weapons[oid])continue;
    const n=Math.max(0,FUSE_LV-c.l)+Math.max(0,FUSE_LV-(P.weapons[oid]||0));if(need===null||n<need){need=n;txt=n?`융합 「${f.name}」까지 ${n}번`:`다음 레벨업에 융합 「${f.name}」`;}}
   const ev=Object.values(WEAPONS).find(x=>x.tier==='evo'&&x.from===c.id);if(ev&&P.weapons[c.id]&&P.passives[ev.req]){const n=Math.max(0,(me.max||8)-c.l);if(need===null||n<need){need=n;txt=n?`진화 「${ev.name}」까지 ${n}번`:`다음 레벨업에 진화 「${ev.name}」`;}}}
  else if(c.k==='p'&&!P.passives[c.id]){for(const ev of Object.values(WEAPONS)){if(ev.tier!=='evo'||ev.req!==c.id||!P.weapons[ev.from])continue;const b=WEAPONS[ev.from],n=Math.max(0,(b.max||8)-P.weapons[ev.from]);if(need===null||n<need){need=n;txt=n?`진화 「${ev.name}」 재료 · 남은 ${n}번`:`다음 레벨업에 진화 「${ev.name}」`;}}}
  if(need!==null&&need<=8&&(!best||need<best.need))best={i,need,txt};});
 return best;}
/* v0.10.33 시작 스킬 3택: 원정을 시작하면 계열의 '혼자서도 싸울 수 있는' 스킬 후보(balance.json START_POOL) 중 3개를 보여 주고 하나 고른다.
   새로고침은 레벨업과 같은 횟수(기본 1 + 운명의 룬)를 쓴다. 고르지 않고 시작된 판(봇·자동 시험)은 기존 시작 스킬 그대로 */
function startPool(wt){const L=((BALANCE.START_POOL||{})[wt]||[]).filter(id=>WEAPONS[id]&&WEAPONS[id].tier==='base');return L.length>=3?L:[WTYPES[wt].start];}
function startChoices(){const L=startPool(P.wtype).slice();const o=[];while(o.length<3&&L.length)o.push(L.splice(Math.floor(Math.random()*L.length),1)[0]);return o.map(id=>({k:'w',id,l:1}));}
function openStartPick(){if(startPool(P.wtype).length<3)return;S.startPick=1;removeW(WTYPES[P.wtype].start);recalc();S.pendingLv=1;state='levelup';S.choices=startChoices();renderChoices();show('lvup');setTimeout(()=>{const b=$('choices').querySelector('button');if(b)b.focus();},30);}
function renderChoices(){
 $('lvTitle').textContent=S.startPick?'시작 스킬 선택':`레벨 ${P.lvl-S.pendingLv+1} 달성`;
 $('skipBtn').style.display=S.startPick?'none':'';{if(S.banLeft===undefined)S.banLeft=BALANCE.BANISH;const bb=$('banBtn');bb.style.display=S.startPick?'none':'';bb.disabled=S.banLeft<=0;bb.textContent=S.banMode?'배제할 카드를 누르세요 (취소)':`배제 (${S.banLeft}회 남음)`;bb.classList.toggle('on',!!S.banMode);$('choices').classList.toggle('ban',!!S.banMode);}$('lvSub').style.display=S.startPick?'none':'';$('lvStartSub').style.display=S.startPick?'':'none';
 S._rec=recPick(S.choices);
 $('choices').innerHTML=S.choices.map(choiceCard).join('');
 $('owned').innerHTML=ownedHtml();
 const rb=$('rerollBtn');rb.textContent=`새로고침 (${S.rerolls}회 남음)`;rb.disabled=S.rerolls<=0;
}
function openLevel(){state='levelup';SFX('level');S.choices=makeChoices();renderChoices();show('lvup');setTimeout(()=>{const b=$('choices').querySelector('button');if(b)b.focus();},30);}
/* v0.10.42 배제: 레벨업 카드 하나를 이번 판에서 다시 안 나오게 빼고 그 자리에 새 카드(판마다 BALANCE.BANISH회, X 키 또는 버튼) */
function banMode(){if(!S||state!=='levelup'||S.startPick)return;if(S.banLeft===undefined)S.banLeft=BALANCE.BANISH;if(S.banLeft<=0&&!S.banMode)return;S.banMode=!S.banMode;renderChoices();}
function banish(i){const c=S.choices[i];S.banMode=false;if(!c||!(c.k==='w'||c.k==='p')){toast('이 카드는 배제할 수 없습니다 (진화·융합·회복 카드)');renderChoices();return;}
 if(S.banLeft<=0){renderChoices();return;}S.ban=S.ban||{};S.ban[c.k+':'+c.id]=1;S.banLeft--;plog('banish',{card:plogCard(c)});
 const nm=c.k==='w'?WEAPONS[c.id].name:PASSIVES[c.id].name;let rep=null;for(let g=0;g<6&&!rep;g++){rep=makeChoices().find(x=>(x.k==='w'||x.k==='p')&&!S.choices.some(y=>y.k===x.k&&y.id===x.id));}
 if(rep)S.choices[i]=rep;else S.choices.splice(i,1);if(!S.choices.length)S.choices.push({k:'heal'});toast(`「${nm}」 배제 · 이번 판에서 다시 나오지 않습니다`);SFX('ui');renderChoices();}
function removeW(id){delete P.weapons[id];delete P.wt[id];delete P.ws[id];delete P.sum[id];}
function choose(i){
 const c=S.choices[i];if(!c||state!=='levelup')return;
 plog('levelup',S.startPick?{offer:S.choices.map(plogCard),pick:plogCard(c),start:1}:{offer:S.choices.map(plogCard),pick:plogCard(c)});
 if(S.startPick&&c.k==='w'){removeW(WTYPES[P.wtype].start);S.startPick=0;P.weapons[c.id]=1;setBanner('시작 스킬 · '+WEAPONS[c.id].name);}
 else if(c.k==='w')P.weapons[c.id]=c.l;
 else if(c.k==='p')P.passives[c.id]=c.l;
 else if(c.k==='evo'){const w=WEAPONS[c.id];removeW(w.from);P.weapons[c.id]=1;setBanner('진화 · '+w.name);S.flash=.4;}
 else if(c.k==='fuse'){const w=WEAPONS[c.id];w.from.forEach(removeW);P.weapons[c.id]=1;setBanner('융합 · '+w.name);S.flash=.5;}
 else if(c.k==='heal')heal(P.stats.maxHp*.5);else S.souls+=3;
 recalc();S.pendingLv--;
 if(S.pendingLv>0){S.choices=makeChoices();renderChoices();}else{hide('lvup');state='play';}
}
$('choices').addEventListener('click',e=>{if(S&&S.banMode){const b0=e.target.closest('[data-i]');if(b0){e.preventDefault();banish(+b0.dataset.i);}return;}if(e.target.closest('.rmtog')){e.preventDefault();e.stopPropagation();RM_OPEN=!RM_OPEN;store.set('abyss_rm_open',RM_OPEN);
  document.querySelectorAll('#choices .rmd').forEach(d=>d.style.display=RM_OPEN?'':'none');document.querySelectorAll('#choices .rmtog').forEach(t=>t.textContent='ⓘ 조건 '+(RM_OPEN?'접기':'보기'));return;}
 const b=e.target.closest('[data-i]');if(b)choose(+b.dataset.i);});
$('altarCh').addEventListener('click',e=>{const b=e.target.closest('[data-ai]');if(b)pickAltar(+b.dataset.ai);});$('altarSkip').addEventListener('click',()=>{if(state==='altar'){plog(S.encNpc?'npc':'altar',{k:'skip'});if(S.encNpc){S.altarObj=S.encNpc;}closeAltar();}});
$('skipBtn').addEventListener('click',()=>{if(state!=='levelup')return;plog('levelup',{offer:S.choices.map(plogCard),pick:'skip'});heal(P.stats.maxHp*.15);S.pendingLv--;SFX('ui');if(S.pendingLv>0){S.choices=makeChoices();renderChoices();}else{hide('lvup');state='play';}});
$('banBtn').addEventListener('click',()=>banMode());
$('rerollBtn').addEventListener('click',()=>{if(S.rerolls>0){plog('reroll',{offer:S.choices.map(plogCard)});S.rerolls--;S.choices=S.startPick?startChoices():makeChoices();renderChoices();}});

/* 장비창 */
function tile(it,slotKey,selKey,label){const col=it?RARITY[it.rar].col:'#5a5350',ic=it?ITYPES[it.type].ic:SLOTS[slotKey]?.ic||'soul';
 const better=it&&selKey.startsWith('b')&&ITYPES[it.type].slots.some(s=>!P.gear[s]||it.power>P.gear[s].power);
 return`<button type="button" class="tile${it?'':' empty'}${sel&&sel.key===selKey?' sel':''}" data-sel="${selKey}" style="color:${col};border-color:${it?col+'66':''}">${svgp(ic)}<span>${esc(label)}</span>${better?'<i class="up">▲</i>':''}</button>`;}
function affLines(it,cmp){
 return it.affixes.map(a=>{let diff='';if(cmp){const o=cmp.affixes.find(b=>b.id===a.id);const dv=a.v-(o?o.v:0);if(dv)diff=` <span class="${dv>0?'plus':'minus'}">(${dv>0?'+':''}${a.id==='leech'?(dv/30).toFixed(2):a.id==='regen'?(dv/10).toFixed(1):dv})</span>`;}
  return`<div class="a" style="${a.uniq?'color:#ff9a2e':''}">${a.uniq?'★ '+(a.un?esc(a.un)+' · ':''):''}${AFFIX[a.id].t(a.v)}${diff}</div>`;}).join('')+
  (cmp?cmp.affixes.filter(b=>!it.affixes.some(a=>a.id===b.id)).map(b=>`<div class="a minus">잃음 · ${AFFIX[b.id].t(b.v)}</div>`).join(''):'');
}
function renderDetail(){
 if(!sel)return'<p class="sub">장착 칸이나 가방의 아이템을 누르면 능력치와 비교 정보가 나옵니다.</p>';
 const it=sel.k==='g'?P.gear[sel.v]:P.bag[sel.v];if(!it){sel=null;return renderDetail();}
 const R=RARITY[it.rar],T=ITYPES[it.type];
 let h=`<b style="color:${R.col};font-size:18px">${esc(it.name)}</b><p class="sub" style="margin:2px 0 10px">${R.name} · ${T.g} · ${it.wt?WTYPES[it.wt].n:T.n} (${esc(it.base)}) · 아이템 레벨 ${it.il}</p>`;
 if(it.wt){const W=WTYPES[it.wt];h+=`<div class="a" style="color:#ffd24a">모든 피해 +${Math.round(Math.min(WEAP_IL.cap,it.il*WEAP_IL.k)*100)}% (아이템 레벨 ${it.il})${sel.k==='b'&&P.gear.weapon?` <span class="${it.il>P.gear.weapon.il?'plus':it.il<P.gear.weapon.il?'minus':''}">· 지금 무기 +${Math.round(Math.min(WEAP_IL.cap,P.gear.weapon.il*WEAP_IL.k)*100)}%</span>`:''}</div><div class="a" style="color:#ffd24a">기본 공격 · ${W.ba.n} — ${W.ba.d} · 기본 공격 피해 +${Math.round(it.il*6)}%</div><div class="a">계열 효과 · ${W.bonus}</div><div class="a" style="color:#a39a8c">스킬 트리 · ${wtTree(it.wt).map(w=>w.name).join(' · ')}</div>`;}
 if(sel.k==='b'){
  for(const s of T.slots){const cur=P.gear[s],dp=it.power-(cur?cur.power:0);h+=`<h3>${SLOTS[s].n} ${cur?`· 장착 중 <span style="color:${RARITY[cur.rar].col}">${esc(cur.name)}</span>`:'· 비어 있음'}</h3><div class="a" style="color:#a39a8c">장비 점수 ${cur?cur.power.toFixed(1)+' → ':''}${it.power.toFixed(1)} ${cur?`<span class="${dp>0?'plus':'minus'}">(${dp>0?'▲':'▼'}${Math.abs(dp).toFixed(1)})</span>`:''}${cur?' · '+Object.keys(GEAR_W.cat).map(k=>{const W=gearW(),x=itemScore(cur,W,k),y=itemScore(it,W,k),d2=y-x;return `${({atk:'공격',def:'생존',util:'편의'})[k]} ${Math.abs(d2)<.05?'=':`<span class="${d2>0?'plus':'minus'}">${d2>0?'▲':'▼'}${Math.abs(d2).toFixed(1)}</span>`}`;}).join(' · '):''}</div>${affLines(it,cur)}<div class="row" style="margin-top:8px"><button class="btn" type="button" data-act="eq:${s}">${SLOTS[s].n}에 장착</button></div>`;}
  h+=`<div class="row"><button class="btn ghost" type="button" data-act="salv">분해 · 영혼석 +${SALV[it.rar]}</button></div>`;
 }else{h+=affLines(it,null)+`<div class="row"><button class="btn ghost" type="button" data-act="uneq" ${P.bag.length>=BAG?'disabled':''}>해제</button><button class="btn ghost" type="button" data-act="salv">분해 · 영혼석 +${SALV[it.rar]}</button></div>`;}
 return h;
}
function renderGear(){
 const grp=g=>Object.keys(SLOTS).filter(k=>SLOTS[k].g===g).map(k=>tile(P.gear[k],k,'g:'+k,SLOTS[k].n)).join('');
 const bag=P.bag.map((it,i)=>tile(it,null,'b:'+i,it.wt?WTYPES[it.wt].n:ITYPES[it.type].n)).join('')+Array.from({length:BAG-P.bag.length},()=>'<div class="tile empty" style="cursor:default"></div>').join('');
 return`<div class="eq"><div><h3>무기</h3><div class="slots">${grp('무기')}</div><h3>방어구</h3><div class="slots">${grp('방어구')}</div><h3>장신구</h3><div class="slots">${grp('장신구')}</div></div>
 <div><h3>가방 ${P.bag.length}/${BAG} · <span class="plus">▲</span> 더 좋은 장비</h3><div class="tgs" style="margin:-2px 0 8px">${Object.entries(GEAR_MODES).map(([k,n])=>`<button type="button" class="tg ${(meta.set.gearMode||'auto')===k?'on':''}" data-act="gmode:${k}">${k==='auto'?n+' · '+CLASSES[P.cls].name:n}</button>`).join('')}<span style="color:#8a8070;font-size:12px;align-self:center">더 좋은 장비 기준</span></div><div class="bag">${bag}</div><div class="row"><button class="btn" type="button" data-act="equipBest">한 번에 장착 · 더 좋은 장비로</button><button class="btn ghost" type="button" data-act="salvAll">일반·고급 등급 모두 분해</button></div></div>
 <div class="detail${sel?' has':''}">${sel?'<button class="btn ghost dclose" type="button" data-act="closeSel">닫기 ✕</button>':''}${renderDetail()}</div></div>`;
}
/* v0.9.65 스킬 탭: 내 무기 계열 + 공용만 · v0.9.68 진화·융합 로드맵(진행도·남은 레벨업·위험도) */
const lvBar=(l,m)=>`<span class="bar"><i style="width:${Math.min(100,(l||0)/m*100)}%"></i></span>`;
/* v0.9.90 융합 조건: 두 스킬 모두 Lv.8 → Lv.5 이상 */
const FUSE_LV=BALANCE.FUSE_LV;
function fusionInfo(w){const fr=w.from||[],need=fr.reduce((t,f)=>t+Math.max(0,FUSE_LV-(P.weapons[f]||0))+(P.weapons[f]?0:0),0),miss=fr.filter(f=>!P.weapons[f]).length,risk=need>=12?'높음':need>=6?'보통':'낮음';return{need,miss,risk};}
function renderSkill(){
 const cw=curWT(),W=WTYPES[cw],mine=w=>!w.wt||w.wt===cw;
 const own=Object.keys(P.weapons).map(id=>{const w=WEAPONS[id],l=P.weapons[id],mx=w.max||1;return`<div class="card">${svg(w.icon,w.col,'rgba(255,255,255,.05)')}<b>${w.name} <span class="tag">${w.tier==='evo'?'진화':w.tier==='fusion'?'융합':'Lv.'+l+'/'+mx}</span></b>${w.tier==='base'?lvBar(l,mx):''}<span class="tgs2">${tagChips(w)}${wMul(id)>1?`<span class="lv"> 패시브 피해 ×${wMul(id).toFixed(2)}</span>`:''}</span><small>${w.desc[Math.min(l,w.desc.length)-1]||w.desc[0]}</small></div>`;}).join('')||'<p class="sub">아직 스킬이 없습니다.</p>';
 const pas=Object.keys(P.passives).map(id=>`<div class="card">${svg(id,PASSIVES[id].col,'rgba(255,255,255,.05)')}<b>${PASSIVES[id].name} <span class="tag">${P.passives[id]}단계</span></b><small>${PASSIVES[id].desc}</small></div>`).join('')||'<p class="sub">아직 패시브가 없습니다.</p>';
 const tree=Object.values(WEAPONS).filter(w=>w.tier==='base'&&mine(w)).map(w=>`<div class="card">${svg(w.icon,w.col,'rgba(255,255,255,.05)')}<b style="color:${w.col}">${w.name}${P.weapons[w.id]?` <span class="tag">Lv.${P.weapons[w.id]}</span>`:''}${w.wt?'':' <span class="tag">공용</span>'}</b><span class="tgs2">${tagChips(w)}</span><small>${w.desc[0]}</small></div>`).join('');
 const evo=Object.values(WEAPONS).filter(w=>w.tier==='evo'&&WEAPONS[w.from]&&WEAPONS[w.from].tier==='base'&&mine(WEAPONS[w.from])).sort((a,b)=>(P.weapons[b.from]||0)-(P.weapons[a.from]||0)).map(w=>{const b=WEAPONS[w.from],l=P.weapons[w.from]||0,done=!!P.weapons[w.id],ready=!done&&l>=(b.max||8)&&P.passives[w.req];
  return`<div class="card${ready?' gold':''}"><b style="color:${w.col}">${w.name}${done?' · 보유':ready?' · 지금 선택 가능':''}</b>${lvBar(l,b.max||8)}<small>${evoSentence(w)}</small></div>`;}).join('');
 const fus=Object.values(WEAPONS).filter(w=>w.tier==='fusion'&&(w.wt?w.wt===cw:(w.from||[]).every(f=>mine(WEAPONS[f])))).sort((a,b)=>fusionInfo(a).need-fusionInfo(b).need).map(w=>{const done=!!P.weapons[w.id],fi=fusionInfo(w),ready=!done&&fi.need===0;
  return`<div class="card${ready?' gold':''}"><b style="color:${w.col}">${w.name}${done?' · 보유':ready?' · 지금 선택 가능':''}</b>${w.from.map(f=>lvBar(P.weapons[f]||0,FUSE_LV)).join('')}<small>${fusionSentence(w)}</small></div>`;}).join('')||'<p class="sub">이 계열의 융합이 없습니다.</p>';
 return`<h3>보유 스킬</h3><div class="recipes">${own}</div><h3>보유 패시브</h3><div class="recipes">${pas}</div>
 <h3>장착 무기 · ${W.n} — 기본 공격 「${W.ba.n}」 ${W.ba.d} · ${W.bonus}</h3><div class="recipes">${tree}</div>
 <h3>진화 — 가진 스킬부터 · 막대는 지금 레벨</h3><div class="recipes">${evo}</div>
 <h3>융합 로드맵 — 완성에 가까운 순서 · 막대는 재료 두 스킬의 지금 레벨</h3><div class="recipes">${fus}</div>
 <p class="sub">다른 직업·무기 계열 스킬은 「스킬 사전」 탭에서 볼 수 있습니다.</p>`;
}
/* 스킬 사전: 직업 → 무기 계열별 전체 목록 */
let dictWT=null;
function renderDict(){const cw=dictWT||curWT();
 const nav=Object.keys(CLS_WT).map(c=>`<div class="tgs"><b style="margin-right:8px">${CLASSES[c].name}</b>${CLS_WT[c].map(x=>`<button type="button" class="tg${x===cw?' on':''}" data-dict="${x}">${WTYPES[x].n}</button>`).join('')}</div>`).join('')+`<div class="tgs"><button type="button" class="tg${cw==='_c'?' on':''}" data-dict="_c">공용 스킬·패시브</button></div>`;
 let body='';
 if(cw==='_c'){body=`<h3>공용 스킬</h3><div class="recipes">${Object.values(WEAPONS).filter(w=>!w.wt&&w.tier!=='off').map(w=>`<div class="card"><b style="color:${w.col}">${w.name} <span class="tag">${w.tier==='base'?'기본':w.tier==='evo'?'진화':'융합'}</span></b><span class="tgs2">${tagChips(w)}</span><small>${w.desc[0]}</small></div>`).join('')}</div><h3>패시브</h3><div class="recipes">${Object.keys(PASSIVES).map(id=>`<div class="card"><b style="color:${PASSIVES[id].col}">${PASSIVES[id].name}</b><small>${PASSIVES[id].desc}${PASSIVES[id].tag?' · 이 태그 스킬을 가지고 있을 때만 등장':''}</small></div>`).join('')}</div>`;}
 else{const L=Object.values(WEAPONS).filter(w=>w.wt===cw&&w.tier!=='off');const sec=(t,n)=>`<h3>${n}</h3><div class="recipes">${L.filter(w=>w.tier===t).map(w=>`<div class="card"><b style="color:${w.col}">${w.name}</b><span class="tgs2">${tagChips(w)}</span><small>${w.desc[0]}</small><small style="opacity:.75">${ST_DESC[skillTags(w)[1]]}</small>${t==='evo'?`<small>← ${WEAPONS[w.from].name} 만렙 + ${PASSIVES[w.req]?PASSIVES[w.req].name:'-'}</small>`:t==='fusion'?`<small>← ${w.from.map(f=>WEAPONS[f].name).join(' + ')} 만렙</small>`:''}</div>`).join('')||'<p class="sub">없음</p>'}</div>`;
  body=`<h3>${WTYPES[cw].n} · ${CLASSES[WTYPES[cw].cls].name}</h3>`+sec('base','기본 스킬')+sec('evo','진화')+sec('fusion','융합');}
 return nav+body;}
function renderCodex(){
 const C=meta.codex||{},rows=[...CLS_WT[P.cls].map(w=>[w,WTYPES[w].n+' (무기)']),...['helm','armor','gloves','boots','ring','amulet'].map(t=>[t,ITYPES[t].n])];
 let got=0,tot=0;const cells=rows.map(([k,lab])=>`<div class="h">${esc(lab)}</div>`+RARITY.map((R,r)=>{tot++;const has=C[k+'|'+r];if(has)got++;return`<div class="c${has?'':' no'}" style="${has?`color:${R.col};border-color:${R.col}66`:''}" title="${R.name}">${has?esc(TIER_NAMES[k][r]):'?'}</div>`;}).join('')).join('');
 return`<div class="sec"><h3>장비도감 · ${got}/${tot} (${(got/tot*100).toFixed(1)}%)</h3><p class="sub">${P?CLASSES[P.cls].name:''} 직업의 무기 3~4종과 방어구·장신구 8부위를 등급별로 기록합니다. 처음 얻은 장비는 자동 등록되고 기록은 저장됩니다. 현재 막에서 나오는 최고 등급: <b style="color:${RARITY[tierCap()].col}">${RARITY[tierCap()].name}</b></p>
 <div class="codex"><div></div>${RARITY.map(R=>`<div class="h" style="color:${R.col}">${R.name}</div>`).join('')}${cells}</div></div>`;}
function renderStat(){
 const st=P.stats,f=v=>Math.round(v*100);
 return`<p class="sub">${CLASSES[P.cls].name} · Lv.${P.lvl} · ${actInfo().name} · 처치 ${S.kills} · 궁극기 ${ultInfo().n} ${Math.floor(P.ult)}%</p>
 <div class="stats"><span>최대 체력<b>${st.maxHp}</b></span><span>방어력<b>${Math.round(st.armor)} (받는 피해 −${Math.round((1-armorK())*100)}%)</b></span><span>공격력<b>${f(st.dmg)}%</b></span><span>무기 아이템 레벨 보너스<b>+${Math.round((st.wil||0)*100)}%</b></span><span>재사용 대기<b>${f(st.cd)}%</b></span><span>공격 범위<b>${f(st.area)}%</b></span><span>치명타 확률<b>${f(st.crit)}%${st.gearCap&&st.gearCap.crit&&st.gearCap.crit.v>st.gearCap.crit.cap?`<i style="display:block;font-size:11px;color:#ffb070;font-style:normal">장비 ${st.gearCap.crit.v}% 중 ${st.gearCap.crit.cap}%만 적용(막 상한)</i>`:''}</b></span><span>치명타 피해<b>${f(st.critMul)}%${st.gearCap&&st.gearCap.critd&&st.gearCap.critd.v>st.gearCap.critd.cap?`<i style="display:block;font-size:11px;color:#ffb070;font-style:normal">장비 ${st.gearCap.critd.v}% 중 ${st.gearCap.critd.cap}%만 적용(막 상한)</i>`:''}</b></span><span>이동 속도<b>${Math.round(st.speed)}</b></span><span>흡혈<b>${(st.lifesteal*100).toFixed(1)}%</b></span><span>초당 재생<b>${st.regen.toFixed(1)}</b></span><span>추가 투사체<b>${st.proj}</b></span><span>획득 반경<b>${Math.round(st.magnet)}</b></span><span>경험치 배율<b>${f(st.xp)}%</b></span><span>궁극기 충전<b>${f(st.ultg)}%</b></span><span>받는 피해<b>${f(st.taken)}%</b></span></div>`;
}
function tg(path,on,label){return`<button type="button" class="tg${on?' on':''}" aria-pressed="${on}" data-tg="${path}">${label}</button>`;}
function renderSynth(){
 synSel=synSel.filter(i=>P.bag.includes(i));const r0=synSel.length?synSel[0].rar:null;
 const bag=P.bag.map((it,i)=>{const col=RARITY[it.rar].col,pk=synSel.includes(it),dim=(r0!==null&&it.rar!==r0)||it.rar>=TOPR;
  const sp=salvMode&&salvSel.includes(it);return`<button type="button" class="tile${pk||sp?' pick':''}${dim&&!pk&&!salvMode?' dim':''}" data-syn="${i}" style="color:${col};border-color:${col}66">${svgp(ITYPES[it.type].ic)}<span>${it.wt?WTYPES[it.wt].n:ITYPES[it.type].n}</span>${isBetter(it)?'<i class="up">▲</i>':''}</button>`;}).join('')||'<p class="sub">가방이 비어 있습니다.</p>';
 salvSel=salvSel.filter(i=>P.bag.includes(i));const cnt=r=>P.bag.filter(i=>i.rar===r).length;
 const batch=`<div class="sec"><h3>일괄 합성 · 같은 등급 3개씩 같은 부위 우선으로 한 번에 합성</h3><div class="row">${[...Array(TOPR).keys()].map(r=>`<button class="btn ghost" type="button" data-act="bsyn:${r}" ${cnt(r)<3?'disabled':''}><span style="color:${RARITY[r].col}">${RARITY[r].name}</span> 전부 합성 (${cnt(r)}개)</button>`).join('')}<button class="btn" type="button" data-act="bsyn:all">연쇄 합성 (현재 막 최고 등급+1까지)</button></div>
 <h3>일괄 분해 · 등급 전부 또는 고른 아이템 전부</h3><div class="row">${[...Array(RN).keys()].map(r=>`<button class="btn ghost" type="button" data-act="bsalv:${r}" ${cnt(r)?'':'disabled'}><span style="color:${RARITY[r].col}">${RARITY[r].name}</span> 전부 분해 (${cnt(r)}개 · 영혼석 ${cnt(r)*SALV[r]})</button>`).join('')}</div>
 <div class="row"><button class="btn ghost" type="button" data-act="salvMode" aria-pressed="${salvMode}">${salvMode?'분해 선택 모드 켜짐 — 가방에서 여러 개 고르기':'분해할 아이템 여러 개 고르기'}</button>${salvMode?`<button class="btn" type="button" data-act="salvSel" ${salvSel.length?'':'disabled'}>선택한 ${salvSel.length}개 분해 · 영혼석 ${salvSel.reduce((t,i)=>t+SALV[i.rar],0)}</button><button class="btn ghost" type="button" data-act="salvSelAll">전부 선택</button>`:''}</div>
 <p class="sub">${meta.set.syn.protect||meta.set.salv.protect?'아래 자동 설정의 「착용보다 좋은 장비 보호」가 켜져 있으면 ▲ 표시 장비는 등급 일괄 처리에서 제외됩니다.':''}</p></div>`;
 let prev='<p class="sub">같은 등급 아이템 3개를 고르면 한 단계 높은 등급 1개로 합성됩니다. 결과 부위는 첫 번째로 고른 아이템을 따르고, 아이템 레벨이 1 오릅니다. 결과 등급은 현재 막에서 나오는 최고 등급보다 두 단계 위까지 가능하며, 어센틱은 합성할 수 없습니다.</p>';
 if(synSel.length){const f=synSel[0];prev=`<p>선택 ${synSel.length}/3 · <span style="color:${RARITY[f.rar].col}">${RARITY[f.rar].name}</span></p>`+synSel.map(i=>`<div class="a" style="color:${RARITY[i.rar].col}">${esc(i.name)} · ${ITYPES[i.type].n}</div>`).join('')+
  (f.rar<TOPR?`<p class="sub" style="margin-top:8px">결과 → <b style="color:${RARITY[f.rar+1].col}">${RARITY[f.rar+1].name}</b> ${ITYPES[f.type].n} · 아이템 레벨 ${Math.max(...synSel.map(i=>i.il))+1}</p>`:'');}
 const S1=meta.set.syn,S2=meta.set.salv,grp=(k,c)=>['무기','방어구','장신구'].map(g=>tg(k+'.grp.'+g,c.grp[g],g)).join('');
 return batch+`<div class="syn"><div><h3>가방 ${P.bag.length}/${BAG} · ${salvMode?'분해할 아이템을 여러 개 누르세요':'합성할 아이템을 누르세요'}</h3><div class="bag">${bag}</div></div>
 <div class="detail">${prev}<div class="row"><button class="btn" type="button" data-act="synth" ${synSel.length===3?'':'disabled'}>합성</button><button class="btn ghost" type="button" data-act="synClear">선택 해제</button></div></div></div>
 <div class="sec"><h3>자동 합성 · 아이템을 주울 때 조건에 맞으면 3개씩 자동으로 합성</h3>
 <div class="tgs">${tg('syn.on',S1.on,S1.on?'자동 합성 켜짐':'자동 합성 꺼짐')}</div>
 <div class="tgs">${[...Array(TOPR).keys()].map(r=>tg('syn.rar.'+r,S1.rar[r],RARITY[r].name+' → '+RARITY[r+1].name)).join('')}</div>
 <div class="tgs">${grp('syn',S1)}${tg('syn.same',S1.same,'같은 부위끼리만')}${tg('syn.protect',S1.protect,'착용보다 좋은 장비 보호')}</div>
 <div class="row" style="margin-top:4px"><button class="btn ghost" type="button" data-act="synNow">지금 조건대로 합성</button></div></div>
 <div class="sec"><h3>자동 분해 · 주운 즉시 조건에 맞으면 영혼석으로 분해</h3>
 <div class="tgs">${tg('salv.on',S2.on,S2.on?'자동 분해 켜짐':'자동 분해 꺼짐')}</div>
 <div class="tgs">${RARITY.map((R,i)=>tg('salv.rar.'+i,S2.rar[i],`${R.name} (영혼석 ${SALV[i]})`)).join('')}</div>
 <div class="tgs">${grp('salv',S2)}${tg('salv.protect',S2.protect,'착용보다 좋은 장비 보호')}</div>
 <div class="row" style="margin-top:4px"><button class="btn ghost" type="button" data-act="salvNow">지금 조건대로 분해</button></div>
 <p class="sub" style="margin-top:10px">같은 등급에 자동 합성과 자동 분해를 함께 켜면 합성이 먼저 적용되고, 분해는 합성 대상이 아닌 등급에만 적용됩니다. 「좋은 장비 보호」는 부위별로 가장 좋은 후보만 남깁니다. 설정을 바꾸면 가방에 바로 적용됩니다. 설정은 다음 원정에도 유지됩니다.</p></div>`;
}
/* v0.9.73 설정 탭: 장비(인벤토리)와 환경설정을 분리 */
function renderSet(){const B=a=>`<button class="btn ghost" ${a} type="button"></button>`;
 return `<div class="setp"><h3>소리</h3><div class="row">${B('data-snd="music"')}${B('data-snd="sfx"')}</div>
 <h3>화면</h3><div class="row">${B('data-q')}${B('data-bri')}${B('data-fls')}${B('data-num')}${B('data-fpsb')}</div>
 <h3>타격감</h3><div class="row">${B('data-efa')}${B('data-shk')}${B('data-hst')}</div>
 <h3>원정</h3><div class="row"><button class="btn ghost" id="quitBtn" type="button">원정 포기</button></div>
 <h3>플레이 기록</h3><div class="row">${plogOnline()?`<button class="btn ghost" id="logSend" type="button" aria-pressed="${meta.set.send!==false}">기록 자동 전송 · ${meta.set.send!==false?'켜짐':'꺼짐'}</button>`:''}<button class="btn ghost" id="logBtn" type="button">파일로 내보내기 (${PLOG.runs.length}판)</button><button class="btn ghost" id="logClr" type="button">기록 지우기</button></div>
 <p class="sub" style="margin-top:6px">${plogOnline()?(meta.set.send!==false?`원정이 끝나면 기록이 익명(테스터 ${plogTid()})으로 자동 전송됩니다${plogPending()?` · 보낼 기록 ${plogPending()}판`:''}. 따로 보내실 것은 없습니다.`:'자동 전송이 꺼져 있습니다. 보내 주실 때는 파일로 내보내 주세요.'):'테스트해 주신 분은 내보낸 파일을 보내 주세요.'} 이름·연락처는 기록하지 않습니다.</p>
 <p class="sub" style="margin-top:8px">설정은 바로 저장되고 다음 원정에도 유지됩니다.</p></div>`;}
let lastPauseTab='';
function renderPause(){
 for(const b of $('tabs').querySelectorAll('[data-tab]'))b.classList.toggle('on',b.dataset.tab===tab);
 const same=lastPauseTab===tab,keep=[];if(same){const sl=$('pause').querySelector('.slab');if(sl)keep.push(['slab',sl.scrollTop]);keep.push(['ov',$('pause').scrollTop]);$('pauseBody').querySelectorAll('.bag,.synthList,[data-scroll]').forEach((el,i)=>keep.push(['in'+i,el.scrollTop]));}
 lastPauseTab=tab;
 $('pauseBody').innerHTML=tab==='gear'?renderGear():tab==='skill'?renderSkill():tab==='synth'?renderSynth():tab==='codex'?renderCodex():tab==='dict'?renderDict():tab==='set'?renderSet():renderStat();
 if(tab==='set')sndLabels();
 if(keep.length){const sl=$('pause').querySelector('.slab'),inn=[...$('pauseBody').querySelectorAll('.bag,.synthList,[data-scroll]')];for(const [k,v] of keep){if(k==='slab'&&sl)sl.scrollTop=v;else if(k==='ov')$('pause').scrollTop=v;else{const el=inn[+k.slice(2)];if(el)el.scrollTop=v;}}}
}
$('tabs').addEventListener('click',e=>{const b=e.target.closest('[data-tab]');if(b){tab=b.dataset.tab;renderPause();}});
$('pauseBody').addEventListener('click',e=>{
 const tgb=e.target.closest('[data-tg]');if(tgb){const ks=tgb.dataset.tg.split('.');let o=meta.set;for(let i=0;i<ks.length-1;i++)o=o[ks[i]];const lk=ks[ks.length-1];o[lk]=!o[lk];if((ks[0]==='syn'||ks[0]==='salv')&&ks[1]==='rar'&&o[lk])meta.set[ks[0]].on=true;/* v0.10.19 등급을 고르면 자동 기능도 켜짐 */saveMeta();if(state!=='menu'&&P&&P.bag){if(ks[0]==='syn'&&meta.set.syn.on)autoSynth();if(ks[0]==='salv'&&meta.set.salv.on)autoSalvNow(true);}renderPause();return;}
 const dc=e.target.closest('[data-dict]');if(dc){dictWT=dc.dataset.dict;renderPause();return;}
 const sy=e.target.closest('[data-syn]');if(sy){const it=P.bag[+sy.dataset.syn];if(!it)return;if(salvMode){if(salvSel.includes(it))salvSel=salvSel.filter(x=>x!==it);else salvSel.push(it);renderPause();return;}if(synSel.includes(it))synSel=synSel.filter(x=>x!==it);else if(synSel.length<3&&it.rar<3&&(!synSel.length||synSel[0].rar===it.rar))synSel.push(it);renderPause();return;}
 const t=e.target.closest('[data-sel]');if(t){const [k,v]=t.dataset.sel.split(':'),now=performance.now();
  if(k==='b'&&lastTap.key===t.dataset.sel&&now-lastTap.t<500){lastTap.key='';quickEquip(+v);return;}
  lastTap={key:t.dataset.sel,t:now};sel={k,v:k==='b'?+v:v,key:t.dataset.sel};renderPause();return;}
 const a=e.target.closest('[data-act]');if(!a)return;const act=a.dataset.act;
 if(act.startsWith('eq:')&&sel&&sel.k==='b'){equipFromBag(sel.v,act.slice(3));sel=null;}
 else if(act==='uneq'&&sel&&sel.k==='g'){unequip(sel.v);sel=null;}
 else if(act==='closeSel'){sel=null;}
 else if(act==='salv'&&sel){salvage(sel);sel=null;}
 else if(act==='synth'){const o=synthesize(synSel);if(!o){toast(synFailMsg(synSel));}synSel=[];if(o){const sl=placeItem(o);toast(`합성 성공 · <b style="color:${RARITY[o.rar].col}">${esc(o.name)}</b>${sl?` · ${sl} 장착`:''}`);}}
 else if(act==='synClear')synSel=[];
 else if(act==='equipBest'){const n=equipBest();toast(n?`${n}개 부위를 더 좋은 장비로 바꿨습니다`:'바꿀 더 좋은 장비가 없습니다');}
 else if(act==='synNow'){if(!autoSynth(true))toast('조건에 맞는 3개 묶음이 없습니다');}
 else if(act==='salvNow')autoSalvNow();
 else if(act.startsWith('gmode:')){meta.set.gearMode=act.slice(6);saveMeta();renderPause();}/* v0.10.22 */
 else if(act.startsWith('bsyn:')){const r=act.slice(5);synSel=[];batchSynth(r==='all'?'all':+r);}
 else if(act.startsWith('bsalv:'))batchSalv(+act.slice(6));
 else if(act==='salvMode'){salvMode=!salvMode;salvSel=[];synSel=[];}
 else if(act==='salvSel'){batchSalv(null,salvSel);salvSel=[];}
 else if(act==='salvSelAll'){salvSel=P.bag.slice();}
 else if(act==='salvAll'){for(let i=P.bag.length-1;i>=0;i--)if(P.bag[i].rar<=1)salvage({k:'b',v:i});sel=null;}
 renderPause();
});
let lastToggle=0;
function togglePause(t){lastToggle=performance.now();if(state==='play'){state='pause';if(t)tab=t;S.newItems=0;renderPause();show('pause');}else if(state==='pause'){hide('pause');state='play';}}
$('resumeBtn').addEventListener('click',()=>togglePause());
/* v0.10.34 원정 포기: 일시정지 화면 위쪽 빨간 버튼(설정 탭 버튼도 같음). 실수 방지로 3초 안에 한 번 더 눌러야 포기 */
let quitArm=0;function quitPress(b){const now=performance.now();if(now-quitArm<3000){quitArm=0;document.querySelectorAll('#quitTop,#quitBtn').forEach(x=>{x.classList.remove('arm');x.textContent='원정 포기';});hide('pause');endRun(false,true);return;}
 quitArm=now;b.classList.add('arm');b.textContent='한 번 더 누르면 포기';setTimeout(()=>{if(performance.now()-quitArm>=2900){b.classList.remove('arm');b.textContent='원정 포기';}},3000);}
$('quitTop').addEventListener('click',e=>quitPress(e.currentTarget));
$('pauseBody').addEventListener('click',e=>{const qb=e.target.closest('#quitBtn');if(qb){quitPress(qb);}
 if(e.target.closest('#logBtn'))plogExport();
 if(e.target.closest('#logSend')){meta.set.send=meta.set.send===false;saveMeta();renderPause();if(meta.set.send)plogFlush();}
 const lc=e.target.closest('#logClr');if(lc){if(lc.dataset.arm){plogClear();toast('플레이 기록을 지웠습니다');renderPause();}else{lc.dataset.arm='1';lc.textContent='한 번 더 누르면 지웁니다';}}});

/* v0.10.41 결과 화면 스킬별 피해량(상위 8개): 막대·총 피해·비율. 기본 공격·궁극기 포함 */
const dmgName=k=>k==='__ba'?'기본 공격 · '+WTYPES[P.wtype].ba.n:k==='__ult'?'궁극기 · '+ultInfo().n:(WEAPONS[k]?WEAPONS[k].name:k);
const dmgCol=k=>k==='__ba'?'#c8bca8':k==='__ult'?'#ffd24a':(WEAPONS[k]?WEAPONS[k].col:'#aaa');
function dmgList(){const M=S.dmgBy||{},tot=Object.values(M).reduce((a,b)=>a+b,0)||1;return Object.entries(M).filter(x=>x[1]>0).sort((a,b)=>b[1]-a[1]).map(([k,v])=>({k,v,p:v/tot}));}
const fmtK=v=>v>=1e6?(v/1e6).toFixed(1)+'M':v>=1e3?(v/1e3).toFixed(1)+'K':String(Math.round(v));
function dmgTable(){const L=dmgList();if(!L.length)return'';const top=L.slice(0,8),mx=top[0].v;
 return`<div class="dmgt"><p class="sub" style="margin:6px 0 4px">스킬별 피해량</p>${top.map(x=>`<div class="dr"><span class="dn" style="color:${dmgCol(x.k)}">${esc(dmgName(x.k))}${P.weapons[x.k]===undefined&&x.k[0]!=='_'?' <small>(진화·융합 전)</small>':''}</span><span class="db"><i style="width:${Math.max(2,x.v/mx*100)}%;background:${dmgCol(x.k)}"></i></span><span class="dv">${fmtK(x.v)}</span><span class="dp">${(x.p*100).toFixed(1)}%</span></div>`).join('')}${L.length>8?`<p class="sub" style="font-size:12px">그 밖의 ${L.length-8}개 · ${(L.slice(8).reduce((a,b)=>a+b.p,0)*100).toFixed(1)}%</p>`:''}${ksnLine()}</div>`;}
/* v0.10.50 스킬 샤워 지표: 일반 몹 한 마리를 죽이기까지 맞힌 서로 다른 스킬 수 */
function ksnLine(){const H=S.ksnRun;if(!H)return'';const t=H.slice(0,6).reduce((a,b)=>a+b,0);if(!t)return'';const m=ksnMed(H);return`<p class="sub" style="font-size:12px;margin-top:6px">스킬 샤워 · 몹 한 마리를 쓰러뜨리는 데 체력 10% 이상을 깎은 스킬 수 중앙값 <b>${m>=5?'5개 이상':m+'개'}</b>(목표 2~4) · 한 방 처치 ${((H[6]||0)/t*100).toFixed(1)}%</p>`;}
function endRun(win,quit){
 if(state==='over'&&!win)return;
 const bonus=Math.floor(S.kills/40),gained=Math.round((S.souls+bonus)*(1+meta.up.greed*.1));
 state='over';hide('lvup');hide('pause');
 plog('run_end',{win:!!win,quit:!!quit,kills:S.kills,sec:Math.round(S.t),souls:gained,skills:Object.keys(P.weapons)});if(PLOG.cur)PLOG.cur.endK=(PLOG.cur.endK||0)+1;plogEndExtra(PLOG.cur);plogSave();if(!win)PLOG.cur=null;
 $('overTitle').textContent=win?'심연의 문이 닫혔습니다':quit?'원정을 포기했습니다':'쓰러졌습니다';
 $('overBody').innerHTML=`<p class="sub">${CLASSES[P.cls].name} · Lv.${P.lvl} · ${actInfo().name} · 처치 ${S.kills} · 원정 시간 ${Math.floor(S.t/60)}분 ${Math.floor(S.t%60)}초</p><p>획득 영혼석 <span class="soul">${gained}</span> <small style="color:#a39a8c">(수집 ${S.souls} + 처치 보너스 ${bonus}${meta.up.greed?` · 탐욕 +${meta.up.greed*10}%`:''})</small></p><p class="sub">최종 스킬 · ${Object.keys(P.weapons).map(id=>WEAPONS[id].name).join(', ')}</p>${dmgTable()}<p class="sub" id="plogSt"></p>${plogCanSend()?`<div id="fbBox" style="margin-top:8px"><p class="sub">이번 판은 어땠나요? (선택)</p><div class="row">${[1,2,3,4,5].map(n=>`<button class="btn ghost" data-fb="${n}" type="button" aria-label="별점 ${n}">${'★'.repeat(n)}</button>`).join('')}</div><div class="row"><input id="fbTxt" maxlength="100" placeholder="한 줄 의견 (이름·연락처는 적지 마세요)" style="flex:1;min-width:200px;padding:8px;background:#1a1414;color:#e8dcc8;border:1px solid #4a3a30;border-radius:6px"><button class="btn ghost" id="fbSend" type="button">의견 보내기</button></div></div>`:''}`;
 const bank=()=>{meta.souls+=gained;saveMeta();};
 if(win){$('overBtns').innerHTML='<button class="btn" id="contBtn" type="button">심연으로 계속</button><button class="btn ghost" id="homeBtn" type="button">야영지로 귀환</button>';
  $('contBtn').onclick=()=>{hide('over');state='play';};$('homeBtn').onclick=()=>{bank();toMenu();};}
 else{bank();$('overBtns').innerHTML='<button class="btn" id="againBtn" type="button">다시 도전</button><button class="btn ghost" id="homeBtn" type="button">야영지로</button>';
  $('againBtn').onclick=()=>{hide('over');newRun(P.cls,P.wtype);state='play';openStartPick();};$('homeBtn').onclick=toMenu;}
 fbBind();show('over');plogFlush();
}
function fbBind(){const box=$('fbBox');if(!box)return;let rate=0;const tx=$('fbTxt');tx.addEventListener('keydown',e=>e.stopPropagation());
 box.querySelectorAll('[data-fb]').forEach(b=>b.onclick=()=>{rate=+b.dataset.fb;box.querySelectorAll('[data-fb]').forEach(x=>x.classList.toggle('sel',x===b));});
 $('fbSend').onclick=()=>{if(!rate&&!tx.value.trim()){toast('별점을 고르거나 의견을 적어 주세요');return;}if(plogFeedback(rate,tx.value.trim()))box.innerHTML='<p class="sub">의견 감사합니다 · 다음 패치에 참고하겠습니다</p>';};}
function toMenu(){hide('over');S=null;state='menu';$('touch').classList.remove('show');renderMenu();Screens.go('camp',{from:'run'});}/* v0.10.52 원정이 끝나면 잿불 야영지로 */

addEventListener('keydown',e=>{
 if(e.code==='F3'){e.preventDefault();if(!e.repeat){meta.set.fps=!meta.set.fps;saveMeta();shkLabels();}return;}
 if(['Space','Tab','ArrowUp','ArrowDown','ArrowLeft','ArrowRight'].includes(e.code))e.preventDefault();
 keys.add(e.code);
 if(e.code==='Space')dash();else if(e.code==='KeyQ')potion();else if(e.code==='KeyR'||e.code==='KeyE')useUlt();
 else if(e.code==='Tab'||e.code==='KeyI'){if(!e.repeat)togglePause('gear');}else if(e.code==='Escape'||e.key==='Escape'){e.preventDefault();if(!e.repeat)togglePause();}
 else if(state==='levelup'&&e.code==='KeyX'){if(!e.repeat)banMode();}
 else if(state==='levelup'&&/^Digit[1-3]$/.test(e.code)){if(S.banMode)banish(+e.code.slice(5)-1);else choose(+e.code.slice(5)-1);}
 else if(state==='altar'&&/^Digit[1-3]$/.test(e.code))pickAltar(+e.code.slice(5)-1);
});
addEventListener('keyup',e=>keys.delete(e.code));
/* Esc로 닫을 때 브라우저가 포커스를 옮기며 blur가 와도 다시 열지 않는다 */
addEventListener('blur',()=>{keys.clear();});/* v0.10.14 다른 창으로 가도 자동 일시정지 안 함(직접 멈출 때만 멈춤). 누르고 있던 키만 풀어 줌 */
/* 탭이 가려지거나 창이 최소화되면 브라우저가 화면 갱신(requestAnimationFrame)을 멈추므로, 마지막 화면 갱신 뒤 0.3초가 넘게 지나면 0.25초 타이머로 흐른 시간만큼 게임을 진행(한 번에 최대 6초 분량) */
/* v0.10.32 보이는 화면에서 프레임이 느릴 때는 끼어들지 않음(느린 프레임 위에 게임 진행을 더 얹어 끊김이 커지는 것 방지) */
let bgLast=0;setInterval(()=>{const now=performance.now();if(now-last<300||document.visibilityState!=='hidden'){bgLast=0;return;}if(!bgLast){bgLast=now;return;}let el=Math.min(6,(now-bgLast)/1000);bgLast=now;
 try{while(el>1e-4&&state==='play'){const d=Math.min(.05,el);update(d);el-=d;}}catch(e){logErr('bg',e);}},250);
cv.addEventListener('pointermove',e=>{if(e.pointerType!=='mouse'||tipPin)return;const h=state==='play'&&hudHit(e.clientX,e.clientY);if(h){if(tipCur!==h.k+':'+(h.id||''))showTip(h);}else if(tipCur)hideTip();});
cv.addEventListener('pointerdown',e=>{if(state!=='play')return;let h=hudHit(e.clientX,e.clientY);
 /* v0.9.69 터치에서는 하단 스킬·패시브 아이콘이 손가락을 가로채지 않음(설명은 일시정지 → 스킬 탭) */
 if(h&&e.pointerType!=='mouse'&&(h.k==='w'||h.k==='p'))h=null;
 if(h&&e.pointerType!=='mouse'&&(h.k==='ult'||h.k==='dash')){e.preventDefault();if(h.k==='ult')useUlt();else dash();return;}
 if(h){if(tipPin&&tipCur===h.k+':'+(h.id||''))hideTip();else{showTip(h);tipPin=performance.now();}return;}
 if(tipPin)hideTip();if(e.pointerType==='mouse')return;joy.on=true;joy.id=e.pointerId;joy.ox=e.clientX;joy.oy=e.clientY;joy.dx=joy.dy=0;});
addEventListener('pointermove',e=>{if(!joy.on||e.pointerId!==joy.id)return;const dx=e.clientX-joy.ox,dy=e.clientY-joy.oy,l=Math.hypot(dx,dy),m=Math.min(1,l/40);joy.dx=l?dx/l*m:0;joy.dy=l?dy/l*m:0;});
const joyEnd=e=>{if(e.pointerId===joy.id){joy.on=false;joy.dx=joy.dy=0;}};
addEventListener('pointerup',joyEnd);addEventListener('pointercancel',joyEnd);
const tapBtn=(id,fn)=>$(id).addEventListener('pointerdown',e=>{e.preventDefault();e.stopPropagation();fn();});tapBtn('tPot',potion);tapBtn('tMenu',()=>togglePause('gear'));

let last=performance.now();
/* 한 프레임에서 오류가 나도 게임 루프는 멈추지 않는다 (오류는 기록만) */
const ERRLOG=[];window.__abyssErr=ERRLOG;
function logErr(where,e){const m=where+': '+(e&&e.message||e);if(ERRLOG.length<50&&!ERRLOG.includes(m))ERRLOG.push(m);console.error('[심연의 룬]',m);}
const PERF={avg:16,low:false,t:0,u:0,r:0,hi:0,hi2:0,hiT:0,slowT:0,hinted:false};
/* v0.10.32 성능 표시(F3 또는 설정 '성능 표시'): 오른쪽 위 버전·시각 바로 아래. 초록 55fps 이상 · 노랑 30~55 · 빨강 30 미만, '최저'는 최근 2초 동안 가장 느린 프레임 */
function drawPerf(){const fps=1000/PERF.avg,lo=1000/Math.max(PERF.avg,PERF.hi2||0);
 const t1=`${fps.toFixed(0)} fps · 최저 ${lo.toFixed(0)}`,t2=`갱신 ${PERF.u.toFixed(1)}ms · 그리기 ${PERF.r.toFixed(1)}ms · 몬스터 ${S.enemies.length} · 그래픽 ${QN[meta.set.q]} · ${Math.round(cv.width)}×${Math.round(cv.height)}`;
 ctx.textAlign='right';ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.8)';
 ctx.font=font(800,16);ctx.strokeText(t1,VW-14,40);ctx.fillStyle=fps>=55?'#7fe07a':fps>=30?'#ffd24a':'#ff6a5a';ctx.fillText(t1,VW-14,40);
 ctx.font=font(700,11);ctx.strokeText(t2,VW-14,57);ctx.fillStyle='rgba(232,220,196,.85)';ctx.fillText(t2,VW-14,57);}
/* v0.10.32 최근 2초 가장 느린 프레임, 그리고 플레이 중 6초 넘게 평균 36fps 미만이면 판마다 한 번 안내 */
function perfWatch(raw,dt){PERF.hi=Math.max(PERF.hi,Math.min(1000,raw));PERF.hiT+=dt;if(PERF.hiT>=2){PERF.hiT=0;PERF.hi2=PERF.hi;PERF.hi=0;}
 if(state!=='play'||PERF.hinted)return;if(PERF.avg>28)PERF.slowT+=dt;else PERF.slowT=Math.max(0,PERF.slowT-dt*2);
 if(PERF.slowT>6){PERF.hinted=true;toast(`화면이 끊기는 것 같습니다 (${(1000/PERF.avg).toFixed(0)}fps)${meta.set.q>0?' · Esc → 설정에서 그래픽을 낮추면 빨라집니다':''} · F3 성능 표시`);}}
function frame(now){requestAnimationFrame(frame);const rawDt=(now-last)||16;const dt=Math.min(.05,rawDt/1000||0);last=now;PERF.avg=PERF.avg*.97+Math.min(100,rawDt)*.03;PERF.t+=dt;if(PERF.t>3){PERF.t=0;PERF.low=PERF.avg>24;}perfWatch(rawDt,dt);if(state==='play')plogPerf(dt);
 const t0=performance.now();try{if(tipCur&&(state!=='play'||(tipPin&&now-tipPin>5000)))hideTip();if(state==='play'){if(S.hs>0&&!meta.set.hst)S.hs=0;/* v0.10.55 타격 멈춤 끄기 */if(S.hs>0){S.hs-=dt;update(dt*.06);}else update(dt);updAmb(dt);}}catch(e){logErr('update',e);}
 try{if(S)betterTick();}catch(e){logErr('better',e);}
 const t1=performance.now();PERF.u=PERF.u*.9+(t1-t0)*.1;try{if(S)render();else renderMenuBg(dt);PERF.r=PERF.r*.9+(performance.now()-t1)*.1;}catch(e){logErr('render',e);try{hudSpace(false);ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';}catch(_){}}}
renderMenu();requestAnimationFrame(frame);
document.addEventListener('click',e=>{if(e.target.closest('button'))SFX('ui');});
window.__abyssHit=(e,d,src)=>{CUR_SRC=src;hit(e,d,{});CUR_SRC=null;};window.__abyssHurt=(d,sx,sy)=>{P.iframe=0;P.dashT=0;hurtPlayer(d,sx,sy);};window.__abyss={ITYPES,AFFIX,openStartPick,startPool,openLevel:()=>{S.pendingLv++;openLevel();},openAltar,pickAltar,openNpc,placeNpc,placeAltar,get chunks(){return chunks},joy,skillTags,wMul,hasTag,PASSIVES,ATL,PROPS,spawnNamed,bossPattern:(e,k)=>bossPattern(e,k,0,1),rollRarity,tierCap,quickEquip,makeChoices2:()=>makeChoices(),renderChoices,nextAct,spawnEnemy,spawnBoss,get S(){return S},get P(){return P},newRun,update,render,choose,useUlt,takeItem,genItem,equipFromBag,renderPause,renderGear,renderSkill,renderStat,makeChoices,updAmb,togglePause,PLOG,plogExport,dash,potion,get state(){return state},set state(v){state=v},WEAPONS};
