// Icon set 2. 48x48, art fills 4..44. Every solid shape goes through B(): the same light from the
// top left, the same shade at the bottom right, the same ink outline. Small signs sit at the bottom right.
const C={gold:'#f2b23c',gem:'#d42a41',violet:'#9b7fe6',steel:'#bcc5ce',iron:'#6b737d',wood:'#a37a52',red:'#dc5746',green:'#7dbb5c',bone:'#ece6d8',ember:'#f08a24',blue:'#6fa3d8',ice:'#a5dcf2',dark:'#33383f',ink:'#0d0f12',orc:'#6fae4c'};
const hex=c=>C[c]||c, mix=(a,b,t)=>{const h=x=>[1,3,5].map(i=>parseInt(x.slice(i,i+2),16)),A=h(a),D=h(b);return '#'+A.map((v,i)=>Math.round(v+(D[i]-v)*t).toString(16).padStart(2,'0')).join('')};
let n=0;
const B=(d,col,o={})=>{const c=hex(col),i='k'+(++n),li=o.li??2.2,sh=o.sh??3.2;
 return `<clipPath id="${i}"><path d="${d}"/></clipPath><g clip-path="url(#${i})" stroke="none"><path d="${d}" fill="${mix(c,'#1a0f14',.38)}"/><g transform="translate(${-sh} ${-sh})"><path d="${d}" fill="${mix(c,'#ffffff',.5)}"/><g clip-path="url(#${i})"><path d="${d}" transform="translate(${li+sh/2} ${li+sh/2})" fill="${c}"/></g></g></g><path d="${d}" fill="none"/>`};
const F=(d,col,x='')=>`<path d="${d}" fill="${hex(col)}" stroke="none" ${x}/>`, L=(d,col='ink',w=2.4)=>`<path d="${d}" fill="none" stroke="${hex(col)}" stroke-width="${w}"/>`, T=(d,col,w=4)=>L(d,'ink',w+5)+L(d,col,w);
const O=(x,y,r)=>`M${x-r} ${y}a${r} ${r} 0 1 1 ${2*r} 0a${r} ${r} 0 1 1 ${-2*r} 0z`, R=(x,y,w,h,q=0)=>`M${x+q} ${y}h${w-2*q}a${q} ${q} 0 0 1 ${q} ${q}v${h-2*q}a${q} ${q} 0 0 1 ${-q} ${q}h${-(w-2*q)}a${q} ${q} 0 0 1 ${-q} ${-q}v${-(h-2*q)}a${q} ${q} 0 0 1 ${q} ${-q}z`;
const P=(pts,a=0,cx=24,cy=24)=>{const t=a*Math.PI/180,s=Math.sin(t),k=Math.cos(t);return 'M'+pts.map(([x,y])=>[(cx+(x-cx)*k-(y-cy)*s).toFixed(1),(cy+(x-cx)*s+(y-cy)*k).toFixed(1)].join(' ')).join('L')+'z'};
const starD=(x,y,R0,q,m=5)=>P(Array.from({length:m*2},(_,i)=>{const a=-Math.PI/2+i*Math.PI/m,r=i%2?q:R0;return[x+Math.cos(a)*r,y+Math.sin(a)*r]}));
const at=(g,x,y,k,w=2.9)=>`<g transform="translate(${x} ${y}) scale(${k})" stroke-width="${(w/k).toFixed(1)}">${g}</g>`;
const sub=(g,k=.5)=>at(g,48-48*k+1,48-48*k+1,k,2.6);           // small sign, bottom right
const main=(g,k=.84)=>at(g,-1,-1,k);                            // the object, moved up left to leave room
// ---- shapes
const swordAt=(a,cx=24,cy=24,k=1)=>{const q=pts=>P(pts.map(([x,y])=>[24+(x-24)*k,24+(y-24)*k]),a,cx,cy);
 return B(q([[21.2,34],[26.8,34],[26.8,44],[21.2,44]]),'wood',{li:1,sh:1.6})+B(q([[19.5,30],[19.5,7],[24,1],[28.5,7],[28.5,30]]),'steel')+L(q([[24,9],[24,25]]).replace('z',''),'ink',1.8)+B(q([[13,29],[35,29],[35,34.500],[13,34.500]]),'gold',{li:1.2,sh:1.8})};
const sword=`<g transform="translate(24 24) scale(1.14) translate(-24 -24)" stroke-width="2.700">${swordAt(45)}</g>`, swords=`<g transform="translate(24 24) scale(1.1) translate(-24 -24)">${swordAt(-45)}${swordAt(45)}</g>`;
const helmD='M8 27C8 12 15 5 24 5s16 7 16 22v13l-10 4V29H18v15L8 40z';
const helm=(c='steel')=>B(helmD,c)+L('M24 6v16','ink',2.4)+L('M9 25h30','ink',2.2);
const hero=B('M22 10C17 2 28 0 35 3c7 4 9 12 6 19-3-8-9-12-19-12z','red')+at(B(helmD,'gold')+L('M24 6v16','ink',2.4)+L('M9 25h30','ink',2.2),0,5,.92);
const heart=B('M24 43C9 32 4 26 4 17.500 4 10.500 8.500 6 14 6c4.500 0 8 2.500 10 6.500C26 8.500 29.500 6 34 6c5.500 0 10 4.500 10 11.500C44 26 39 32 24 43z','red');
const coin=B(O(24,24,20),'gold')+`<circle cx="24" cy="24" r="13.500" fill="#b97a1c" stroke="none"/>`+L('M31 18.700A9 9 0 1 0 32.700 25.500H25.500','ink',8)+L('M31 18.700A9 9 0 1 0 32.700 25.500H25.500','#ffe9a8',4.200);
const gemD='M13 6h22l9 12-20 25L4 18z';
const gem=B(gemD,'gem')+F('M13 6h22l-5.500 12h-11z','#f0596a')+F('M13 6L4 18h14.500z','#ea4a5e')+F('M35 6l9 12H29.500z','#9a1730')+F('M18.500 18h11L24 43z','#bd2039')+F('M29.500 18H44L24 43z','#7b1022')+L('M4 18h40M13 6l5.500 12L24 43l5.500-25L35 6','ink',1.4)+F('M20 7.500l1.200 3.600 3.600 1.200-3.600 1.200-1.200 3.600-1.200-3.600-3.600-1.200 3.600-1.200z','#fff')+`<path d="${gemD}"/>`;
const crown=B('M5 38L6 13l9.500 9L24 7l8.500 15L42 13l1 25z','gold')+B(R(4,34,40,9,2.500),'gold',{li:1.500,sh:2})+F(O(15,38.500,2.400),'red')+F(O(24,38.500,2.400),'red')+F(O(33,38.500,2.400),'red')+B(O(6,11.500,3),'gold',{li:1,sh:1})+B(O(24,6.500,3),'gold',{li:1,sh:1})+B(O(42,11.500,3),'gold',{li:1,sh:1});
const shieldD='M6 9c7 0 13-1.500 18-5.500C29 7.500 35 9 42 9c0 17-4 28-18 36C10 37 6 26 6 9z', shield=c=>B(shieldD,c);
const towerS=B('M9 5h7v5h5V5h6v5h5V5h7v15l-4.500 4v20h-21V24L9 20z','steel')+B('M19.500 44V33c0-6 9-6 9 0v11z','dark',{li:0,sh:0})+L('M14 24h20','ink',2.200);
const castle=B('M4 15h6v5h4v-5h5v7h10v-7h5v5h4v-5h6v29H4z','steel')+B('M17 44V33c0-9 14-9 14 0v11z','wood')+L('M24 27v17','ink',2)+L('M24 22V5','ink',3)+B('M24 3l13 5-13 5z','ember',{li:1,sh:1.500});
const gate=B('M4 44V22C4 10 12 4 24 4s20 6 20 18v22z','steel')+B('M11 44V24c0-8 5-13 13-13s13 5 13 13v20z','wood')+L('M19.500 12v32M28.500 12v32','ink',2)+L('M11 26h26M11 36h26','iron',3.500);
const orc=B('M10 20L1 13c0 8 3 13 9 15zM38 20l9-7c0 8-3 13-9 15z','orc',{li:1,sh:1.500})+B('M9 23C9 11 15 5 24 5s15 6 15 18c0 6-1 10-3 13-3 5-7 7-12 7s-9-2-12-7c-2-3-3-7-3-13z','orc')+L('M13 18l8 4M35 18l-8 4','ink',3.500)+F(O(17.500,24,2.800),'gold')+F(O(30.500,24,2.800),'gold')+F('M14 31h20c0 6-4 9-10 9s-10-3-10-9z','ink')+F('M15.500 33.500l3-8.500 3 8.500zM32.500 33.500l-3-8.500-3 8.500z','#fff')+L('M15.500 33.500l3-8.500 3 8.500M32.500 33.500l-3-8.500-3 8.500','ink',1.600);
const clock=B(O(24,24,20),'bone')+L('M24 12v12l8 5','ink',4), upD='M24 3l19 20H33v21H15V23H5z', up=B(upD,'green');
const gear=B((()=>{let q=[];for(let i=0;i<8;i++){const a=i*Math.PI/4;for(const[o,r]of[[-.28,15],[-.19,21.500],[.19,21.500],[.28,15]])q.push([24+Math.cos(a+o)*r,24+Math.sin(a+o)*r])}return P(q)})(),'steel')+B(O(24,24,6.500),'dark',{li:0,sh:0});
const bubble=B('M10 5h28q6 0 6 6v18q0 6-6 6H25L13 45V35h-3q-6 0-6-6V11q0-6 6-6z','bone');
const video=B(R(3,8,42,32,6),'bone')+B('M18.500 15.500L33 24l-14.500 8.500z','red',{li:1,sh:1.800});
const boot=B('M12 4h16v18l11 5c5 2 6 5 6 10H12z','wood')+B(R(9,36,37,7,2.500),'dark',{li:1,sh:1})+L('M13 12h14','ink',2.200);
const lines=y=>[0,8,16].map((d,i)=>T(`M${i==1?2.500:5} ${y+d}h${i==1?7:5.500}`,'bone',2.600)).join('');
const chestB=B(R(4,24,40,19,3),'wood')+L('M13 25v18M35 25v18','gold',4)+B(R(19,22,10,11,2),'gold',{li:1,sh:1.500})+F(O(24,27.500,1.700),'ink');
const chestOf=t=>t+chestB, lid=B('M4 24c0-10 4-15 11-15h18c7 0 11 5 11 15z','wood')+L('M13 10v14M35 10v14','gold',4);
const three=(g,k,a,b,c)=>at(g,a[0],a[1],k)+at(g,b[0],b[1],k)+at(g,c[0],c[1],k);
const chestGem=chestOf(three(gem,.4,[4,6],[25,6],[13,1])), chestCoin=chestOf(three(coin,.4,[4,6],[25,6],[13,1]));
const chestShut=lid+chestB;
const wall=B('M3 19h8v-7h8v7h10v-7h8v7h8v25H3z','steel')+L('M3 28h42M3 36h42M16 28v8M32 28v8M24 19v9M24 36v8M9 36v8M39 36v8','ink',1.900);
const loopD='M24 6A18 18 0 1 0 42 24', loop=(g,k=.5)=>L('M31 7.200A18.500 18.500 0 1 0 42 20','ink',10.500)+L('M31 7.200A18.500 18.500 0 1 0 42 20','green',5)+B('M28 -1l14 8.500-14 9z','green',{li:1,sh:1.500})+at(g,24-24*k,25.500-24*k,k,2.700);
const trophy=B('M13 5h22v12c0 8-4 13-11 13s-11-5-11-13z','gold')+T('M13 9H5.500c0 8 3 12 9 12.500M35 9h7.500c0 8-3 12-9 12.500','gold',2.600)+B('M13 5h22v12c0 8-4 13-11 13s-11-5-11-13z','gold')+B('M21 30h6v6h7v8H14v-8h7z','gold');
const num=(d,w=3.200)=>L(d,'ink',w), medal=(c,d)=>B('M11 3h11l4 14-8 4zM37 3H26l-4 14 8 4z','red')+B(O(24,29,15),c)+num(d,4);
const podium=B('M3 44V29h14v15z','steel')+B('M31 44V33h14v11z','wood')+B('M16 44V20h16v24z','gold')+L('M22.500 28.500l2.500-2v11','ink',3)+B(starD(24,10,8.500,4),'gold',{li:1.200,sh:1.500});
const person=B('M5 44c0-22 38-22 38 0z','blue')+B(O(24,15,11),'bone');
const speaker=B('M4 18h9L25 7v34L13 30H4z','bone');
const cross=T('M31 17l12 13M43 17L31 30','red',3.500);
const slash=T('M8 41L40 7','red',4.500);
const lockI=T('M15 23v-7c0-12 18-12 18 0v7','steel',4)+B(R(7,21,34,23,5),'gold')+L('M24 30v6','ink',5);
const globe=B(O(24,24,20),'blue')+L('M4.500 24h39M24 4c-13 12-13 28 0 40M24 4c13 12 13 28 0 40M8 14h32M8 34h32','ink',2);
const flake=T('M24 5v38M7.500 14.500l33 19M40.500 14.500l-33 19','ice',4)+L('M19 8l5 5 5-5M19 40l5-5 5 5M9 20l6-2-1-6M39 28l-6 2 1 6M39 20l-6-2 1-6M9 28l6 2-1 6','ice',2.600);
const bolt=B('M29 2L8 27h13l-4 19 23-28H27z','gold');
const gift=B(R(7,20,34,24,3),'red')+B(R(20,20,8,24),'gold',{li:1,sh:1.500})+T('M24 12C13 12 11 3 17 4c5 0 7 8 7 8s2-8 7-8c6-1 4 8-7 8','gold',2.400)+B(R(4,12,40,10,3),'red')+B(R(20,12,8,10),'gold',{li:1,sh:1.500});
const burst=B(starD(24,24,23,13.500,8),'ember',{li:1.500,sh:2})+F(starD(24,24,13,7.500,8),'#ffd66b');
const banner=T('M9 5v39','wood',3.500)+B('M10 6h33v26l-8-5.500-8.500 5.500-8-5.500L10 32z','blue')+F('M23 8.500h6.500V14H35v6h-5.500v5.500H23V20h-5.500v-6H23z','bone');
const pencil=B(P([[18,10],[30,10],[30,34],[18,34]],45),'gold')+B(P([[18,3],[30,3],[30,11],[18,11]],45),'red',{li:1,sh:1.500})+B(P([[18,34],[30,34],[24,46]],45),'bone',{li:.8,sh:1})+F(P([[21.500,41],[26.500,41],[24,46]],45),'ink');
const x2=L('M2 24l13 15M15 24L2 39M21 27c1-7 13-7 13 0 0 5-13 9-13 13h14','ink',10)+L('M2 24l13 15M15 24L2 39M21 27c1-7 13-7 13 0 0 5-13 9-13 13h14','#fff',4.500);
const plusS=B('M17 4h14v13h13v14H31v13H17V31H4V17h13z','green');
const army3=at(helm(),9.5,-3,.6)+at(helm(),-3.5,18,.6)+at(helm(),22.5,18,.6);  // three separate helmets: overlapping ones looked like horns
const upg=(g,k=.86)=>at(g,-1.500,-1,k)+sub(up,.5), minis=(g,s,k=.86,q=.52)=>at(g,-1.500,-1,k)+sub(s,q);
const token=(g,c)=>B(P([[24,2],[43.500,13],[43.500,35],[24,46],[4.500,35],[4.500,13]]),c)+g;
const starG=B(starD(24,25.500,22,10),'gold');
const board=B(R(7,6,34,39,4),'bone')+B(R(16,2,16,9,3),'wood',{li:1,sh:1.500})+L('M13 21l4 4 6-7M13 34l4 4 6-7','#4b8b34',4)+L('M28 22h7M28 35h7','ink',3.200);
const bubbleDots=bubble+F(O(14,20,3)+O(24,20,3)+O(34,20,3),'ink');
const stall=B('M7 21h34v23H7z','bone')+B('M12 28h11v16H12z','wood',{li:1,sh:1.500})+B(R(27,28,10,8,1),'ice',{li:1,sh:1})+B('M7 4h34l4 15c0 7-9 7-10.500 1-1 6-9.500 6-10.500 0-1 6-9.500 6-10.500 0C12 26 3 26 3 19z','red')+F('M15 5.500h6l-2 14c-1 3-6 3-6.500 0zM27 5.500h6l2.500 14c-1 3-6 3-6.500 0z','bone')+L('M7 4h34l4 15c0 7-9 7-10.500 1-1 6-9.500 6-10.500 0-1 6-9.500 6-10.500 0C12 26 3 26 3 19z','ink',3);
const calendar=B(R(4,8,40,36,4),'bone')+B('M8 8h32a4 4 0 0 1 4 4v7H4v-7a4 4 0 0 1 4-4z','red')+T('M14 4v7M34 4v7','steel',2.600);
const flagGift=T('M9 45V4','wood',3.4)+B('M11 4c9-4 17 5 31 0v22c-14 5-22-4-31 0z','ember')+at(gift,17.5,17.5,.64);   // reach the level, get the prize
const steps=B('M4 44V34h11v-9h11v-9h18v28z','steel')+L('M15 34h29M26 25h18','ink',1.900)+T('M34 16V3','wood',2)+B('M35 2l10 4-10 4.500z','ember',{li:.8,sh:1});
const sack=(k=1)=>B('M17 13C6 21 3 28 4 36c1 7 7 8 20 8s19-1 20-8c1-8-2-15-13-23z','wood')+B('M14 3l10 4 10-4-3 11H17z','wood')+L('M16 14h16','gold',3.500);
const arrowsOut=T('M12 24h24','ember',4)+B('M15 14L4.500 24 15 34zM33 14l10.500 10L33 34z','ember',{li:1,sh:1.500});
const mapF=B('M3 10l13-5 16 5 13-5v33l-13 5-16-5-13 5z','bone')+L('M16 5v33M32 10v33','ink',2)+T('M8 32c5-10 9 0 12-6s6-2 9-6','red',2.200)+T('M35 14l6 6M41 14l-6 6','red',2);
const book=B('M24 9C18 4 10 4 3 6v34c7-2 15-2 21 3 6-5 14-5 21-3V6c-7-2-15-2-21 3z','bone')+L('M24 9v34','ink',2.200)+L('M30 17c1-5 9-4 8 1-.500 3-4 3-4 7M34 31v.500','ink',3.200)+L('M8 14c4-1 8-1 11 1M8 22c4-1 8-1 11 1M8 30c4-1 8-1 11 1','iron',2.400);
const target=B(O(24,24,20),'bone')+B(O(24,24,13),'red',{li:0,sh:0})+B(O(24,24,6),'bone',{li:0,sh:0});
const bow=T('M13 4c24 7 24 33 0 40','wood',4)+L('M13 4v40','bone',2)+T('M4 24h31','steel',2.600)+B('M33 15l13 9-13 9z','steel',{li:1,sh:1.500});
const chain=T('M13 34l8-10 5 6 9-14','gold',3.500)+at(orc,-1,25,.46,2.600)+at(orc,26.500,-1,.46,2.600);
const flagS=T('M10 4v40','wood',3.500)+B('M11 6h33l-8 10.500 8 10.500H11z','ember')+B(starD(22,17,7,3.200),'gold',{li:.8,sh:.8});
// ---- the set: id: [name, svg, what it means]
// the flame of the icons: the shape stays, inside it glows softly like the fire of the battle (Wesley, 2026-12-27)
const glowing=d=>{const i='k'+(++n),b=(c,k)=>`<g transform="translate(24 ${31+(1-k)*5}) scale(${k}) translate(-24 -31)"><path d="${d}" fill="${c}" stroke="none" filter="url(#${i}b)"/></g>`;
 return `<filter id="${i}b" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="2.6"/></filter><clipPath id="${i}"><path d="${d}"/></clipPath><path d="${d}" fill="#dc4a1a" stroke="none"/><g clip-path="url(#${i})">${b('#ff7a1c',.92)}${b('#ffb63a',.7)}${b('#fff3c0',.42)}</g><path d="${d}" fill="none"/>`};
const fireD='M24 2c3 9 16 14 16 27 0 10-7 16-16 16S8 39 8 29c0-7 5-10 6-18 4 2 5 5 5 8 4-4 5-10 5-17z', fireI=glowing(fireD), brandI=T('M24 26v19','wood',4)+at(fireI,8,0,.68);
const IC={
'Money':{
 gold:['Gold',coin,'Earned in battle. Buys troop levels.'],
 diamond:['Diamonds',gem,'Premium money. Buys ranks, slots, heroes and towers.'],
 glory:['Glory',crown,'You get it from Prestige. Levels up heroes and towers.'],
 sigil:['Sigils',token(at(starG,7.500,7,.69),'violet'),'From events, the Hero Pass and offers. Buys hero and tower stars.'],
 crest:['Crests',shield('red')+at(towerS,10.500,9,.56),'Event money. Buys castle upgrades.'],
 ticket:['Name change ticket',minis(B('M3 11h42v9c-5 0-5 8 0 8v9H3v-9c5 0 5-8 0-8z','bone')+at(person,12.500,13.500,.46),pencil,.94),'Changes your chat name once.']},
'Main screen buttons':{
 settings:['Settings',gear,'Sound, language, privacy and this glossary.'],
 daily:['Daily rewards',calendar+at(gift,12.500,19.500,.47),'A reward for each day you come back.'],
 missions:['Missions',board,'Daily and weekly tasks with rewards.'],
 heropass:['Hero Pass',B(R(3,9,42,30,5),'violet')+B(starD(24,24,12,5.2),'gold',{li:1,sh:2})+L('M10 15v0M10 24v0M10 33v0M38 15v0M38 24v0M38 33v0','ink',4),'Rewards for every 10 maps you clear, new each month.'],
 offer:['Special offer','<g transform="rotate(-8 24 24)">'+B('M4 23L22 5h20v20L24 43z','red')+B(O(35,12,3),'bone',{li:0,sh:0})+L('M21.500 18.500v14M14.500 25.500h14','bone',5)+'</g>','A pack for real money. A new one comes every 2 days.'],
 boost:['Gold x2',at(coin,2,-2,.84)+at(x2,7,8,.88,2.900),'Doubles all gold for 1 hour.'],
 castle:['Castle event',castle,'The castle event.'],
 activities:['Event activities',flagGift,'Rewards for reaching levels in the event.'],
 chat:['Chat',bubbleDots,'Talk to other players.'],
 back:['Back',B('M22 5L3 24l19 19V32h23V16H22z','bone'),'Goes to the screen before.'],
 close:['Close',B(P([[19,3],[29,3],[29,19],[45,19],[45,29],[29,29],[29,45],[19,45],[19,29],[3,29],[3,19],[19,19]],45),'bone'),'Closes the popup.']},
'Tabs':{
 army:['Army',army3,'Your troops.'],
 heroes:['Heroes',hero,'Your heroes.'],
 towers:['Towers',towerS,'Your towers.'],
 shop:['Shop',stall,'Packs, chests and boosts.'],
 ranking:['Ranking',podium,'Your place in the event.'],
 prestige:['Prestige',loop(crown,.56),'Start over from map 1 and get Glory.'],
 prestige_ev:['Event Prestige',loop(shield('red')+at(towerS,10.500,9,.56),.54),'Start the event over and get Crests.'],
 prizes:['Prizes',trophy,'What each place in the ranking wins.']},
'Battle numbers':{
 orcs:['Orcs',orc,'Orcs beaten and orcs to beat on this map.'],
 troops:['Troops',helm(),'Troops alive now.'],
 map:['Map',mapF,'The map you are on.'],
 level:['Level',flagS,'Goes up every 10 maps.'],
 base:['Base health',minis(gate,heart,.9,.54),'What you defend. At 0 you lose the map.'],
 timer:['Time left',clock,'Time until it ends.']},
'Troop, hero and tower numbers':{
 levelup:['Unit level',up,'The unit\'s level.'],
 rank:['Rank',B('M24 3l19 15v11L24 14 5 29V18zM24 19l19 15v11L24 30 5 45V34z','violet'),'Bought with diamonds, up to 50.'],
 star:['Hero stars',starG,'Each star adds a power.'],
 damage:['Damage',sword,'How hard it hits.'],
 life:['Life',heart,'How much damage it can take.'],
 attackspeed:['Attack speed',minis(sword,clock,.95),'Attacks per second.'],
 movespeed:['Move speed',lines(12)+boot,'How fast it walks.'],
 range:['Range',arrowsOut+T('M2.500 9v30M45.500 9v30','bone',2),'How far it can hit.'],
 area:['Damage area',L(O(24,24,20.500),'ink',7)+L(O(24,24,20.500),'bone',2.600)+at(burst,5,5,.79,2.200),'How wide the hit is.'],
 single:['Single target',target,'Hits one enemy at a time.'],
 rate:['Troops per second',minis(helm(),clock,.9),'How fast new troops arrive.']},
'Roles and powers':{
 melee:['Melee',swords,'Fights up close.'],
 ranged:['Ranged',bow,'Shoots from far away.'],
 support:['Support',banner,'Helps the units near it.'],
 armybonus:['Army bonus',at(army3,-1.500,-3,.92)+sub(up,.5),'Makes the whole army stronger.'],
 heal:['Heal',minis(heart,plusS,.9),'Gives life back.'],
 guard:['Protection',shield('blue'),'Troops take less damage.'],
 haste:['Faster attacks',minis(swords,bolt,.9,.6),'Troops nearby attack faster.'],
 slow:['Slow',minis(boot,flake,.92,.62),'Orcs walk slower.'],
 chain:['Chain hit',chain,'The hit jumps to more orcs.']},
'Shop':{
 starter:['Starter pack',minis(gift,gem,.92,.56),'Diamonds and a gold boost, once.'],
 noads:['Remove ads',video+slash,'No more ads. Ad rewards come at once.'],
 watchad:['Watch ad',video,'Watch a short video to get it.'],
 pouch:['Pouch of diamonds',at(sack(),7,8,.72)+at(gem,14,20.500,.44),'100 diamonds.'],
 bag:['Bag of diamonds',sack()+at(gem,6,18,.44)+at(gem,21,18,.44)+at(gem,13.500,22,.46),'550 diamonds.'],
 chest:['Chest of diamonds',chestGem,'1,200 diamonds.'],
 goldchest:['Gold chest',chestCoin,'Gold worth 2 hours of battle.'],
 pass:['Castle Pass',B('M8 3h32v42l-16-9-16 9z','ember')+at(castle,9.500,6,.6),'More gold and rewards all event.'],
 drums:['War drums',B('M6 16v18c0 13 36 13 36 0V16z','red')+T('M9 27l8 12 7-11 7 11 8-12','gold',2)+`<g>${B('M6 16a18 9 0 1 1 36 0a18 9 0 1 1 -36 0z','bone')}</g>`+T('M10 3l11 12M38 3L27 15','wood',3),'The castle fights at double speed.']},
'Castle upgrades':{
 up_walls:['Strong towers',upg(wall,.92),'Towers hit harder.'],
 up_heroes:['Hero training',upg(hero),'Heroes get more damage and life.'],
 up_chest:['War chest',upg(chestCoin),'More event gold.'],
 up_gate:['Iron gate',at(gate,-1.500,4,.84)+at(heart,20,21,.58,2.600)+at(up,25,-1,.46,2.600),'The gate has more health.'],
 up_start:['Head start',upg(flagS,.92),'Start each Prestige at a higher level.']},
'Chat and account':{
 send:['Send',B('M3 5l43 19L3 43l7-19z','ember')+L('M11 24h16','ink',3),'Sends the message.'],
 room:['Chat room',minis(bubble,globe,.94,.58),'Changes the language room.'],
 chatset:['Chat settings',minis(bubble,gear,.94,.58),'Name, filters and blocked players.'],
 mute:['Mute',speaker+cross,'Hides a player for 24 hours.'],
 block:['Block',minis(person,T('M8 8l32 32M40 8L8 40','red',7),.92),'Hides a player forever.'],
 report:['Report',T('M10 4v40','wood',3.500)+B('M11 6h33l-8 10.500 8 10.500H11z','red')+L('M22 11v6M22 21.500v.300','bone',4),'Tells the moderators.'],
 rename:['Change name',pencil,'Pick another chat name.'],
 account:['Account',person,'Sign in to keep your progress.'],
 language:['Language',globe,'The language of the game.'],
 sound:['Sound',speaker+T('M31 17c4 4 4 10 0 14M37 10c9 8 9 20 0 28','ember',3),'Volume.'],
 privacy:['Privacy',shield('blue')+at(lockI,11.500,9,.54),'What the game may record.'],
 offline:['Offline',minis(globe,B(P([[19,3],[29,3],[29,19],[45,19],[45,29],[29,29],[29,45],[19,45],[19,29],[3,29],[3,19],[19,19]],45),'red'),.94,.5),'No internet connection.']},
'Signs':{
 plus:['Add',B('M18 4h12v14h14v12H30v14H18V30H4V18h14z','bone'),'Adds something new.'],
 check:['Done',L('M7 26l11 11 23-27','ink',16)+L('M7 26l11 11 23-27','#7fd36b',8.500),'Already done or taken.'],
 lock:['Locked',lockI,'You do not have it yet.'],
 revive:['Revive',loop(heart,.56),'Come back with a full base.'],
 info:['Glossary',book,'What every icon means.']},
'Horde Night':{
 campfire:['Bonfire',fireI,'What you defend at night, and your light. At 0 the night starts again.'],
 up_reach:['Bonfire reach',main(fireI)+at(up,25,24,.46,2.600),'The bonfire lights a bigger area.'],
 up_torches:['More torches',at(brandI,-4,6,.8)+at(brandI,15,1,.8),'More torches in each throw.'],
 up_torchfast:['Faster torches',at(brandI,-5,1,.95)+sub(clock,.52),'Less time between throws.'],
 up_flame:['Great Flame',L(O(24,24,20),'ink',8)+L(O(24,24,20),'ember',3.500)+at(fireI,9,7,.62),'A ring of fire that goes off by itself when enough orcs fall.']},
'Events and places':{
 siege:['Castle Siege',castle,'Event: defend the castle.'],
 hunt:['Warlord Hunt',B('M22 14C15 14 9 10 8 1C2 8 4 19 15 23zM26 14C33 14 39 10 40 1C46 8 44 19 33 23z','bone',{li:1,sh:1.500})+at(orc,3.500,7.500,.85),'Event: a boss with a small guard.'],
 horde:['Horde Night',F(O(33,14,13),'#f4ecc8')+L(O(33,14,13),'ink',3)+three(orc,.56,[-2,14],[22,16],[9,21]),'Event: many orcs at night.'],
 first:['1st place',medal('gold','M20.500 25.500l4.500-3.500v14.500'),'Gold medal.'],
 second:['2nd place',medal('steel','M18.500 26c1-6 11-5 10.500 0-.500 4-10 6-10.500 10h11'),'Silver medal.'],
 third:['3rd place',medal('#c98249','M18.500 24c2-4 10-3 9.500 1.500-.300 3-3 3.500-5 3.500 3 0 6 1 6 4 0 5-9 5.500-11 1'),'Bronze medal.']}
};

// ---- second round: chests and daily rewards, three designs each
const band=(d,sh=1.200)=>B(d,'gold',{li:1,sh});
// 1: shut chest seen from the front, what is inside is the big seal on the lock
const shut=t=>B('M4 22C4 11 10 6 17 6h14c7 0 13 5 13 16z','wood')+B(R(4,22,40,21,3),'wood')+band('M4 22C4 14 7 9.500 11 7.500V22zM44 22c0-8-3-12.500-7-14.500V22z')+band('M4 22h7v21H7a3 3 0 0 1-3-3zM44 22h-7v21h4a3 3 0 0 0 3-3z')+band(R(3,19.500,42,6,1.500))+t;
// 2: open chest, lid tipped back, one heap of treasure
const open=(heap)=>B('M6 21L9 6q.800-3 4-3h22q3.200 0 4 3l3 15z','wood')+F('M11 21l2-11q.500-2.500 3-2.500h16q2.500 0 3 2.500l2 11z','#2a1c14')+heap+B(R(4,25,40,19,3),'wood')+band('M4 25h7v19H7a3 3 0 0 1-3-3zM44 25h-7v19h4a3 3 0 0 0 3-3z')+band(R(3,23,42,6,1.500))+B(R(19.500,24,9,11,2),'gold',{li:1,sh:1.500})+F(O(24,28.500,1.700)+R(23,29,2,3.500),'ink');
const heapCoin=B('M9 26c1-9 7-14 15-14s14 5 15 14z','gold')+[[15,19],[33,19],[24,13],[24,21]].map(([x,y])=>B(O(x,y,5.200),'gold',{li:1.200,sh:1.300})+L(`M${x} ${y-1.800}v3.600`,'#b97a1c',1.800)).join('');
const heapGem=at(gem,5.500,10,.36,2.400)+at(gem,25.500,10,.36,2.400)+at(gem,11.500,1.500,.52,2.600);
// 3: small shut chest behind, one big coin or diamond in front
const front=t=>at(shut(B(R(20,22,8,9,2),'gold',{li:1,sh:1.500})),-2.500,-3,.86)+sub(t,.62);
const giftBig=B(R(6,21,36,23,3),'red')+B(R(19.500,21,9,23),'gold',{li:1,sh:1.500})+B('M24 13C19 3 8 0 7.500 7c-.500 6 9 7 16.500 6zM24 13c5-10 16-13 16.500-6 .500 6-9 7-16.500 6z','gold',{li:1.300,sh:1.800})+F('M20 11c-3-4-7.500-5.500-8-3.500-.300 2 4 3.500 8 3.500zM28 11c3-4 7.500-5.500 8-3.500.300 2-4 3.500-8 3.500z','ink')+B(R(3,12.500,42,10,2.500),'red')+B(R(19,12.500,10,10),'gold',{li:1,sh:1.300});
const cal=t=>B(R(4,7,40,37,5),'bone')+B('M9 7h30a5 5 0 0 1 5 5v6H4v-6a5 5 0 0 1 5-5z','red',{li:1.500,sh:2})+T('M14 3.500v7M34 3.500v7','steel',2.800)+t;
const D2={
 chest1:shut(at(gem,13,14.500,.46,2.600)), gold1:shut(at(coin,12.500,13.500,.48,2.600)),
 chest2:open(heapGem), gold2:open(heapCoin),
 chest3:front(gem), gold3:front(coin),
 day1:cal(at(starG,10.500,16.500,.56,2.500)), day2:giftBig, day3:at(giftBig,-1.500,-1.500,.88)+sub(cal(T('M14 30l7 7 13-13','green',4)),.52)};
for(const i of[1,2,3])D2['war'+i]=at(D2['gold'+i],-1.500,-1,.86)+sub(up,.5);

// ---- third round: two more designs for every icon in the game (A is the one in IC)
const FL=(g)=>`<g transform="translate(48 0) scale(-1 1)">${g}</g>`, ROT=(g,a,k=1)=>`<g transform="translate(24 24) rotate(${a}) scale(${k}) translate(-24 -24)">${g}</g>`;
const spd=(y=14,c='bone')=>T(`M3 ${y}h9M1 ${y+9}h9M3 ${y+18}h9`,c,2.600), ring=(c,r=20.500,w=3)=>L(O(24,24,r),'ink',w+4.500)+L(O(24,24,r),c,w);
const axe=(a=40)=>ROT(B(R(21.500,3,5.500,42,2),'wood',{li:1,sh:1.500})+B('M27 6c6 0 11-1 15-5 3 7 3 17 0 24-4-4-9-5-15-5zM21 9l-9-3v14l9-3z','steel'),a);
const redGem=(k=1)=>gem, gem2D='M16 4h16l12 12v16L32 44H16L4 32V16z', gem2=B(gem2D,'gem')+B('M18 12h12l7 7v10l-7 7H18l-7-7V19z','#e8485c',{li:1.500,sh:2})+L('M16 4l2 8M32 4l-2 8M44 16l-7 3M44 32l-7-3M32 44l-2-8M16 44l2-8M4 32l7-3M4 16l7 3','ink',1.400)+F(starD(18,18,5,1.500,4),'#fff');
const gem3D='M24 2l15 13v18L24 46 9 33V15z', gem3=B(gem3D,'gem')+F('M24 2l15 13-8 4H17l-8-4z','#ee5a6b')+F('M17 19h14v11H17z','#d42a41')+F('M39 15v18l-8-3V19z','#9a1730')+F('M9 33l8-3h14l8 3-15 13z','#7b1022')+L('M9 15l8 4h14l8-4M17 19v11l-8 3M31 19v11l8 3M17 30h14M24 2l-7 17M24 2l7 17M17 30l7 16 7-16','ink',1.300)+F(starD(18,13,5,1.500,4),'#fff')+`<path d="${gem3D}"/>`;
const coinE=(x,y)=>B(`M${x} ${y}a13 5 0 0 1 26 0v6a13 5 0 0 1-26 0z`,'gold',{li:1.500,sh:1.500})+B(`M${x} ${y}a13 5 0 0 1 26 0a13 5 0 0 1-26 0z`,'#ffd66b',{li:1,sh:1});
// four whole leaves on each side, open at the bottom (Wesley's pick, 2026-12-27)
const laurel=()=>[0,1,2,3].map(i=>{const d=113+i*37,a=d*Math.PI/180,x=24+Math.cos(a)*18.800,y=24+Math.sin(a)*18.800;return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${d+192}) scale(.925 .74)">${B('M0 9C-6 4-5-4 0-9 5-4 6 4 0 9z','gold',{li:1,sh:1.200})}</g>`}).join('');
const wreath=()=>`<g stroke-width="2.3">${laurel()+FL(laurel())}</g>`+at(starG,9.120,8.500,.62);
const crown2=F('M9 34c-2-22 32-22 30 0z','red')+L('M9 34c-2-22 32-22 30 0z')+B('M3 38L5 17l9 8 10-15 10 15 9-8 2 21z','gold')+B(R(3,34,42,9,3),'gold',{li:1.500,sh:2})+B(O(24,9,4),'red',{li:1,sh:1});
const tw=at(towerS,10.500,9,.56), shT=shield('red')+tw;
const pennant=(c,g)=>T('M5 6h38','wood',3.500)+B('M9 7h30v36l-15-8-15 8z',c)+g;
const seal=(c,g)=>B(starD(24,24,22.500,18.500,12),c,{li:1.500,sh:2.400})+g;
const sliders=T('M5 12h38M5 24h38M5 36h38','steel',2.800)+B(O(31,12,5.500),'gold',{li:1,sh:1.500})+B(O(15,24,5.500),'gold',{li:1,sh:1.500})+B(O(29,36,5.500),'gold',{li:1,sh:1.500});
const wrench=ROT(B('M17 2v11h14V2c8 4 9 16 1 21v18c0 7-16 7-16 0V23C8 18 9 6 17 2z','steel'),40);
const scroll=(g)=>B('M10 8h28v32H10z','bone')+B(R(4,3,40,9,4.500),'wood',{li:1,sh:1.500})+B(R(4,36,40,9,4.500),'wood',{li:1,sh:1.500})+g;
const keep=T('M24 14V3','wood',2)+B('M25 1l12 4-12 5z','ember',{li:.8,sh:1})+B('M9 14h7v5h5v-5h6v5h5v-5h7v30H9z','steel')+B('M18 44V34c0-8 12-8 12 0v10z','wood',{li:1,sh:1.500})+L('M16 25h4M28 25h4','ink',2.400);
const hill=(c)=>B('M2 44L18 18l7 9 5-6 16 23z',c);
const bub2=B('M20 3h20q5 0 5 5v13q0 5-5 5h-2v7l-8-7H20q-5 0-5-5V8q0-5 5-5z','steel')+B('M8 15h20q5 0 5 5v11q0 5-5 5H17l-8 8v-8H8q-5 0-5-5V20q0-5 5-5z','bone');
const bubL=bubble+L('M12 15h24M12 24h15','ink',3.600);
const wing=B('M44 6c-2 16-10 24-24 25l2-6-7 0 4-6-6-2C24 16 30 6 44 6z','bone',{li:1.500,sh:2});
const sword2=(k=.8,a=45)=>at(ROT(swordAt(0),a),24-24*k,24-24*k,k);
const bag2=T('M16 16c-1-16 17-16 16 0','wood',3)+B('M6 14h36l3 30H3z','ember')+at(gem,14.500,20,.4,2.600);
const cart=T('M2 7h7l6 25h24','steel',3)+B('M10 12h35l-5 16H15z','red')+L('M22 13l2 14M33 13l-1 14','ink',2)+B(O(18,40,4.500),'iron',{li:1,sh:1})+B(O(36,40,4.500),'iron',{li:1,sh:1});
const listP=B(R(4,4,40,40,5),'bone')+B(R(9,8,30,9,2),'gold',{li:1,sh:1.500})+B(R(9,20,24,8,2),'steel',{li:1,sh:1.500})+B(R(9,31,18,8,2),'#c98249',{li:1,sh:1.500});
const med1=B('M13 26l-5 19 9-3 7 5 7-5 9 3-5-19z','red')+B(starD(24,19,18.500,15,12),'gold')+num('M20 14.500l5-4v17',4);
const loop2=(g,k=.5)=>[0,180].map(a=>ROT(L('M6 20A18.500 18.500 0 0 1 36 10','ink',10)+L('M6 20A18.500 18.500 0 0 1 36 10','green',4.500)+B('M33 1l12 13-15 3z','green',{li:1,sh:1.500}),a)).join('')+at(g,24-24*k,24-24*k,k,2.700);
const loopS=loop('',0), hornO=B('M22 14C15 14 9 10 8 1C2 8 4 19 15 23zM26 14C33 14 39 10 40 1C46 8 44 19 33 23z','bone',{li:1,sh:1.500})+at(orc,3.500,7.500,.85);
const bust=(c='blue')=>B('M4 45c0-17 8-19 20-19s20 2 20 19z',c)+at(helm(),7.500,0,.69);
const shieldS=k=>at(shield('blue'),0,0,k);
const pin=B('M24 46C13 32 8 26 8 18a16 16 0 0 1 32 0c0 8-5 14-16 28z','red')+B(O(24,18,6),'bone',{li:0,sh:0});
const hour=B('M10 5h28c0 12-9 14-9 19s9 7 9 19H10c0-12 9-14 9-19s-9-7-9-19z','ice')+F('M15 11h18c-2 5-6 7-9 9-3-2-7-4-9-9zM14 41c1-6 7-8 10-8s9 2 10 8z','gold')+B(R(6,2,36,7,2.500),'wood',{li:1,sh:1.500})+B(R(6,39,36,7,2.500),'wood',{li:1,sh:1.500});
const stopw=B(R(19,1,10,9,2),'steel',{li:1,sh:1.500})+T('M38 9l4 4','steel',3)+B(O(24,27,18),'bone')+B('M24 27V13a14 14 0 0 1 14 14z','red',{li:0,sh:0})+L('M24 14v13h9','ink',3);
const disc=(c,g)=>B(O(24,24,21),c)+g;
const barsUp=B(R(3,29,10,15,1.500),'green',{li:1,sh:1.500})+B(R(16,19,10,25,1.500),'green',{li:1,sh:1.500})+at(up,24,2,.5)+B(R(31,27,10,17,1.500),'green',{li:1,sh:1.500});
const chevU=(y,c)=>L(`M13 ${y}l11-8 11 8`,'ink',9)+L(`M13 ${y}l11-8 11 8`,c,4.500);
const potion=(c,g='')=>B('M18 12h12v8c9 4 14 10 12 18-2 7-34 7-36 0-2-8 3-14 12-18z','bone')+B('M7 31h34c3 12-1 13-17 13S4 43 7 31z',c,{li:1.500,sh:2})+B(R(16,3,16,10,2.500),'wood',{li:1,sh:1.500})+g;
const crossW=(k,c='bone')=>at(B('M17 4h14v13h13v14H31v13H17V31H4V17h13z',c),24-24*k,24-24*k,k,2.600);
const foot=(x,y)=>B(`M${x} ${y}c-9 0-10 9-7 16 2 5 10 5 12 0 2-6 3-16-5-16z`,'bone',{li:1,sh:1.500})+B(`M${x-6} ${y+20}h11c1 10-11 10-11 0z`,'bone',{li:1,sh:1});
const ruler=ROT(B(R(-1,14,50,20,2),'gold')+L('M6 15v8M13 15v5M20 15v8M27 15v5M34 15v8M41 15v5','ink',2.600),-35);
const bomb=T('M32 13c2-7 8-8 11-5','wood',2.600)+F(starD(43,7,6,2.500,6),'#ffd66b')+L(starD(43,7,6,2.500,6),'ink',1.600)+B(R(24,9,12,9,2),'iron',{li:1,sh:1})+B(O(21,29,16.500),'iron');
const cross2=c=>T('M24 1v11M24 36v11M1 24h11M36 24h11',c,3);
const tent=B('M24 4l21 40H3z','red')+B('M24 16l9 28H15z','dark',{li:0,sh:0})+L('M24 4v12','ink',2)+T('M24 5V1','wood',2);
const arrow1=ROT(T('M24 44V10','wood',3)+B('M24 0l9 13H15z','steel',{li:1,sh:1.500})+B('M24 35l8 5v8l-8-5-8 5v-8z','red',{li:1,sh:1.500}),45);
const horn=B('M4 18c12 2 22-3 30-14 8 5 12 14 11 24-14-2-26 4-32 14C6 38 2 28 4 18z','bone')+B('M34 4c8 5 12 14 11 24l-5-1c0-8-3-14-9-19z','gold',{li:1,sh:1.500})+L('M14 19l8 14','gold',4);
const staff=T('M24 20v26','wood',3.500)+B(O(24,15,13),'blue')+F(starD(24,15,9,3,4),'#fff');
const snail=B('M3 42c0-6 6-8 12-8h20c4 0 3-9 4-14l7 2c0 12-3 20-10 20z','ice')+B(O(21,25,14),'wood')+L('M21 25c0-4 6-4 6 1 0 7-12 7-12-1 0-10 15-11 18-2','ink',2.600)+T('M41 20l-3-8M44 21l2-8','ice',2);
const ball=T('M8 7h10M18 7c6 2 4 10 8 14','steel',3)+B(R(2,3,13,9,4),'steel',{li:1,sh:1.500})+B(O(29,30,15),'iron');
const link=a=>`<g transform="rotate(${a} 24 24)">`, links=ROT(L(R(1,16,25,16,8),'ink',10)+L(R(1,16,25,16,8),'gold',5)+L(R(22,16,25,16,8),'ink',10)+L(R(22,16,25,16,8),'gold',5)+L('M9 16h9M18 32h-9','gold',5),-40,.86);
const pack=T('M16 9c0-9 16-9 16 0','wood',2.600)+B('M8 18C8 9 14 7 24 7s16 2 16 11v26H8z','green')+B(R(12,25,24,15,3),'wood',{li:1,sh:1.500})+L('M8 20h32','ink',2.200)+at(gem,16.500,22,.32,2.400);
const tv=T('M15 3l9 9 9-9','steel',2.400)+B(R(3,11,42,30,5),'wood')+B(R(8,16,25,20,3),'bone',{li:0,sh:0})+B('M16 20l10 6-10 6z','red',{li:.8,sh:1})+F(O(39,20,2)+O(39,28,2),'ink');
const mega=B('M4 18h10L38 5v36L14 30H4z','ember')+T('M12 32l4 12','wood',4)+L('M38 5v36','ink',3)+B('M38 17c8 0 8 12 0 12z','bone',{li:1,sh:1});
const ban=L(O(24,24,19.500)+'M10.500 10.500l27 27','ink',9.500)+L(O(24,24,19.500)+'M10.500 10.500l27 27','red',5);
const jar=B('M10 14h28c6 6 6 30 0 30H10c-6 0-6-24 0-30z','ice')+at(gem,7,24,.36,2.400)+at(gem,23.500,24,.36,2.400)+at(gem,15,16,.38,2.400)+B(R(10,4,28,10,3),'wood',{li:1,sh:1.500});
const crate=(g)=>g+B('M3 23h42v21H3z','wood')+L('M3 30h42M3 37h42','ink',1.800)+B(R(5,21,6,23),'gold',{li:1,sh:1})+B(R(37,21,6,23),'gold',{li:1,sh:1});
const dumb=ROT(T('M10 24h28','steel',5)+B(R(3,11,9,26,3),'iron',{li:1.500,sh:2})+B(R(36,11,9,26,3),'iron',{li:1.500,sh:2}),-30,.95);
const port=B('M4 44V8h40v36z','steel')+F('M11 16h26v28H11z','ink')+L('M17.500 16v26M24 16v26M30.500 16v26','iron',3)+L('M11 23h26M11 32h26','iron',3)+L('M11 44V16h26v28','ink',2.600);
const envel=B(R(3,9,42,31,4),'bone')+L('M5 12l19 16 19-16M5 38l14-14M43 38L29 24','ink',2.800);
const arrR=B('M4 17h20V6l21 18-21 18V31H4z','ember');
const door=B(R(9,3,30,42,2),'wood')+B(R(14,8,20,14,1.500),'wood',{li:1,sh:1.500})+B(O(32,28,2.800),'gold',{li:.8,sh:.8});
const idc=B(R(2,8,44,33,5),'bone')+at(person,6,13,.46)+L('M31 18h9M31 25h9M31 32h6','ink',3);
const chk=(k,c='green',w=6)=>at(L('M9 25l10 10 20-22','ink',w+7)+L('M9 25l10 10 20-22',c,w),24-24*k,24-24*k,k);
const qm='M16.500 17c1-11 16-10 15 0-.600 6-7.500 5-7.500 12M24 36v.500';
const magn=T('M31 31l12 12','wood',5)+B(O(20,20,16.500),'ice')+at(L(qm,'ink',6),5,4,.64,6);
const xs=B(P([[19,3],[29,3],[29,19],[45,19],[45,29],[29,29],[29,45],[19,45],[19,29],[3,29],[3,19],[19,19]],45),'bone');
const gems2=at(gem,-1,13,.66)+at(gem,18.500,2,.6), pile=at(gem,2,1,.42,2.500)+at(gem,25,1,.42,2.500)+at(gem,-2,22,.5,2.500)+at(gem,26,22,.5,2.500)+at(gem,9.500,8,.62,2.600);
const heroStar=hero+at(starG,14,19,.4,2.600), wingH=FL(at(wing,24,2,.58,2.600))+at(wing,24,2,.58,2.600)+at(B(helmD,'gold')+L('M24 6v16','ink',2.4)+L('M9 25h30','ink',2.2),5,7,.79);
const roofT=B('M24 1l17 18H7z','red')+B('M11 19h26v25H11z','steel')+B('M19 44V34c0-7 10-7 10 0v10z','wood',{li:1,sh:1.500})+L('M24 24v5','ink',3);
const bigTower=B('M4 4h9v6h6V4h10v6h6V4h9v17H4z','steel')+B('M9 21h30v23H9z','steel')+T('M24 27v10','dark',1)+B('M20 44V34c0-6 8-6 8 0v10z','dark',{li:0,sh:0})+L('M24 24v4','ink',3);
const ALT={
 gold:[['Two coins',at(coin,15,0,.68)+at(coin,-1,13,.72)],['Stack of coins',coinE(3,37)+coinE(5,29)+coinE(2,21)+at(coin,17,1,.64)]],
 diamond:[['Tall cut',gem3],['Square cut',gem2]],
 glory:[['Crown with red cap',crown2],['Laurel and star',wreath()]],
 sigil:[['Violet shield',shield('violet')+at(starG,10.500,8,.56)],['Violet seal',seal('violet',at(starG,10,9,.58))]],
 crest:[['Hanging banner',pennant('red',at(towerS,12,9,.5))],['Red seal',seal('red',at(towerS,11.500,11.500,.52))]],
 ticket:[['Name tag',minis(B(R(2,10,44,31,5),'bone')+F('M4 12h40v8H4z','red')+L('M2 20h44','ink',2.400)+L('M11 30h26','ink',4),pencil,.92)],['Pencil and line',L('M4 43h40','ink',7)+L('M4 43h40','bone',2.600)+at(pencil,4,-3,.86)]],
 settings:[['Sliders',sliders],['Wrench',wrench]],
 missions:[['Scroll with checks',scroll(L('M15 19l3 3 5-6M15 30l3 3 5-6','#4b8b34',3.600)+L('M28 19h6M28 30h6','ink',3))],['Scroll with a mark',scroll(L('M24 16v9M24 31v.500','red',5.500))]],
 boost:[['Coin and lightning',minis(coin,bolt,.94,.64)],['x2 on a burst',at(burst,-1,-1,1.040)+at(x2,5,3,.84,2.900)]],
 castle:[['Tall keep',keep],['Castle and shield',minis(castle,shield('blue'),.94,.58)]],
 activities:[['Flag on a mountain',hill('iron')+T('M18 18V3','wood',2)+B('M19 2l13 4.500-13 5z','ember',{li:.8,sh:1})],['Gift on the steps',B('M3 44V36h13v-9h28v17z','steel')+L('M16 36h28','ink',1.900)+at(gift,18,0,.56)]],
 chat:[['Two bubbles',bub2],['Bubble with text',bubL]],
 back:[['Curved arrow',L('M14 15h15c18 0 18 24 0 24H12','ink',11)+L('M14 15h15c18 0 18 24 0 24H12','bone',5.500)+B('M17 3v24L3 15z','bone',{li:1,sh:1.500})],['Chevron',B('M31 3l8 8-13 13 13 13-8 8L9 24z','bone')]],
 close:[['Red round',disc('red',at(xs,11,11,.54))],['Red cross',B(P([[19,3],[29,3],[29,19],[45,19],[45,29],[29,29],[29,45],[19,45],[19,29],[3,29],[3,19],[19,19]],45),'red')]],
 army:[['Helmet and swords',swords+at(helm(),9.500,9,.6)],['Army banner',pennant('blue',at(helm(),12.500,9,.48))]],
 heroes:[['Winged helmet',wingH],['Helmet with a star',heroStar]],
 towers:[['Wide tower',bigTower],['Tower with a roof',roofT]],
 shop:[['Shopping bag',bag2],['Cart',cart]],
 ranking:[['Medal',med1],['Ranking list',listP]],
 prestige:[['Glory, start over sign',minis(wreath(),loopS,.9,.62)],['Two arrows',loop2(crown,.5)]],
 prestige_ev:[['Crest, start over sign',minis(pennant('red',at(towerS,12,9,.5)),loopS,.9,.62)],['Two arrows',loop2(shT,.5)]],
 prizes:[['Trophy with a star',trophy+at(starG,14.500,5.500,.4,2.600)],['Trophy and coins',minis(trophy,coin,.92,.52)]],
 orcs:[['Horned orc',hornO],['Orc and axe',minis(orc,axe(35),.9,.66)]],
 troops:[['Soldier',bust()],['Helmet and shield',minis(helm(),shield('blue'),.9,.56)]],
 map:[['Map with a pin',at(mapF,-1,6,.88)+at(pin,18,-2,.62)],['Treasure scroll',scroll(T('M13 31c4-9 8-1 12-8','red',2)+T('M28 17l6 6M34 17l-6 6','red',2))]],
 level:[['Flag on a hill',B('M2 44c4-18 40-18 44 0z','green')+T('M22 33V4','wood',3)+B('M23 4l20 7.500L23 19z','ember',{li:1,sh:1.500})],['Hanging flag',pennant('ember',at(starG,12,8,.5))]],
 base:[['Tower and heart',minis(at(bigTower,1,0,.96),heart,.92,.56)],['Heart with a tower',heart+at(towerS,12,8.500,.5)]],
 timer:[['Hourglass',hour],['Stopwatch',stopw]],
 levelup:[['Arrow on a disc',disc('green',crossW(0)+at(B(upD,'bone'),10,9,.58))],['Growing bars',barsUp]],
 rank:[['Rank badge',shield('violet')+chevU(20,'bone')+chevU(31,'bone')],['Chevron and star',B('M24 23l19 14v9L24 34 5 46v-9z','violet')+at(starG,11,-1,.54)]],
 star:[['Star in a disc',disc('violet',at(starG,7.500,6.500,.69))],['Three stars',at(starG,-1,16,.56)+at(starG,22,16,.56)+at(starG,8.500,-1,.64)]],
 damage:[['Axe',axe()],['Hit',B(starD(24,24,23.500,12,8),'red',{li:1.500,sh:2})+F(starD(24,24,12,6.500,8),'bone')]],
 life:[['Heart with a beat',heart+L('M6 23h9l4-8 6 15 4-7h13','#fff',3)],['Red potion',potion('red')]],
 attackspeed:[['Sword with speed lines',spd(6)+at(sword,8,4,.86)],['Sword and arrow round',at(sword,-1,-1,.9)+sub(loopS,.6)]],
 movespeed:[['Boot and arrow',minis(boot,B('M4 17h20V6l21 18-21 18V31H4z','ember'),.94,.58)],['Footprints',foot(14,16)+foot(35,2)]],
 range:[['Reach of a circle',ring('bone')+B(O(24,24,4.500),'ember',{li:.8,sh:1})+T('M26 22L36 12','ember',3)+B('M40.500 7.500l-2 11-9-9z','ember',{li:.8,sh:1})],['Ruler',ruler]],
 area:[['Bomb',bomb],['Orcs in a ring',ring('ember',20.500,3)+three(orc,.36,[4.500,15],[26,15],[15.500,24])]],
 single:[['Arrow in the target',target+at(arrow1,18,-3,.66)],['Orc in the sight',at(orc,8,8,.67)+ring('red',18.500,2.600)+at(cross2('red'),0,0,1)]],
 rate:[['Helmet with speed lines',spd(10)+at(helm(),10,5,.84)],['Tent and clock',minis(tent,clock,.92)]],
 melee:[['Sword and shield',at(sword,-3,-2,.92)+at(shield('blue'),17,17,.64)],['Crossed axes',FL(axe(38))+axe(38)]],
 ranged:[['Arrow',arrow1],['Three arrows',at(arrow1,-3,-3,.72)+at(arrow1,16,-3,.0)+at(arrow1,15,-2,.68)+at(arrow1,7,16,.68)]],
 support:[['Book of prayers',B(R(6,3,36,42,4),'blue')+L('M12 4v40','ink',2.400)+at(crossW(.6),3,-1,1)],['Magic staff',staff]],
 armybonus:[['Army and star',at(army3,-1.500,-3,.92)+sub(starG,.54)],['Banner with arrow',upg(pennant('blue',at(sword,12,8,.5)),.9)]],
 heal:[['Green cross',disc('bone',crossW(.66,'green'))],['Green heart',at(B('M24 43C9 32 4 26 4 17.500 4 10.500 8.500 6 14 6c4.500 0 8 2.500 10 6.500C26 8.500 29.500 6 34 6c5.500 0 10 4.500 10 11.500C44 26 39 32 24 43z','green'),0,0,1)+at(crossW(.5),0,-1.500,1)]],
 guard:[['Steel shield',disc('steel',L(O(24,24,14),'ink',2)+B(O(24,24,6.500),'gold',{li:1,sh:1.500}))],['Helmet and shield',at(helm(),-1,-2,.8)+at(shield('blue'),15,14,.7)]],
 haste:[['Lightning',spd(8)+at(bolt,7,0,1)],['Swords with arrow',upg(swords,.94)]],
 slow:[['Snail',snail],['Boot in ice',B('M4 9l7-6h33v35l-7 7H4z','ice')+L('M4 9h33v36M37 9l7-6','ink',2)+at(boot,8,14,.56)]],
 chain:[['Chain links',links],['Lightning jumps',T('M9 38L21 25l6 5L39 10','gold',3.500)+at(burst,-2,26,.46,2.400)+at(burst,27,-2,.46,2.400)+at(burst,15,17,.34,2.400)]],
 starter:[['Backpack',pack],['Gift, coins, diamond',at(gift,5,-2,.8)+at(coin,-1,25,.48)+at(gem,24,24,.5)]],
 noads:[['Stop sign',B(R(5,12,38,24,3),'bone')+L('M11 31l4-14 4 14M12 27h6M25 17v14h3c8 0 8-14 0-14z','ink',3)+ban],['Megaphone off',mega+slash]],
 watchad:[['Old TV',tv],['Play button',disc('red',B('M17 12l19 12-19 12z','bone',{li:1,sh:2}))]],
 pouch:[['Two diamonds',gems2],['Jar',jar]],
 bag:[['Pile of diamonds',pile],['Crate',crate(three(gem,.42,[4,5],[24,5],[14,0]))]],
 up_walls:[['Wall and sword',minis(wall,sword,.94,.62)],['Tower with arrow',upg(towerS,.92)]],
 up_heroes:[['Weights',upg(dumb,.92)],['Helmet and sword',minis(hero,sword,.92,.62)]],
 up_gate:[['Gate and shield',minis(gate,shield('blue'),.92,.56)],['Bars with arrow',upg(port,.9)]],
 up_start:[['Flag and lightning',minis(flagS,bolt,.94,.62)],['Steps with arrow',upg(steps,.92)]],
 send:[['Arrow',arrR],['Envelope',envel]],
 room:[['Door',minis(door,bubble,.94,.6)],['Two bubbles and globe',minis(bub2,globe,.94,.56)]],
 chatset:[['Bubble with sliders',bubble+at(sliders,11,7,.54,2.200)],['Bubble and wrench',minis(bubble,wrench,.94,.64)]],
 account:[['Person in a circle',disc('blue',B('M10 39c1-15 27-15 28 0-8 7-20 7-28 0z','bone',{li:1,sh:1.500})+B(O(24,17,7.500),'bone',{li:1,sh:1.500}))],['Identity card',idc]],
 check:[['Check on a disc',disc('green',chk(.62,'bone',7))],['Checked box',B(R(4,6,38,38,6),'bone')+at(L('M9 25l10 10 22-28','ink',13)+L('M9 25l10 10 22-28','green',7),4,-1,.9)]],
 info:[['Question mark',disc('blue',L(qm,'ink',9)+L(qm,'bone',5))],['Magnifying glass',magn]]};
IC['Main screen buttons'].daily=['Daily rewards',D2.day2,'A reward for each day you come back.'];
IC.Shop.chest=['Chest of diamonds',D2.chest1,'1,200 diamonds.']; IC.Shop.goldchest=['Gold chest',D2.gold1,'Gold worth 2 hours of battle.'];
IC.Shop.timeskip=['Time skip',hour,'The gold of some hours at once.']; IC.Shop.crown=['Crown',crown,'Bought the Supreme offer in this event.'];
IC['Castle upgrades'].up_chest=['War chest',D2.war1,'More event gold.'];
// ---- Warlord Hunt
const bHorns=B('M9 20C2 19 0 11 2 3c4 6 7 7 12 8zM39 20c7-1 9-9 7-17-4 6-7 7-12 8z','bone',{li:1,sh:1.500}), bHelm=bHorns+B('M8 27C8 13 14 7 24 7s16 6 16 20v12l-9 5V31H17v13l-9-5z','iron')+L('M24 7v17','gold',3)+L('M9 27h30','ink',2.200);
IC['Warlord Hunt']={
 hunt_boss:['Boss',bHorns+at(orc,2.400,6,.9),'The boss of this hunt and his life.'],
 hunt_break:['Break',bHorns+B('M8 27C8 13 14 7 24 7l-3 6 5 4-4 7 1 3zM8 27h15l-1 4h-5v13l-9-5z','iron')+'<g transform="translate(2.500 -1) rotate(7 32 26)">'+B('M27 7.300C36 8.500 40 15 40 27v12l-9 5V31h-5l1-4-1-3 4-7-5-4z','iron')+L('M28.500 27h11','ink',2.2)+'</g>','Breaks the armour of the boss faster.'],
 hunt_dodge:['Dodge',minis(boot,B('M4 17h20V6l21 18-21 18V31H4z','green'),.94,.6),'Chance to get out of the big blow.'],
 hunt_helm:['Boss helmet',bHelm,'Broken: the boss is stunned for a moment.'],
 hunt_shoulder:['Shoulder pads',B('M11 18L5 5l14 7zM21 11l3-9 6 9zM35 15l10-8-4 15z','bone',{li:1,sh:1.500})+B('M5 36C5 17 14 9 25 9s18 9 18 27l-9 4c0-9-4-13-10-13s-9 4-10 13z','iron')+F(O(24,18,2.600),'gold'),'Broken: every hit hurts the boss more.'],
 hunt_weapon:['Boss weapon',B('M20 20h8v26h-8z','wood')+B('M7 5h34v18H7z','iron')+B(R(3,3,9,22,2),'gold',{li:1,sh:2})+B(R(36,3,9,22,2),'gold',{li:1,sh:2}),'Broken: the big blow gets smaller.']};
// Wesley's picks: 1 or 2 = that design of ALT; icons not listed use the one in IC.
const PICK={castle:2,crest:1,glory:2,levelup:1,map:1,movespeed:1,prestige:1,prestige_ev:1,range:2,ranking:1,shop:1,sigil:2,star:1,timer:2,towers:1,up_walls:2};
const FLAT={};for(const g in IC)for(const k in IC[g])FLAT[k]=PICK[k]?[IC[g][k][0],ALT[k][PICK[k]-1][1],IC[g][k][2]]:IC[g][k];
// ---- Event Prestige currency: its own picture in each event (picked by Wesley, 2026-12-24); the siege keeps the crest
const fit=(g,k,x=0,y=0)=>`<g transform="translate(${24+x} ${24+y}) scale(${k}) translate(-24 -24)">${g}</g>`;
const soul=fit(B('M24 1c2 7 16 11 16 26 0 11-7 18-14 20 1-3 0-5-2-6-3 2-4 4-9 5 1-3 0-4-1-5C10 38 8 33 8 27c0-6 3-9 4-15 3 1 5 3 5 6 4-4 7-9 7-17z','#4fd6c0')+F('M24 17c4 3 9 5 9 12 0 6-4 9-9 9s-9-3-9-9c0-7 5-9 9-12z','#c9fff3')+F('M16 25l7 3.500c0 3-1.500 4-3.500 4S16 30 16 25zM32 25l-7 3.500c0 3 1.500 4 3.500 4S32 30 32 25z','ink'),.96);
// the ring goes through the lower edge of the ear: one side in front of it, the other behind
const ringG=O(32.500,34,6.500), ringF='M27.200 30.300A6.500 6.500 0 0 0 33.600 40.400';
const ear=L(ringG,'ink',7)+L(ringG,'gold',3)+B('M7 43C1 30 4 16 15 12c10-3 21-3 31-9-1 8-3 13-6 17l-6-1 2 6c-3 3-6 5-8 8-4 9-12 15-21 10z','orc')+F('M12 34c-2-9 2-15 8-16 5-1 9-2 14-4-2 5-7 8-11 11-3 3-3 5-4 8-2 4-5 4-7 1z','#3d6b2c')+L('M13 27c4-2 6 0 6 4','ink',2.400)+F(O(27.200,30.300,3),'ink')+L(ringF,'ink',7).replace('stroke-width','stroke-linecap="butt" stroke-width')+L(ringF,'gold',3);
const flipX=g=>`<g transform="translate(48 0) scale(-1 1)">${g}</g>`;
for(const[k,n,g,a]of[['hunt','Warlord Souls',soul,soul],['horde','Orc Ears',fit(ear,.93,1),fit(ear,.93,1)]]){
 FLAT['crest_'+k]=[n,g,'Event money.'];FLAT['prestige_'+k]=['Event Prestige',minis(a,loopS,.9,.62),'Start the event over.']}
// the ear faces the same way as in the tab (Wesley, 2026-12-27): smaller, so the arrow leaves its ring in sight
FLAT.prestige_horde[1]=at(ear,-3,-1,.82)+at(loopS,25.500,25,.48,2.600);
// the event upgrade "gate" protects the bonfire at the camp and gives time in the hunt
FLAT.up_fire=['Dry wood',at(fireI,-3,-2,.9)+at(heart,23,25,.5,2.600)+at(up,27,-1,.42,2.600),'The bonfire has more life.'];
FLAT.up_hunt=['Longer hunt',at(FLAT.hunt_boss[1],-2,-2,.86)+sub(clock,.56),'More time to beat each boss.'];
// Glory upgrades of the main game: the picture of the stat with the green arrow of the castle upgrades
for(const[k,of,n,t]of[['up_atk','damage','Sharp weapons','Troops hit harder.'],['up_hp','guard','Strong armor','Troops have more life.'],['up_rate','troops','Reinforcements','More troops per second.'],['up_speed','haste','Game speed','The whole battle runs faster.']])FLAT[k]=[n,upg(FLAT[of][1]),t];
// Strong armor: steel rim with rivets. Head start: the units that gain the levels, with a double arrow (troops in
// the main game, heroes and towers in the events). Wesley's picks, 2026-12-27.
{const inD='M12.500 15c4.500-.4 8-1.600 11.500-4 3.500 2.400 7 3.600 11.500 4-.4 10.500-3 17-11.500 22.500C15.500 32 12.900 25.500 12.500 15z';
const armor=shield('steel')+`<g stroke-width="2.1">${B(inD,'blue',{li:1.400,sh:2})}</g>`+[[9.300,12.200],[38.700,12.200],[24,6.300],[12,28.500],[36,28.500],[24,41.200]].map(([x,y])=>F(O(x,y,1.450),'ink')).join('')+B(O(24,22,6.200),'steel',{li:1.200,sh:1.800});
const chev=y=>B(`M24 ${y}l19 18v9L24 ${y+11} 5 ${y+27}v-9z`,'green',{li:1.600,sh:2.400}), up2=at(chev(1)+chev(20),26.500,24,.48,2.500);
FLAT.up_hp[1]=upg(armor);FLAT.up_start[1]=at(helm(),-1,2,.86)+up2;
FLAT.up_start_ev=['Head start',at(towerS,16.500,-1,.66)+at(hero,-1,8,.68)+up2,FLAT.up_start[2]];}
{// ---- The four offers of the event shop in each event (approved by Wesley, 2026-12-24): each one solid object seen
// from the front that fills the cell, built like the chest.
const teal='#4fd6c0',pale='#c9fff3',CO=(x,y,r=5.2)=>B(O(x,y,r),'gold',{li:1.200,sh:1.300})+L(`M${x} ${y-r*.35}v${r*.7}`,'#b97a1c',1.800);
const shine=(d,w=2)=>L(d,'#ffffff',w).replace('stroke=','opacity=".65" stroke=');
const box=(c,heap,x='')=>B('M6 21L9 6q.800-3 4-3h22q3.200 0 4 3l3 15z',c)+F('M11 21l2-11q.500-2.500 3-2.500h16q2.500 0 3 2.500l2 11z','#2a1c14')+x+heap+B(R(4,25,40,19,3),c)+band('M4 25h7v19H7a3 3 0 0 1-3-3zM44 25h-7v19h4a3 3 0 0 0 3-3z')+band(R(3,23,42,6,1.500))+B(R(19.500,24,9,11,2),'gold',{li:1,sh:1.500})+F(O(24,28.500,1.700)+R(23,29,2,3.500),'ink');
// hunt: open hunter's pouch, coins to the brim, tusk on the cord
const pouch=F('M8 20c0-5 7-8 16-8s16 3 16 8-7 6-16 6-16-1-16-6z','#2a1c14')+L('M8 20c0-5 7-8 16-8s16 3 16 8')+at(heapCoin,0,-3,1,3)+B('M8 20c5 4 27 4 32 0 5 7 6 14 4 19-2 4-7 6-20 6S6 43 4 39c-2-5-1-12 4-19z','wood')+L('M7.500 27.500c8 4.500 25 4.500 33 0','ink',6.500)+L('M7.500 27.500c8 4.500 25 4.500 33 0','gold',2.800)+B('M20 28h8c1 6-1 11-5 15-3-4-4-9-3-15z','bone',{li:1,sh:1.600})+B(R(18.500,26.500,11,5,1.500),'gold',{li:1,sh:1.200});
// hunt: round flask, the soul is the liquid
const flask=B('M18 8h12v9c8 2 14 8 14 15 0 8-8 13-20 13S4 40 4 32c0-7 6-13 14-15z','#dff3fb')+`<clipPath id="kfl"><path d="M18 8h12v9c8 2 14 8 14 15 0 8-8 13-20 13S4 40 4 32c0-7 6-13 14-15z"/></clipPath><g clip-path="url(#kfl)">`+F('M0 29c5-4 8-2 12-1 3-8 8-8 10-13 4 4 3 7 6 9 3-1 3-3 3-4 4 4 4 7 7 8 4 0 6-1 10 1v20H0z',teal)+F('M10 36c4-2 6-9 12-11 3 4 12 3 15 11 0 5-6 8-13 8s-14-3-14-8z',pale)+'</g>'+F('M15 31l8 3.500c0 3-1.800 4.500-4 4.500s-4-2.500-4-8zM33 31l-8 3.500c0 3 1.800 4.500 4 4.500s4-2.500 4-8z','ink')+shine('M9 30c1-4 3-6 6-8',2.400)+L('M18 8h12v9c8 2 14 8 14 15 0 8-8 13-20 13S4 40 4 32c0-7 6-13 14-15z')+B(R(15.500,12,17,5,1.500),'gold',{li:1,sh:1.300})+B(R(17.500,2.500,13,8,2),'wood',{li:1.300,sh:1.800});
// hunt: the boss's own chest, iron with his horns, full of souls
const soulHeap=B('M8 27C6 19 8 14 12 9c1 2 2 3 3 4C16 9 21 8 23 2.500c4 4 9 5.500 10 10.500 1-1 2-2 3-4 4 5 6 10 4 18z',teal)+F('M13 27c-1-7 5-10 10.500-18C29 17 36 20 35 27z',pale)+F('M14.500 15.500l8 3.500c0 2.500-1.500 4-3.700 4s-4.300-2.500-4.300-7.500zM33.500 15.500l-8 3.500c0 2.500 1.500 4 3.700 4s4.300-2.500 4.300-7.500z','ink');
const bossBox=B('M8 17C1 17-1 9 1 2c4 5 7 6 10 6zM40 17c7 0 9-8 7-15-4 5-7 6-10 6z','bone',{li:1,sh:1.500})+box('iron',soulHeap);
// hunt: throne with the boss's horns
const throne=B('M12 13C5 13 2 8 3 1c4 4 8 5 13 5zM36 13c7 0 10-5 9-12-4 4-8 5-13 5z','bone',{li:1,sh:1.500})+B('M10 38V13c0-6 6-10 14-10s14 4 14 10v25z','iron')+B('M15 31V15c0-4 4-6 9-6s9 2 9 6v16z','red',{li:1.500,sh:2})+F(O(24,14.500,1.300)+O(19.500,20,1.300)+O(28.500,20,1.300)+O(24,25.500,1.300),'gold')+B('M8 38h32v7H8z','iron')+B(R(9,30,30,8,3),'red',{li:1.500,sh:2})+B(R(3,25,8.500,20,2),'gold',{li:1.200,sh:1.800})+B(R(36.500,25,8.500,20,2),'gold',{li:1.200,sh:1.800})+B(O(7.250,24,4.500),'gold',{li:1.200,sh:1.500})+B(O(40.750,24,4.500),'gold',{li:1.200,sh:1.500});
// horde: night-blue loot sack with the moon, coins at its foot
const nsack=B('M15 13l-5-8 7 1 7-4 7 4 7-1-5 8z','#4d5f9e')+B('M15 14C6 20 3 28 4 36c1 7 7 9 20 9s19-2 20-9c1-8-2-16-11-22z','#4d5f9e')+L('M14 14h20','ink',7)+L('M14 14h20','gold',3.200)+F('M27 20c-7 0-12 4-12 9.500S20 39 27 39c-4-2-6-5.500-6-9.500s2-7.500 6-9.500z','#ffe9a8')+F(starD(30,27,3.400,1.400)+starD(33.500,33.500,2.200,.9),'#ffe9a8')+CO(9,40,5)+CO(39,40,5)+CO(18.500,42,4.500);
// horde: cauldron seen a little from above, three orc ears float in the brew (Wesley's idea and pick)
const brew='#9a63d6';
const E2=(x,y,a,k,flip)=>`<g transform="translate(${x} ${y}) rotate(${a}) scale(${flip?-k:k} ${k}) translate(-24 -25)" stroke-width="${(2.300/k).toFixed(1)}">`+ear+'</g>';
const el=(y,rx,ry)=>`M${24-rx} ${y}a${rx} ${ry} 0 1 0 ${2*rx} 0a${rx} ${ry} 0 1 0 ${-2*rx} 0z`;
const wave=(x,y,w)=>L(`M${x-w} ${y}q${w} 3 ${2*w} 0`,'#c79bf0',1.600);
const earPot=B('M9 37l-3 8h7l3-6zM39 37l3 8h-7l-3-6z','iron',{li:1,sh:1.500})+B('M4 20C1 31 7 43.500 24 43.500S47 31 44 20z','iron',{li:2,sh:3})+B(el(19,22,10),'iron',{li:1.500,sh:1.500})+B(el(19,17.500,6.800),brew,{li:0,sh:0})+E2(25,11.500,-46,.42)+E2(13.500,14.500,20,.42,1)+E2(35.500,15,-4,.42)+`<g stroke="none">`+F('M7.500 19c3-2 6 1 9.500 0s4-3 7.500-2 5 2.500 8 1.500 5-1 8 .5c-.5 4-8 6.300-16.500 6.300S8 23 7.500 19z',brew)+'</g>'+wave(15,22,3)+wave(31,22.500,3)+shine('M8.500 32c.8 3 2.500 5.200 4.800 6.800',2.400)+B(O(4,29.500,2.800)+O(44,29.500,2.800),'gold',{li:.8,sh:1});
// horde: loot cart, coins over the planks, spoked wheels
const wheel=(x,y,r)=>B(O(x,y,r),'#c08d5f',{li:1.300,sh:1.800})+F(O(x,y,r-2.800),'#3a2a20')+L(`M${x-r+2} ${y}h${2*r-4}M${x} ${y-r+2}v${2*r-4}`,'#c08d5f',2.800)+B(O(x,y,2.600),'gold',{li:.7,sh:.9});
const cart2=at(heapCoin,-1.500,-10,1.060,3)+B('M2 17h44l-5 18H7z','wood')+L('M4 23.500h40M5.500 29.500h37','ink',1.900)+band('M10 17h5.500l1.500 18h-5zM38 17h-5.500L31 35h5z')+band(R(1,14.500,46,5,1.500))+wheel(13,37,8.500)+wheel(35,37,8.500);
// siege: royal chest, crown on the coins
const royal=box('#7a4bb0',B('M9 27c1-8 7-11 15-11s14 3 15 11z','gold')+CO(13,21,4.800)+CO(35,21,4.800)+at(crown,11,-2,.54,2.600));
// siege: crown with a castle wall around it
const mural=B('M7 26C5 12 14 7 24 7s19 5 17 19z','red')+band('M21.500 7h5v18h-5z')+B(O(24,5.500,3.700),'gold',{li:1,sh:1.300})+B('M3 14h8v5h5.500v-5h15v5H37v-5h8l-3 21H6z','gold',{li:1.500,sh:2.200})+F('M21 31v-7c0-4 6-4 6 0v7zM10.500 31l-.500-5c0-3 4-3 4 0v5zM34 31v-5c0-3 4-3 4 0l-.500 5z','ink')+B(R(4,33,40,11.500,3),'gold',{li:1.500,sh:2.200})+B(P([[24,33],[29.500,38.700],[24,44.400],[18.500,38.700]]),'gem',{li:1,sh:1.300})+B(O(11.500,38.700,2.800)+O(36.500,38.700,2.800),'blue',{li:.8,sh:1});
// horde: the whole crown is one fire, held by a gold band
const fc2=B('M6 38C2 29 2 20 6 11c1 4 3 6 6 8 0-7 6-11 11-18 5 6 12 10 12 18 3-2 5-4 6-8 5 9 6 18 1 27z','ember',{li:1.800,sh:2.500})+F('M9 36C6 30 6 25 7.500 20c2 4 5 5 8 6 0-6 5-9 8.500-15 4 6 8.500 9 8.500 15 3-1 6-2 8-6 1.500 5 1.500 10-1.500 16z','#ffb43a')+F('M14 36c-1-5 2-6 4-7 0-4 4-6 6-10 2 4 6 6 6 10 2 1 5 2 4 7z','#fff0a8')+B('M3 33c13 4 29 4 42 0v9c-13 4.500-29 4.500-42 0z','gold',{li:1.500,sh:2.200})+B(P([[24,33.500],[29,39.300],[24,45],[19,39.300]]),'red',{li:1,sh:1.300})+B(O(11.500,38.800,2.600)+O(36.500,38.800,2.600),'red',{li:.8,sh:1});
const crestI=FLAT.crest[1],crests=at(crestI,-3,5,.62)+at(crestI,21,5,.62)+at(crestI,6,-1,.76);
for(const[e,l]of Object.entries({hunt:[pouch,flask,bossBox,throne],horde:[nsack,earPot,cart2,fc2],siege:[D2.gold2,crests,royal,mural]}))l.forEach((g,i)=>FLAT['offer_'+e+(i+1)]=['Offer',g,'']);}
// battery saver (Settings and the dimmed screen); not in the glossary
FLAT.sale=['Discount','<path d="M5 8c0-2 1-3 3-3h16c1.5 0 2.5.5 3.5 1.5L43 22c2 2 2 4 0 6L28 43c-2 2-4 2-6 0L6.5 27.5C5.5 26.5 5 25.5 5 24z" fill="#ffd65a" stroke-width="3.4"/><circle cx="13.5" cy="13.5" r="3.2" fill="#c8321f"/><path d="M31 19.5L19.5 31" stroke-width="3.6"/><circle cx="20.5" cy="22" r="1.7" fill="#0d0f12"/><circle cx="29.5" cy="29" r="1.7" fill="#0d0f12"/>','A lower price.'];
FLAT.battery=['Save battery',B(R(18,3,12,8,2),'steel')+B(R(9,8,30,37,5),'iron')+F(R(15,14,18,25,2),'ink')+F(R(16.500,26,15,11.500,1),'green')+F(P([[27,14.500],[16.500,28.500],[23,28.500],[20.500,38],[31.500,24],[25,24]]),'gold'),''];
// Horde Night upgrades: a sign says what grows, ruler = reach, sword = damage (Wesley, 2026-12-26)
FLAT.up_reach[1]=main(fireI)+sub(ruler,.56);FLAT.up_torches[1]=at(brandI,-6,0,.8)+at(brandI,11,-4,.8)+sub(sword,.52);FLAT.up_torches[2]='Torches burn orcs. More damage per level, and more torches at some levels.';FLAT.up_flame[1]=at(FLAT.up_flame[1],-1,-1,.92)+sub(sword,.52);
const icon=(k,s=24)=>{if(!FLAT[k])throw Error('icon '+k);return raw(FLAT[k][1],s)};
const raw=(g,s)=>{const u='u'+(++n)+'_';return `<svg width="${s}" height="${s}" viewBox="0 0 48 48" stroke="#0d0f12" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" fill="none" style="flex:none;display:block;overflow:visible">${g.replace(/id="k/g,`id="${u}k`).replace(/url\(#k/g,`url(#${u}k`)}</svg>`};
module.exports={IC,FLAT,icon,C,D2,ALT,raw};
