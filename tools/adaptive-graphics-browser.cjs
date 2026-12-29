// Actual-input adaptive graphics stress, using an isolated Chrome context/loopback export.
// TEST_WEB_ROOT pins exact original/candidate pack; no user profiles or normal-origin storage.
const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH||'playwright');
const {start}=require('./test-server.cjs');
const software=process.env.SOFTWARE!=='0',candidate=process.env.CANDIDATE==='1';
const scene=process.env.TEST_SCENE||'metro';
const out=path.resolve(process.env.TEST_OUTPUT||'.playtest/adaptive');
const timeout=150000;
(async()=>{
 await fs.mkdir(out,{recursive:true});
 const browser=await chromium.launch({channel:'chrome',headless:true,args:software?['--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-gpu-vsync']:[]});
 const server=await start().catch(async e=>{await browser.close();throw e});
 const context=await browser.newContext({viewport:{width:Number(process.env.TEST_WIDTH||960),height:Number(process.env.TEST_HEIGHT||600)},deviceScaleFactor:1});
 const errors=[],warnings=[],events=[],samples=[];
 await context.addInitScript(()=>{
  let calls=0,triangles=0,rows=[],prev=0;
  window.testFrameReset=()=>{rows=[];prev=0};window.testFrames=()=>rows.slice();
  for(const api of [window.WebGLRenderingContext,window.WebGL2RenderingContext])if(api)for(const n of ['drawElements','drawArrays','drawElementsInstanced','drawArraysInstanced']){
   const orig=api.prototype[n];if(!orig||orig.__testMeasured)continue;
   const f=function(...a){calls++;if(a[0]===4)triangles+=(n.includes('Elements')?a[1]:a[2])*(n.endsWith('Instanced')?a[n.includes('Elements')?4:3]:1)/3;return orig.apply(this,a)};
   f.__testMeasured=true;api.prototype[n]=f;
  }
  function tick(t){if(prev&&calls)rows.push([t-prev,calls,triangles]);if(rows.length>600)rows.shift();prev=t;calls=triangles=0;requestAnimationFrame(tick)}requestAnimationFrame(tick);
  window.addEventListener('webglcontextlost',()=>{window.testContextLost=(window.testContextLost||0)+1},true);
 });
 const page=await context.newPage();page.setDefaultTimeout(timeout);
 page.on('pageerror',x=>errors.push(x.message));page.on('console',m=>{if(m.type()==='error')errors.push(m.text());else if(/GL_INVALID|INVALID_OPERATION|context lost|blitFramebuffer/i.test(m.text()))warnings.push(m.text())});
 const canvas=page.locator('canvas');
 const state=async()=>JSON.parse(await canvas.getAttribute('data-game-state',{timeout}));
 const waitState=(predicate,...rest)=>page.waitForFunction(predicate,rest.length?rest[0]:null,{timeout});
 const title=t=>waitState(t=>JSON.parse(document.querySelector('canvas')?.dataset.gameState||'{}').dialog===t,t);
 const active=()=>waitState(()=>JSON.parse(document.querySelector('canvas')?.dataset.gameState||'{}').player_active);
 const checks=()=>({scene,software,candidate,events,samples,errors,warnings});
 const save=()=>fs.writeFile(path.join(out,'result.json'),JSON.stringify(checks(),null,2));
 async function choose(label,from=0){
  const s=await state(),i=s.choices.indexOf(label);assert(i>=0,JSON.stringify([label,s.dialog,s.choices]));
  for(let j=0;j<Math.abs(i-from);j++)await page.keyboard.press(i<from?'Shift+Tab':'Tab');
  await page.keyboard.press('Enter');await page.waitForTimeout(250);
 }
 let fixture=null;
 if(scene!=='metro'){
  assert(process.env.EARNED_FIXTURE,'Requires a real previously earned fixture');
  fixture=JSON.parse(await fs.readFile(process.env.EARNED_FIXTURE,'utf8'));
  // Approved exact key/value export of actual inputs, not synthetic progress.
  await page.route(server.url+'__seed',route=>route.fulfill({contentType:'text/html',body:'<!doctype html><title>Isolated test</title>'}));
  await page.goto(server.url+'__seed');await page.evaluate(f=>{for(const [k,v] of Object.entries(f))localStorage.setItem(k,v)},fixture);
 }
 async function load(reload=false){
  const t=Date.now();if(reload)await page.reload({waitUntil:'domcontentloaded'});else await page.goto(server.url,{waitUntil:'domcontentloaded'});
  await page.waitForFunction(()=>!!document.querySelector('canvas')?.dataset.gameState,null,{timeout:180000});
  const end=Date.now();
  const timings=await page.evaluate(()=>performance.getEntriesByType('resource').filter(r=>/index\.(pck|wasm)$/.test(r.name)).map(r=>({asset:new URL(r.name).pathname.split('/').pop(),transfer:r.transferSize,decoded:r.decodedBodySize,duration:r.duration,responseEnd:r.responseEnd})));
  const render=await page.evaluate(()=>{const gl=document.querySelector('canvas').getContext('webgl2'),ext=gl.getExtension('WEBGL_debug_renderer_info');return {renderer:ext&&gl.getParameter(ext.UNMASKED_RENDERER_WEBGL),size:[gl.drawingBufferWidth,gl.drawingBufferHeight],lost:gl.isContextLost(),contextLost:window.testContextLost||0}});
  if(software)assert(/swiftshader/i.test(render.renderer||''),render.renderer);assert(!render.lost);
  events.push({type:reload?'reload':'cold-engine',wallMs:end-t,timings,renderer:render.renderer,size:render.size,state:(await state()).browser_compatibility});console.log(JSON.stringify(events.at(-1)));await save();await canvas.focus();
 }
 async function enter(){
  const s=await state(),label=s.choices.find(x=>['Begin case','Continue case','Revisit prior investigation','Revisit completed investigation'].includes(x));assert(label,JSON.stringify(s.choices));
  const t=Date.now();await choose(label);await active();const after=await state();assert.equal(after.location,scene==='metro'?'metro':'swamp');
  events.push({type:'enter-case',wallMs:Date.now()-t,location:after.location,position:after.position,stage:after.stage});await save();
 }
 async function sample(name){
  await page.waitForTimeout(software?1200:4000);const info=await page.evaluate(()=>{const gl=document.querySelector('canvas').getContext('webgl2');window.testFrameReset();return [gl.drawingBufferWidth,gl.drawingBufferHeight]});
  const start=Date.now();let rows=[];while(Date.now()-start<30000){await page.waitForTimeout(1500);rows=await page.evaluate(()=>window.testFrames());if(rows.length>=18)break}
  assert(rows.length>=8,name+' insufficient completed frames '+rows.length);
  const q=(i,f)=>rows.map(r=>r[i]).sort((a,b)=>a-b)[Math.floor((rows.length-1)*f)];
  const s=await state();const data={name,frames:rows.length,medianMs:q(0,.5),p95Ms:q(0,.95),draws:q(1,.5),triangles:q(2,.5),buffer:info,settings:s.browser_compatibility,position:s.position,yaw:s.yaw,pitch:s.pitch,evidence:s.evidence,stage:s.stage,location:s.location};
  samples.push(data);console.log(JSON.stringify(data));await save();await page.screenshot({path:path.join(out,name+'.png'),timeout});
 }
 async function pause(){
  await page.evaluate(()=>document.exitPointerLock?.());await canvas.focus();await page.waitForTimeout(200);
  await page.keyboard.press('Escape');try{await page.waitForFunction(()=>JSON.parse(document.querySelector('canvas')?.dataset.gameState||'{}').dialog==='PAUSED',null,{timeout:5000})}
  catch{await page.keyboard.press('Escape');await title('PAUSED')};
 }
 async function change(mode){
  await pause();await choose('Settings');await title('SETTINGS');let s=await state();const graphics=s.browser_compatibility.high_pack_status!==undefined?'Use Low graphics':'Graphics: toggle Auto / Low';
  const t=Date.now();let toggled=false;
  if(s.browser_compatibility.graphics_mode!==mode){toggled=true;await choose(graphics);await title('SETTINGS');s=await state();assert.equal(s.browser_compatibility.graphics_mode,mode)}
  if(candidate){
   assert(s.body.includes('Graphics: '+(mode==='auto'?'Auto':'Low')),'Requested quality not visible');
   if(software){assert(s.browser_compatibility.high_pack_status!==undefined?s.body.includes('software rendering'):s.body.includes('safe Low')&&s.body.includes('software renderer')&&s.body.includes('lighting kept'),'Effective software quality not accurately visible');}
  }
  events.push({type:'toggle',requested:mode,wallMs:Date.now()-t,state:s.browser_compatibility,visibleGraphics:s.body.split('\n').filter(x=>/Graphics:|shadow detail|safe Low|Text stays sharp|responsive gameplay/.test(x))});console.log(JSON.stringify(events.at(-1)));await save();
  await page.screenshot({path:path.join(out,'settings-'+mode+'-'+events.length+'.png'),timeout});
  // Graphics action retains focus when rebuilding Settings.
  const selected=await page.evaluate(()=>document.hasFocus());assert(selected);
  await choose('Back',toggled?s.choices.indexOf(graphics):0);await title('PAUSED');
  await choose('Resume');await active();
 }
 try {
  await load();
  if(candidate&&software)assert.equal((await state()).browser_compatibility.graphics_mode,'low','new weak renderer defaults safely');
  if(scene==='swamp'&&process.env.QUICK_FIELD==='1'){
   // Select actual Low in normal game Settings before opening the earned field checkpoint.
   if((await state()).browser_compatibility.graphics_mode!=='low'){
    await choose('Settings and controls');await title('SETTINGS');
    const graphics=(await state()).browser_compatibility.high_pack_status!==undefined?'Use Low graphics':'Graphics: toggle Auto / Low';await choose(graphics);await title('SETTINGS');
    const s=await state();assert.equal(s.browser_compatibility.graphics_mode,'low');await choose('Back',s.choices.indexOf(graphics));
    await title('HOMICIDAL TENDENCIES');
   }
   await enter();const initial=await state();await sample('mile-nine-low');
   const before=initial.yaw;await canvas.focus();await page.keyboard.down('ArrowRight');await page.waitForTimeout(1300);await page.keyboard.up('ArrowRight');
   await waitState(b=>Math.abs(JSON.parse(document.querySelector('canvas').dataset.gameState).yaw-b)>.025,before);
   const lost=await page.evaluate(()=>document.querySelector('canvas').getContext('webgl2').isContextLost());
   assert(!lost);assert.deepEqual((await state()).evidence,initial.evidence);assert.equal((await state()).stage,initial.stage);
   assert.deepEqual(errors,[]);assert.deepEqual(warnings,[]);events.push({type:'verified',realKeyboardTurn:true,contextLost:0});await save();console.log('FIELD LOW PASS');return;
  }
  await enter();const initial=await state();
  const explicitHighMode=initial.browser_compatibility.high_pack_status!==undefined;
  if(explicitHighMode){
   // V7 defaults Low; never turn an Auto benchmark into an implicit High
   // opt-in. High's own exact pack/transfer route is high-detail-browser.cjs.
   await sample('fresh-low');await change('low');await sample('low-repeat');
   await load(true);assert.equal((await state()).browser_compatibility.graphics_mode,'low');await enter();await sample('low-reload');
   assert(samples.every(s=>s.settings.graphics_mode==='low'&&s.settings.high_pack_requests===0&&s.settings.high_decodes===0));
   assert.equal(new Set(samples.map(s=>s.settings.shadow_atlas)).size,1,'no browser atlas churn');
  }else{
  await sample('fresh');
  await change('low');await sample('low-1');
  await change('auto');await sample('auto-1');
  await change('low');await sample('low-2');
  await change('auto');await sample('auto-2');
  await load(true);assert.equal((await state()).browser_compatibility.graphics_mode,'auto','explicit choice must persist without storing an unsafe effective profile');
  await enter();await sample('auto-reload');
  if(candidate){
   if(software)for(const s of samples)assert.notEqual(s.settings.effective_graphics_mode,'full','software Auto must not start expensive full shadows');
   assert.equal(new Set(samples.map(s=>s.settings.shadow_atlas)).size,1,'no browser atlas churn');
   assert(samples.every(s=>s.settings.viewport_msaa===0),'no live browser MSAA churn');
   if(!software){
    const boot=events.find(e=>e.type==='cold-engine').state;
    assert.equal(boot.renderer_capability,'hardware','This run must actually use identified hardware');
    assert.equal(boot.effective_graphics_mode,'low','Hardware Auto starts conservatively');
    const lows=samples.filter(s=>s.settings.graphics_mode==='low');
    assert(lows.length&&lows.every(s=>s.settings.effective_graphics_mode==='low'&&s.settings.shadows.directional_splits<=2&&s.settings.shadows.omni===0),'Low hardware shadows not as intended');
    const full=samples.filter(s=>s.settings.graphics_mode==='auto'&&s.settings.effective_graphics_mode==='full');
    assert(full.length>0,'Known responsive hardware never qualified for full graphics');
    assert(full.every(s=>s.settings.shadows.directional===1&&s.settings.shadows.directional_splits===4&&s.settings.shadows.omni===2),'Qualified Auto did not restore authored Metro shadows');
   }
  }
  }
  for(const s of samples){assert.deepEqual(s.evidence,initial.evidence);assert.equal(s.stage,initial.stage);assert.equal(s.location,initial.location)}
  const before=(await state()).yaw;await canvas.focus();await page.keyboard.down('ArrowRight');await page.waitForTimeout(1300);await page.keyboard.up('ArrowRight');
  await waitState(b=>Math.abs(JSON.parse(document.querySelector('canvas').dataset.gameState).yaw-b)>.025,before);
  const lost=await page.evaluate(()=>({count:window.testContextLost||0,lost:document.querySelector('canvas').getContext('webgl2').isContextLost()}));assert.equal(lost.count,0);assert(!lost.lost);
  if(scene==='metro'){
    // Ordinary evidence reader remains native-size and text accessible.
    await page.keyboard.press('KeyJ');await title('CASE NOTEBOOK');assert((await state()).body.length>0);
    await page.screenshot({path:path.join(out,'notebook.png'),timeout});
  }
  assert.deepEqual(errors,[]);assert.deepEqual(warnings,[]);events.push({type:'verified',realKeyboardTurn:true,contextLost:lost.count});await save();console.log('ADAPTIVE GRAPHICS PASS');
 }catch(e){await save();console.log('FAILED',await state().catch(()=>null));await page.screenshot({path:path.join(out,'failure.png'),timeout:15000}).catch(()=>{});throw e;}
 finally{await context.close();await browser.close();await server.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
