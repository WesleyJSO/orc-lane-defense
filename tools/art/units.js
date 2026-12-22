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
 constructor(g,sty){this.g=g;this.s=STY[sty];this.sty=sty;this.k=1}
 col(n){return this.s.c[n]||n}
 // path: function that builds path; fill name
 sh(build,fill,o={}){const g=this.g,s=this.s;g.save();g.beginPath();build(g);g.fillStyle=this.col(fill);g.fill();
  if(!o.flat){g.save();g.clip();
   if(s.shade){g.beginPath();const b=o.b||1;g.fillStyle=hexA(s.ink,s.shade);g.rect(-6,o.cy!==undefined?o.cy+b*.22:.12,12,6);g.fill();
     g.beginPath();g.fillStyle=`rgba(255,255,255,${s.hi})`;g.ellipse((o.cx||0)-.22*b,(o.cy||0)-.38*b,.5*b,.28*b,-.3,0,7);g.fill()}
   if(s.hatch&&o.b!==0){g.strokeStyle=hexA(s.ink,.55);g.lineWidth=.055;g.beginPath();const cx=o.cx||0,cy=o.cy||0,b=o.b||1;for(let i=0;i<7;i++){const t=i*.17*b;g.moveTo(cx+b*.15+t,cy+b*1.0);g.lineTo(cx+b*.95+t,cy+b*.02)}g.stroke()}
   g.restore();}
  g.beginPath();build(g);g.lineWidth=(o.lw||s.lw)*this.k;g.strokeStyle=s.ink;g.lineJoin='round';g.lineCap='round';g.stroke();g.restore()}
 circ(x,y,r,f,o={}){this.sh(g=>g.arc(x,y,r,0,7),f,{cx:x,cy:y,b:r,...o})}
 ell(x,y,a,b,f,o={}){this.sh(g=>g.ellipse(x,y,a,b,0,0,7),f,{cx:x,cy:y,b:Math.min(a,b)*1.2,...o})}
 poly(p,f,o={}){this.sh(g=>{p.forEach((q,i)=>i?g.lineTo(q[0],q[1]):g.moveTo(q[0],q[1]));g.closePath()},f,{b:0,flat:1,...o})}
 // outlined thick line
 bar(x1,y1,x2,y2,w,f){const g=this.g;g.save();g.lineCap='round';g.beginPath();g.moveTo(x1,y1);g.lineTo(x2,y2);g.strokeStyle=this.s.ink;g.lineWidth=w+this.s.lw*1.7*this.k;g.stroke();g.strokeStyle=this.col(f);g.lineWidth=w;g.stroke();g.restore()}
 arc(x,y,r,a,b,w,f){const g=this.g;g.save();g.lineCap='round';g.beginPath();g.arc(x,y,r,a,b);g.strokeStyle=this.s.ink;g.lineWidth=w+this.s.lw*1.7*this.k;g.stroke();g.strokeStyle=this.col(f);g.lineWidth=w;g.stroke();g.restore()}
 ln(x1,y1,x2,y2,w,c){const g=this.g;g.save();g.lineCap='round';g.beginPath();g.moveTo(x1,y1);g.lineTo(x2,y2);g.strokeStyle=c?this.col(c):this.s.ink;g.lineWidth=w;g.stroke();g.restore()}
 glow(x,y,r,c,a=.8){if(this.sty=='paper')return;if(this.sty=='mini'){a*=.45;r*=.8}const g=this.g,h=this.col(c);g.save();g.globalCompositeOperation='lighter';const q=g.createRadialGradient(x,y,0,x,y,r);q.addColorStop(0,hexA(h,a*.7));q.addColorStop(1,hexA(h,0));g.fillStyle=q;g.beginPath();g.arc(x,y,r,0,7);g.fill();g.restore()}
}
// ---- weapons (hand at x,y)
const W={
 sword(p,x,y,l,w=.2,f='steel'){p.poly([[x-w*.7,y],[x-w*.7,y-l+.25],[x,y-l],[x+w*.7,y-l+.25],[x+w*.7,y]],f);p.ln(x,y-.15,x,y-l+.35,.05);p.bar(x-.3,y,x+.3,y,.13,'gold')},
 spear(p,x,y,l){p.bar(x,y+.9,x,y-l,.12,'wood');p.poly([[x-.2,y-l],[x,y-l-.6],[x+.2,y-l]],'steel')},
 bow(p,x,y,r){p.arc(x,y,r,Math.PI*1.12,Math.PI*1.88,.15,'wood');const a=Math.PI*.12;const d=NOW.pose=='wind'?.55:0,e=d*.6,shot=NOW.pose=='hit';p.ln(x-r*Math.cos(a),y-r*Math.sin(a),x,y+.12+d,.06);p.ln(x+r*Math.cos(a),y-r*Math.sin(a),x,y+.12+d,.06);if(!shot){p.bar(x,y+.2+d,x,y-r-.3+e,.07,'wood');p.poly([[x-.15,y-r-.2+e],[x,y-r-.6+e],[x+.15,y-r-.2+e]],'steel')}},
 axe(p,x,y,l,s,d=1,f='steel'){p.bar(x,y+.35,x,y-l,.14,'wood');p.sh(g=>{g.moveTo(x,y-l+.12);g.quadraticCurveTo(x+d*s*.5,y-l-.1,x+d*s,y-l-.35*s);g.quadraticCurveTo(x+d*s*1.35,y-l+s*.35,x+d*s*.9,y-l+s*.95);g.quadraticCurveTo(x+d*s*.4,y-l+s*.55,x,y-l+s*.55);g.closePath()},f,{flat:1})},
 club(p,x,y,l,w){p.bar(x,y+.2,x,y-l*.5,.16,'wood');p.bar(x,y-l*.55,x,y-l,w,'wood')},
 staff(p,x,y,l,c){p.bar(x,y+.9,x,y-l,.13,'wood');p.glow(x,y-l-.25,1.1,c);p.circ(x,y-l-.25,.3,c)},
 xbow(p,x,y,l,s){p.bar(x,y+.4,x,y-l,.2,'wood');p.arc(x,y-l+s*.95,s,Math.PI*1.2,Math.PI*1.8,.14,'steel');if(NOW.pose!='hit')p.poly([[x-.12,y-l-.05],[x,y-l-.4],[x+.12,y-l-.05]],'steel')}
};
// ---- poses: '' standing, 'a' and 'b' the two steps, 'wind' and 'hit' the attack (pull back, strike),
// 'fall' and 'dead' the death (tipping over, stretched out on the ground: head, torso and legs apart).
// KIND = what each arm does in the attack: [left, right, middle].
const KIND={militia:[0,'swing'],archer:[0,0,'draw'],spearman:[0,'thrust'],slinger:[0,'swing'],swordsman:[0,'swing'],shield:['push','push','push'],crossbow:['kick','kick','kick'],
 berserker:['swing','swing'],mage:[0,'raise'],knight:[0,'thrust'],captain:[0,'swing'],ranger:[0,0,'draw'],chaplain:[0,'raise'],warlord:[0,'swing'],sharpshooter:['kick','kick','kick'],
 sage:[0,'raise'],champion:[0,'swing'],stormcaller:[0,'raise'],oracle:['push','push','push'],grunt:[0,'swing'],orc_archer:[0,0,'draw'],brute:[0,'swing'],warboss:[0,'swing'],
 goblin:[0,'thrust'],wolf_rider:[0,'thrust'],shield_orc:['push','push','push'],shaman:[0,'raise'],drummer:['beat','beat'],bomber:['push','push','push']};
const NOW={pose:'',id:''};
// draw fn as part of the left (-1), right (1) arm or in front of the body (0)
const arm=(p,side,fn)=>{const g=p.g,ps=NOW.pose;g.save();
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
 slinger(p){arm(p,1,()=>{p.g.save();p.arc(1.05,-.95,.55,2.2,5.6,.08,'leather');p.circ(1.45,-1.3,.25,'stone',{flat:1});p.g.restore()});p.circ(-.7,.5,.36,'leather');should(p,'yellow',.9);hands(p);head(p,()=>{p.circ(0,-.05,.46,'hair');p.arc(0,-.05,.4,0,7,.13,'red')});},
 swordsman(p){W.sword(p,.88,-.45,1.5,.2);should(p,'blue');hands(p);arm(p,-1,()=>{p.sh(g=>{g.moveTo(-1.3,-.85);g.lineTo(-.4,-.85);g.quadraticCurveTo(-.4,-.2,-.85,.12);g.quadraticCurveTo(-1.3,-.2,-1.3,-.85)},'blue',{cx:-.85,cy:-.5,b:.5});p.ln(-.85,-.75,-.85,-.05,.1)});head(p,()=>{helm(p)});},
 shield(p){should(p,'steel',1.0,.65);hands(p,'steel',-.75,-.45,.75,-.45);head(p,()=>{helm(p,'steel',.52)});arm(p,0,()=>{p.sh(g=>{g.moveTo(-1.2,-.62);g.quadraticCurveTo(0,-1.35,1.2,-.62);g.lineTo(1.12,-.32);g.quadraticCurveTo(0,-.98,-1.12,-.32);g.closePath()},'blue',{cy:-.8,b:.6});p.circ(0,-.9,.2,'gold',{flat:1})});},
 crossbow(p){W.xbow(p,.35,-.35,1.15,.85);should(p,'purple',.95);hands(p,'skin',-.1,-.75,.45,-.1);head(p,()=>{p.circ(-.05,.02,.5,'purple');p.sh(g=>{g.moveTo(-.4,.1);g.quadraticCurveTo(-.9,.5,-.75,1);g.quadraticCurveTo(-.4,.7,-.2,.25);g.closePath()},'white',{flat:1})});},
 berserker(p){W.axe(p,.95,-.35,.95,.62,1);W.axe(p,-.95,-.35,.95,.62,-1);chest(p,1.05,.6,'skin');p.ln(-.6,-.1,-.35,.4,.12,'red');p.ln(.6,-.1,.35,.4,.12,'red');hands(p,'skin',-.95,-.35,.95,-.35);head(p,()=>{p.sh(g=>{g.moveTo(-.46,-.1);g.arc(0,-.1,.46,Math.PI,0);g.lineTo(.3,.75);g.lineTo(0,.5);g.lineTo(-.3,.75);g.closePath()},'red',{b:.4})});},
 mage(p){W.staff(p,.95,-.3,1.05,'blue');p.circ(0,.15,.88,'blue');hands(p);head(p,()=>{p.circ(0,-.05,.72,'blue');p.sh(g=>{g.moveTo(-.36,-.1);g.arc(0,-.1,.36,Math.PI,0);g.quadraticCurveTo(.3,.4,.12,.85);g.quadraticCurveTo(-.2,.4,-.36,-.1)},'blue',{b:.4});p.circ(0,-.12,.1,'gold',{flat:1,lw:.07})});},
 knight(p){arm(p,1,()=>{p.bar(.62,.7,.62,-2.3,.15,'white');p.poly([[.45,-2.2],[.62,-2.7],[.79,-2.2]],'steel')});p.sh(g=>{g.moveTo(-.1,1.5);g.quadraticCurveTo(-.4,2,.1,2.2);g.quadraticCurveTo(.3,1.9,.1,1.5)},'hair',{flat:1});p.ell(0,.35,.62,1.25,'horse');p.sh(g=>{g.moveTo(-.3,-.8);g.quadraticCurveTo(-.36,-1.7,0,-1.85);g.quadraticCurveTo(.36,-1.7,.3,-.8);g.closePath()},'horse',{cy:-1.3,b:.4});p.ln(0,-1.5,0,-.75,.16,'hair');p.sh(g=>g.rect(-.74,.1,1.48,.95),'yellow',{cy:.4,b:.7});rider(p,()=>{chest(p,.78,.45,'steel',.2);hands(p,'steel',-.6,-.2,.62,-.2);head(p,()=>{helm(p,'steel',.44);plume(p,'red')})})},
 captain(p){cape(p,'red');W.sword(p,.95,-.4,1.7,.24);should(p,'steel');p.circ(-.85,.02,.32,'gold');p.circ(.85,.02,.32,'gold');hands(p,'steel');head(p,()=>{helm(p,'steel',.52);plume(p,'red')});},
 ranger(p){cape(p,'green',1.05,1.55);W.bow(p,0,-.55,1.3);should(p,'leather',.95);hands(p,'skin',-.5,-.6,.3,-.4);head(p,()=>{hood(p,'green',.56);p.sh(g=>{g.moveTo(.2,.1);g.quadraticCurveTo(.7,.3,.8,.95);g.quadraticCurveTo(.4,.7,.2,.1)},'red',{flat:1})});},
 chaplain(p){cape(p,'white',1,1.3);arm(p,1,()=>{p.bar(.95,.6,.95,-1.3,.15,'gold');p.bar(.62,-.95,1.28,-.95,.15,'gold')});should(p,'white');hands(p);p.circ(-.85,-.5,.33,'rust',{flat:1});head(p,()=>{p.glow(0,-.05,1.3,'gold',.5);p.circ(0,-.05,.44,'hair');p.circ(0,-.05,.2,'skin',{flat:1,lw:.07});p.arc(0,-.05,.7,0,7,.12,'gold')});},
 warlord(p){cape(p,'leather',1.15,1.4);W.axe(p,1.0,-.35,1.35,.85,1);W.axe(p,1.0,-.35,1.35,.65,-1);chest(p,1.15,.68,'steel');p.circ(-.9,.02,.42,'rust');p.circ(.9,.02,.42,'rust');hands(p,'leather',-.95,-.45,1.0,-.45);head(p,()=>{p.circ(0,-.08,.52,'iron');horns(p)});},
 sharpshooter(p){cape(p,'leather',.95,1.35);arm(p,0,()=>{p.bar(.4,.2,.4,-.75,.28,'wood');p.bar(.4,-.8,.4,-2.0,.16,'iron');if(NOW.pose=='hit'){p.glow(.4,-2.35,.9,'fire',1);p.circ(.4,-2.3,.2,'bolt',{flat:1,lw:.07})}});should(p,'brown');hands(p,'leather',.1,-.95,.5,-.1);head(p,()=>{p.circ(0,0,.86,'leather');p.circ(0,-.02,.42,'leather');p.arc(0,-.02,.42,0,7,.09,'red')});},
 sage(p){cape(p,'purple',1.1,1.35);W.staff(p,1,-.3,1.25,'purple');p.circ(0,.15,.9,'purple');hands(p);arm(p,-1,()=>{p.poly([[-1.25,-.95],[-.75,-.8],[-.25,-.95],[-.25,-.35],[-.75,-.2],[-1.25,-.35]],'white');p.ln(-.75,-.8,-.75,-.2,.07)});head(p,()=>{hood(p,'purple',.55);p.circ(0,-.15,.14,'gold',{flat:1,lw:.07})});},
 champion(p){cape(p,'yellow',1.2,1.65);W.sword(p,1.0,-.4,2.1,.34);chest(p,1.12,.68,'gold');p.circ(-.92,.02,.44,'white');p.circ(.92,.02,.44,'white');hands(p,'gold',-.9,-.5,1,-.45);head(p,()=>{p.circ(0,-.08,.5,'steel');p.sh(g=>{for(let i=0;i<14;i++){const a=i/14*6.283,r=i%2?.4:.68;g[i?'lineTo':'moveTo'](Math.cos(a)*r,-.08+Math.sin(a)*r)}g.closePath()},'gold',{b:.6});p.circ(0,-.08,.26,'red',{flat:1,lw:.09})});},
 stormcaller(p){cape(p,'blue',1.15,1.5);arm(p,1,()=>{p.bar(.98,.8,.98,-1.1,.14,'wood');p.glow(.98,-1.6,1.4,'bolt');p.poly([[1.15,-2.3],[.65,-1.6],[.95,-1.55],[.75,-1.0],[1.4,-1.75],[1.08,-1.8]],'bolt')});should(p,'steel');hands(p);p.circ(-.85,-.5,.22,'bolt',{flat:1});p.glow(-.85,-.5,.8,'bolt');head(p,()=>{p.circ(0,-.08,.5,'steel');for(const d of[-1,1])p.poly([[d*.35,-.4],[d*1.0,-.15],[d*.9,.2],[d*.42,.15]],'white')});},
 oracle(p){cape(p,'teal',1.15,1.5);p.circ(0,.15,.88,'teal');hands(p,'skin',-.6,-.6,.6,-.6);arm(p,0,()=>{p.glow(0,-1.15,1.2,'teal');p.poly([[0,-1.65],[.3,-1.15],[0,-.7],[-.3,-1.15]],'ice')});for(const a of[.35,2.8]){p.poly([[Math.cos(a)*1.4,Math.sin(a)*1.4-.28],[Math.cos(a)*1.4+.18,Math.sin(a)*1.4],[Math.cos(a)*1.4,Math.sin(a)*1.4+.28],[Math.cos(a)*1.4-.18,Math.sin(a)*1.4]],'ice')}head(p,()=>{hood(p,'white',.52);p.arc(0,-.1,.36,3.3,6.1,.1,'gold')});},
 grunt(p){W.club(p,.9,-.4,1.2,.38);chest(p,1.05,.62,'orc');p.ell(0,.25,.6,.42,'rust');hands(p,'orc');head(p,()=>{orcHead(p)});},
 orc_archer(p){W.bow(p,0,-.5,1.05);chest(p,.92,.56,'orc');p.bar(-.4,.7,.35,-.05,.16,'leather');hands(p,'orc',-.45,-.5,.3,-.35);head(p,()=>{orcHead(p,.46);p.arc(0,-.1,.32,0,7,.14,'rust')});},
 brute(p){arm(p,1,()=>{p.bar(1.0,.2,1.0,-1.2,.2,'wood');p.sh(g=>g.rect(.5,-1.75,1.0,.7),'iron',{cx:1,cy:-1.4,b:.5})});chest(p,1.2,.78,'orcD');p.circ(-.95,-.02,.46,'iron');p.poly([[-1.1,-.3],[-1.25,-.8],[-.85,-.4]],'bone',{lw:.1});hands(p,'orcD',-.9,-.6,1,-.5);head(p,()=>{orcHead(p,.46,'orcD')});},
 warboss(p){cape(p,'rust',1.2,1.45);W.axe(p,1.12,-.35,1.3,1.05,1,'iron');chest(p,1.22,.78,'orcD');for(const d of[-1,1]){for(const k of[-.35,0,.35])p.poly([[d*(.95+k)-.13,-.25],[d*(.98+k*1.6),-.75],[d*(.95+k)+.13,-.25]],'bone',{lw:.09});p.circ(d*.95,.02,.48,'iron')}hands(p,'orcD',-.85,-.62,1.12,-.45);head(p,()=>{orcHead(p,.5,'orcD');p.circ(0,-.05,.42,'iron');horns(p,-.05,1.05);p.circ(0,-.05,.14,'fire',{flat:1,lw:.08});p.glow(0,-.05,.6,'fire')});},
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
const T={
 arrow(p){box(p,.78,.45,'wood','leather');for(const x of[-.4,0,.4])p.ln(x,-.7,x,.7,.05);crenB(p,.78,'wood');p.k=.7;p.g.save();p.g.scale(.55,.55);U.archer(p);p.g.restore();p.k=1},
 spike(p){p.sh(g=>{for(let i=0;i<20;i++){const a=i/20*6.283,r=i%2?.55:1.12;g[i?'lineTo':'moveTo'](Math.cos(a)*r,Math.sin(a)*r)}g.closePath()},'steel',{b:1});p.circ(0,0,.52,'wood');p.circ(0,0,.2,'iron')},
 drum(p){drum(p,.9,.35,'rust','leather');p.circ(0,0,.7,'bone');p.circ(0,0,.2,'rust',{flat:1});p.bar(-.75,.75,-.15,.1,.13,'wood');p.circ(-.13,.08,.16,'white',{flat:1});p.bar(.75,.75,.25,-.2,.13,'wood');p.circ(.23,-.22,.16,'white',{flat:1})},
 ballista(p){box(p,.8,.4,'stone','stoneD');crenB(p,.8,'stone');W.xbow(p,0,.2,1.05,.95);p.circ(0,.15,.2,'iron')},
 catapult(p){box(p,.8,.35,'stone','stoneD');for(const d of[-1,1])p.bar(d*.52,.7,d*.52,-.6,.16,'wood');p.bar(-.52,.35,.52,.35,.14,'wood');p.bar(0,.6,0,-.45,.16,'leather');p.circ(0,-.62,.36,'leather');p.circ(0,-.62,.24,'stone')},
 frost(p){drum(p,.85,.4,'stone','stoneD');cren(p,.8,8,'stone');p.glow(0,0,1.6,'ice');p.poly([[0,-1.05],[.42,-.1],[0,.55],[-.42,-.1]],'ice');p.ln(0,-.95,0,.45,.06);p.poly([[.5,-.35],[.72,.12],[.45,.5],[.25,.1]],'ice');p.poly([[-.5,-.35],[-.72,.12],[-.45,.5],[-.25,.1]],'ice')},
 cannon(p){drum(p,.92,.4,'stone','stoneD');cren(p,.88,10,'stone');p.sh(g=>{g.moveTo(-.34,.45);g.lineTo(-.24,-1.15);g.lineTo(.24,-1.15);g.lineTo(.34,.45);g.arc(0,.45,.34,0,Math.PI)},'iron',{cy:-.2,b:.6});p.bar(-.27,-1.12,.27,-1.12,.14,'iron');p.bar(-.32,.2,.32,.2,.1,'gold');p.circ(0,-1.2,.15,'dark',{flat:1})},
 fire(p){drum(p,.88,.4,'stone','stoneD');cren(p,.84,8,'stone');p.circ(0,0,.62,'iron');p.glow(0,-.1,2.4,'fire',1);p.sh(g=>{g.moveTo(0,-1.05);g.bezierCurveTo(.2,-.6,.6,-.4,.5,.05);g.bezierCurveTo(.4,.5,-.4,.5,-.5,.05);g.bezierCurveTo(-.55,-.3,-.25,-.3,-.25,-.65);g.bezierCurveTo(-.1,-.5,0,-.7,0,-1.05)},'fire',{flat:1});p.sh(g=>{g.moveTo(.03,-.5);g.bezierCurveTo(.3,-.1,.3,.25,0,.27);g.bezierCurveTo(-.3,.25,-.2,-.1,.03,-.5)},'bolt',{flat:1,lw:.05})},
 lightning(p){drum(p,.86,.4,'stone','stoneD');cren(p,.82,8,'stone');p.circ(0,0,.5,'iron');p.arc(0,0,.34,0,7,.1,'gold');p.glow(0,0,1.8,'bolt',.9);p.poly([[.24,-1.35],[-.42,-.12],[-.04,-.08],[-.26,.62],[.46,-.36],[.08,-.4]],'bolt')}
};
function unit(g,sty,id,x,y,r,rot=0,o={}){const p=new Pen(g,sty),s=STY[sty];g.save();g.translate(x,y);g.scale(r,r);
 if(o.k)p.k=o.k;
 if(sty=='paper'){}else{g.fillStyle=hexA(s.ink,sty=='mini'?.28:.45);g.beginPath();g.ellipse(.14,.42,1.12,.82,0,0,7);g.fill()}
 if(s.base&&!T[id]&&!o.nobase){const orc=['grunt','orc_archer','brute','warboss','goblin','wolf_rider','shield_orc','shaman','drummer','bomber'].includes(id);const b=orc?'#4c5a38':'#2f62b8';g.fillStyle=s.ink;g.beginPath();g.arc(0,.18,1.14,0,7);g.fill();g.fillStyle=b;g.beginPath();g.arc(0,.1,1.05,0,7);g.fill();g.fillStyle=orc?'#6f8250':'#4b83dc';g.beginPath();g.arc(0,.1,.88,0,7);g.fill()}
 g.rotate(rot);if(U[id]){NOW.pose=o.pose||'';NOW.id=id;feet(p,id);U[id](p);NOW.pose=''}else T[id](p);g.restore()}
