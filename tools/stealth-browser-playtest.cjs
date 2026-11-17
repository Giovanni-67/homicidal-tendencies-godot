// Physical-input checks. Canvas metadata is read-only; no gameplay methods or save state are injected.
const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH||'playwright');
const fs=require('node:fs/promises'),path=require('node:path'),assert=require('node:assert/strict');
(async()=>{
 const out=path.resolve(process.env.TEST_OUTPUT||'.stealth-playtest');await fs.mkdir(out,{recursive:true});
 const browser=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
 const context=await browser.newContext({viewport:{width:1440,height:900}}),p=await context.newPage();
 const errors=[],logs=[],samples=[];p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error')logs.push(m.text())});
 const state=async()=>{const v=JSON.parse(await p.locator('canvas').getAttribute('data-game-state'));samples.push(v.fps);return v};
 const wait=ms=>p.waitForTimeout(ms);
 const ready=()=>p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});
 const shot=async name=>{await wait(200);await p.screenshot({path:path.join(out,name+'.png')})};
 const choose=async label=>{const labels=(await state()).choices,i=typeof label==='number'?label:labels.indexOf(label);assert(i>=0,'Missing '+label+' in '+JSON.stringify(labels));for(let n=0;n<i;n++)await p.keyboard.press('Tab');await p.keyboard.press('Enter');await wait(200)};
 const walk=async(key,ms)=>{await p.keyboard.down(key);await wait(ms);await p.keyboard.up(key);await wait(120)};
 let mx=0,my=0;
 async function turn(yaw,pitch=0){for(let n=0;n<5;n++){const v=await state();if(Math.abs(v.yaw-yaw)<.025&&Math.abs(v.pitch-pitch)<.025)return;mx+=(v.yaw-yaw)/.002;my+=(v.pitch-pitch)/.002;await p.mouse.move(mx,my);await wait(200)}assert(Math.abs((await state()).yaw-yaw)<.05,'Camera rotation failed')}
 async function go(axis,target){console.log('GO',axis,target);for(let n=0;n<120;n++){const v=await state(),d=target-v.position[axis];if(Math.abs(d)<.1)return;const a=v.yaw,dirs={w:[-Math.sin(a),-Math.cos(a)],s:[Math.sin(a),Math.cos(a)],d:[Math.cos(a),-Math.sin(a)],a:[-Math.cos(a),Math.sin(a)]};const key=Object.keys(dirs).sort((l,r)=>dirs[r][axis===0?0:1]*Math.sign(d)-dirs[l][axis===0?0:1]*Math.sign(d))[0];await walk(key,Math.min(250,Math.max(25,Math.abs(d)*220)));await wait(150)}throw Error('Blocked route '+axis+' '+target+' '+JSON.stringify(await state()))}
 async function collision(){
  await choose(0);await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,1.3);await go(2,3);
  await walk('d',1600);assert((await state()).position[0]<1.8,'Walked through divider');
  await p.keyboard.press('c');await wait(250);assert((await state()).crouched);
  await p.keyboard.down('x');await walk('d',1000);let v=await state();assert(v.position[0]<1.8&&v.camera_position[0]<1.95,'Crouch/peek crossed divider');await p.keyboard.up('x');
  await p.keyboard.press('v');await turn(Math.PI/2,.3);await wait(250);v=await state();assert(v.third_person&&v.camera_position[0]<1.95,'Third-person camera entered divider');await shot('divider-camera');
  await p.keyboard.press('v');await p.keyboard.press('c');await turn(0,0);await go(2,0);await go(0,-.6);await go(2,1.8);await walk('s',1500);assert((await state()).position[2]<2.32,'Walked through desk');await shot('desk-block');
  await go(2,0);await go(0,-5.3);await go(2,5.4);await walk('d',1600);assert((await state()).position[0]<-3.79,'Crossed glass');await shot('glass-block');
  await go(0,-5.3);await go(2,0);await go(0,11.9);await walk('d',1600);assert((await state()).position[0]<12.66,'Crossed external wall');
  await p.keyboard.press('v');await turn(Math.PI/2,0);await wait(250);assert((await state()).camera_position[0]<12.8,'Camera entered external wall');await shot('wall-camera');await p.keyboard.press('v');
  await go(0,11.5);await go(2,5);await turn(Math.PI,-.12);await p.keyboard.press('e');await wait(250);await go(2,8);await shot('doorway-pass');
  await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);return {collision:true,final:await state()};
 }
 let local;
 try{
  if(process.argv.includes('--serve-local'))local=await require('./test-server.cjs').start();
  await p.goto(local?.url||process.argv.find(v=>/^https?:/.test(v))||'http://127.0.0.1:8910/');await ready();
  const result=await collision();
  assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);await fs.writeFile(path.join(out,'result.json'),JSON.stringify({...result,errors,logs,fpsSamples:samples,physicalInput:true},null,2));console.log('COLLISION INPUT PASS');
 }catch(e){console.error(e);console.error(await state().catch(()=>null));await shot('failure');throw e}
 finally{await p.evaluate(()=>document.exitPointerLock?.()).catch(()=>{});await context.close();await browser.close();await local?.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
