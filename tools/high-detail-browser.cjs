// Exact local export, actual settings input, approved earned field fixture only.
// TEST_WEB_ROOT contains the base export and (for success mode) separate
// high-detail.json / high-detail.pck. TEST_FLOW=success|failure|legacy|eligibility.
const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH||'playwright');
const {start}=require('./test-server.cjs');
const flow=process.env.TEST_FLOW||'success',out=path.resolve(process.env.TEST_OUTPUT||'.playtest/high-detail');
const viewport={width:Number(process.env.TEST_VIEWPORT_WIDTH||1440),height:Number(process.env.TEST_VIEWPORT_HEIGHT||900)};
assert(Number.isInteger(viewport.width)&&Number.isInteger(viewport.height)&&viewport.width>=320&&viewport.height>=320&&viewport.width<=2560&&viewport.height<=2560,'Bounded test viewport');
const low='Use Low graphics',high='Use High graphics',controlKey='homicidal-tendencies-godot.controls.v1';
(async()=>{
 await fs.mkdir(out,{recursive:true});
 const server=await start();
 const browser=await chromium.launch({channel:'chrome',headless:true,args:process.env.SOFTWARE==='1'?['--use-angle=swiftshader','--enable-unsafe-swiftshader']:[]});
 const results={flow,browser:browser.version(),requests:[],responses:[],errors:[],samples:[],checks:[],qualification:[]};
 const save=()=>fs.writeFile(path.join(out,'result.json'),JSON.stringify(results,null,2));
 const optional=url=>/\/high-detail(?:-[a-z]+)?\.(json|pck)$/.test(new URL(url).pathname);
 const fixture=process.env.EARNED_FIXTURE?JSON.parse(await fs.readFile(process.env.EARNED_FIXTURE,'utf8')):null;
 let context,page;
 async function open(seed=null,failure=false){
  context=await browser.newContext({viewport,deviceScaleFactor:1});
  page=await context.newPage();
  if(process.env.MASK_GPU==='1')await page.addInitScript(()=>{const original=WebGL2RenderingContext.prototype.getExtension;WebGL2RenderingContext.prototype.getExtension=function(name){return name==='WEBGL_debug_renderer_info'?null:original.call(this,name)}});
  page.on('request',r=>{if(optional(r.url()))results.requests.push({name:new URL(r.url()).pathname.split('/').pop(),time:Date.now()})});
  page.on('response',r=>{if(optional(r.url()))results.responses.push({name:new URL(r.url()).pathname.split('/').pop(),status:r.status(),bytes:r.headers()['content-length']||null})});
  page.on('pageerror',e=>results.errors.push(e.message));
  page.on('console',m=>{if(m.type()==='error'&&!failure)results.errors.push(m.text());if(/context lost|GL_INVALID|same.*image|blitFramebuffer/i.test(m.text()))results.errors.push(m.text())});
  if(seed){
   await page.route(server.url+'__seed',r=>r.fulfill({contentType:'text/html',body:'<!doctype html><title>Isolated review</title>'}));
   await page.goto(server.url+'__seed');await page.evaluate(values=>{for(const [k,v] of Object.entries(values))localStorage.setItem(k,v)},seed);
  }
  if(failure)await page.route('**/high-detail.pck',r=>r.fulfill({status:404,body:'Unavailable test fixture'}));
  await boot();
 }
 const state=async()=>JSON.parse(await page.locator('canvas').getAttribute('data-game-state'));
 const wait=(predicate,arg=null,timeout=30000)=>page.waitForFunction(predicate,arg,{timeout});
 const title=t=>wait(t=>JSON.parse(document.querySelector('canvas')?.dataset.gameState||'{}').dialog===t,t);
 const active=()=>wait(()=>JSON.parse(document.querySelector('canvas')?.dataset.gameState||'{}').player_active);
 const records=()=>page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')&&!k.endsWith('.controls.v1')&&!k.endsWith('.mix.v1')).sort().map(k=>[k,localStorage.getItem(k)])));
 async function boot(reload=false){
  if(reload)await page.reload({waitUntil:'domcontentloaded'});else await page.goto(server.url,{waitUntil:'domcontentloaded'});
  await wait(()=>!!document.querySelector('canvas')?.dataset.gameState,null,120000);
  await title('HOMICIDAL TENDENCIES');await page.locator('canvas').focus();
 }
 async function choose(label,from=0){
  const s=await state(),i=s.choices.indexOf(label);
  assert(i>=0,JSON.stringify({label,dialog:s.dialog,choices:s.choices}));
  if(s.dialog==='SETTINGS'&&s.settings_focus?.label&&s.choices.includes(s.settings_focus.label))from=s.choices.indexOf(s.settings_focus.label);
  if(typeof from==='string')from=s.choices.indexOf(from);
  for(let j=0;j<Math.abs(i-from);j++)await page.keyboard.press(i<from?'Shift+Tab':'Tab');
  await page.keyboard.press('Enter');await page.waitForTimeout(200);
 }
 async function settings(fromTitle=false){
  if(!fromTitle){await page.locator('canvas').focus();await page.keyboard.press('Escape');await title('PAUSED');}
  await choose(fromTitle?'Settings and controls':'Settings');await title('SETTINGS');
 }
 async function focus(label){
  await wait(label=>{const s=JSON.parse(document.querySelector('canvas').dataset.gameState);return s.settings_focus?.label===label&&s.settings_focus.visible},label);
 }
 async function leaveSettings(resume=true){
  await choose('Back');await title(resume?'PAUSED':'HOMICIDAL TENDENCIES');
  if(resume){await choose('Resume');await active();}
 }
 async function enter(){
  const s=await state(),label=s.choices.find(x=>['Begin case','Continue case','Revisit prior investigation','Revisit completed investigation'].includes(x));
  assert(label);await choose(label);await active();
 }
 async function assertLowNoPack(mark){
  const s=await state(),g=s.browser_compatibility;
  assert.equal(g.graphics_mode,'low');assert.equal(g.high_pack_requests,0);
  assert.equal(g.high_decodes,0);assert.equal(g.high_visuals_active,false);
  results.checks.push(mark);
 }
 async function waitHigh(){
  await page.locator('canvas').focus();
  for(let i=0;i<25;i++){
   await page.waitForTimeout(1000);
   const s=await state(),g=s.browser_compatibility;
   const q={second:i+1,focused:s.keyboard_focused,active:s.player_active,dialog:s.dialog,graphics:g,fps:s.fps,process:s.performance?.process_ms};
   results.qualification.push(q);console.log('HIGH QUALIFICATION',JSON.stringify(q));await save();
   if(g.high_visuals_active&&g.high_decodes>=3)return;
   if(g.graphics_mode==='low')throw Error('High fell back before visual activation');
  }
  throw Error('High did not activate after responsive gameplay');
 }
 async function sample(name){
  await page.waitForTimeout(400);
  const pacing=await page.evaluate(()=>new Promise(resolve=>{let prev=performance.now(),start=prev,a=[];function tick(t){a.push(t-prev);prev=t;if(t-start<2000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({frames:a.length,medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)]})}}requestAnimationFrame(tick)}));
  const s=await state();
  results.samples.push({name,location:s.location,position:s.position,yaw:s.yaw,pitch:s.pitch,pacing,performance:s.performance,graphics:s.browser_compatibility});
  await page.screenshot({path:path.join(out,name+'.png')});await save();
 }
 try{
  // A real software renderer or deliberately hidden GPU information exercises
  // the browser's existing refusal path at a narrow portrait viewport. It
  // is not proof of a specific independent reviewer's device capability.
  if(flow==='eligibility'){
   const expected=process.env.EXPECT_HIGH_REASON||(process.env.MASK_GPU==='1'?'gpu_unverified':'software_renderer');
   const phrases={software_renderer:'software rendering instead',gpu_unverified:'not provide enough GPU information',webkit_compatibility:'WebKit compatibility mode',browser_unverified:"browser's graphics mode could not be verified",performance_lock:'did not stay responsive in this session'};
   assert(phrases[expected],'Expected an explicit conservative eligibility reason');
   await open();await assertLowNoPack('fresh Low starts without optional request/decode');
   assert.equal((await state()).browser_compatibility.high_unavailable_reason,expected);
   await settings(true);assert((await state()).body.includes(phrases[expected]));
   assert((await state()).body.includes("only the current area's pack downloads"));
   for(let i=0;i<5;i++)await choose('Text size: cycle 100-150%');
   const prior=await records();await choose(low);await focus(low);
   let s=await state();assert.equal(s.browser_compatibility.high_unavailable_reason,expected);
   assert.equal(s.browser_compatibility.graphics_mode,'low');assert.equal(s.browser_compatibility.high_pack_requests,0);assert.equal(s.browser_compatibility.high_decodes,0);
   assert(!s.choices.includes(high)&&s.settings_high_choice.disabled&&!s.settings_high_choice.focusable,'Unavailable High is disabled, not an actionable choice');
   await page.keyboard.press('Tab');await focus('Change keybindings');
   await page.keyboard.press('Shift+Tab');await focus(low);
   assert.equal(results.requests.length,0);assert.deepEqual(await records(),prior);
   await wait(()=>{const x=JSON.parse(document.querySelector('canvas').dataset.gameState);return x.settings_focus?.visible&&x.settings_high_feedback?.visible&&x.settings_high_choice?.visible},null,10000);
   s=await state();assert(s.settings_high_feedback.text.includes(phrases[expected])&&s.body.includes(phrases[expected]),'Precise refusal remains visible without focusing disabled High');
   await sample('high-unavailable-'+expected+'-portrait-settings');
   await boot(true);await assertLowNoPack('refusal persisted Low after reload');assert.equal(results.requests.length,0);assert.deepEqual(await records(),prior);assert.deepEqual(results.errors,[]);
   results.checks.push('Disabled High skipped by physical Tab and Shift+Tab, precise explanation visible, Low persisted, no scene requests');return;
  }
  // Verify genuine fresh Low and complete legacy Auto migration before field.
  if(flow==='legacy'&&process.env.LEGACY_CONTROLS_FIXTURE){
   // Separate complete legacy config produced from the native settings
   // schema, not a user's settings file or synthetic progression.
   const legacy=await fs.readFile(process.env.LEGACY_CONTROLS_FIXTURE,'utf8');
   assert(/low_graphics=false/.test(legacy)&&!legacy.includes('high_graphics_opt_in'));
   await open({[controlKey]:legacy});
   await assertLowNoPack('legacy Auto does not imply High');
   assert.equal(results.requests.length,0);
   await settings(true);assert((await state()).body.includes('Graphics: Low'));await choose(low);await focus(low);
   await sample('legacy-auto-migrated-low-settings');
   await boot(true);await assertLowNoPack('explicit migrated Low survives reload');
   assert.equal(results.requests.length,0);assert.deepEqual(results.errors,[]);return;
  }
  if(process.env.TEST_DIAGNOSTIC!=='1'||flow==='legacy'){
  await open();
  await assertLowNoPack('fresh Low starts without optional request/decode');
  assert.equal(results.requests.length,0);
  const savedLow=await page.evaluate(k=>localStorage.getItem(k),controlKey);
  assert(savedLow&&/low_graphics=true/.test(savedLow)&&/high_graphics_opt_in=false/.test(savedLow),'Fresh Low preference must persist');
  if(flow==='legacy'){
   const legacy=savedLow.replace(/^high_graphics_opt_in=.*\r?\n/m,'').replace(/^low_graphics=true/m,'low_graphics=false');
   await context.close();context=null;
   await open({[controlKey]:legacy});
   await assertLowNoPack('legacy Auto does not imply High');
   assert.equal(results.requests.length,0);
   await settings(true);assert((await state()).body.includes('Graphics: Low'));await choose(low);await focus(low);
   await sample('legacy-auto-migrated-low-settings');
   await boot(true);await assertLowNoPack('explicit migrated Low survives reload');
   assert.equal(results.requests.length,0);assert.deepEqual(results.errors,[]);return;
  }
  await context.close();context=null;
  }
  assert(fixture,'Requires an actual approved Mile Nine checkpoint for visual validation');
  await open(fixture,flow==='failure');
  await assertLowNoPack('field starts Low');assert.equal(results.requests.length,0);
  await enter();assert.equal((await state()).location,'swamp');
  await sample('mile-nine-low-before');
  const prior=await records(),initial=await state();
  await settings();await choose('Text size: cycle 100-150%');
  for(let i=0;i<4;i++)await choose('Text size: cycle 100-150%');
  await choose(high);
  await wait(()=>{const g=JSON.parse(document.querySelector('canvas').dataset.gameState).browser_compatibility;return g.high_pack_status==='ready'||g.high_pack_status==='failed'||g.graphics_mode==='low'},null,90000);
  await focus(high);
  await sample('high-selection-settings-150');
  let g=(await state()).browser_compatibility;
  if(flow==='failure'||g.renderer_capability!=='hardware'){
   assert.equal(g.graphics_mode,'low');assert.equal(g.high_visuals_active,false);assert.equal(g.high_decodes,0);
   assert.deepEqual(await records(),prior);assert.match((await state()).body,/Low retained|Low restored/);
   if(g.renderer_capability==='hardware')assert.deepEqual(results.requests.map(r=>r.name),['high-detail.json','high-detail.pck']);
   else assert.equal(results.requests.length,0,'Unqualified renderer cannot fetch High');
   await boot(true);await assertLowNoPack('failure fallback persisted Low on reload');
   results.checks.push('failure path preserves case records and retains focus');assert.deepEqual(results.errors,[]);
   return;
  }
  assert.equal(g.graphics_mode,'high');assert.equal(g.high_pack_status,'ready');
  assert.deepEqual(results.requests.map(r=>r.name),['high-detail.json','high-detail.pck']);
  assert.deepEqual(await records(),prior);
  await choose('Text size: cycle 100-150%'); // restore same 100% HUD for visual comparison
  await leaveSettings();
  await waitHigh();
  await page.screenshot({path:path.join(out,'mile-nine-high-initial.png')});
  await page.waitForTimeout(5000);
  assert((await state()).browser_compatibility.high_visuals_active,'High must stay active beyond initial render settling');
  await sample('mile-nine-high');
  assert((await state()).browser_compatibility.high_visuals_active,'High must remain active through sustained visual sampling, not just transiently');
  assert.deepEqual((await state()).position,initial.position,'Visual swap cannot move the player');
  assert.deepEqual(await records(),prior,'Visual swap cannot write gameplay progress');
  results.checks.push('High requested/downloaded only after button and visually activated after qualification');
  // Saved High is an earlier explicit choice, not an inferred legacy Auto.
  await boot(true);
  assert.equal((await state()).browser_compatibility.graphics_mode,'high');
  assert.deepEqual(results.requests.map(r=>r.name),['high-detail.json','high-detail.pck'],'Saved High still must not fetch scenes at title');
  await enter();
  await wait(()=>JSON.parse(document.querySelector('canvas').dataset.gameState).browser_compatibility.high_pack_status==='ready',null,90000);
  assert.deepEqual(results.requests.map(r=>r.name),['high-detail.json','high-detail.pck','high-detail.json','high-detail.pck']);
  await waitHigh();
  await page.waitForTimeout(5000);assert((await state()).browser_compatibility.high_visuals_active,'Reloaded High remains active after settling');
  const reloadedPrior=await records();
  await settings();await choose(low);await focus(low);
  g=(await state()).browser_compatibility;
  assert.equal(g.graphics_mode,'low');assert.equal(g.high_visuals_active,false);assert.equal(g.high_decodes,3);
  assert.deepEqual(await records(),reloadedPrior);
  await leaveSettings();await sample('mile-nine-low-restored');
  await boot(true);await assertLowNoPack('explicit Low opt-out survives reload');
  assert.equal(results.requests.length,4,'New Low launch does not request optional assets again');
  results.checks.push('Low swap and reload preserved records; no extra High requests');
 }catch(e){
  try{results.failure={error:String(e),state:await state()};await page.screenshot({path:path.join(out,'failure.png')});}catch{};throw e;
 }finally{
  await save();
  if(context)await context.close();
  await browser.close();await server.close();
 }
 assert.deepEqual(results.errors,[]);
})().catch(e=>{console.error(e);process.exitCode=1});
