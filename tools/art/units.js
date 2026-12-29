// Top-down unit art. Local space: unit radius = 1, facing up (-y).
const STY={
 ember:{ink:'#0d0f12',lw:.17,shade:.26,hi:.16,
  c:{steel:'#b9c0c9',cloth:'#dfe1e2',skin:'#e6c3a0',wood:'#8a6a4b',gold:'#f0b03a',hair:'#6b4a33',leather:'#77604c',
   brown:'#94785c',green:'#7f9a78',blue:'#7f97b5',red:'#c9574a',purple:'#9a84ad',teal:'#7fb3b1',yellow:'#d8b25c',white:'#eceae4',horse:'#8b8682',
   orc:'#5f9150',orcD:'#46733c',iron:'#5a6069',bone:'#e4ddc8',rust:'#7a4232',dark:'#33383f',stone:'#8d949c',stoneD:'#5e656d',fire:'#ff9b2f',ice:'#a9d3e6',bolt:'#ffe169'}},
 mini:{ink:'#22304a',lw:.13,shade:.2,hi:.34,base:1,
  c:{steel:'#d3deea',cloth:'#4f8fe0',skin:'#ffd2a6',wood:'#b57a45',gold:'#ffc93c',hair:'#8b4f2b',leather:'#a9693c',
   brown:'#c98a4e',green:'#49b265',blue:'#3f86f0',red:'#ee5548',purple:'#a566e0',teal:'#2fc2bd',yellow:'#ffc64a',white:'#ffffff',horse:'#c79a6e',
   orc:'#86c440',orcD:'#5e9e36',iron:'#6c7688',bone:'#fff3d6',rust:'#a8512f',dark:'#4a4460',stone:'#c3ccd6',stoneD:'#8b97a8',fire:'#ff8a1f',ice:'#8fe0ff',bolt:'#fff04d'}},
 paper:{ink:'#23262b',lw:.15,shade:0,hi:0,hatch:1,
  c:{steel:'#f4f4f1',cloth:'#f4f4f1',skin:'#f4f4f1',wood:'#d8d6cf',gold:'#f4f4f1',hair:'#4a4d53',leather:'#c9c8c2',
   brown:'#f4f4f1',green:'#a9b9c9',blue:'#5b82ab',red:'#5b82ab',purple:'#86a1bd',teal:'#a9c2d8',yellow:'#cfdbe6',white:'#ffffff',horse:'#e2e1db',
   orc:'#4b5a45',orcD:'#36432f',iron:'#2e3135',bone:'#f4f4f1',rust:'#b8432f',dark:'#2e3135',stone:'#e9e8e3',stoneD:'#c2c1bb',fire:'#d8573a',ice:'#cfe0ee',bolt:'#5b82ab'}}
};
function hexA(h,a){const n=parseInt(h.slice(1),16);return `rgba(${n>>16},${n>>8&255},${n&255},${a})`}
class Pen{
 constructor(g,sty){this.g=g;this.s=STY[sty];this.sty=sty;this.k=1;this.q=1}   // k, q = thickness of the outlines; q belongs to the towers (TW)
 col(n){return this.s.c[n]||n}
 // path: function that builds path; fill name
 sh(build,fill,o={}){const g=this.g,s=this.s;g.save();g.beginPath();build(g);g.fillStyle=this.col(fill);g.fill();
  if(!o.flat){g.save();g.clip();
   if(s.shade){g.beginPath();const b=o.b||1;g.fillStyle=hexA(s.ink,s.shade);g.rect(-6,o.cy!==undefined?o.cy+b*.22:.12,12,6);g.fill();
     g.beginPath();g.fillStyle=`rgba(255,255,255,${s.hi})`;g.ellipse((o.cx||0)-.22*b,(o.cy||0)-.38*b,.5*b,.28*b,-.3,0,7);g.fill()}
   if(s.hatch&&o.b!==0){g.strokeStyle=hexA(s.ink,.55);g.lineWidth=.055;g.beginPath();const cx=o.cx||0,cy=o.cy||0,b=o.b||1;for(let i=0;i<7;i++){const t=i*.17*b;g.moveTo(cx+b*.15+t,cy+b*1.0);g.lineTo(cx+b*.95+t,cy+b*.02)}g.stroke()}
   g.restore();}
  g.beginPath();build(g);g.lineWidth=(o.lw||s.lw)*this.k*this.q;g.strokeStyle=s.ink;g.lineJoin='round';g.lineCap='round';g.stroke();g.restore()}
 circ(x,y,r,f,o={}){this.sh(g=>g.arc(x,y,r,0,7),f,{cx:x,cy:y,b:r,...o})}
 ell(x,y,a,b,f,o={}){this.sh(g=>g.ellipse(x,y,a,b,0,0,7),f,{cx:x,cy:y,b:Math.min(a,b)*1.2,...o})}
 poly(p,f,o={}){this.sh(g=>{p.forEach((q,i)=>i?g.lineTo(q[0],q[1]):g.moveTo(q[0],q[1]));g.closePath()},f,{b:0,flat:1,...o})}
 // outlined thick line
 bar(x1,y1,x2,y2,w,f){const g=this.g;g.save();g.lineCap='round';g.beginPath();g.moveTo(x1,y1);g.lineTo(x2,y2);g.strokeStyle=this.s.ink;g.lineWidth=w+this.s.lw*1.7*this.k*this.q;g.stroke();g.strokeStyle=this.col(f);g.lineWidth=w;g.stroke();g.restore()}
 arc(x,y,r,a,b,w,f){const g=this.g;g.save();g.lineCap='round';g.beginPath();g.arc(x,y,r,a,b);g.strokeStyle=this.s.ink;g.lineWidth=w+this.s.lw*1.7*this.k*this.q;g.stroke();g.strokeStyle=this.col(f);g.lineWidth=w;g.stroke();g.restore()}
 ln(x1,y1,x2,y2,w,c){const g=this.g;g.save();g.lineCap='round';g.beginPath();g.moveTo(x1,y1);g.lineTo(x2,y2);g.strokeStyle=c?this.col(c):this.s.ink;g.lineWidth=w;g.stroke();g.restore()}
 glow(x,y,r,c,a=.8){if(this.sty=='paper')return;if(this.sty=='mini'){a*=.45;r*=.8}const g=this.g,h=this.col(c);g.save();g.globalCompositeOperation='lighter';const q=g.createRadialGradient(x,y,0,x,y,r);q.addColorStop(0,hexA(h,a*.7));q.addColorStop(1,hexA(h,0));g.fillStyle=q;g.beginPath();g.arc(x,y,r,0,7);g.fill();g.restore()}
}
// ---- weapons (hand at x,y)
// axe head: a crescent with its light cutting edge on side d; axeAt draws the whole axe held from (x,y), tilted
// outward so the edge faces the enemy, also through the swing (Wesley's pick, 2026-12-24). o: f head, e edge, w handle, two = small second edge
const axeHead=(p,x,y,d,s,f='steel',e='#eef3f8')=>{p.sh(g=>{g.moveTo(x,y-.17);g.quadraticCurveTo(x+d*.5*s,y-.2,x+d*.82*s,y-.8*s);g.quadraticCurveTo(x+d*1.32*s,y,x+d*.82*s,y+.86*s);g.quadraticCurveTo(x+d*.5*s,y+.24,x,y+.19);g.closePath()},f,{cx:x+d*s*.5,cy:y,b:s*.8});
 const g=p.g;g.save();g.beginPath();g.moveTo(x+d*.86*s,y-.58*s);g.quadraticCurveTo(x+d*1.16*s,y,x+d*.86*s,y+.64*s);g.lineWidth=.1*Math.max(1,s);g.lineCap='round';g.strokeStyle=p.col(e);g.stroke();g.restore()};
const axeBack=(p,x,y,d)=>p.poly([[x,y-.15],[x+d*.26,y-.12],[x+d*.26,y+.14],[x,y+.17]],'iron',{lw:.11});
const axeAt=(p,x,y,l,s,o={})=>{const g=p.g,d=x<0?-1:1,h=y-l+.24;g.save();g.translate(x,y);g.rotate(d*.8);g.translate(-x,-y);p.bar(x,y+.35,x,y-l-.12,.14,o.w||'wood');if(o.glow)p.glow(x-d*s*.5,h,1,o.glow,1);
 if(o.two)axeHead(p,x,h,d,s*.5,o.f,o.e);else axeBack(p,x,h,d);axeHead(p,x,h,-d,s*1.08,o.f,o.e);g.restore()};
// THE arrow (Wesley, 2026-12-25): the same drawing on every bow and in the air. Points up, from y = -1.12 to 1.02.
// t = look of the archer: green glowing head from 4 on. arrowOn puts it on a bow, with its head at y0 and its tail at y1.
const arrowSh=(p,t=0)=>{if(t>=4)p.glow(0,-.9,.8,'#8dff7a',1);p.bar(0,.85,0,-.7,.1,'wood');for(const d of[-1,1])p.poly([[0,.5],[d*.2,.68],[d*.2,1.02],[0,.86]],'white',{lw:.08});p.poly([[-.2,-.62],[0,-1.12],[.2,-.62]],t==5?'white':t==4?'#8dff7a':'steel',{lw:.12})};
const arrowOn=(p,x,y0,y1,t=0)=>{const k=(y1-y0)/2.14;p.g.save();p.g.translate(x,y0+1.12*k);p.g.scale(k,k);arrowSh(p,t);p.g.restore()};
const W={
 sword(p,x,y,l,w=.2,f='steel'){p.poly([[x-w*.7,y],[x-w*.7,y-l+.25],[x,y-l],[x+w*.7,y-l+.25],[x+w*.7,y]],f);p.ln(x,y-.15,x,y-l+.35,.05);p.bar(x-.3,y,x+.3,y,.13,'gold')},
 spear(p,x,y,l){p.bar(x,y+.9,x,y-l,.12,'wood');p.poly([[x-.2,y-l],[x,y-l-.6],[x+.2,y-l]],'steel')},
 bow(p,x,y,r){p.arc(x,y,r,Math.PI*1.12,Math.PI*1.88,.15,'wood');const a=Math.PI*.12;const d=NOW.pose=='wind'?.55:0,e=d*.6,shot=NOW.pose=='hit';p.ln(x-r*Math.cos(a),y-r*Math.sin(a),x,y+.12+d,.06);p.ln(x+r*Math.cos(a),y-r*Math.sin(a),x,y+.12+d,.06);if(!shot)arrowOn(p,x,y-r-.62+e,y+.24+d)},
 axe(p,x,y,l,s,f){axeAt(p,x,y,l,s,{f})},
 club(p,x,y,l,w){p.bar(x,y+.2,x,y-l*.5,.16,'wood');p.bar(x,y-l*.55,x,y-l,w,'wood')},
 staff(p,x,y,l,c){p.bar(x,y+.9,x,y-l,.13,'wood');p.glow(x,y-l-.25,1.1,c);p.circ(x,y-l-.25,.3,c)},
 xbow(p,x,y,l,s){p.bar(x,y+.4,x,y-l,.2,'wood');p.arc(x,y-l+s*.95,s,Math.PI*1.2,Math.PI*1.8,.14,'steel');if(NOW.pose!='hit')p.poly([[x-.12,y-l-.05],[x,y-l-.4],[x+.12,y-l-.05]],'steel')}
};
// ---- poses: '' standing, 'a' and 'b' the two steps, 'wind' and 'hit' the attack (pull back, strike),
// 'fall' and 'dead' the death (tipping over, stretched out on the ground: head, torso and legs apart).
// KIND = what each arm does in the attack: [left, right, middle].
const KIND={militia:[0,'swing'],archer:[0,0,'draw'],spearman:[0,'thrust'],slinger:[0,'swing'],swordsman:[0,'swing'],shield:['push','push','push'],crossbow:['kick','kick','kick'],
 berserker:['swing','swing'],mage:[0,'raise'],knight:[0,'thrust'],captain:[0,'swing'],ranger:[0,0,'draw'],chaplain:[0,'raise'],warlord:[0,'swing'],sharpshooter:['kick','kick','kick'],
 sage:[0,'raise'],champion:[0,'swing'],stormcaller:[0,'raise'],oracle:['push','push','push'],warden:[0,'raise'],grunt:[0,'swing'],orc_archer:[0,0,'draw'],brute:[0,'swing'],warboss:[0,'swing'],
 goblin:[0,'thrust'],wolf_rider:[0,'thrust'],shield_orc:['push','push','push'],shaman:[0,'raise'],drummer:['beat','beat'],bomber:['push','push','push']};
// Attack moves of everyone with a melee weapon (approved by Wesley, 2026-12-27): held pictures, the game turns and moves
// the body in between (scripts/melee.gd, same order: MOVES there names them). A picture = [right, left, middle arm], each
// [turn, dx, dy, size, length] or 0. They have no feet: the game draws those where they stand (prop `boot`), so nobody slides.
const cut=d=>{const a=q=>d>0?[q,0,0]:[0,q,0];return[a([d*1.8,d*.05,.1]),a([d*.7,0,-.1,1.05]),a([-d*.4,-d*.1,-.32,1.05]),a([-d*1.35,-d*.3,-.2])]};
const push3=(y,s)=>[[0,0,y],[0,0,y],[0,0,y,s]];
const MOVES={slash:cut(1),
 back:[[[-1.5,-.3,-.1],0,0],[[-.6,-.15,-.3,1.05],0,0],[[.35,0,-.3,1.05],0,0],[[1.4,.05,0],0,0]],
 chop:[[[.35,.1,.45,1.3,.6],0,0],[[.1,-.05,-.1,1.35,.8],0,0],[[-.4,-.35,-.42,1.05,1],0,0],[[-.42,-.35,-.34],0,0]],
 thrust:[[[.05,.12,.85],0,0],[[-.05,-.05,-.3],0,0],[[-.12,-.2,-1.2],0,0],[[-.08,-.1,-.6],0,0]],
 push:[push3(.3,.95),push3(-.1,1.05),push3(-.42,1.12),push3(-.2)],
 // the Captain's ability: he bashes with the shield on his arm
 bash:[[0,[.2,.35,-.35,1.25],0],[[.5,.1,.25],[.12,.78,-.95,1.65],0],[0,[.05,.4,-.4,1.25],0]],
 rest:[[0,0,0]]};   // standing, for the end of a blow
// The pictures of a unit in the atlas, after the seven poses. The game mirrors the Berserker's for his left axe.
const MELEE={captain:['slash','thrust','bash'],warlord:['chop'],champion:['slash','back'],militia:['chop'],spearman:['thrust'],swordsman:['slash'],shield:['push'],berserker:['slash'],knight:['thrust']};
const strikes=id=>(MELEE[id]?[...MELEE[id],'rest']:[]).flatMap(m=>MOVES[m].map((_,i)=>m+':'+i));
const NOW={pose:'',id:''};
const moveNow=()=>{const[m,i]=NOW.pose.split(':');return i&&MOVES[m][i]};
// draw fn as part of the left (-1), right (1) arm or in front of the body (0)
const arm=(p,side,fn)=>{const g=p.g,ps=NOW.pose,mv=moveNow();g.save();
 if(mv){const q=mv[side>0?0:side<0?1:2];if(q){const[a,dx=0,dy=0,k=1,len=1]=q,x=side*.72;g.translate(x+dx,.05+dy);g.rotate(a);g.scale(k,k*len);g.translate(-x,-.05)}}
 if(ps=='a'||ps=='b')g.translate(0,(ps=='a'?1:-1)*side*.17);
 if(ps=='fall'){g.translate(side*.3,side?-.3:-.2);g.rotate(side*.55)}
 if(ps=='dead'){if(side){g.translate(side*.95,.55);g.rotate(side*1.25);g.translate(-side*.5,.25)}else{g.translate(-1.05,.1);g.rotate(-.7)}}
 if(ps=='wind')switch((KIND[NOW.id]||[])[side<0?0:side>0?1:2]){
  case'swing':g.translate(side*.5,.25);g.rotate(side*.62);g.translate(-side*.5,0);break;
  case'thrust':g.translate(side*.1,.5);break;
  case'raise':g.translate(side*.12,.32);g.rotate(side*.12);break;
  case'push':g.translate(0,.16);break;
  case'draw':g.translate(0,-.05);break;
  case'kick':g.translate(0,-.14);break;
  case'beat':g.translate(side*.16,-.12);g.rotate(side*.16);break}
 if(ps=='hit')switch((KIND[NOW.id]||[])[side<0?0:side>0?1:2]){
  case'swing':g.translate(side*.5,-.15);g.rotate(-side*.95);g.translate(-side*.5,-.1);break;
  case'thrust':g.translate(-side*.12,-.75);break;
  case'raise':g.translate(-side*.15,-.42);break;
  case'push':g.translate(0,-.42);break;
  case'draw':g.translate(0,-.16);break;
  case'kick':g.translate(0,.24);break;
  case'beat':g.translate(-side*.02,.22);break}
 fn();g.restore()};
for(const k of Object.keys(W)){const f=W[k];W[k]=(p,x,...a)=>arm(p,x>.4?1:x<-.4?-1:0,()=>f(p,x,...a))}
const MOUNT={knight:'dark',wolf_rider:'stoneD'},BARE=['grunt','orc_archer','brute','warboss','goblin','shield_orc','shaman','drummer','bomber'];
// feet under the body: one forward and one back in a step; animals move their legs crosswise
const feet=(p,id)=>{const ps=NOW.pose,boot=BARE.includes(id)?'orcD':'leather';
 if(ps=='dead'&&!MOUNT[id]){for(const s of[-1,1]){p.bar(s*.32,.5,s*(s>0?.62:.4),1.55,.3,boot);p.ell(s*(s>0?.68:.42),1.75,.24,.32,'dark',{flat:1})}return}
 const d=ps=='a'?1:ps=='b'?-1:0;
 if(MOUNT[id]){for(const s of[-1,1])for(const y of[-.6,1.2])ps=='dead'?p.bar(.3,y,1.05,y+s*.16+.1,.22,MOUNT[id]):p.ell(s*(ps=='fall'?.62:.46),y-d*s*(y>0?-1:1)*.34,.19,.36,MOUNT[id],{flat:1});return}
 if(moveNow())return;
 const lunge=ps=='hit'?-.55:ps=='wind'?.3:0,trip=ps=='fall'?.75:0;for(const s of[-1,1])p.ell(s*.42,.1+(d?d*s*.72:s*lunge)+trip,.24,.34,boot,{flat:1})};
// the arm of a body on the ground, from the shoulder to where arm() puts the hand
const limb=(p,x,y,f)=>{if(NOW.pose!='dead'||Math.abs(x)<.56)return;const s=x<0?-1:1,c=Math.cos(1.25),n=Math.sin(1.25),u=x*s-.5,v=y+.25;p.bar(s*.72,.0,s*(.95+u*c-v*n),.55+u*n+v*c,.24,f)};
const hands=(p,f='skin',lx=-.82,ly=-.4,rx=.82,ry=-.4)=>{limb(p,lx,ly,f);limb(p,rx,ry,f);arm(p,Math.abs(lx)>.55?-1:0,()=>p.circ(lx,ly,.23,f,{flat:1}));arm(p,Math.abs(rx)>.55?1:0,()=>p.circ(rx,ry,.23,f,{flat:1}))};
// a body seen from above hides its length; one that falls shows it: the head leaves the torso, the torso gets longer
const LIE={fall:.5,dead:1};
const head=(p,fn)=>{p.g.save();p.g.translate(0,-.92*(LIE[NOW.pose]||0));fn();p.g.restore()};
const chest=(p,a,b,f,y=.12)=>{const l=LIE[NOW.pose]||0;p.ell(0,y+.12*l,a*(1-.14*l),b*(1+.4*l),f)};
const should=(p,f,a=.98,b=.6)=>chest(p,a,b,f);
// a rider ends up beside the animal
const rider=(p,fn)=>{p.g.save();if(NOW.pose=='dead'){p.g.translate(-1.05,.35);p.g.rotate(-.5)}fn();p.g.restore()};
const cape=(p,f,w=1,l=1.5)=>{p.g.save();p.g.rotate(NOW.pose=='a'?.12:NOW.pose=='b'?-.12:0);p.sh(g=>{g.moveTo(-.7*w,0);g.quadraticCurveTo(-1.15*w,l*.7,-.85*w,l);g.quadraticCurveTo(-.4*w,l*.86,0,l*1.04);g.quadraticCurveTo(.4*w,l*.86,.85*w,l);g.quadraticCurveTo(1.15*w,l*.7,.7*w,0);g.closePath()},f,{cy:l*.3,b:l*.8});p.g.restore()};
const hood=(p,f,r=.52)=>p.sh(g=>{g.moveTo(-r,-.1);g.arc(0,-.1,r,Math.PI,0);g.quadraticCurveTo(r,.45,0,.95);g.quadraticCurveTo(-r,.45,-r,-.1)},f,{cy:-.05,b:r});
const plume=(p,f)=>p.sh(g=>{g.moveTo(-.1,-.45);g.quadraticCurveTo(-.34,.4,-.12,1.05);g.lineTo(.12,1.05);g.quadraticCurveTo(.34,.4,.1,-.45);g.closePath()},f,{flat:1});
const helm=(p,f='steel',r=.5)=>{p.circ(0,-.08,r,f);p.ln(0,-.08-r*.85,0,-.08+r*.85,.09)};
const horns=(p,y=-.1,s=1)=>{for(const d of[-1,1])p.sh(g=>{g.moveTo(d*.4*s,y+.16);g.quadraticCurveTo(d*1.0*s,y+.2,d*1.02*s,y-.62*s);g.quadraticCurveTo(d*.72*s,y-.2,d*.36*s,y-.2);g.closePath()},'bone',{flat:1})};
const orcHead=(p,r=.5,f='orc')=>{for(const d of[-1,1])p.poly([[d*r*.7,-.2],[d*(r+.42),-.02],[d*r*.75,.16]],f);p.circ(0,-.1,r,f);for(const d of[-1,1])p.poly([[d*.26,-.1-r*.82],[d*.17,-.1-r*1.35],[d*.06,-.1-r*.9]],'bone',{lw:.09})};
const U={
 militia(p){W.club(p,.85,-.4,1.15,.3);should(p,'brown');hands(p);head(p,()=>{p.circ(0,-.05,.46,'hair')});},
 archer(p){p.bar(-.35,.95,.05,.45,.34,'leather');W.bow(p,0,-.5,1.02);should(p,'green',.9);hands(p,'skin',-.45,-.5,.3,-.35);head(p,()=>{hood(p,'green')});},
 spearman(p){W.spear(p,.88,-.3,1.7);should(p,'brown');hands(p);arm(p,-1,()=>{p.circ(-.78,-.55,.5,'yellow');p.circ(-.78,-.55,.16,'steel',{flat:1})});head(p,()=>{p.circ(0,-.05,.58,'steel');p.circ(0,-.05,.27,'steel',{flat:1})});},
 slinger(p){EV.slinger(p,0)}, // drawn in evo.js, which must be loaded too
 swordsman(p){W.sword(p,.88,-.45,1.5,.2);should(p,'blue');hands(p);arm(p,-1,()=>{p.sh(g=>{g.moveTo(-1.3,-.85);g.lineTo(-.4,-.85);g.quadraticCurveTo(-.4,-.2,-.85,.12);g.quadraticCurveTo(-1.3,-.2,-1.3,-.85)},'blue',{cx:-.85,cy:-.5,b:.5});p.ln(-.85,-.75,-.85,-.05,.1)});head(p,()=>{helm(p)});},
 shield(p){should(p,'steel',1.0,.65);hands(p,'steel',-.75,-.45,.75,-.45);head(p,()=>{helm(p,'steel',.52)});arm(p,0,()=>{p.sh(g=>{g.moveTo(-1.2,-.62);g.quadraticCurveTo(0,-1.35,1.2,-.62);g.lineTo(1.12,-.32);g.quadraticCurveTo(0,-.98,-1.12,-.32);g.closePath()},'blue',{cy:-.8,b:.6});p.circ(0,-.9,.2,'gold',{flat:1})});},
 crossbow(p){W.xbow(p,.35,-.35,1.15,.85);should(p,'purple',.95);hands(p,'skin',-.1,-.75,.45,-.1);head(p,()=>{p.circ(-.05,.02,.5,'purple');p.sh(g=>{g.moveTo(-.4,.1);g.quadraticCurveTo(-.9,.5,-.75,1);g.quadraticCurveTo(-.4,.7,-.2,.25);g.closePath()},'white',{flat:1})});},
 berserker(p){W.axe(p,.95,-.35,.95,.62);W.axe(p,-.95,-.35,.95,.62);chest(p,1.05,.6,'skin');p.ln(-.6,-.1,-.35,.4,.12,'red');p.ln(.6,-.1,.35,.4,.12,'red');hands(p,'skin',-.95,-.35,.95,-.35);head(p,()=>{p.sh(g=>{g.moveTo(-.46,-.1);g.arc(0,-.1,.46,Math.PI,0);g.lineTo(.3,.75);g.lineTo(0,.5);g.lineTo(-.3,.75);g.closePath()},'red',{b:.4})});},
 mage(p){W.staff(p,.95,-.3,1.05,'blue');p.circ(0,.15,.88,'blue');hands(p);head(p,()=>{p.circ(0,-.05,.72,'blue');p.sh(g=>{g.moveTo(-.36,-.1);g.arc(0,-.1,.36,Math.PI,0);g.quadraticCurveTo(.3,.4,.12,.85);g.quadraticCurveTo(-.2,.4,-.36,-.1)},'blue',{b:.4});p.circ(0,-.12,.1,'gold',{flat:1,lw:.07})});},
 knight(p){arm(p,1,()=>{p.bar(.62,.7,.62,-2.3,.15,'white');p.poly([[.45,-2.2],[.62,-2.7],[.79,-2.2]],'steel')});p.sh(g=>{g.moveTo(-.1,1.5);g.quadraticCurveTo(-.4,2,.1,2.2);g.quadraticCurveTo(.3,1.9,.1,1.5)},'hair',{flat:1});p.ell(0,.35,.62,1.25,'horse');p.sh(g=>{g.moveTo(-.3,-.8);g.quadraticCurveTo(-.36,-1.7,0,-1.85);g.quadraticCurveTo(.36,-1.7,.3,-.8);g.closePath()},'horse',{cy:-1.3,b:.4});p.ln(0,-1.5,0,-.75,.16,'hair');p.sh(g=>g.rect(-.74,.1,1.48,.95),'yellow',{cy:.4,b:.7});rider(p,()=>{chest(p,.78,.45,'steel',.2);hands(p,'steel',-.6,-.2,.62,-.2);head(p,()=>{helm(p,'steel',.44);plume(p,'red')})})},
 captain(p){cape(p,'red');W.sword(p,.95,-.4,1.7,.24);should(p,'steel');p.circ(-.85,.02,.32,'gold');p.circ(.85,.02,.32,'gold');hands(p,'steel');shieldE(p,-.92,-.5,1.1,'red',0);head(p,()=>{helm(p,'steel',.52);plume(p,'red')});},
 ranger(p){cape(p,'green',1.05,1.55);W.bow(p,0,-.55,1.3);should(p,'leather',.95);hands(p,'skin',-.5,-.6,.3,-.4);head(p,()=>{hood(p,'green',.56);p.sh(g=>{g.moveTo(.2,.1);g.quadraticCurveTo(.7,.3,.8,.95);g.quadraticCurveTo(.4,.7,.2,.1)},'red',{flat:1})});},
 chaplain(p){cape(p,'white',1,1.3);arm(p,1,()=>{p.bar(.95,.6,.95,-1.3,.15,'gold');p.bar(.62,-.95,1.28,-.95,.15,'gold')});should(p,'white');hands(p);p.circ(-.85,-.5,.33,'rust',{flat:1});head(p,()=>{p.glow(0,-.05,1.3,'gold',.5);p.circ(0,-.05,.44,'hair');p.circ(0,-.05,.2,'skin',{flat:1,lw:.07});p.arc(0,-.05,.7,0,7,.12,'gold')});},
 warlord(p){cape(p,'leather',1.15,1.4);W.axe(p,1.0,-.35,1.35,.85);chest(p,1.15,.68,'steel');p.circ(-.9,.02,.42,'rust');p.circ(.9,.02,.42,'rust');hands(p,'leather',-.95,-.45,1.0,-.45);head(p,()=>{p.circ(0,-.08,.52,'iron');horns(p)});},
 sharpshooter(p){cape(p,'leather',.95,1.35);arm(p,0,()=>{p.bar(.4,.2,.4,-.75,.28,'wood');p.bar(.4,-.8,.4,-2.0,.16,'iron');if(NOW.pose=='hit'){p.glow(.4,-2.35,.9,'fire',1);p.circ(.4,-2.3,.2,'bolt',{flat:1,lw:.07})}});should(p,'brown');hands(p,'leather',.1,-.95,.5,-.1);head(p,()=>{p.circ(0,0,.86,'leather');p.circ(0,-.02,.42,'leather');p.arc(0,-.02,.42,0,7,.09,'red')});},
 sage(p){cape(p,'purple',1.1,1.35);W.staff(p,1,-.3,1.25,'purple');p.circ(0,.15,.9,'purple');hands(p);arm(p,-1,()=>{p.poly([[-1.25,-.95],[-.75,-.8],[-.25,-.95],[-.25,-.35],[-.75,-.2],[-1.25,-.35]],'white');p.ln(-.75,-.8,-.75,-.2,.07)});head(p,()=>{hood(p,'purple',.55);p.circ(0,-.15,.14,'gold',{flat:1,lw:.07})});},
 champion(p){cape(p,'yellow',1.2,1.65);W.sword(p,1.0,-.4,2.1,.34);chest(p,1.12,.68,'gold');p.circ(-.92,.02,.44,'white');p.circ(.92,.02,.44,'white');hands(p,'gold',-.9,-.5,1,-.45);head(p,()=>{p.circ(0,-.08,.5,'steel');p.sh(g=>{for(let i=0;i<14;i++){const a=i/14*6.283,r=i%2?.4:.68;g[i?'lineTo':'moveTo'](Math.cos(a)*r,-.08+Math.sin(a)*r)}g.closePath()},'gold',{b:.6});p.circ(0,-.08,.26,'red',{flat:1,lw:.09})});},
 stormcaller(p){cape(p,'blue',1.15,1.5);arm(p,1,()=>{p.bar(.98,.8,.98,-1.1,.14,'wood');coil(p,.98,-1.25,.72)});should(p,'steel');hands(p);p.circ(-.85,-.5,.22,'bolt',{flat:1});p.glow(-.85,-.5,.8,'bolt');head(p,()=>{p.circ(0,-.08,.5,'steel');for(const d of[-1,1])p.poly([[d*.35,-.4],[d*1.0,-.15],[d*.9,.2],[d*.42,.15]],'white')});},
 oracle(p){cape(p,'teal',1.15,1.5);p.circ(0,.15,.88,'teal');hands(p,'skin',-.6,-.6,.6,-.6);arm(p,0,()=>{p.glow(0,-1.15,1.2,'teal');p.poly([[0,-1.65],[.3,-1.15],[0,-.7],[-.3,-1.15]],'ice')});for(const a of[.35,2.8]){p.poly([[Math.cos(a)*1.4,Math.sin(a)*1.4-.28],[Math.cos(a)*1.4+.18,Math.sin(a)*1.4],[Math.cos(a)*1.4,Math.sin(a)*1.4+.28],[Math.cos(a)*1.4-.18,Math.sin(a)*1.4]],'ice')}head(p,()=>{hood(p,'white',.52);p.arc(0,-.1,.36,3.3,6.1,.1,'gold')});},
 warden(p){cape(p,'purple',1.15,1.45);arm(p,1,()=>{p.bar(.98,.85,.98,-2.0,.15,'wood');p.poly([[.98,-2.0],[2.0,-1.82],[1.7,-1.45],[2.0,-1.08],[.98,-1.2]],'blue')});should(p,'steel');hands(p,'steel');head(p,()=>{helm(p,'steel',.52);plume(p,'blue')});},
 grunt(p){W.club(p,.9,-.4,1.2,.38);chest(p,1.05,.62,'orc');p.ell(0,.25,.6,.42,'rust');hands(p,'orc');head(p,()=>{orcHead(p)});},
 orc_archer(p){W.bow(p,0,-.5,1.05);chest(p,.92,.56,'orc');p.bar(-.4,.7,.35,-.05,.16,'leather');hands(p,'orc',-.45,-.5,.3,-.35);head(p,()=>{orcHead(p,.46);p.arc(0,-.1,.32,0,7,.14,'rust')});},
 brute(p){arm(p,1,()=>{p.bar(1.0,.2,1.0,-1.2,.2,'wood');p.sh(g=>g.rect(.5,-1.75,1.0,.7),'iron',{cx:1,cy:-1.4,b:.5})});chest(p,1.2,.78,'orcD');p.circ(-.95,-.02,.46,'iron');p.poly([[-1.1,-.3],[-1.25,-.8],[-.85,-.4]],'bone',{lw:.1});hands(p,'orcD',-.9,-.6,1,-.5);head(p,()=>{orcHead(p,.46,'orcD')});},
 warboss(p){cape(p,'rust',1.2,1.45);W.axe(p,1.12,-.35,1.3,1.05,'iron');chest(p,1.22,.78,'orcD');for(const d of[-1,1]){for(const k of[-.35,0,.35])p.poly([[d*(.95+k)-.13,-.25],[d*(.98+k*1.6),-.75],[d*(.95+k)+.13,-.25]],'bone',{lw:.09});p.circ(d*.95,.02,.48,'iron')}hands(p,'orcD',-.85,-.62,1.12,-.45);head(p,()=>{orcHead(p,.5,'orcD');p.circ(0,-.05,.42,'iron');horns(p,-.05,1.05);p.circ(0,-.05,.14,'fire',{flat:1,lw:.08});p.glow(0,-.05,.6,'fire')});},
 goblin(p){arm(p,1,()=>{p.bar(.72,-.25,.72,-.75,.13,'wood');p.poly([[.55,-.75],[.72,-1.45],[.89,-.75]],'steel')});chest(p,.8,.5,'leather',.14);hands(p,'orc',-.68,-.42,.7,-.38);head(p,()=>{for(const d of[-1,1])p.poly([[d*.3,-.3],[d*1.2,-.42],[d*.42,.14]],'orc');p.circ(0,-.08,.5,'orc');p.sh(g=>{g.moveTo(-.46,-.02);g.arc(0,-.05,.46,Math.PI,0);g.quadraticCurveTo(0,.12,-.46,-.02)},'rust',{flat:1})});},
 wolf_rider(p){p.sh(g=>{g.moveTo(-.14,1.35);g.quadraticCurveTo(-.5,2.1,.05,2.35);g.quadraticCurveTo(.32,1.9,.14,1.35)},'stoneD',{flat:1});p.ell(0,.35,.56,1.2,'stoneD');for(const d of[-1,1])p.poly([[d*.12,-1.25],[d*.46,-1.62],[d*.44,-.95]],'stoneD');p.sh(g=>{g.moveTo(-.42,-.95);g.quadraticCurveTo(-.36,-1.6,-.14,-2.0);g.quadraticCurveTo(0,-2.12,.14,-2.0);g.quadraticCurveTo(.36,-1.6,.42,-.95);g.quadraticCurveTo(0,-.6,-.42,-.95)},'stone',{cy:-1.3,b:.5});p.circ(0,-1.98,.1,'dark',{flat:1,lw:.06});W.spear(p,.86,-.1,1.5);rider(p,()=>{chest(p,.86,.52,'rust',.2);hands(p,'orc',-.62,-.4,.84,-.3);head(p,()=>orcHead(p,.44))})},
 shield_orc(p){chest(p,1.08,.66,'orcD',.2);p.circ(-.92,.1,.36,'iron');p.circ(.92,.1,.36,'iron');head(p,()=>{orcHead(p,.46,'orcD')});arm(p,0,()=>{p.sh(g=>{g.moveTo(-1.32,-.5);g.quadraticCurveTo(0,-1.6,1.32,-.5);g.lineTo(1.2,-.12);g.quadraticCurveTo(0,-1.12,-1.2,-.12);g.closePath()},'wood',{cy:-.8,b:.6});for(const x of[-.72,0,.72])p.poly([[x-.15,-.98+Math.abs(x)*.25],[x,-1.5+Math.abs(x)*.3],[x+.15,-.98+Math.abs(x)*.25]],'bone',{lw:.09});for(const x of[-.72,.72])p.circ(x,-.62,.1,'iron',{flat:1,lw:.07})});},
 shaman(p){cape(p,'teal',1,1.25);arm(p,1,()=>{p.bar(.98,.8,.98,-1.05,.14,'wood');p.glow(.98,-1.35,1.3,'#7dff6a');p.circ(.98,-1.35,.34,'bone');for(const d of[-1,1])p.circ(.98+d*.12,-1.38,.07,'dark',{flat:1,lw:.03})});should(p,'purple',.95);hands(p,'orc',-.8,-.45,.96,-.35);head(p,()=>{orcHead(p,.46);for(const a of[-.55,0,.55])p.poly([[Math.sin(a)*.3-.1,.12],[Math.sin(a)*1.05,.95-Math.abs(a)*.3],[Math.sin(a)*.3+.12,.1]],a?'red':'yellow',{lw:.09});p.circ(0,-.12,.2,'bone',{flat:1})});},
 drummer(p){chest(p,1.05,.62,'orc',.25);p.ln(-.75,.55,.7,-.35,.2,'leather');head(p,()=>{orcHead(p,.46)});arm(p,0,()=>{p.g.translate(0,-.98);p.ell(0,.12,.86,.62,'rust');p.ell(0,-.04,.72,.5,'bone');p.ell(0,-.04,.24,.17,'red',{flat:1,lw:.07})});for(const d of[-1,1]){limb(p,d*.98,-.3,'orc');arm(p,d,()=>{p.bar(d*.95,-.35,d*.34,-1.3,.13,'wood');p.circ(d*.34,-1.3,.16,'bone',{flat:1});p.circ(d*.98,-.3,.24,'orc',{flat:1})})}},
 bomber(p){chest(p,.82,.52,'leather',.2);head(p,()=>{for(const d of[-1,1])p.poly([[d*.3,-.1],[d*1.12,-.18],[d*.42,.32]],'orc');p.circ(0,.12,.48,'orc');p.arc(0,.12,.3,0,7,.12,'leather')});arm(p,0,()=>{p.circ(0,-.92,.62,'dark');p.bar(.2,-1.45,.42,-1.72,.12,'bone');p.glow(.46,-1.8,1,'fire',1);p.circ(.46,-1.8,.15,'bolt',{flat:1,lw:.07})});hands(p,'orc',-.6,-.62,.6,-.62)}
};
// towers: radius 1, slight wall height drawn below
const drum=(p,r,h,f,fd)=>{p.sh(g=>{g.arc(0,0,r,0,Math.PI);g.lineTo(-r,h*0);g.moveTo(-r,0);g.lineTo(-r,h);g.arc(0,h,r,Math.PI,0,true);g.lineTo(r,0);g.closePath()},fd,{flat:1});p.circ(0,0,r,f)};
const box=(p,r,h,f,fd)=>{p.sh(g=>g.rect(-r,-r,2*r,2*r+h),fd,{flat:1});p.sh(g=>g.rect(-r,-r,2*r,2*r),f,{b:0,flat:1})};
const cren=(p,r,n,f)=>{for(let i=0;i<n;i++){const a=(i+.5)/n*6.283;p.g.save();p.g.rotate(a);p.sh(g=>g.rect(r-.2,-.15,.3,.3),f,{flat:1,lw:.08});p.g.restore()}};
const crenB=(p,r,f)=>{for(const x of[-1,0,1])for(const y of[-1,0,1])if(x||y)p.sh(g=>g.rect(x*r-.16,y*r-.16,.32,.32),f,{flat:1,lw:.08})};
const T={};
// Towers in two layers: `base` stays put, `top` turns to the target. Poses like the units:
// '' at rest, 'a' and 'b' the idle movement, 'wind' and 'hit' the attack (load, fire).
const pose=(o)=>o[NOW.pose]??o[''];
const flameSh=(p,h,w,lean=0)=>{p.sh(g=>{g.moveTo(lean,-h);g.bezierCurveTo(lean*.5+.2*w,-h*.57,.6*w,-h*.38,.5*w,.05);g.bezierCurveTo(.4*w,.5,-.4*w,.5,-.5*w,.05);g.bezierCurveTo(-.55*w,-h*.29,-.25*w,-h*.29,lean*.3-.25*w,-h*.62);g.bezierCurveTo(-.1*w,-h*.48,lean*.5,-h*.67,lean,-h)},'fire',{flat:1});
 const q=h*.48;p.sh(g=>{g.moveTo(lean*.4,-q);g.bezierCurveTo(.3*w,-q*.2,.3*w,.25,0,.27);g.bezierCurveTo(-.3*w,.25,-.2*w,-q*.2,lean*.4,-q)},'bolt',{flat:1,lw:.05})};
const spark=(p,x,y,r,a)=>{p.g.save();p.g.translate(x,y);p.g.rotate(a);p.g.scale(r,r);p.poly([[.1,-1],[-.45,.1],[-.05,.05],[-.12,1],[.45,-.15],[.05,-.12]],'bolt',{lw:.2});p.g.restore()};
const zig=(p,x,y,a,l,w=.07)=>{const g=p.g;g.save();g.translate(x,y);g.rotate(a);g.lineJoin=g.lineCap='round';for(const[c,q]of[[p.s.ink,w+.13],[p.col('bolt'),w]]){g.beginPath();g.moveTo(0,0);g.lineTo(.13,-l*.35);g.lineTo(-.1,-l*.6);g.lineTo(.04,-l);g.strokeStyle=c;g.lineWidth=q;g.stroke()}g.restore()};
// k = size; the ball sits at (x, y - 0.62k)
const coil=(p,x,y,k)=>{const s=NOW.pose,hot=s=='hit'?2:s=='wind'?1:0,g=p.g;g.save();g.translate(x,y);g.scale(k,k);
 for(let i=0;i<4;i++)p.ell(0,.24-i*.2,.62-i*.08,.4-i*.045,'#d08a4e',{lw:.09,flat:1});
 p.glow(0,-.62,[.8,1.5,2.3][hot],'bolt',[.35,.9,1][hot]);
 const z={a:[[.9,.42]],b:[[-1.1,.42]],wind:[[.7,.5],[-.8,.5],[2.3,.4],[-2.2,.4]],hit:[[.4,.75],[-.5,.75],[1.5,.7],[-1.6,.7],[2.6,.55],[-2.6,.55]]}[s]||[];
 for(const[a,l]of z)zig(p,Math.sin(a)*.32,-.62-Math.cos(a)*.32,a,l);
 p.circ(0,-.62,hot==2?.44:.38,['steel','bolt','#fff6c9'][hot]);g.restore()};
// THE fire of the game (Wesley, 2026-12-27): soft, seen from above like the units. Puffs leave the hot middle in uneven
// directions, curl, thin out and cool from white to red. ph = 0..1 is one loop; its body has a radius of about 1.
const softFire=(g,ph,q=.1)=>{const N=64,TA=Math.PI*2,rn=i=>{const v=Math.sin(i*127.1+311.7+q*57)*43758.5453;return v-Math.floor(v)},A=[];
 for(let i=0;i<N;i++){const k=(ph+i/N+rn(i)*.2)%1,curl=(rn(i+130)-.5)*2.4,d=.1+(.5+.55*rn(i+90))*k**.8,b=rn(i+50)*TA+curl*k;
  A.push([k,Math.cos(b)*d+.16*k-.04,Math.sin(b)*d-.2*k+.05,(.4-.29*k)*(.7+.55*rn(i+170)),b+curl*.5])}
 const lay=(rk,c,a,lim,pull)=>{for(const[k,x,y,r,b]of A){if(k>lim)continue;const R=r*rk,al=a*Math.min(1,(lim-k)*3);g.save();g.translate(x*pull,y*pull);g.rotate(b);g.scale(1+.4*k,1-.15*k);
  const z=g.createRadialGradient(0,0,0,0,0,R);z.addColorStop(0,`rgba(${c},${al})`);z.addColorStop(.55,`rgba(${c},${al*.75})`);z.addColorStop(1,`rgba(${c},0)`);g.fillStyle=z;g.beginPath();g.arc(0,0,R,0,7);g.fill();g.restore()}};
 lay(1.45,'196,52,18',.55,1,1);lay(1.08,'255,122,28',.85,.82,.92);lay(.8,'255,196,64',.9,.55,.8);lay(.55,'255,246,200',.95,.34,.65);
 for(let i=0;i<6;i++){const k=(ph+i/6+rn(i+7)*.15)%1,a=rn(i+210)*TA+k*.8,d=.45+k*1.05;g.globalAlpha=Math.min(1,2*(1-k));g.fillStyle=i%2?'#ffd04a':'#ff9f2b';g.beginPath();g.arc(Math.cos(a)*d+.2*k,Math.sin(a)*d-.3*k,.055*(1.2-k*.6),0,7);g.fill()}
 g.globalAlpha=1};
let LIVE=false; // true while the tower layers are baked: the game draws the moving fire itself (scripts/fire.gd)
const TT={
 arrow:{turn:1,base(p){box(p,.78,.45,'wood','leather');for(const x of[-.4,0,.4])p.ln(x,-.7,x,.7,.05);crenB(p,.78,'wood')},
  top(p){p.k=1.25;p.g.save();p.g.scale(.62,.62);U.archer(p);p.g.restore();p.k=1}},
 // the spikes fly off all around ('hit' = bare post) and new ones grow ('wind' = short)
 spike:{turn:0,base(p){p.circ(0,0,.78,'leather')},
  top(p){const s=NOW.pose,R=pose({'':1.2,wind:.96}),I=pose({'':.55,wind:.66}),A=pose({'':0,a:.08,b:-.08});p.g.save();p.g.rotate(A);
   if(s=='hit')for(let i=0;i<10;i++){const a=i/10*6.283+.314;p.circ(Math.cos(a)*.66,Math.sin(a)*.66,.09,'dark',{flat:1,lw:.07})}
   else p.sh(g=>{for(let i=0;i<20;i++){const a=i/20*6.283,r=i%2?R:I;g[i?'lineTo':'moveTo'](Math.cos(a)*r,Math.sin(a)*r)}g.closePath()},'steel',{b:1});
   p.circ(0,0,.52,'wood');p.circ(0,0,.2,'iron');p.g.restore()}},
 drum:{turn:0,base(p){drum(p,.9,.35,'rust','leather')},
  top(p){const s=NOW.pose,q=s=='a'||s=='b'||s=='hit';p.circ(0,0,.7,'bone');p.circ(0,0,.2,'rust',{flat:1});if(q){const g=p.g;g.strokeStyle=p.col('rust');g.lineWidth=.07;for(const r of[.36,.53]){g.beginPath();g.arc(0,0,r,0,7);g.stroke()}}
   const st=(d,down)=>down?(p.bar(d*.85,.7,d*.22,.02,.13,'wood'),p.circ(d*.2,0,.17,'white',{flat:1})):(p.bar(d*1.15,.55,d*.78,-.5,.13,'wood'),p.circ(d*.77,-.54,.17,'white',{flat:1}));
   st(-1,s=='a'||s=='hit'||!s);st(1,s=='b'||s=='hit')}},
 ballista:{turn:1,base(p){box(p,.8,.4,'stone','stoneD');crenB(p,.8,'stone')},
  top(p){const s=NOW.pose,k=s=='hit'?.22:0,y=s=='wind'?.55:s=='hit'?-.42:.15;p.g.save();p.g.translate(0,k);p.bar(0,.75,0,-.95,.24,'wood');const b=s=='wind'?.16:s=='hit'?-.1:0;
   for(const d of[-1,1]){p.g.save();p.g.beginPath();const pa=()=>{p.g.beginPath();p.g.moveTo(d*.1,-.82);p.g.quadraticCurveTo(d*.7,-.95+b*.4,d*(1.02-Math.abs(b)*.4),-.4+b)};p.g.lineCap='round';pa();p.g.strokeStyle=p.s.ink;p.g.lineWidth=.46;p.g.stroke();pa();p.g.strokeStyle=p.col('steel');p.g.lineWidth=.17;p.g.stroke();p.g.restore();p.ln(d*(1.02-Math.abs(b)*.4),-.4+b,0,y,.07,'white')}
   if(s!='hit'){p.bar(0,y,0,-1.05+(s=='wind'?.3:0),.12,'iron');const t=-1.05+(s=='wind'?.3:0);p.poly([[-.2,t],[0,t-.42],[.2,t]],'steel',{lw:.12})}
   p.circ(0,.42,.2,'iron');p.g.restore()}},
 catapult:{turn:1,up:1,base(p){ET.catapult.base(p,0)},top(p){ET.catapult.top(p,0)}},   // drawn in evo_towers.js, like fire
 // the three outer shards are thrown ('hit' = gone) and grow back ('wind' = small)
 frost:{turn:0,base(p){drum(p,.85,.4,'stone','stoneD');cren(p,.8,8,'stone')},
  top(p){const s=NOW.pose,k=pose({'':1,a:1.06,b:.96,wind:.92,hit:1.2}),A=pose({'':0,a:.12,b:-.12,wind:-.1}),q=pose({'':1,wind:.6,hit:0});p.glow(0,0,pose({'':1.6,a:1.8,b:1.5,hit:2.4}),'ice',s=='hit'?1:.8);
   if(q){p.g.save();p.g.rotate(A);for(const a of[0,2.094,4.189]){p.g.save();p.g.rotate(a+.52);p.g.translate(0,-.68);p.g.scale(q,q);p.poly([[0,-.55],[.24,.05],[0,.36],[-.24,.05]],'ice',{lw:.13});p.g.restore()}p.g.restore()}
   p.g.save();p.g.scale(k,k);p.poly([[0,-.95],[.42,-.1],[0,.6],[-.42,-.1]],'ice');p.ln(0,-.85,0,.5,.06);p.g.restore()}},
 cannon:{turn:1,base(p){drum(p,.92,.4,'stone','stoneD');cren(p,.88,10,'stone')},
  top(p){const s=NOW.pose;p.g.save();p.g.translate(0,s=='hit'?.36:s=='wind'?.06:0);if(s=='hit'){p.glow(0,-1.5,1.3,'fire',1);p.sh(g=>{for(let i=0;i<14;i++){const a=i/14*6.283,r=i%2?.24:.5;g[i?'lineTo':'moveTo'](Math.cos(a)*r,-1.62+Math.sin(a)*r)}g.closePath()},'bolt',{flat:1,lw:.09})}
   p.sh(g=>{g.moveTo(-.34,.45);g.lineTo(-.24,-1.15);g.lineTo(.24,-1.15);g.lineTo(.34,.45);g.arc(0,.45,.34,0,Math.PI)},'iron',{cy:-.2,b:.6});p.poly([[-.34,-.98],[-.34,-1.24],[.34,-1.24],[.34,-.98]],'iron',{lw:.14});p.bar(-.32,.2,.32,.2,.1,'gold');
   if(s=='wind'){p.bar(0,.55,.16,.85,.07,'bone');p.glow(.2,.95,.7,'fire',1);p.circ(.2,.92,.14,'bolt',{flat:1,lw:.06})}p.g.restore()}},
 fire:{turn:1,up:1,base(p){ET.fire.base(p,0)},top(p){ET.fire.top(p,0)}},
 // Tesla coil: copper rings with a metal ball on top; the ball turns yellow, then the lightning leaves it
 lightning:{turn:0,base(p){drum(p,.88,.4,'stone','stoneD');cren(p,.84,8,'stone')},
  top(p){p.circ(0,.05,.6,'dark');coil(p,0,0,1)}}
};
// one still picture of a tower: its base with the top at rest
for(const id in TT)T[id]=p=>{TT[id].base(p);topOf(p,id,'')};
function topOf(p,id,s){NOW.pose=s;NOW.id=id=='arrow'?'archer':id;TT[id].top(p);NOW.pose=''}
// Outlines (Wesley's pick, 2026-12-29): the same thickness for every unit of a kind, not thicker on the bigger ones: 0.08 S for troops and
// orcs, 0.10 for heroes and the brute, 0.12 (like the towers) for the warboss. UQ = that / (.17 * its drawn radius: data/unit_sizes.json,
// heroes as big as on the main lane), so a new size there needs a new number here.
const UQ={archer:.99,slinger:.96,crossbow:.95,mage:.97,militia:.89,spearman:.97,swordsman:.94,shield:.9,berserker:.99,knight:.92,captain:.78,ranger:.81,chaplain:.75,warlord:.76,sharpshooter:.68,sage:.74,champion:.73,stormcaller:.68,oracle:.68,warden:.69,goblin:1.18,bomber:1.05,orc_archer:.96,grunt:.94,shaman:.94,drummer:.9,shield_orc:.86,wolf_rider:.91,brute:.9,warboss:.78};
function unit(g,sty,id,x,y,r,rot=0,o={}){const p=new Pen(g,sty),s=STY[sty];g.save();g.translate(x,y);g.scale(r,r);
 if(o.k)p.k=o.k;if(UQ[id]){p.k=1;p.q=UQ[id]}
 if(sty=='paper'){}else{g.fillStyle=hexA(s.ink,sty=='mini'?.28:.45);g.beginPath();g.ellipse(.14,.42,1.12,.82,0,0,7);g.fill()}
 if(s.base&&!T[id]&&!o.nobase){const orc=['grunt','orc_archer','brute','warboss','goblin','wolf_rider','shield_orc','shaman','drummer','bomber'].includes(id);const b=orc?'#4c5a38':'#2f62b8';g.fillStyle=s.ink;g.beginPath();g.arc(0,.18,1.14,0,7);g.fill();g.fillStyle=b;g.beginPath();g.arc(0,.1,1.05,0,7);g.fill();g.fillStyle=orc?'#6f8250':'#4b83dc';g.beginPath();g.arc(0,.1,.88,0,7);g.fill()}
 g.rotate(rot);if(U[id]){NOW.pose=o.pose||'';NOW.id=id;feet(p,id);U[id](p);NOW.pose=''}else T[id](p);g.restore()}
// ---- the two standing drummers of Castle Siege (the walking one is U.drummer): drawn for the side they face, down to the
// castle, and never turned, so light and drum sit right (Wesley, 2026-12-28). q = 'wind' sticks up, 'hit' sticks on the skin
const warDrum=(p,x,y,a,b,h,o={})=>{const g=p.g;p.sh(g=>{g.moveTo(x-a,y);g.lineTo(x-a*.94,y+h);g.ellipse(x,y+h,a*.94,b,0,Math.PI,0,true);g.lineTo(x+a,y);g.closePath()},'rust',{cy:y+h*.55,b:.5});
 g.save();g.lineJoin='round';g.strokeStyle='#e4ddc8';g.lineWidth=.07;g.beginPath();const n=o.n||5;for(let i=0;i<=n*2;i++){const t=Math.PI*(1-(i+.0)/(n*2)),X=x+a*.93*Math.cos(t),s=b*Math.sin(t);g[i?'lineTo':'moveTo'](X,y+s+(i%2?h*.86:h*.2))}g.stroke();g.restore();
 p.ell(x,y,a,b,'bone');p.ell(x,y+.01,a*.34,b*.34,'red',{flat:1,lw:.07})};
const stick=(p,d,hx,hy,tx,ty,skin='orc')=>{p.bar(d*hx,hy,d*tx,ty,.13,'wood');p.circ(d*tx,ty,.16,'bone',{flat:1});p.circ(d*hx,hy,.24,skin,{flat:1})};
const drummerBig=(p,q)=>{const w=q=='wind',h=q=='hit';p.ell(0,-.2,1.05,.58,'orc');p.ln(-.72,-.5,.62,.17,.2,'leather');
  warDrum(p,0,1.0,1.04,.62,.6,{n:6});for(const d of[-1,1])p.poly([[d*.32,-.3],[d*.92,-.24],[d*.35,.08]],'orc');p.circ(0,-.1,.48,'orc');for(const d of[-1,1])p.poly([[d*.32,.24],[d*.21,.6],[d*.08,.32]],'bone',{lw:.09});
  for(const d of[-1,1])stick(p,d,w?1.18:1.02,w?-.12:.2,w?.88:.36,w?.62:h?1.1:.98)}
