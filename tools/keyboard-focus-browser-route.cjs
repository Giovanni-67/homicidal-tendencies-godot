// Isolated same-origin outer page models the private launcher's explicit
// iframe focus handoff. No user profile or progress is inherited.
const assert=require('node:assert/strict'),fs=require('node:fs/promises'),os=require('node:os'),path=require('node:path');
const {start}=require('./test-server.cjs');
function playwright(){
 if(process.env.PLAYWRIGHT_MODULE_PATH)return require(process.env.PLAYWRIGHT_MODULE_PATH);
 try{return require('playwright')}catch(error){
  if(error.code!=='MODULE_NOT_FOUND'||!process.env.APPDATA)throw error;
  return require(path.join(process.env.APPDATA,'npm/node_modules/@playwright/cli/node_modules/playwright'));
 }
}
(async()=>{
 const out=process.env.TEST_FOCUS_OUTPUT||await fs.mkdtemp(path.join(os.tmpdir(),'dexter-keyboard-focus-'));
 await fs.mkdir(out,{recursive:true});
 const server=await start();let browser,page,frame,step='launch';
 const result={passed:false,checks:[],errors:[],rendererWarnings:[]};
 const wrapper=`<!doctype html><html lang="en"><meta charset="utf-8"><title>Keyboard focus QA</title>
 <style>body{margin:0}header{height:64px;display:flex;align-items:center;gap:12px;padding:0 12px;box-sizing:border-box}iframe{width:100%;height:calc(100vh - 64px);display:block;border:0}</style>
 <header><h1 id="heading">Isolated QA</h1><button id="launch">Open game</button><button id="focus" hidden>Focus game</button><input id="other" aria-label="Other input" hidden></header><main id="game"></main>
 <script>const launch=document.getElementById('launch'),focus=document.getElementById('focus'),input=document.getElementById('other');let frame;
 launch.onclick=()=>{launch.hidden=true;focus.hidden=false;input.hidden=false;frame=document.createElement('iframe');frame.title='Isolated Dexter game';frame.src='/index.html';document.getElementById('game').appendChild(frame);frame.focus()};
 focus.onclick=()=>{const canvas=frame.contentDocument.getElementById('canvas');if(canvas)canvas.focus({preventScroll:true});else frame.focus()};
 </script></html>`;
 const state=()=>frame.locator('canvas').getAttribute('data-game-state').then(JSON.parse);
 const waitDialog=d=>frame.waitForFunction(d=>JSON.parse(document.querySelector('canvas')?.getAttribute('data-game-state')||'{}').dialog===d,d,{timeout:10000});
 const waitFocus=value=>frame.waitForFunction(value=>{const canvas=document.getElementById('canvas'),s=JSON.parse(canvas?.getAttribute('data-game-state')||'{}');return s.keyboard_focused===value&&(document.hasFocus()&&document.activeElement===canvas)===value},value,{timeout:10000});
 const releaseLock=async()=>{await frame.evaluate(()=>document.exitPointerLock?.());await frame.waitForFunction(()=>!document.pointerLockElement,null,{timeout:5000})};
 const delta=(a,b)=>Math.atan2(Math.sin(a-b),Math.cos(a-b));
 const still=async(message)=>{await page.waitForTimeout(210);const a=await state();await page.waitForTimeout(420);const b=await state();assert(Math.abs(delta(a.yaw,b.yaw))<.015&&Math.abs(a.pitch-b.pitch)<.015&&Math.hypot(a.position[0]-b.position[0],a.position[2]-b.position[2])<.025,message)};
 const turn=async(key,sign,release=true)=>{
  const before=await state();
  await page.keyboard.down(key);
  try{await frame.waitForFunction(({yaw,sign})=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return Math.atan2(Math.sin(s.yaw-yaw),Math.cos(s.yaw-yaw))*sign>.08}, {yaw:before.yaw,sign},{timeout:4000})}
  finally{if(release)await page.keyboard.up(key)}
 };
 const gameFocused=()=>page.evaluate(()=>document.activeElement?.tagName==='IFRAME');
 const guardParentInput=async()=>{
  await page.locator('#other').click();await waitFocus(false);
  await page.keyboard.type('abc');await page.keyboard.press('ArrowLeft');
  const field=await page.locator('#other').evaluate(el=>({value:el.value,caret:el.selectionStart,focused:document.activeElement===el}));
  assert.deepEqual(field,{value:'abc',caret:2,focused:true},'Game must not intercept keys or focus of another input');
  await still('Camera drifted while another page input was active')
 };
 try{
  const {chromium}=playwright();browser=await chromium.launch({headless:true,channel:'chrome',timeout:20000});result.browser=browser.version();
  page=await browser.newPage({viewport:{width:1280,height:860},deviceScaleFactor:1});
  page.on('pageerror',e=>result.errors.push(e.message));
  page.on('console',m=>{if(m.type()==='error')result.errors.push(m.text());if(m.type()==='warning'&&/GL_INVALID|FRAMEBUFFER|same[- ]image|blitFramebuffer/i.test(m.text()))result.rendererWarnings.push(m.text())});
  await page.route(server.url+'focus-test',route=>route.fulfill({contentType:'text/html',body:wrapper}));
  await page.goto(server.url+'focus-test');
  await page.keyboard.press('Tab');
  assert.equal(await page.evaluate(()=>document.activeElement.id),'launch');
  await page.keyboard.press('Enter');
  await page.locator('iframe').waitFor();
  frame=await(await page.locator('iframe').elementHandle()).contentFrame();
  await frame.locator('canvas[data-game-state]').waitFor({timeout:90000});
  await waitDialog('HOMICIDAL TENDENCIES');await waitFocus(true);assert(await gameFocused(),'Keyboard launch should focus game through its normal handoff');
  const original=await state();
  assert.equal(original.stage,0);assert.deepEqual(original.evidence,[]);
  await page.keyboard.press('Enter');await waitDialog('');
  await frame.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active);
  await releaseLock();await waitFocus(true);
  await turn('ArrowLeft',1);await still('Default arrow drifted after a normal release');
  result.checks.push('Keyboard launcher Enter led to a focused game canvas; Enter and arrows work even after pointer lock releases.');

  step='lost physical key release to outer page';
  await turn('ArrowLeft',1,false);
  await page.keyboard.down('a');await page.waitForTimeout(130);
  await page.locator('#heading').click();
  await page.keyboard.up('a');await page.keyboard.up('ArrowLeft');
  await waitFocus(false);await still('Held movement or camera rotation persisted outside game focus');
  await page.screenshot({path:path.join(out,'01-focus-lost.png')});
  await page.keyboard.press('Tab');
  assert.equal(await page.evaluate(()=>document.activeElement.id),'focus');
  await page.keyboard.press('Enter');await waitFocus(true);assert(await gameFocused());
  await still('Old keys were resurrected when focus returned');
  await turn('ArrowLeft',1);await still('A fresh press/release after focus return left a stuck key');
  result.checks.push('Arrow and movement held before focus loss do not drift after their keyups land outside the game. Deliberate keyboard Focus game restores control without a mouse.');

  step='other input and same-document focus';
  await guardParentInput();
  await page.keyboard.press('Shift+Tab');assert.equal(await page.evaluate(()=>document.activeElement.id),'focus');
  await page.keyboard.press('Enter');await waitFocus(true);
  // Instrument an otherwise unrelated input inside the browser frame.
  // This changes only the test DOM, not the game or checkpoint state.
  await frame.evaluate(()=>{const el=document.createElement('input');el.id='qa-other-input';el.style.cssText='position:absolute;top:6px;left:6px;width:160px;z-index:10000';document.body.appendChild(el)});
  await turn('ArrowRight',-1,false);
  await frame.locator('#qa-other-input').click();await page.keyboard.up('ArrowRight');await waitFocus(false);
  await page.keyboard.type('xyz');await page.keyboard.press('ArrowLeft');
  assert.deepEqual(await frame.locator('#qa-other-input').evaluate(el=>({value:el.value,caret:el.selectionStart,focused:document.activeElement===el})),{value:'xyz',caret:2,focused:true});
  await still('Camera drifted with an unrelated in-frame input focused');
  await page.keyboard.press('Shift+Tab');await waitFocus(true);await still('Canvas focus alone resumed a stale action');
  await frame.locator('#qa-other-input').evaluate(el=>el.remove());
  await turn('ArrowRight',-1);await still('A new right turn failed to stop');
  result.checks.push('Parent and in-frame HTML text inputs retain focus and caret navigation; actual Tab recovery and new arrows work without stale actions.');

  step='modal keyboard navigation and resume';
  await page.keyboard.press('j');await waitDialog('CASE NOTEBOOK');await waitFocus(true);
  const beforeReader=await state();
  await page.keyboard.down('ArrowDown');await page.waitForTimeout(300);await page.keyboard.up('ArrowDown');
  await page.keyboard.press('Home');await page.keyboard.press('PageDown');await still('Arrow in reader rotated the camera');
  const afterReader=await state();assert.equal(afterReader.dialog,'CASE NOTEBOOK');assert.equal(afterReader.yaw,beforeReader.yaw);assert.equal(afterReader.pitch,beforeReader.pitch);
  await page.keyboard.press('Escape');await waitDialog('PAUSED');await waitFocus(true);
  await page.keyboard.press('Enter');await waitDialog('');await waitFocus(true);
  await releaseLock();await turn('ArrowLeft',1);await still('Camera drifted after pause/resume');
  const final=await state();assert.equal(final.stage,original.stage);assert.deepEqual(final.evidence,original.evidence);assert.deepEqual(final.wetland,original.wetland);
  result.checks.push('Notebook and pause accept keyboard UI navigation without moving the camera; resume restores gameplay and preserves case progress.');
  assert.deepEqual(result.errors,[]);assert.deepEqual(result.rendererWarnings,[]);
  await page.screenshot({path:path.join(out,'02-focus-restored.png')});
  result.passed=true;
 }catch(error){result.error=step+': '+error.message;if(frame)result.lastState=await state().catch(()=>null);if(page)await page.screenshot({path:path.join(out,'failure.png')}).catch(()=>{});process.exitCode=1}
 finally{if(browser)await browser.close();await server.close();await fs.writeFile(path.join(out,'result.json'),JSON.stringify(result,null,2));console.log((result.passed?'PASS':'FAIL'),'keyboard focus',out,result.error||'')}
})().catch(e=>{console.error(e);process.exitCode=1});
