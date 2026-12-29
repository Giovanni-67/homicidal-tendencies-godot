// Compact desktop compatibility gate. A WebKit pass is a useful engine check,
// not a claim that macOS Safari or the private hosted iframe has been tested.
// BROWSER_ENGINE=chrome|edge|webkit, TEST_URL optional (must already be accessible).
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
  assert.ok(['chrome','edge','webkit'].includes(name), 'Unknown BROWSER_ENGINE');
  const out = process.env.TEST_OUTPUT || await fs.mkdtemp(path.join(os.tmpdir(),'dexter-mac-smoke-'));
  await fs.mkdir(out,{recursive:true});
  const pw=getPlaywright();
  const info={engine:name,viewport:'1280x800 CSS pixels',passed:false,checks:[],errors:[],rendererWarnings:[],failedRequests:[],screenshots:[],
    input:{mouseRequired:name!=='webkit',pointerLockRecovered:false,mouseYawVerified:false,invertedMousePitchVerified:false,invertedLookPersisted:false,mouseStatus:'not-tested',unlockedKeyboardLook:false,remapHonored:false,modalLookSuppressed:false,resumeKeyboardLook:false}};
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
  const choose=async(label,fromFocus=null)=>{
    const state=await readState();
    const index=state.choices.indexOf(label);
    assert.ok(index>=0,'Missing choice "'+label+'" in '+state.dialog);
    const origin=fromFocus===null?0:state.choices.indexOf(fromFocus);
    assert.ok(origin>=0,'Known focus "'+fromFocus+'" missing in '+state.dialog);
    // Most panels focus their first button. Settings intentionally restores
    // the previously activated control after cycling a preference; account
    // for that known current focus rather than firing Enter on the old row.
    for(let i=0;i<Math.abs(index-origin);i++)await page.keyboard.press(index<origin?'Shift+Tab':'Tab');
    await page.keyboard.press('Enter');
  };
  const shot=async n=>{
    await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))));
    const filename=n+'.png';
    await page.screenshot({path:path.join(out,filename),timeout:12000});
    info.screenshots.push(filename);
  };
  const waitLock=expected=>page.waitForFunction(want=>!!document.pointerLockElement===want,expected,{timeout:5000});
  const waitActive=()=>page.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).player_active===true);
  const direction=(after,before)=>Math.atan2(Math.sin(after-before),Math.cos(after-before));
  const lookPage=async()=>{
    for(let i=0;i<3;i++){
      const s=await readState();
      if(s.choices.some(x=>x.startsWith('Turn right:')))return s;
      await choose('More controls');
      // Each controls page has the same dialog heading. Wait for its actual
      // choices to change before traversing the next panel's first focus.
      await page.waitForFunction(previous=>{
        const next=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));
        return next.dialog==='KEYBINDINGS'&&JSON.stringify(next.choices)!==previous;
      },JSON.stringify(s.choices),{timeout:10000});
    }
    throw Error('Keyboard look binding page unavailable');
  };
  const holdLook=async(key,axis,sign)=>{
    const before=await readState();
    await page.keyboard.down(key);
    try{
      await page.waitForFunction(({axis,value,sign})=>{
        const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));
        const change=axis==='yaw'?Math.atan2(Math.sin(s.yaw-value),Math.cos(s.yaw-value)):s.pitch-value;
        return change*sign>.07;
      },{axis,value:before[axis],sign},{timeout:3500});
    }finally{await page.keyboard.up(key);}
    await page.waitForTimeout(120);
    return direction((await readState())[axis],before[axis]);
  };
  const unchangedLook=async(key)=>{
    const before=await readState();
    await page.keyboard.down(key);
    try{await page.waitForTimeout(350);}
    finally{await page.keyboard.up(key);}
    const after=await readState();
    assert.ok(Math.abs(direction(after.yaw,before.yaw))<.015&&Math.abs(after.pitch-before.pitch)<.015,
      key+' unexpectedly moved the camera while unbound or in a modal');
  };
  const releaseLock=async()=>{
    await page.evaluate(()=>{if(document.pointerLockElement)document.exitPointerLock?.();});
    await waitLock(false);
  };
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
      pw.chromium.launch({channel:name==='edge'?'msedge':'chrome',headless:true,timeout:15000}));
    info.browserVersion=browser.version();
    page=await browser.newPage({viewport:{width:1280,height:800},deviceScaleFactor:1});
    page.on('pageerror',e=>info.errors.push(e.message));
    page.on('console',m=>{
      if(m.type()==='error')info.errors.push(m.text());
      if(m.type()==='warning'&&/GL_INVALID_(?:OPERATION|FRAMEBUFFER_OPERATION)|same[- ]image|blitFramebuffer|source.*destination.*same/i.test(m.text()))
        info.rendererWarnings.push(m.text());
    });
    page.on('requestfailed',r=>info.failedRequests.push({resource:r.url().split('?')[0].split('/').at(-1),error:r.failure()?.errorText}));
    step='compact menu and large text';
    await page.goto(process.env.TEST_URL||server.url,{waitUntil:'domcontentloaded',timeout:20000});
    await ready(); await waitDialog('HOMICIDAL TENDENCIES');
    assert.equal((await readState()).stage,0);
    info.webGL2=await page.evaluate(()=>!!document.querySelector('canvas')?.getContext('webgl2'));
    assert.equal(info.webGL2,true,'Game canvas must use WebGL2');
    // Start a fresh case using only keyboard input before custom bindings,
    // pointer capture/reacquisition helpers or a mouse event. The physical
    // Arrow keys must orient the view and let the player inspect the desk.
    step='fresh keyboard-only orientation and inspection';
    assert.match((await readState()).body,/Arrow keys: look around/);
    await choose('Begin case');await waitDialog('');await waitActive();
    const initialView=await readState();
    const aimBack=async(axis,target,negative,positive)=>{
      // Adjust in measured small presses rather than injecting yaw/pitch.
      for(let attempt=0;attempt<20;attempt++){
        const s=await readState(),change=axis==='yaw'?direction(target,s.yaw):target-s.pitch;
        // 1.8 rad/s at 60 physics ticks gives .03 radians per tick.
        // Aim precisely enough to reacquire the small desk folder.
        if(Math.abs(change)<.035)return;
        const key=change>0?positive:negative;
        await page.keyboard.down(key);
        try{await page.waitForTimeout(Math.max(22,Math.min(95,Math.abs(change)/1.8*1000)));}
        finally{await page.keyboard.up(key);}
        await page.waitForTimeout(150);
      }
      const s=await readState(),change=axis==='yaw'?direction(target,s.yaw):target-s.pitch;
      assert(Math.abs(change)<.05,'Keyboard could not restore '+axis+' toward desk');
    };
    await holdLook('ArrowLeft','yaw',1);
    await holdLook('ArrowRight','yaw',-1);
    await aimBack('yaw',initialView.yaw,'ArrowRight','ArrowLeft');
    await holdLook('ArrowUp','pitch',1);
    await holdLook('ArrowDown','pitch',-1);
    await aimBack('pitch',initialView.pitch,'ArrowDown','ArrowUp');
    const released=await readState();
    await page.waitForTimeout(350);
    const stable=await readState();
    assert(Math.abs(direction(stable.yaw,released.yaw))<.015&&Math.abs(stable.pitch-released.pitch)<.015,'Released keyboard look must not drift');
    step='fresh keyboard-only desk interaction';
    await page.keyboard.press('e');await waitDialog('CHAIN OF CUSTODY / PAGE 1 OF 2');
    await unchangedLook('ArrowRight');await unchangedLook('ArrowDown');
    await page.keyboard.press('Home');await page.keyboard.press('PageDown');
    assert.equal((await readState()).dialog,'CHAIN OF CUSTODY / PAGE 1 OF 2');
    assert.deepEqual((await readState()).evidence,[]);
    // No evidence earned yet: keep the existing smoke's fresh-investigation
    // path and reset the initial camera by reloading this fresh context.
    await page.reload({waitUntil:'domcontentloaded',timeout:20000});
    await ready();await waitDialog('HOMICIDAL TENDENCIES');
    assert.equal((await readState()).stage,0);
    assert.deepEqual((await readState()).evidence,[]);
    info.checks.push('Without any mouse actions, a fresh default-key player oriented all four directions, released keys without drift, read the desk file with E, and navigated the reader without rotating the camera.');
    step='title investigation guide';
    const guideBefore=await page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')).map(k=>[k,localStorage.getItem(k)])));
    await choose('How to investigate');await waitDialog('HOW TO INVESTIGATE');
    assert.deepEqual((await readState()).choices,['Back to title']);assert.equal((await readState()).player_active,false);
    await page.keyboard.press('Escape');await waitDialog('HOMICIDAL TENDENCIES');
    assert.deepEqual(await page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')).map(k=>[k,localStorage.getItem(k)]))),guideBefore,'Title guide does not write records');
    await choose('Settings and controls'); await waitDialog('SETTINGS');
    await waitBody('Arrow keys: look around');
    await waitBody('remap in Change keybindings');
    await choose('Text size: cycle 100-150%');await waitBody('Text: 110%');
    for(const percent of [120,130,140,150]){
      await page.keyboard.press('Enter');await waitBody('Text: '+percent+'%');
    }
    await waitBody('Vertical mouse look: Normal');
    await choose('Invert vertical mouse look','Text size: cycle 100-150%');
    await waitBody('Vertical mouse look: Inverted');
    const graphics='Use Low graphics';
    const lowMSAA=0;
    const assertGraphics=async(mode,msaa)=>{
      await waitBody('Graphics: '+(mode==='low'?'Low':'High'));
      const s=await readState();
      assert.equal(s.browser_compatibility.graphics_mode,mode);
      assert.equal(s.browser_compatibility.viewport_msaa,msaa);
      if(mode==='low')assert.equal(s.browser_compatibility.high_pack_requests,0,'Initial/explicit Low never requests optional assets');
      return s;
    };
    await assertGraphics('low',lowMSAA);
    await choose(graphics,'Invert vertical mouse look');
    await assertGraphics('low',0);
    await shot('01-compact-settings-150');
    step='explicit occupied-key swap and reload';
    await choose('Change keybindings',graphics);await waitDialog('KEYBINDINGS');
    const originalForward=(await readState()).choices.find(x=>x.startsWith('Move forward:'));
    assert.match(originalForward,/^Move forward:\s*W$/i);
    await choose(originalForward);await waitDialog('PRESS A KEY');
    await page.keyboard.press('ArrowUp');await waitDialog('SWAP CONTROLS?');
    assert.deepEqual((await readState()).choices,['Cancel','Swap keys']);
    const swapText=(await readState()).body;
    assert.match(swapText,/Move forward/i);assert.match(swapText,/Look up/i);
    await shot('01a-swap-confirmation');
    await page.keyboard.press('Escape');await waitDialog('KEYBINDINGS');
    assert((await readState()).choices.includes(originalForward),'Cancel must preserve original key');
    await choose(originalForward);await waitDialog('PRESS A KEY');
    await page.keyboard.press('ArrowUp');await waitDialog('SWAP CONTROLS?');
    await choose('Swap keys','Cancel');await waitDialog('KEYBINDINGS');
    assert((await readState()).choices.some(x=>/^Move forward:\s*(?:Arrow\s*)?Up$/i.test(x)));
    const swappedLook=await lookPage();assert(swappedLook.choices.some(x=>/^Look up:\s*W$/i.test(x)));
    await page.reload({waitUntil:'domcontentloaded',timeout:20000});
    await ready();await waitDialog('HOMICIDAL TENDENCIES');
    await choose('Settings and controls');await waitDialog('SETTINGS');
    await waitBody('Text: 150%');await waitBody('Vertical mouse look: Inverted');
    await assertGraphics('low',0);
    await choose('Change keybindings');await waitDialog('KEYBINDINGS');
    assert((await readState()).choices.some(x=>/^Move forward:\s*(?:Arrow\s*)?Up$/i.test(x)),'Swapped movement key persists');
    const persistedSwap=await lookPage();assert(persistedSwap.choices.some(x=>/^Look up:\s*W$/i.test(x)),'Swapped look key persists');
    // Return to default bindings before the existing actual movement/remap route.
    await choose('Reset controls');await waitBody('Defaults saved');
    assert((await readState()).choices.some(x=>/^Look up:\s*(?:Arrow\s*)?Up$/i.test(x)));
    info.checks.push('Occupied key conflict names both actions; Escape cancels; explicit swap persists both keys across reload; Reset controls preserves existing inversion/text preferences.');
    step='remap keyboard look';
    const look=await lookPage();
    const turnRight=look.choices.find(x=>x.startsWith('Turn right:'));
    assert.match(turnRight,/^Turn right:\s*(?:Arrow\s*)?Right$/i);
    await choose(turnRight);await waitDialog('PRESS A KEY');
    await page.keyboard.press('l');await waitDialog('KEYBINDINGS');
    const rebound=await lookPage();
    assert.ok(rebound.choices.some(x=>/^Turn right:\s*L$/i.test(x)),'Turn right must display the new L key');
    await shot('01b-look-binding');
    await page.keyboard.press('Escape');await waitDialog('SETTINGS');
    await waitBody('Look around:');
    assert.match((await readState()).body,/Look around:[^\n]*\/L\//i);
    await assertGraphics('low',0);
    await page.keyboard.press('Escape');await waitDialog('HOMICIDAL TENDENCIES');
    await choose('Begin case');await waitDialog('');
    step='initial file with actual keyboard';
    // A fresh notebook distinguishes missing prerequisites without recording them.
    await page.keyboard.press('j');await waitDialog('CASE NOTEBOOK');
    await waitBody('COMPARISON READINESS');
    assert.match((await readState()).body,/Compare dispatch and intake[\s\S]{0,35}MISSING\s*\(0 of 2 records\)/i);
    assert.deepEqual((await readState()).evidence,[]);
    await choose('Close notebook');await waitDialog('');
    // Read from the unmodified spawn before moving the camera.
    await page.keyboard.press('e');await waitDialog('CHAIN OF CUSTODY / PAGE 1 OF 2');
    assert.deepEqual((await readState()).evidence,[]);
    await unchangedLook('l');
    info.input.documentLookSuppressed=true;
    await page.keyboard.press('End');await shot('02-compact-reader-end');
    await page.keyboard.press('Home');await shot('03-compact-reader-home');
    await choose('Next page');await waitDialog('CHAIN OF CUSTODY / PAGE 2 OF 2');
    await shot('04-compact-reader-page2');
    await choose('Record document and close');await waitDialog('');
    assert.deepEqual((await readState()).evidence,['file']);
    assert.equal((await readState()).stage,1);
    info.checks.push('Compact viewport, 150% text, keyboard page navigation and actual first evidence.');
    // Observe the same initial view before any camera or movement input.
    // These render counters are a scene comparison, not an FPS benchmark.
    await waitActive();
    const firstViewSamples=[];
    for(let i=0;i<5;i++){
      await page.waitForTimeout(150);
      const s=await readState();
      firstViewSamples.push({location:s.location,stage:s.stage,dialog:s.dialog,position:s.position,camera_position:s.camera_position,yaw:s.yaw,pitch:s.pitch,third_person:s.third_person,player_active:s.player_active,performance:s.performance});
    }
    const counters=['draw_calls','objects','primitives','video_bytes'];
    info.firstViewRender={purpose:'Observational render counters, not an FPS benchmark',viewport:page.viewportSize(),samples:firstViewSamples,median:Object.fromEntries(counters.map(key=>[key,firstViewSamples.map(s=>s.performance[key]).sort((a,b)=>a-b)[2]]))};
    if(process.env.TEST_FIRST_VIEW_ONLY==='1'){
      assert.deepEqual(info.errors,[]);assert.deepEqual(info.rendererWarnings,[]);assert.deepEqual(info.failedRequests,[]);
      info.acceptanceScope='first-view render diagnostics only; not control or full-game acceptance';
      info.passed=true;
      return;
    }
    step='recorded document review with actual keyboard';
    const caseCheckpoint=()=>page.evaluate(()=>localStorage.getItem('homicidal-tendencies-godot.case.v2'));
    const beforeReview=await caseCheckpoint();
    assert.ok(beforeReview);
    await page.keyboard.press('j');await waitDialog('CASE NOTEBOOK');
    assert.match((await readState()).body,/Compare dispatch and intake[\s\S]{0,35}MISSING\s*\(1 of 2 records\)/i);
    assert.equal(await caseCheckpoint(),beforeReview,'Readiness status itself does not write progress');
    await choose('Review recorded documents');await waitDialog('RECORDED CASE DOCUMENTS');
    assert.deepEqual((await readState()).choices,['Review CHAIN OF CUSTODY','Return to notebook']);
    assert.ok(!(await readState()).body.includes('INTAKE RECEIPT'));
    await choose('Review CHAIN OF CUSTODY');await waitDialog('CHAIN OF CUSTODY / PAGE 1 OF 2');
    await waitBody('RECORDED COPY / REVIEW ONLY');
    assert.ok(!(await readState()).choices.includes('Record document and close'));
    await choose('Next page');await waitDialog('CHAIN OF CUSTODY / PAGE 2 OF 2');
    await waitBody('Dispatch carbon');
    await shot('04b-compact-recorded-copy');
    await choose('Previous page');await waitDialog('CHAIN OF CUSTODY / PAGE 1 OF 2');
    await choose('Back to recorded documents');await waitDialog('RECORDED CASE DOCUMENTS');
    await choose('Return to notebook');await waitDialog('CASE NOTEBOOK');
    assert.deepEqual((await readState()).evidence,['file']);
    assert.equal((await readState()).stage,1);
    assert.equal(await caseCheckpoint(),beforeReview);
    await choose('Close notebook');await waitDialog('');
    info.checks.push('Recorded document review uses earned evidence, original pagination and returns to the notebook without changing the case checkpoint.');
    step='unlocked keyboard look and actual remap';
    await releaseLock();await waitActive();
    await holdLook('ArrowLeft','yaw',1);
    await unchangedLook('ArrowRight');
    await holdLook('l','yaw',-1);
    await holdLook('ArrowUp','pitch',1);
    await holdLook('ArrowDown','pitch',-1);
    await waitLock(false);
    info.input.unlockedKeyboardLook=true;
    info.input.remapHonored=true;
    info.checks.push('Unlocked gameplay responds to actual arrow-key yaw/pitch input and remapped L; the former right-arrow binding remains inactive; named vertical keyboard directions are unchanged with inversion enabled.');
    step='pointer lock recovery and actual mouse look';
    // Simulate an external pointer release, as a browser may perform on blur.
    // Acquire it again only through the actual game canvas click, not JS.
    await releaseLock();
    await page.mouse.click(640,400);
    try {await waitLock(true);info.input.pointerLockRecovered=true;}
    catch(error){
      if(name!=='webkit')throw error;
      if(error.name!=='TimeoutError')throw error;
      info.input.mouseStatus='pointer-lock-not-recovered-in-headless-webkit';
    }
    let before=await readState();
    if(info.input.pointerLockRecovered){
      await page.mouse.move(735,465,{steps:5});
      try{
        await page.waitForFunction(y=>{
          const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));
          return Math.abs(Math.atan2(Math.sin(s.yaw-y),Math.cos(s.yaw-y)))>.07;
        },before.yaw,{timeout:5000});
        info.input.mouseYawVerified=true;
        await page.waitForFunction(pitch=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).pitch-pitch>.07,before.pitch,{timeout:5000});
        info.input.invertedMousePitchVerified=true;
        info.input.mouseStatus='physical-mouse-verified';
        info.checks.push('Canvas click regained pointer lock and physical mouse input changed camera yaw and produced the expected inverted positive pitch from downward motion.');
      }catch(error){
        if(name!=='webkit')throw error;
        if(error.name!=='TimeoutError')throw error;
        info.input.mouseStatus='pointer-lock-recovered-but-headless-webkit-mouse-axes-unverified';
      }
    }
    if(name==='webkit'&&!(info.input.mouseYawVerified&&info.input.invertedMousePitchVerified)){
      await releaseLock();await waitActive();
      await holdLook('l','yaw',-1);
      info.checks.push('WebKit physical mouse input remains unverified in this headless engine; actual unlocked keyboard fallback verified again after the lock attempt.');
    }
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
    info.checks.push('Physical S movement changed player position after mouse/fallback checks.');
    step='Escape then resume';
    await pause();await shot('06-escape-paused');
    step='read-only location directory';
    const beforeDirectory=await readState();
    const storageBeforeDirectory=await page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')).map(k=>[k,localStorage.getItem(k)])));
    await choose('Location directory');await waitDialog('LOCATION DIRECTORY');
    const directory=await readState();
    assert.equal(directory.player_active,false);
    for(const landmark of ['reception','bullpen','forensics','interview'])assert(directory.body.toLowerCase().includes(landmark),`Metro directory includes ${landmark}`);
    await page.keyboard.press('PageDown');await page.keyboard.press('Home');await shot('06b-location-directory-150');
    await page.keyboard.press('Escape');await waitDialog('PAUSED');
    const afterDirectory=await readState();
    assert.equal(afterDirectory.player_active,false);
    assert.deepEqual(afterDirectory.position,beforeDirectory.position);
    assert.equal(afterDirectory.stage,beforeDirectory.stage);
    assert.deepEqual(afterDirectory.evidence,beforeDirectory.evidence);
    assert.deepEqual(await page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')).map(k=>[k,localStorage.getItem(k)]))),storageBeforeDirectory,'Directory does not write progress or preferences');
    info.checks.push('Compact location directory opens at 150% text, scrolls, returns to Pause with Escape, and leaves position and saved records unchanged.');
    step='pause investigation guide at compact text';
    await choose('How to investigate');await waitDialog('HOW TO INVESTIGATE');
    assert.deepEqual((await readState()).choices,['Back to pause']);
    assert.equal((await readState()).player_active,false);
    await page.keyboard.press('PageDown');await page.keyboard.press('Home');await shot('06c-investigation-guide-150');
    await page.keyboard.press('Escape');await waitDialog('PAUSED');
    assert.equal((await readState()).player_active,false);
    assert.deepEqual(await page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')).map(k=>[k,localStorage.getItem(k)]))),storageBeforeDirectory,'Pause guide does not write records');
    info.checks.push('Investigation guide returns to title or Pause, remains non-playing, and preserves saved progress.');
    await unchangedLook('l');await unchangedLook('ArrowUp');
    info.input.modalLookSuppressed=true;
    // Arrow navigation may have moved menu focus while the camera remained
    // gated. Escape is the supported direct Resume path, independent of focus.
    await page.keyboard.press('Escape');await waitDialog('');await waitActive();
    if(name!=='webkit'){
      await waitLock(true).catch(async()=>{await page.mouse.click(640,400);await waitLock(true);});
    }else{
      await releaseLock();
      await holdLook('l','yaw',-1);
      info.input.resumeKeyboardLook=true;
    }
    info.checks.push('Escape released browser lock; pause blocked yaw/pitch and resume restored gameplay input.');
    step='explicit Low and real save and preferences reload';
    await pause();
    const earnedRecords=()=>page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')&&!k.endsWith('.controls.v1')&&!k.endsWith('.mix.v1')).map(k=>[k,localStorage.getItem(k)])));
    const earnedBefore=await earnedRecords();
    await choose('Settings');await waitDialog('SETTINGS');
    await assertGraphics('low',0);
    await choose(graphics);
    await assertGraphics('low',lowMSAA);
    assert.deepEqual(await earnedRecords(),earnedBefore,'Graphics changes must not write earned investigation records');
    await page.reload({waitUntil:'domcontentloaded',timeout:20000});
    await ready();await waitDialog('HOMICIDAL TENDENCIES');
    assert.deepEqual((await readState()).evidence,['file']);
    await choose('Settings and controls');await waitDialog('SETTINGS');
    await waitBody('Text: 150%');
    await waitBody('Vertical mouse look: Inverted');
    await assertGraphics('low',lowMSAA);
    info.checks.push('Low remained the persistent default through controls reset, gameplay and reload; explicit Low did not request optional High assets or change earned records.');
    info.input.invertedLookPersisted=true;
    await shot('07-reloaded-150');
    await choose('Change keybindings');await waitDialog('KEYBINDINGS');
    const persisted=await lookPage();
    assert.ok(persisted.choices.some(x=>/^Turn right:\s*L$/i.test(x)),'Remapped look key must survive reload');
    info.checks.push('Actual evidence, 150% text, inverted vertical look and remapped look binding survived page reload.');
    assert.deepEqual(info.errors,[]);
    assert.deepEqual(info.rendererWarnings,[]);
    assert.deepEqual(info.failedRequests,[]);
    assert(info.input.unlockedKeyboardLook&&info.input.remapHonored&&info.input.documentLookSuppressed&&info.input.modalLookSuppressed);
    assert(info.input.invertedLookPersisted,'The selected mouse direction must persist across reload');
    if(name!=='webkit')assert(info.input.mouseYawVerified&&info.input.invertedMousePitchVerified,'Desktop Chromium requires physical horizontal and inverted vertical mouse look');
    if(name==='webkit')assert(info.input.resumeKeyboardLook,'WebKit resume must work with keyboard fallback');
    info.acceptanceScope=(info.input.mouseYawVerified&&info.input.invertedMousePitchVerified)?'renderer, mouse and keyboard verified':'headless WebKit renderer and keyboard fallback only; physical mouse look unverified';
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
    const label=info.passed?(process.env.TEST_FIRST_VIEW_ONLY==='1'?'PASS (render diagnostic only)':(info.input.mouseYawVerified&&info.input.invertedMousePitchVerified)?'PASS':'PASS (keyboard fallback; mouse unverified)'):'FAIL';
    console.log(label+' '+name+' '+out);
    if(info.error)console.error(info.error);
  }
})().catch(error=>{console.error(error);process.exitCode=1;});
