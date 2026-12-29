// The nine towers with 1 to 5 stars (looks approved by Wesley, 2026-12-27). Load after units.js and evo.js. ET[id].base(p,t) stays put,
// ET[id].top(p,t) turns and has the poses of TT in units.js. Same space as there (radius 1); no star = the drawing in units.js.
// Same ladder as the heroes: colour > metal > steel and a new part > gold > gold, light and a star-shaped foot.
const trim=t=>t>=4?GOLD:t>=2?'steel':'iron';
const foot=(p,t,c)=>{ // what sticks out under the tower
 if(t>=5){p.glow(0,.15,2.1,c,.95);starSh(p,0,.2,8,1.02,1.42,GOLD,{lw:.14})}
 else if(t>=2)for(let i=0;i<4;i++){const a=Math.PI/4+i*Math.PI/2;p.g.save();p.g.translate(0,.16);p.g.rotate(a);p.sh(g=>g.rect(.8,-.2,.45,.4),trim(t),{flat:1,lw:.12});p.g.restore()}};
const boxE=(p,r,h,f,fd,t,c)=>{foot(p,t,c);if(t>=2&&t<5)for(const d of[-1,1])p.sh(g=>{g.moveTo(d*r,-.42);g.lineTo(d*(r+.4),-.26);g.lineTo(d*(r+.4),.3);g.lineTo(d*r,.52);g.closePath()},t>=4?GOLD:c,{flat:1,lw:.12});box(p,r,h,f,fd);if(t>=2){p.g.save();p.g.strokeStyle=p.col(trim(t));p.g.lineWidth=.12;p.g.strokeRect(-r+.17,-r+.17,2*r-.34,2*r-.34);p.g.restore()}
 for(const x of[-1,1])p.sh(g=>g.rect(x*r*.62-.13,r+.04,.26,h-.06),c,{flat:1,lw:.08});crenB(p,r,t>=4?GOLD:t>=2?'steel':f);
 if(t>=3)for(const x of[-1,1])for(const y of[-1,1])p.circ(x*r,y*r,.21,t==5?'white':trim(t),{flat:1,lw:.1}),t>=4&&p.circ(x*r,y*r,.09,c,{flat:1,lw:.04})};
const drumE=(p,r,h,f,fd,n,t,c)=>{foot(p,t,c);drum(p,r,h,f,fd);for(const a of[-.5,0,.5])p.sh(g=>g.rect(a*r*1.05-.12,Math.sqrt(1-a*a)*r+.02,.24,h-.1),c,{flat:1,lw:.08});
 if(t>=2){p.g.strokeStyle=p.col(trim(t));p.g.lineWidth=.12;p.g.beginPath();p.g.arc(0,0,r-.2,0,7);p.g.stroke()}cren(p,r-.04,n,t>=4?GOLD:t>=2?'steel':f);
 if(t>=3)for(let i=0;i<4;i++){const a=i*Math.PI/2+Math.PI/4;p.circ(Math.cos(a)*r,Math.sin(a)*r,.2,t==5?'white':trim(t),{flat:1,lw:.1});if(t>=4)p.circ(Math.cos(a)*r,Math.sin(a)*r,.085,c,{flat:1,lw:.04})}};
const WOOD='#a9743f',WOODD='#7b5130',ROCK='#8f9eb0',ROCKD='#5d6b7d';
const spikesRing=(p,n,R,I,f,rot=0,lw)=>{p.g.save();p.g.rotate(rot);p.sh(g=>{for(let i=0;i<n*2;i++){const a=i/(n*2)*6.283,r=i%2?R:I;g[i?'lineTo':'moveTo'](Math.cos(a)*r,Math.sin(a)*r)}g.closePath()},f,{b:1,lw});p.g.restore()};
// The moving fires are the game's (scripts/fire.gd); a still picture shows one of their frames. Blue = the same with red and blue swapped.
const stillFire=(p,x,y,r,blue)=>{if(LIVE)return;const g=p.g;g.save();g.translate(x,y);g.scale(r,r);if(!blue)softFire(g,.4);else{const N=300,c=document.createElement('canvas');c.width=c.height=N;const q=c.getContext('2d');q.translate(N/2,N/2);q.scale(N/4,N/4);softFire(q,.4);swapRB(q,N,N);g.drawImage(c,-2,-2,4,4)}g.restore()};
const swapRB=(g,w,h)=>{const m=g.getImageData(0,0,w,h),d=m.data;for(let i=0;i<d.length;i+=4){const r=d[i];d[i]=d[i+2];d[i+2]=r}g.putImageData(m,0,0)};
const recoil=(p,f)=>{const s=NOW.pose;p.g.save();p.g.translate(0,s=='hit'?.3:s=='wind'?.05:0);f(s);p.g.restore()};
// ---- the two catapults (picked by Wesley, 2026-12-29). They also have the pose 'up': the arm swings over the middle, nearer to the eye.
// The machine itself is the tower: only a low round floor stays still under it.
const OAK='#b98247',OAKD='#7d5430',ROPE='#e6d3a0',IRN='#525b67',RED='#c8402c';
const floorR=(p,r,f,fd,t,c)=>{foot(p,t,c);drum(p,r,.2,f,fd)};
const planks=(p,r,n,w=.05)=>{for(let i=1;i<n;i++){const x=-r+i*2*r/n,y=Math.sqrt(r*r-x*x)-.1;p.ln(x,-y,x,y,w)}};
const beam=(p,x1,y1,x2,y2,w,f)=>{p.bar(x1,y1,x2,y2,w*1.25,f);p.g.save();p.g.globalAlpha=.3;p.ln(x1-w*.3,y1-w*.25,x2-w*.3,y2-w*.25,w*.25,'#fff');p.g.restore()};
// ropes wound around a bar
const winding=(p,x,y,w,h,f=ROPE)=>{p.sh(g=>g.roundRect(x-w/2,y-h/2,w,h,.07),f,{flat:1,lw:.11});const n=Math.round(w/.13);for(let i=1;i<n;i++){const q=x-w/2+i*w/n;p.ln(q-.03,y+h/2-.03,q+.03,y-h/2+.03,.04)}};
const rock=(p,x,y,r,f='#b4bcc6')=>{const P=[[-.9,-.3],[-.35,-.95],[.45,-.88],[.98,-.15],[.78,.65],[.1,.98],[-.7,.72]].map(([a,b])=>[x+a*r,y+b*r]);p.sh(g=>{P.forEach((q,i)=>g[i?'lineTo':'moveTo'](...q));g.closePath()},f,{cx:x,cy:y,b:r,lw:.13});p.ln(x-.1*r,y-.35*r,x+.3*r,y+.05*r,.05);p.ln(x+.3*r,y+.05*r,x+.2*r,y+.42*r,.05)};
const flameBall=(p,x,y,r,t)=>{if(LIVE)return;p.glow(x,y,r*3.2,t==5?'#58a8ff':'fire',1);p.circ(x,y,r,'rust',{flat:1,lw:.11});stillFire(p,x,y-.02,r*1.75,t==5)};
// how the arm lies: y of the bowl, its size (nearer to the eye while it flies over)
const armY=(rest,wind,hit)=>pose({'':rest,wind,hit,up:-.25}),armK=()=>pose({'':1,up:1.3});
const kick=(p,f)=>{const s=NOW.pose;p.g.save();p.g.translate(0,s=='hit'?.16:0);const k=p.k;p.k=1.05;f(s);p.k=k;p.g.restore()};
const has=()=>NOW.pose!='hit'&&NOW.pose!='empty';
const metal=(t,o)=>t>=4?GOLD:t>=2?'steel':o;
const rockS=(p,x,y,r)=>p.circ(x,y,r,'#aab3bd',{flat:1,lw:.08});
const clawTips=(p,x,y,r,v,m)=>{for(const a of[-2.35,0,2.35]){p.g.save();p.g.translate(x,y);p.g.rotate(a+(v<0?Math.PI:0)+Math.PI);p.sh(g=>{g.moveTo(-.13,-r*.72);g.quadraticCurveTo(-.2,-r*1.35,.02,-r*1.42);g.quadraticCurveTo(.24,-r*1.2,.13,-r*.72);g.quadraticCurveTo(.05,-r*.45,0,-r*.4);g.quadraticCurveTo(-.05,-r*.5,-.13,-r*.72)},m,{flat:1,lw:.1});p.g.restore()}};
const ET={
 arrow:{base(p,t){boxE(p,.78,.45,WOOD,WOODD,t,'#3fa64b');for(const x of[-.4,0,.4])p.ln(x,-.6,x,.6,.05);
   if(t>=3)for(const d of[-1,1]){for(const q of[-.1,.1])p.bar(d*.62+q,.55,d*.62+q,-.05,.07,'wood');p.circ(d*.62,.5,.2,trim(t),{flat:1,lw:.1})}},
  top(p,t){p.k=1.25;p.g.save();const s=.62+t*.02;p.g.scale(s,s);NOW.id='archer';EV.archer(p,t);p.g.restore();p.k=1}},
 spike:{base(p,t){if(t==5)foot(p,t,'#e0563f');p.circ(0,0,.8,'leather')},
  top(p,t){const c='#e0563f',s=NOW.pose,G=pose({'':1,wind:.86}),A=pose({'':0,a:.08,b:-.08}),g=p.g;g.save();g.rotate(A);
   if(s=='hit')for(let i=0;i<10;i++){const a=i/10*6.283+.314;p.circ(Math.cos(a)*.68,Math.sin(a)*.68,.09,'dark',{flat:1,lw:.07})}
   else{if(t>=3)spikesRing(p,8,1.5*G,.95*G,t>=4?GOLD:'#5b84b5',.39,.1);
    spikesRing(p,t>=3?8:10,(1.2+t*.02)*G,.7+t*.02,t>=2?'#dfe6ee':'steel',0,.1);if(t==2)for(let i=0;i<10;i++){const a=(i+.5)/10*6.283,q=(x,d)=>[Math.cos(a+d)*x*G,Math.sin(a+d)*x*G];p.poly([q(1.36,0),q(.93,.17),q(.93,-.17)],c,{lw:.1})}if(t==5)spikesRing(p,8,.8,.62,'fire',.39,.07)}
   if(t==3){p.circ(0,0,.72,'#59636f',{lw:.12});for(let i=0;i<8;i++)p.circ(Math.cos(i*.785)*.61,Math.sin(i*.785)*.61,.075,'white',{flat:1,lw:.04})}p.circ(0,0,.5,t>=3?trim(t):WOOD);p.arc(0,0,.36,0,7,.09,c);if(t>=4)p.glow(0,0,.9,'fire',1);p.circ(0,0,.2,t>=4?'fire':'iron',{flat:1});g.restore()}},
 drum:{base(p,t){const c='#d8402f';if(t>=3)for(const d of[-1,1]){p.g.save();p.g.translate(d*1.02,.42);drum(p,.42,.24,c,'#8e2a20');p.circ(0,0,.3,'bone',{flat:1});p.circ(0,0,.1,trim(t),{flat:1,lw:.06});p.g.restore()}
   foot(p,t==3||t==2?0:t,c);drum(p,.9,.38,c,'#8e2a20');if(t>=2)for(let i=0;i<5;i++){const x=-.7+i*.35;p.ln(x,Math.sqrt(.81-x*x)+.05,x+.1,Math.sqrt(.81-x*x)+.33,.08,trim(t))}
   if(t>=2){p.g.strokeStyle=p.col(trim(t));p.g.lineWidth=.13;p.g.beginPath();p.g.arc(0,0,.8,0,7);p.g.stroke()}},
  top(p,t){const c='#d8402f',s=NOW.pose,q=s=='a'||s=='b'||s=='hit';p.circ(0,0,.68,'bone');if(t<3)p.circ(0,0,.22,c,{flat:1});else starSh(p,0,0,t==5?8:4,.2,.5,t>=4?GOLD:c,{lw:.1});if(t==5)p.glow(0,0,.9,'fire',.8);
   if(q){p.g.strokeStyle=p.col(c);p.g.lineWidth=.06;for(const r of[.42,.55]){p.g.beginPath();p.g.arc(0,0,r,0,7);p.g.stroke()}}const h=t>=4?GOLD:t>=2?'steel':'white';
   const st=(d,down)=>down?(p.bar(d*.85,.7,d*.22,.05,.13,'wood'),p.circ(d*.2,.02,.19,h,{flat:1})):(p.bar(d*1.15,.55,d*.78,-.5,.13,'wood'),p.circ(d*.77,-.54,.19,h,{flat:1}));
   st(-1,s=='a'||s=='hit'||!s);st(1,s=='b'||s=='hit')}},
 ballista:{base(p,t){boxE(p,.8,.4,ROCK,ROCKD,t,'#3f7fd0')},
  top(p,t){const c='#3f7fd0',s=NOW.pose,b=s=='wind'?.16:s=='hit'?-.1:0,sy=s=='wind'?.55:s=='hit'?-.42:.2,g=p.g;g.save();g.translate(0,s=='hit'?.22:0);
   const arms=(y,w,f)=>{for(const d of[-1,1]){const x=d*(1.02-Math.abs(b)*.4)*w,pa=()=>{g.beginPath();g.moveTo(d*.1,y-.42);g.quadraticCurveTo(d*.7*w,y-.55+b*.4,x,y+b)};g.save();g.lineCap='round';pa();g.strokeStyle=p.s.ink;g.lineWidth=.48;g.stroke();pa();g.strokeStyle=p.col(f);g.lineWidth=.2;g.stroke();g.restore();p.ln(x,y+b,0,sy,.07,'white');if(t>=2)p.circ(x,y+b,.15,t==5?'white':trim(t),{flat:1,lw:.1})}};
   p.bar(0,.75,0,-.95,.26,t>=3?'iron':WOOD);if(t>=3)arms(0,.8,t>=4?'steel':'iron');arms(-.4,1+t*.05,t>=4?GOLD:t>=2?'steel':c);
   if(s!='hit'){const o=s=='wind'?.3:0,k=1+t*.1,y=-1.05-t*.05+o;if(t==5)p.glow(0,-1.3+o,1.2,'#7fc4ff',1);p.bar(0,.15+o,0,y,.12+t*.012,t==5?'white':'iron');p.poly([[-.2*k,y],[0,y-.42*k],[.2*k,y]],t==5?'#8fd0ff':t==4?GOLD:'steel',{lw:.12})}
   p.circ(0,.42,.22,trim(t));if(t>=4)p.circ(0,.42,.09,c,{flat:1,lw:.04});g.restore()}},
 // a trebuchet: two triangle trestles, a heavy box in front, the stone in a sling on two ropes behind
 catapult:{base(p,t){floorR(p,.8,'#a08a68','#6b5a42',t,'#7fa03a');planks(p,.8,5)},
  top(p,t){kick(p,s=>{const c='#7fa03a',m=metal(t,'iron'),f=s=='hit',w=s=='wind',u=s=='up',k=u?1.3:1,OL=t==5?'#ffe9a0':undefined;
   if(t>=3)for(const d of[-1,1])for(const yy of[-.55,.45])p.poly([[d*1,yy-.2],[d*1.5,yy],[d*1,yy+.2]],m,{lw:.12});
   for(const d of[-1,1]){beam(p,d*.95,.85,d*.5,-.12,.16,OAK);beam(p,d*.95,-.95,d*.5,-.12,.16,OAK);beam(p,d*.95,.85,d*.95,-.95,.17,t?c:OAKD);if(t>=2)for(const yy of[.85,-.95])p.circ(d*.95,yy,.17,t==5?'white':m,{flat:1,lw:.09})}
   beam(p,-.95,.85,.95,.85,.15,t>=2?m:OAKD);if(t>=2)for(const d of[-1,1])for(const yy of[-.5,.4])p.ln(d*.95-.17,yy,d*.95+.17,yy,.12,m);
   const tip=f?-1.05:w?1.15:u?.1:1,box=f?.42:u?-.12:-.72,sl=f?-1.7:w?1.8:u?-.3:1.62;
   const load=()=>{p.sh(g=>g.roundRect(-.42,box-.3,.84,.52,.07),t>=2?m:OAKD,{flat:1});for(const q of[-.2,0,.2])rockS(p,q,box-.05,.13);if(t)p.ln(-.34,box+.13,.34,box+.13,.1,c)};if(u)load();
   beam(p,0,box,0,tip,.2,t>=4?'#e8c47c':OAK);beam(p,-.62,-.12,.62,-.12,.17,m);winding(p,0,-.12,.42,.3);
   if(t>=3&&!u)for(const q of[.45,.7])p.ln(-.11,-.12+(tip+.12)*q,.11,-.12+(tip+.12)*q,.1,m);
   for(const d of[-1,1])for(const[lw,q]of[[.13],[.07,ROPE]])p.ln(0,tip,d*.32,sl,lw,q);
   p.sh(g=>{g.moveTo(-.34*k,sl);g.quadraticCurveTo(0,sl+(f?-.5:.5)*k,.34*k,sl);g.quadraticCurveTo(0,sl+(f?.2:-.2)*k,-.34*k,sl)},t>=2?m:'leather',{flat:1,lw:.11});
   if(has()){if(t==5)p.glow(0,sl,1.1,'bolt',1);rock(p,0,sl,.33*k,OL)}
   if(!u)load()})}},
 frost:{base(p,t){drumE(p,.85,.4,ROCK,ROCKD,8,t,'#58b9ea')},
  top(p,t){const c='#58b9ea',I='#8fdcff',s=NOW.pose,k0=pose({'':1,a:1.06,b:.96,wind:.92,hit:1.15}),A=pose({'':0,a:.12,b:-.12,wind:-.1}),q=pose({'':1,wind:.6,hit:0}),g=p.g;p.glow(0,0,(1.6+t*.14)*(s=='hit'?1.4:1),c,s=='hit'?1:.8+t*.04);
   const n=[3,3,4,5,6,6][t];if(q)for(let i=0;i<n;i++){g.save();g.rotate(i/n*6.283+.52+A);g.translate(0,-.68-t*.035);const z=(1+t*.05)*q;g.scale(z,z);p.poly([[0,-.55],[.2,.05],[0,.36],[-.2,.05]],I,{lw:t>=3?.09:.12});g.restore()}
   const k=(1+t*.05)*k0;g.save();g.scale(k,k);if(t>=3)for(const d of[-1,1])p.poly([[d*.2,-.8],[d*.74,-.05],[d*.15,.5]],'#5aa9dc',{lw:.1});p.poly([[0,-1],[.42,-.1],[0,.6],[-.42,-.1]],t==5?'white':I,{lw:t>=3?.11:.17});p.ln(0,-.85,0,.5,.06);if(t>=4)p.poly([[0,-.42],[.17,-.12],[0,.2],[-.17,-.12]],t==5?c:GOLD,{lw:.07});g.restore()}},
 cannon:{base(p,t){drumE(p,.92,.4,ROCK,ROCKD,10,t,'#c8452f')},
  top(p,t){const c='#c8452f',G=t>=5?GOLD:t>=2?'#454d5a':'iron';recoil(p,s=>{const b=x=>{p.g.save();p.g.translate(x,0);const w=x?.8:1+t*.05;
    if(s=='hit'){p.glow(0,-1.5,1.1,'fire',1);p.sh(g=>{for(let i=0;i<14;i++){const a=i/14*6.283,r=(i%2?.24:.5)*(x?.75:1);g[i?'lineTo':'moveTo'](Math.cos(a)*r,-1.55+Math.sin(a)*r)}g.closePath()},'bolt',{flat:1,lw:.09})}
    p.sh(g=>{g.moveTo(-.34*w,.45);g.lineTo(-.24*w,-1.15);g.lineTo(.24*w,-1.15);g.lineTo(.34*w,.45);g.arc(0,.45,.34*w,0,Math.PI)},G,{cy:-.2,b:.6});p.poly([[-.34*w,-.98],[-.34*w,-1.26],[.34*w,-1.26],[.34*w,-.98]],t>=4?(t==5?'white':GOLD):t>=2?'steel':'iron',{lw:.14});
    for(const y of t>=2?[.2,-.4]:[.2])p.bar(-.3*w,y,.3*w,y,.1,t==5?'white':GOLD);p.g.restore()};
   if(t>=3){b(-.34);b(.34)}else b(0);if(t>=4){p.circ(0,.42,.25,t==5?'white':GOLD,{lw:.12});p.circ(0,.42,.1,c,{flat:1,lw:.04})}if(t==5&&s!='hit')for(const d of[-.34,.34]){p.glow(d,-1.35,.9,'fire',1);p.circ(d,-1.2,.13,'bolt',{flat:1,lw:.06})}
   if(s=='wind'){p.bar(0,.62,.16,.88,.07,'bone');p.glow(.2,.95,.6,'fire',1);p.circ(.2,.92,.14,'bolt',{flat:1,lw:.06})}})}},
 // an iron ram with teeth in front; its long arm holds the burning ball in three claws. The game draws the ball's moving fire
 // (Art.draw_tower): under this layer while the arm is back, over it while the arm swings ('up')
 fire:{base(p,t){foot(p,t,'#ff7a1f');drum(p,.8,.24,'#6b727b','#434951')},
  top(p,t){kick(p,s=>{const y=armY(1.42,1.7,-1.42),m=metal(t,'#8b949f'),v=s=='hit'?-1:1;
   for(const x of[-.54,-.18,.18,.54])p.poly([[x-.19,-.98],[x,-1.5+Math.abs(x)*.25],[x+.19,-.98]],t>=5?'white':m,{lw:.13});
   if(t>=3)for(const d of[-1,1])for(const yy of[-.35,.3])p.poly([[d*.72,yy-.2],[d*1.25,yy],[d*.72,yy+.2]],m,{lw:.13});
   for(const d of[-1,1]){p.poly([[d*.36,-.95],[d*.86,-.95],[d*.74,.95],[d*.36,.95]],t?RED:'#6e5346',{lw:.13});p.ln(d*.6,-.6,d*.55,.72,.1,m)}
   beam(p,-.76,-.9,.76,-.9,.24,IRN);beam(p,-.5,.66,.5,.66,.14,IRN);beam(p,-.62,.1,.62,.1,.2,IRN);winding(p,0,.1,.7,.36,m);
   beam(p,0,.1,0,y-.25*v,.22,IRN);const k=armK();if(!LIVE||!has()||s=='up')p.circ(0,y,.42*k,'#2a1712',{flat:1});if(has())flameBall(p,0,y,.3*k,t);clawTips(p,0,y,.52*k,v,m)})}},
 lightning:{base(p,t){drumE(p,.88,.4,ROCK,ROCKD,8,t,'#e8c22e')},
  top(p,t){const s=NOW.pose,hot=s=='hit'?2:s=='wind'?1:0;p.circ(0,.05,.62,t>=3?'#2c3f63':'dark');if(t>=3)for(const d of[-1,1]){p.g.save();p.g.translate(d*.72,.3);p.g.scale(.42,.42);for(let i=0;i<3;i++)p.ell(0,.24-i*.2,.62-i*.08,.4,t>=4?GOLD:'#d08a4e',{lw:.14,flat:1});p.glow(0,-.5,1.2,'bolt',.9);p.circ(0,-.5,.4,'bolt',{flat:1,lw:.16});p.g.restore()}
   const n=4+(t>=2)+(t>=4);for(let i=0;i<n;i++)p.ell(0,.26-i*.19,.64-i*.065,.41-i*.035,t>=4?GOLD:'#e08b45',{lw:.09,flat:1});const y=.26-n*.19-.08;p.glow(0,y,(1+t*.28)*(1+hot*.35),'bolt',Math.min(1,.5+t*.1+hot*.25));
   const more={a:.5,b:-.5,wind:.25,hit:.1}[s]||0,l0=1+hot*.3,z=[[],[[.9,.4]],[[.9,.45],[-1.1,.45]],[[.8,.5],[-.9,.5]],[[.7,.6],[-.8,.6],[2.2,.45]],[[.5,.7],[-.6,.7],[1.6,.65],[-1.7,.65]]][t];for(const[a0,l]of[...z,...(hot?[[2.5,.45],[-2.4,.45]]:[])]){const a=a0+more;zig(p,Math.sin(a)*.32,y-Math.cos(a)*.32,a,l*l0)}p.circ(0,y,(.38+t*.015)*(hot==2?1.12:1),hot==2||t==5?'#fff6c9':hot||t>=3?'bolt':'steel')}}
};
// One tower layer: 'base', or its top in a pose.
function towerLayer(p,id,t,s){if(s=='base')return ET[id].base(p,t);NOW.pose=s;NOW.id=id;ET[id].top(p,t);NOW.pose=''}
// ---- outlines and sizes (Wesley's pick, 2026-12-29). A tower's outline used to grow with the tower and the big ones looked like black
// blots: now it is LINE thick (in S, 1 S = width of a basic troop) on all of them. r = its radius in balance.json, s = how big it is
// drawn (looks only; the fireball of Art.draw_tower follows the atlas's `s`).
const LINE=.12,TW={arrow:{r:1,s:1.14},spike:{r:1,s:.98},drum:{r:1,s:1.02},ballista:{r:1.2,s:.92},catapult:{r:1.2,s:.92},frost:{r:1.2,s:.96},
 cannon:{r:1.4,s:.86},fire:{r:1.4,s:.85},lightning:{r:1.4,s:.88}};
for(const id in TW)for(const o of[TT[id],ET[id]])if(o!==TT[id]||!TT[id].up)for(const f of['base','top']){const f0=o[f],{r,s}=TW[id];   // TT of the catapults calls ET
 o[f]=(p,t)=>{const{k,q}=p;p.k=1;p.q=LINE/(STY.ember.lw*r*1.05*s);p.g.save();p.g.scale(s,s);f0(p,t);p.g.restore();p.k=k;p.q=q}}
