// Compact desktop compatibility gate. A WebKit pass is a useful engine check,
// not a claim that macOS Safari or the private hosted iframe has been tested.
// BROWSER_ENGINE=chrome|webkit, TEST_URL optional (must already be accessible).
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const os = require('node:os');
const {start} = require('./test-server.cjs');

function getPlaywright() {
  if (process.env.PLAYWRIGHT_MODULE_PATH) return require(process.env.PLAYWRIGHT_MODULE_PATH);
  try { return require('playwright'); } catch (error) {
    if (error.code !== 'MODULE_NOT_FOUND' || !process.env.APPDATA) throw error;
    return require(path.join(process.env.APPDATA, 'npm/node_modules/@playwright/cli/node_modules/playwright'));
  }
}

(async () => {
  const name = process.env.BROWSER_ENGINE || 'chrome';
  assert.ok(['chrome','webkit'].includes(name), 'Unknown BROWSER_ENGINE');
  const out = process.env.TEST_OUTPUT || await fs.mkdtemp(path.join(os.tmpdir(),'dexter-mac-smoke-'));
  await fs.mkdir(out,{recursive:true});
  const pw=getPlaywright();
  const info={engine:name,viewport:'1280x800 CSS pixels',passed:false,checks:[],errors:[],failedRequests:[],screenshots:[]};
  let browser, page, server, step='launch';
  const readState=()=>page.locator('canvas').getAttribute('data-game-state').then(JSON.parse);
  const waitDialog=name=>page.waitForFunction(name=>{
    const raw=document.querySelector('canvas')?.getAttribute('data-game-state');
    return raw&&JSON.parse(raw).dialog===name;
  },name,{timeout:10000});
  const waitBody=expected=>page.waitForFunction(expected=>{
    const raw=document.querySelector('canvas')?.getAttribute('data-game-state');
    return raw&&JSON.parse(raw).body.includes(expected);
  },expected,{timeout:10000});
  const ready=()=>page.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});
  const choose=async label=>{
    const state=await readState();
    const index=state.choices.indexOf(label);
    assert.ok(index>=0,'Missing choice "'+label+'" in '+state.dialog);
    for(let i=0;i<index;i++) await page.keyboard.press('Tab');
    await page.keyboard.press('Enter');
  };
  const shot=async n=>{
    await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))));
    const filename=n+'.png';
    await page.screenshot({path:path.join(out,filename),timeout:12000});
    info.screenshots.push(filename);
  };
  const waitLock=expected=>page.waitForFunction(want=>!!document.pointerLockElement===want,expected,{timeout:5000});
  const pause=async()=>{
    await page.keyboard.press('Escape');
    await waitLock(false);
    // Some browsers reserve the first Escape for exiting pointer lock.
    // Only retry if the game's own Pause menu did not open.
    try {await page.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='PAUSED',null,{timeout:2000});}
    catch {
      await page.keyboard.press('Escape');
      await waitDialog('PAUSED');
      info.checks.push('Browser release consumed the first Escape; second Escape opened pause.');
    }
  };
  try {
    if (!process.env.TEST_URL) server=await start();
    browser=await (name==='webkit'?pw.webkit.launch({headless:true,timeout:15000}):
      pw.chromium.launch({channel:'chrome',headless:true,timeout:15000}));
    info.browserVersion=browser.version();
    page=await browser.newPage({viewport:{width:1280,height:800},deviceScaleFactor:1});
    page.on('pageerror',e=>info.errors.push(e.message));
    page.on('console',m=>{if(m.type()==='error')info.errors.push(m.text());});
    page.on('requestfailed',r=>info.failedRequests.push({resource:r.url().split('?')[0].split('/').at(-1),error:r.failure()?.errorText}));
    step='compact menu and large text';
    await page.goto(process.env.TEST_URL||server.url,{waitUntil:'domcontentloaded',timeout:20000});
    await ready(); await waitDialog('HOMICIDAL TENDENCIES');
    assert.equal((await readState()).stage,0);
    info.webGL2=await page.evaluate(()=>!!document.querySelector('canvas')?.getContext('webgl2'));
    assert.equal(info.webGL2,true,'Game canvas must use WebGL2');
    await choose('Settings and controls'); await waitDialog('SETTINGS');
    await choose('Text size: cycle 100-150%');await waitBody('Text: 110%');
    for(const percent of [120,130,140,150]){
      await page.keyboard.press('Enter');await waitBody('Text: '+percent+'%');
    }
    await shot('01-compact-settings-150');
    await page.keyboard.press('Escape');await waitDialog('HOMICIDAL TENDENCIES');
    await choose('Begin case');await waitDialog('');
    step='initial file with actual keyboard';
    // Read from the unmodified spawn before moving the camera.
    await page.keyboard.press('e');await waitDialog('CHAIN OF CUSTODY / PAGE 1 OF 2');
    assert.deepEqual((await readState()).evidence,[]);
    await page.keyboard.press('End');await shot('02-compact-reader-end');
    await page.keyboard.press('Home');await shot('03-compact-reader-home');
    await choose('Next page');await waitDialog('CHAIN OF CUSTODY / PAGE 2 OF 2');
    await shot('04-compact-reader-page2');
    await choose('Record document and close');await waitDialog('');
    assert.deepEqual((await readState()).evidence,['file']);
    assert.equal((await readState()).stage,1);
    info.checks.push('Compact viewport, 150% text, keyboard page navigation and actual first evidence.');
    step='pointer lock recovery and actual look';
    // Simulate an external pointer release, as a browser may perform on blur.
    // Acquire it again only through the actual game canvas click, not JS.
    await page.evaluate(()=>document.exitPointerLock?.());await waitLock(false);
    await page.mouse.click(640,400);
    await waitLock(true);
    let before=await readState();
    await page.mouse.move(735,420,{steps:5});
    await page.waitForFunction(y=>{
      const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));
      return Math.abs(s.yaw-y)>.07;
    },before.yaw,{timeout:5000});
    info.checks.push('Canvas click regained pointer lock and physical mouse input changed camera yaw.');
    step='physical keyboard movement';
    before=await readState();
    await page.keyboard.down('s');
    try{
      await page.waitForFunction(pos=>{
        const p=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).position;
        return Math.hypot(p[0]-pos[0],p[2]-pos[2])>.18;
      },before.position,{timeout:3000});
    }finally{await page.keyboard.up('s');}
    await shot('05-player-after-input');
    info.checks.push('Physical S movement changed player position after pointer recovery.');
    step='Escape then resume';
    await pause();await shot('06-escape-paused');
    await choose('Resume');await waitDialog('');
    await waitLock(true).catch(async()=>{await page.mouse.click(640,400);await waitLock(true);});
    info.checks.push('Escape released browser lock; Pause and Resume remained usable.');
    step='real save and preferences reload';
    await pause();
    await page.reload({waitUntil:'domcontentloaded',timeout:20000});
    await ready();await waitDialog('HOMICIDAL TENDENCIES');
    assert.deepEqual((await readState()).evidence,['file']);
    await choose('Settings and controls');await waitDialog('SETTINGS');
    await waitBody('Text: 150%');
    await shot('07-reloaded-150');
    info.checks.push('Actual evidence and 150% text survived page reload.');
    assert.deepEqual(info.errors,[]);
    assert.deepEqual(info.failedRequests,[]);
    info.passed=true;
  }catch(error){
    info.error=step+': '+error.message;
    if(page){
      info.lastState=await readState().catch(()=>null);
      await shot('failure').catch(()=>{});
    }
    process.exitCode=1;
  }finally{
    await page?.evaluate(()=>document.exitPointerLock?.()).catch(()=>{});
    await browser?.close().catch(()=>{});
    await server?.close();
    await fs.writeFile(path.join(out,'result.json'),JSON.stringify(info,null,2));
    console.log((info.passed?'PASS':'FAIL')+' '+name+' '+out);
    if(info.error)console.error(info.error);
  }
})().catch(error=>{console.error(error);process.exitCode=1;});
