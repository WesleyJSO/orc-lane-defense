// Draws every sprite atlas of the game from code: node tools/art/bake.js  (needs Playwright + Chromium)
// units.js = top-down unit and tower drawings, icons.js = SVG icons, bake.html = props, wall, ground patterns.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const {FLAT}=require('./icons.js'),OUT=path.join(__dirname,'../../game/art');
(async()=>{const b=await chromium.launch(),p=await b.newPage();p.on('pageerror',e=>{console.error(e.stack);process.exitCode=1});
await p.goto('file://'+path.join(__dirname,'bake.html'));fs.mkdirSync(OUT,{recursive:true});
const png=(n,d)=>fs.writeFileSync(path.join(OUT,n+'.png'),Buffer.from(d.split(',')[1],'base64')),meta={};
for(const n of['units','poses','towers','props','base']){const[d,m]=await p.evaluate(n=>window[n](),n);png(n,d);meta[n]=m}
for(const n of['pattern','noise'])png(n,await p.evaluate(n=>window[n](),n));
png('button',await p.evaluate(()=>button(false)));png('button_down',await p.evaluate(()=>button(true)));
const svgs=Object.entries(FLAT).map(([k,v])=>[k,`<svg xmlns="http://www.w3.org/2000/svg" width="88" height="88" viewBox="-1 -1 50 50" stroke="#0d0f12" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" fill="none">${v[1]}</svg>`]);
const[d,m]=await p.evaluate(l=>icons(l),svgs);png('icons',d);meta.icons=m;
fs.writeFileSync(path.join(OUT,'../data/atlas.json'),JSON.stringify(meta));await b.close()})()
