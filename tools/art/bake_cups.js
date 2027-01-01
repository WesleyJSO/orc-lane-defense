// Draws game/art/trophies.png: node tools/art/bake_cups.js  (needs Playwright + Chromium)
// Four 512 px cells side by side (1st, 2nd, 3rd, the rest) with their glow; the art is 260 of a cell's 328 units.
const {chromium}=require('playwright'),path=require('path'),{cup}=require('./cups.js');
const GLOW=['0 0 26px #ffd36acc','0 0 20px #dfe8f099','0 0 16px #e08a4a88',''];
(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:2048,height:512}});
await p.goto('file://'+path.join(__dirname,'bake.html'));
await p.setContent(`<style>@font-face{font-family:G;src:url(file://${path.join(__dirname,'../../game/fonts/Grenze_700Bold.ttf')})}body{margin:0;display:flex;font-family:G}div{width:512px;height:512px;overflow:hidden}</style>${GLOW.map((g,i)=>`<div style="${g?`filter:drop-shadow(${g})`:''}">${cup(i+1,512)}</div>`).join('')}`);
await p.evaluate(()=>document.fonts.load('20px G'));
await p.screenshot({path:path.join(__dirname,'../../game/art/trophies.png'),omitBackground:true});await b.close()})()
