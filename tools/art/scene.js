const TH={
 ember:{high:'#2b3037',high2:'#242930',floor:'#6a717a',floor2:'#5c636c',cliff:'#1a1e23',line:'#0d0f12',tree:'#39453d',tree2:'#2c3630',rock:'#474e57',grass:'#3d464a',night:.62,nc:'8,11,18',camp:'#4b2f2a',base:'#8d949c'},
 frost:{high:'#c3ced8',high2:'#aebccb',floor:'#7c8a99',floor2:'#6d7b8b',cliff:'#46535f',line:'#0d0f12',tree:'#4f6b6c',tree2:'#e6eef3',rock:'#93a2b1',grass:'#e2eaf0',night:.42,nc:'12,22,46',camp:'#4b3a40',base:'#a7b2bc'},
 swamp:{high:'#2c382f',high2:'#253027',floor:'#5d6650',floor2:'#525b46',cliff:'#1a221b',line:'#0d0f12',tree:'#4d6b3f',tree2:'#3a5231',rock:'#4b5648',grass:'#55734a',night:.55,nc:'6,16,12',camp:'#4a3a24',base:'#858c80',pool:'#6f8f4a'},
 lava:{high:'#2a2526',high2:'#221e20',floor:'#5f5757',floor2:'#534b4c',cliff:'#171314',line:'#0d0f12',tree:'#3a3334',tree2:'#2c2627',rock:'#453d3e',grass:'#4a3f3c',night:.62,nc:'18,8,6',camp:'#5a2a1e',base:'#8a8482',pool:'#ff7a22'},
 mini:{high:'#8cc06a',high2:'#7db35d',floor:'#e6d2a4',floor2:'#d9c391',cliff:'#a98658',line:'#22304a',tree:'#4fa05a',tree2:'#6dbb66',rock:'#b9c3cc',grass:'#a5d47c',night:0,camp:'#c98f6a',base:'#c3ccd6'},
 paper:{high:'#cfcec8',high2:'#c6c5be',floor:'#eceae5',floor2:'#e1dfd8',cliff:'#8f918f',line:'#23262b',tree:'#d8d7d1',tree2:'#c2c1bb',rock:'#dddcd6',grass:'#a9a9a3',night:0,camp:'#dcc9c0',base:'#e9e8e3'}};
function rng(a){return()=>{a|=0;a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
// lane half-shape: [y, left, right]
const LANES=[[[-2,2,16],[3,2,16],[6,4.6,14.2],[9,5.6,12.6],[12,4.4,12.4],[16,3.6,13.4],[20,4.6,14.6],[24,6,13.6],[27,4.2,14],[30,2.6,15.6],[31,2.4,15.6],[40,2.4,15.6]],
 [[-2,1,12],[4,1,12],[7,3,12.5],[11,6,15.5],[15,7,16.5],[19,4.5,14.5],[23,2.5,11.5],[27,3,13],[30,2.4,15.6],[40,2.4,15.6]],
 [[-2,5,17],[4,5,17],[8,3,13],[12,1.6,10.8],[16,3,12],[20,6,16],[24,5,15],[28,3,15],[30,2.4,15.6],[40,2.4,15.6]],
 [[-2,3,15],[5,3,15],[8,6.2,11.8],[13,6.2,11.8],[16,2,16],[22,2,16],[25,5.8,12.2],[28,4,14],[30,2.4,15.6],[40,2.4,15.6]]];
function laneAt(L,y){for(let i=1;i<L.length;i++)if(y<=L[i][0]){const a=L[i-1],b=L[i],t=(y-a[0])/(b[0]-a[0]);return[a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t]}return L.at(-1).slice(1)}
function scene(cv,o){const sty=o.sty,t=TH[o.theme||sty],S=STY[sty],g=cv.getContext('2d'),w=cv.width,h=cv.height,sc=h/36,ox=(w-18*sc)/2,R=rng(o.seed||7),L=LANES[o.lane||0],UK=o.uk||1.5;
 const X=x=>ox+x*sc,Y=y=>y*sc,XMIN=-ox/sc,XMAX=18+ox/sc;
 const lanePath=(dx=0,dy=0)=>{const J=rng(99);g.beginPath();const l=[],r=[];for(let y=-2;y<=38;y+=.8){const a=laneAt(L,y);const j=y>29.5?0:.28;l.push([a[0]+(J()-.5)*j*2,y]);r.push([a[1]+(J()-.5)*j*2,y])}l.forEach((q,i)=>g[i?'lineTo':'moveTo'](X(q[0]+dx),Y(q[1]+dy)));r.reverse().forEach(q=>g.lineTo(X(q[0]+dx),Y(q[1]+dy)));g.closePath()};
 g.fillStyle=t.high;g.fillRect(0,0,w,h);
 for(let i=0;i<70;i++){g.fillStyle=t.high2;g.beginPath();g.ellipse(R()*w,R()*h,(.5+R()*1.8)*sc,(.3+R()*.9)*sc,0,0,7);g.fill()}
 // lane
 g.lineJoin='round';lanePath();g.strokeStyle=t.line;g.lineWidth=.42*sc;g.stroke();
 g.save();lanePath();g.clip();g.fillStyle=t.cliff;g.fillRect(0,0,w,h);
 if(sty=='paper'){g.strokeStyle=t.line;g.lineWidth=.05*sc;g.beginPath();for(let y=-10;y<h/sc*2+30;y+=.34){g.moveTo(0,Y(y));g.lineTo(w,Y(y-14))}g.stroke()}
 lanePath(.35,.75);g.fillStyle=t.floor;g.fill();g.lineWidth=.1*sc;g.strokeStyle=t.line;g.globalAlpha=.5;g.stroke();g.globalAlpha=1;
 lanePath(.35,.75);g.clip();
 for(let i=0;i<150;i++){const x=X(R()*18),y=R()*h,a=(.35+R()*.7)*sc,b=(.25+R()*.35)*sc;g.beginPath();g.roundRect(x,y,a,b,.12*sc);if(R()<.75){g.fillStyle=t.floor2;g.fill()}else{g.strokeStyle=hexA(t.line,.28);g.lineWidth=.06*sc;g.stroke()}}
 if(t.pool)for(let i=0;i<7;i++){const y=5+i*3.6,a=laneAt(L,y),x=i%2?a[0]+.9:a[1]-.7;g.fillStyle=t.line;g.beginPath();g.ellipse(X(x),Y(y),1.25*sc,.7*sc,.2,0,7);g.fill();g.fillStyle=t.pool;g.beginPath();g.ellipse(X(x),Y(y),1.1*sc,.55*sc,.2,0,7);g.fill();g.fillStyle='rgba(255,255,255,.3)';g.beginPath();g.ellipse(X(x-.3),Y(y-.12),.35*sc,.12*sc,.2,0,7);g.fill()}
 // splats and stuck arrows
 for(let i=0;i<26;i++){const y=8+R()*18,a=laneAt(L,y),x=a[0]+1+R()*(a[1]-a[0]-2);g.fillStyle=sty=='paper'?hexA('#4b5a45',.35):hexA('#2f4a28',sty=='mini'?.3:.5);g.beginPath();for(let k=0;k<4;k++)g.ellipse(X(x+(R()-.5)*.8),Y(y+(R()-.5)*.5),R()*.35*sc,R()*.22*sc,0,0,7);g.fill()}
 for(let i=0;i<16;i++){const y=8+R()*14,a=laneAt(L,y),x=a[0]+1+R()*(a[1]-a[0]-2),A=-.6+R()*1.2;g.save();g.translate(X(x),Y(y));g.rotate(A);g.strokeStyle=t.line;g.lineWidth=.13*sc;g.beginPath();g.moveTo(0,0);g.lineTo(0,.8*sc);g.stroke();g.fillStyle=S.c.white;g.fillRect(-.12*sc,.6*sc,.24*sc,.3*sc);g.restore()}
 g.restore();
 const p0=new Pen(g,sty);
 const at=(x,y,r,f,rot=0)=>{g.save();g.translate(X(x),Y(y));g.scale(r*sc,r*sc);g.rotate(rot);f(p0);g.restore()};
 const shadow=(a=1,b=.8)=>{if(sty!='paper'){g.fillStyle='rgba(0,0,0,.3)';g.beginPath();g.ellipse(.2,.35,a,b,0,0,7);g.fill()}};
 const tree=p=>{shadow();p.sh(g=>{for(let i=0;i<18;i++){const a=i/18*6.283,r=i%2?.82:1.05;g[i?'lineTo':'moveTo'](Math.cos(a)*r,Math.sin(a)*r)}g.closePath()},t.tree,{b:0,flat:1,lw:.13});p.sh(g=>{for(let i=0;i<14;i++){const a=i/14*6.283+.2,r=i%2?.4:.56;g[i?'lineTo':'moveTo'](Math.cos(a)*r-.12,Math.sin(a)*r-.14)}g.closePath()},t.tree2,{flat:1,lw:.08})};
 const rock=p=>{shadow();p.poly([[-.9,.3],[-.6,-.5],[.1,-.75],[.8,-.3],[.9,.4],[.1,.7]],t.rock,{lw:.13});p.ln(-.5,-.35,.1,-.1,.08);p.ln(.1,-.1,.15,.5,.08)};
 // high-ground deco
 const pads=[],taken=o.towers||[];let n=0;while(n<(o.deco||44)){const y=R()*31,a=laneAt(L,y);const left=R()<.5;const x=left?XMIN+R()*(a[0]-XMIN-1.1):a[1]+1.1+R()*(XMAX-a[1]-1.1);if((left&&a[0]-XMIN<1.4)||(!left&&XMAX-a[1]<1.4)){n+=.3;continue}
  if(taken.some(q=>Math.hypot(q[1]-x,q[2]-y)<2.4)){n+=.2;continue}
  n++;pads.push([x,y,R()])}
 pads.sort((a,b)=>a[1]-b[1]).forEach(([x,y,k])=>{if(k<.42)at(x,y,.75+k,tree);else if(k<.66)at(x,y,.4+k*.4,rock);else at(x,y,.5,p=>{for(const d of[-.5,0,.5])p.ln(d,.3,d*1.5,-.4,.14,t.grass)})});
 // orc camp
 at(0,0,1,p=>{});for(const sd of[0,1])for(let i=0;i<5;i++){const y=.8+i*.72,a=laneAt(L,y);at(sd?a[1]+.15:a[0]-.15,y,.55,p=>p.poly([[-.45,.8],[-.38,-.5],[0,-1.3],[.38,-.5],[.45,.8]],'leather',{lw:.16}))}
 const fires=o.fires||[[laneAt(L,4.4)[0]-1,4.6],[laneAt(L,4.4)[1]+1,4.6]];
 const flame=(p,s=1)=>{p.circ(0,.35,.55,'iron',{flat:1});p.sh(g=>{g.moveTo(0,-1*s);g.bezierCurveTo(.2,-.6,.6,-.4,.5,.1);g.bezierCurveTo(.4,.5,-.4,.5,-.5,.1);g.bezierCurveTo(-.55,-.3,-.2,-.3,0,-1*s)},'fire',{flat:1});p.sh(g=>g.ellipse(0,.12,.2,.28,0,0,7),'bolt',{flat:1,lw:.04})};
 // base rampart
 const lights=[];
 if(o.castle){castle()}else{
 const by=31.2;g.fillStyle=t.line;g.fillRect(0,Y(by)-.2*sc,w,.2*sc);g.fillStyle=t.base;g.fillRect(0,Y(by),w,h);
 g.fillStyle=hexA(t.line,.16);for(let y=0;y<8;y++)for(let x=0;x<30;x++)if((x+y)%2)g.fillRect(x*1.6*sc,Y(by+.9+y*.8),1.5*sc,.72*sc);
 for(let x=XMIN;x<XMAX;x+=1.35){if(x>6.9&&x<10.2)continue;g.fillStyle=t.line;g.fillRect(X(x)-.1*sc,Y(by-.55),1.0*sc,1.25*sc);g.fillStyle=t.base;g.fillRect(X(x),Y(by-.45),.8*sc,1.05*sc);g.fillStyle='rgba(255,255,255,.22)';g.fillRect(X(x),Y(by-.45),.8*sc,.22*sc)}
 g.fillStyle=t.line;g.fillRect(X(7),Y(by-.3),4*sc,.95*sc);g.fillStyle=S.c.wood;for(let i=0;i<6;i++)g.fillRect(X(7.15+i*.62),Y(by-.15),.52*sc,.65*sc);
 for(const x of[6.2,11.8]){at(x,by,.8,p=>flame(p,1.2));lights.push([x,by-.2,11,'255,150,50',1])}
 for(const x of[1.2,16.8])at(x,by+1.9,1.1,p=>{p.bar(0,1,0,-.9,.14,'wood');p.poly([[0,-.9],[1.3,-.7],[1,-.3],[1.3,.1],[0,0]],'red',{lw:.12})})}
 fires.forEach(([x,y])=>{at(x,y,.6,p=>flame(p));lights.push([x,y,4.5,'255,110,40',.8])});
 function castle(){const wy=30.4;g.fillStyle=t.line;g.fillRect(0,Y(wy)-.2*sc,w,h);g.fillStyle=t.base;g.fillRect(0,Y(wy),w,3*sc);g.fillStyle=t.floor2;g.fillRect(0,Y(wy+3.2),w,h);
  g.fillStyle='rgba(0,0,0,.35)';g.fillRect(0,Y(wy+3.2),w,.8*sc);g.strokeStyle=hexA(t.line,.35);g.lineWidth=.07*sc;for(let y=0;y<3;y++)for(let x=XMIN;x<XMAX;x+=1.6){g.strokeRect(X(x+(y%2)*.8),Y(wy+.55+y*.8),1.6*sc,.8*sc)}
  for(let x=XMIN;x<XMAX;x+=1.35){if(x>6.9&&x<10.2)continue;g.fillStyle=t.line;g.fillRect(X(x)-.1*sc,Y(wy-.75),1.0*sc,1.3*sc);g.fillStyle=t.base;g.fillRect(X(x),Y(wy-.65),.8*sc,1.1*sc);g.fillStyle='rgba(255,255,255,.22)';g.fillRect(X(x),Y(wy-.65),.8*sc,.22*sc)}
  g.fillStyle=t.line;g.fillRect(X(7),Y(wy-.6),4*sc,3.8*sc);for(let i=0;i<5;i++){g.fillStyle=S.c.wood;g.fillRect(X(7.2+i*.74),Y(wy-.4),.64*sc,3.4*sc)}g.fillStyle=S.c.iron;for(const y of[.3,2])g.fillRect(X(7.2),Y(wy+y),3.6*sc,.35*sc);
  for(const x of[6.3,11.7]){at(x,wy-.2,.75,p=>flame(p,1.2));lights.push([x,wy,10,'255,150,50',1])}
  for(const [x,y,ww,hh,c] of[[.6,34.8,3,2,'rust'],[5.2,35.2,2.6,1.6,'leather'],[10.6,35,3.2,1.8,'rust'],[15,34.8,2.6,2,'leather']]){at(x,y,1,p=>{shadow(ww*.5,hh*.6);p.sh(g=>g.rect(0,-hh/2,ww,hh),c,{flat:1});p.ln(0,0,ww,0,.12);for(let i=.5;i<ww;i+=.6)p.ln(i,-hh/2,i,hh/2,.05)})}}
 // units
 const us=[];const place=(list,y0,y1,cnt,rot,pack)=>{let tries=0,c=0;while(c<cnt&&tries++<9000){const id=list[Math.floor(R()*list.length)],y=y0+(y1-y0)*R(),a=laneAt(L,y);if(o.castle&&0)continue;const r=RAD[id]*UK,x=a[0]+r+.4+R()*(a[1]-a[0]-2*r-.5);if(us.some(u=>Math.hypot(u.x-x,(u.y-y)*1.15)<(u.r+r)*pack))continue;us.push({id,x,y,r,rot:rot+(R()-.5)*.35});c++}};
 (o.fixed||[]).forEach(([id,x,y,rot,k])=>us.push({id,x,y,r:RAD[id]*UK*(k||1),rot:rot||0}));
 (o.groups||[]).forEach(q=>place(...q));
 us.sort((a,b)=>a.y-b.y);us.forEach(u=>unit(g,sty,u.id,X(u.x),Y(u.y),u.r*sc,u.rot,{k:1.1}));
 (o.towers||[]).forEach(([id,x,y,r])=>{const P=new Pen(g,sty);if(!o.castle)at(x,y+.15,(r||1.4)*1.22,p=>{p.circ(0,0,1,t.cliff,{flat:1,lw:.08})});unit(g,sty,id,X(x),Y(y),(r||1.4)*sc,0);if(id=='fire')lights.push([x,y,7,'255,130,40',1]);if(id=='frost')lights.push([x,y,5,'120,190,255',.6]);if(id=='lightning')lights.push([x,y,5,'255,235,120',.6])});
 // fx
 const G=(x,y,r,c,a)=>{if(sty=='paper')return;g.save();g.globalCompositeOperation='lighter';const q=g.createRadialGradient(X(x),Y(y),0,X(x),Y(y),r*sc);q.addColorStop(0,`rgba(${c},${a})`);q.addColorStop(1,`rgba(${c},0)`);g.fillStyle=q;g.fillRect(X(x-r),Y(y-r),2*r*sc,2*r*sc);g.restore()};
 (o.arrows||[]).forEach(([x,y,A])=>at(x,y,.62,p=>{p.bar(0,.9,0,-.7,.1,'wood');p.poly([[-.18,-.7],[0,-1.15],[.18,-.7]],'steel');p.poly([[-.16,.7],[0,.9],[.16,.7],[.16,1.15],[-.16,1.15]],'white',{lw:.08})},A));
 (o.hits||[]).forEach(([x,y,s])=>at(x,y,s||.8,p=>p.sh(g=>{for(let i=0;i<16;i++){const a=i/16*6.283,r=i%2?.38:1+.25*Math.sin(i*5);g[i?'lineTo':'moveTo'](Math.cos(a)*r,Math.sin(a)*r)}g.closePath()},sty=='paper'?'#fff':'bolt',{flat:1,lw:.12})));
 (o.blasts||[]).forEach(([x,y,s,c])=>{const col=c||'fire';at(x,y,s,p=>{p.sh(g=>{for(let i=0;i<9;i++){const a=i/9*6.283;g.moveTo(Math.cos(a)*.75+.42,Math.sin(a)*.75);g.arc(Math.cos(a)*.75,Math.sin(a)*.75,.42,0,7)}},'dark',{flat:1});p.g.fillStyle=p.col(col);p.g.beginPath();p.g.arc(0,0,.85,0,7);p.g.fill();p.g.fillStyle=p.col(col=='ice'?'white':'bolt');p.g.beginPath();p.g.arc(-.05,-.05,.45,0,7);p.g.fill()});lights.push([x,y,s*4,col=='ice'?'130,200,255':'255,150,50',1])});
 (o.zaps||[]).forEach(pts=>{const q=[];for(let i=1;i<pts.length;i++){const a=pts[i-1],b=pts[i];for(let k=0;k<5;k++){const f=k/5;q.push([a[0]+(b[0]-a[0])*f+(k?(R()-.5)*.8:0),a[1]+(b[1]-a[1])*f+(k?(R()-.5)*.8:0)])}}q.push(pts.at(-1));for(const[c,lw]of[[S.ink,.42],[S.c.bolt,.22]]){g.strokeStyle=c;g.lineWidth=lw*sc;g.beginPath();q.forEach((z,i)=>g[i?'lineTo':'moveTo'](X(z[0]),Y(z[1])));g.stroke()}pts.forEach(z=>lights.push([z[0],z[1],2.5,'255,235,130',.8]))});
 // light
 if(t.night){const d=document.createElement('canvas');d.width=w>>2;d.height=h>>2;const q=d.getContext('2d');q.scale(.25,.25);q.fillStyle=`rgba(${t.nc},${t.night})`;q.fillRect(0,0,w,h);q.globalCompositeOperation='destination-out';
  const hole=(x,y,r,a)=>{const z=q.createRadialGradient(X(x),Y(y),0,X(x),Y(y),r*sc);z.addColorStop(0,`rgba(0,0,0,${a})`);z.addColorStop(1,'rgba(0,0,0,0)');q.fillStyle=z;q.fillRect(0,0,w,h)};
  lights.forEach(l=>hole(l[0],l[1],l[2]*1.3,l[4]));hole(9,16,15,.85);g.imageSmoothingEnabled=true;g.drawImage(d,0,0,w,h);lights.forEach(l=>G(l[0],l[1],l[2]*.95,l[3],(l[2]>=10?.2:.3)*l[4]))}
 (o.gold||[]).forEach(([x,y,s])=>{g.font=`700 ${1.15*sc}px ${sty=='mini'?'"Baloo 2"':'"Barlow Semi Condensed"'}, sans-serif`;g.textAlign='center';g.lineWidth=.3*sc;g.strokeStyle=S.ink;g.strokeText(s,X(x),Y(y));g.fillStyle=sty=='paper'?'#fff':S.c.gold;g.fillText(s,X(x),Y(y))});
}
const RAD={militia:.35,archer:.32,spearman:.36,slinger:.32,swordsman:.4,shield:.48,crossbow:.36,berserker:.42,mage:.38,knight:.55,captain:.6,ranger:.55,chaplain:.55,warlord:.75,sharpshooter:.65,sage:.65,champion:.85,stormcaller:.78,oracle:.78,grunt:.4,orc_archer:.36,brute:.62,warboss:1};
const P=Math.PI,TR=['militia','militia','archer','spearman','swordsman','shield','crossbow','mage','slinger','berserker','knight'],OR=['grunt','grunt','grunt','grunt','orc_archer','brute'];
const BATTLE={lane:0,towers:[['fire',2.1,13,1.4],['ballista',16,18.4,1.3],['lightning',15.2,9.6,1.4]],
 fixed:[['champion',8.8,17.2,.1],['stormcaller',11.7,18.6,0],['ranger',5.8,18.8,-.1],['warboss',9.4,8.2,P]],
 groups:[[['swordsman','shield','berserker','knight','spearman'],15.4,17.6,8,0,.95],[TR,19.6,30,58,0,1],[['grunt','brute','grunt'],12.8,14.4,9,P,.95],[OR,-.5,12.4,74,P,.98]],
 arrows:[[7,14.5,.1],[10.4,14,-.1],[8.2,11.4,0],[11.2,11.8,.15],[6.4,12.8,-.2]],hits:[[7.6,15.1,.8],[9.9,15.2,.95],[11.9,15.3,.7],[6,15.4,.6]],blasts:[[7.4,11,1.2]],zaps:[[[15.2,9.2],[12,10.4],[10.6,9.6],[8.8,10.2]]],gold:[[5.6,13.6,'+12'],[12.4,13.2,'+8'],[9,6.4,'+40']]};
const CASTLE={castle:1,lane:3,towers:[['arrow',1.8,31.6,1.15],['spike',4.6,31.6,1.1],['ballista',13.2,31.6,1.2],['cannon',16,31.6,1.25]],fixed:[['captain',7.6,28.4,0],['sage',10.4,28.6,0],['warboss',9,19,P,1.35]],groups:[[['grunt','brute','grunt','grunt','orc_archer'],20.5,26.8,34,P,.86],[OR,-1,18,90,P,.88]],hits:[[7.4,27,.9],[10.5,27.2,.7]],blasts:[[12,23,1.3],[4.8,21,1]],arrows:[[3.4,28,.3],[6,25,.2],[11.4,26,-.2]],gold:[[5.6,24,'+31'],[12.4,20,'+31']]};
