// Short, fresh-player smoke. No fixture, persistent browser profile or state injection.
// From a candidate export: node tools/polish-browser-smoke.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const os = require('node:os');
const { start } = require('./test-server.cjs');

function getPlaywright() {
  if (process.env.PLAYWRIGHT_MODULE_PATH) return require(process.env.PLAYWRIGHT_MODULE_PATH);
  try { return require('playwright'); } catch (error) {
    if (error.code !== 'MODULE_NOT_FOUND' || !process.env.APPDATA) throw error;
    return require(path.join(process.env.APPDATA, 'npm/node_modules/@playwright/cli/node_modules/playwright'));
  }
}

(async () => {
  const out = process.env.TEST_OUTPUT || await fs.mkdtemp(path.join(os.tmpdir(), 'dexter-polish-smoke-'));
  await fs.mkdir(out, { recursive: true });
  const { chromium } = getPlaywright();
  const server = await start();
  let browser, page;
  let step = 'launch';
  const errors = [], info = { passed: false, screenshots: [], checks: [] };
  const waitDialog = (name) => page.waitForFunction((target) => {
    const raw = document.querySelector('canvas')?.getAttribute('data-game-state');
    return raw && JSON.parse(raw).dialog === target;
  }, name, { timeout: 10000 });
  const state = () => page.locator('canvas').getAttribute('data-game-state').then(JSON.parse);
  const screenshot = async (name) => {
    // Capture painted output, not a loader/UI frame immediately before text layout.
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    const file = name + '.png';
    await page.screenshot({ path: path.join(out, file), timeout: 12000 });
    info.screenshots.push(file);
  };
  const choose = async (label) => {
    // Each ordinary panel initially focuses its first action. Use actual keyboard traversal.
    const current = await state();
    const index = current.choices.indexOf(label);
    assert.ok(index >= 0, 'Cannot find '+label+' in '+current.dialog+': '+current.choices.join(', '));
    for (let i=0; i<index; i++) await page.keyboard.press('Tab');
    await page.keyboard.press('Enter');
  };
  const record = text => info.checks.push(text);
  try {
    browser = await chromium.launch({ headless: true, channel: 'chrome', timeout: 15000 });
    page = await browser.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 });
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()); });
    step = 'fresh menu';
    await page.goto(server.url, { waitUntil: 'domcontentloaded', timeout: 20000 });
    await page.waitForFunction(() => !!document.querySelector('canvas')?.getAttribute('data-game-state'), null, {timeout: 75000});
    await waitDialog('HOMICIDAL TENDENCIES');
    const menu = await state();
    assert.equal(menu.stage, 0);
    assert.deepEqual(menu.evidence, []);
    assert.ok(menu.body.trim() && menu.choices.includes('Begin case'));
    await screenshot('01-title');
    record('Fresh main menu, empty evidence, Begin case offered.');
    step = 'begin';
    await choose('Begin case'); await waitDialog('');
    assert.equal((await state()).location, 'metro');
    await screenshot('02-first-view');
    step = 'keyboard pause and resume';
    await page.keyboard.press('Escape'); await waitDialog('PAUSED');
    assert.ok((await state()).choices.includes('Resume'));
    await page.keyboard.press('Escape'); await waitDialog('');
    record('Escape opens Pause and a second Escape resumes.');
    step = 'initial desk document';
    await page.keyboard.press('e');
    await waitDialog('CHAIN OF CUSTODY / PAGE 1 OF 2');
    const first = await state();
    assert.match(first.body, /B-17/); assert.match(first.body, /Q442/);
    assert.deepEqual(first.evidence, []);
    await page.setViewportSize({ width: 1280, height: 720 });
    await screenshot('03-document-1280x720');
    await choose('Next page'); await waitDialog('CHAIN OF CUSTODY / PAGE 2 OF 2');
    assert.notEqual((await state()).body, first.body);
    await choose('Record document and close'); await waitDialog('');
    const recorded = await state();
    assert.deepEqual(recorded.evidence,['file']);
    assert.equal(recorded.stage,1);
    record('The first desk file opens from spawn with E; both pages can be read before it is recorded.');
    step = 'reload';
    await page.reload({waitUntil:'domcontentloaded',timeout:20000});
    await page.waitForFunction(() => document.querySelector('canvas')?.getAttribute('data-game-state'), null, {timeout:75000});
    await waitDialog('HOMICIDAL TENDENCIES');
    const resumed = await state();
    assert.equal(resumed.stage,1); assert.deepEqual(resumed.evidence,['file']);
    await choose('Continue case'); await waitDialog('');
    record('Real saved document and Continue survive a browser reload.');
    step = 'return to title and persist text preference';
    await page.keyboard.press('Escape'); await waitDialog('PAUSED');
    await choose('Main menu'); await waitDialog('HOMICIDAL TENDENCIES');
    await choose('Settings and controls'); await waitDialog('SETTINGS');
    assert.match((await state()).body, /Text: 100%/);
    await choose('Text size: cycle 100-150%');
    await page.waitForFunction(() => JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).body.includes('Text: 110%'));
    await page.keyboard.press('Escape'); await waitDialog('HOMICIDAL TENDENCIES');
    await choose('Settings and controls'); await waitDialog('SETTINGS');
    await choose('Change keybindings'); await waitDialog('KEYBINDINGS');
    await choose('Inspect / interact: E'); await waitDialog('PRESS A KEY');
    await page.keyboard.press('f'); await waitDialog('KEYBINDINGS');
    assert.equal((await state()).interact, 'F');
    await page.keyboard.press('Escape'); await waitDialog('SETTINGS');
    await page.keyboard.press('Escape'); await waitDialog('HOMICIDAL TENDENCIES');
    await page.reload({waitUntil:'domcontentloaded',timeout:20000});
    await page.waitForFunction(() => !!document.querySelector('canvas')?.getAttribute('data-game-state'), null, {timeout:75000});
    await waitDialog('HOMICIDAL TENDENCIES');
    await choose('Settings and controls'); await waitDialog('SETTINGS');
    assert.match((await state()).body, /Text: 110%/);
    assert.equal((await state()).stage, 1);
    assert.equal((await state()).interact, 'F');
    await screenshot('04-persisted-text-settings');
    await page.keyboard.press('Escape'); await waitDialog('HOMICIDAL TENDENCIES');
    record('Returning to the title from Pause keeps Settings navigation correct and text size and a custom interaction binding survive reload.');
    // Controlled QA checkpoint in a separate browser context, not a real player's save.
    // The fresh player's real save/reload route above does not use injected state.
    step = 'wetland renderer smoke';
    const fieldContext = await browser.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 });
    await fieldContext.addInitScript(() => {
      localStorage.setItem('homicidal-tendencies-godot.case.v2', JSON.stringify({version:2,stage:2,evidence:['file','lab'],comparisons:[],accused:false,corrected:false,trust:2,suspicion:0}));
      localStorage.setItem('homicidal-tendencies-godot.wetland.v1', JSON.stringify({version:1,evidence:['field_lead'],compared:false,premature:false,finding:false,completed:false,escorted:false,seen:false,catches:0,location:'swamp'}));
    });
    page = await fieldContext.newPage();
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()); });
    await page.goto(server.url, {waitUntil:'domcontentloaded',timeout:20000});
    await page.waitForFunction(() => !!document.querySelector('canvas')?.getAttribute('data-game-state'), null, {timeout:75000});
    await waitDialog('HOMICIDAL TENDENCIES');
    await choose('Continue case');
    await page.waitForFunction(() => {const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location==='swamp' && !!s.guard && !s.dialog;},null,{timeout:30000});
    // Let Compatibility/WebGL draw the new water and marsh surfaces before the screenshot.
    await screenshot('05-wetland-compatibility');
    record('Separate QA checkpoint renders Mile Nine in Chromium with no shader errors.');
    assert.deepEqual(errors, []);
    info.passed = true;
  } catch (e) {
    info.error = step+': '+e.message;
    if (page) {
      info.lastState = await state().then(x=>({dialog:x.dialog, choices:x.choices, stage:x.stage})).catch(()=>null);
      await screenshot('failure').catch(()=>{});
    }
    process.exitCode=1;
  } finally {
    info.browserErrors = errors;
    await browser?.close().catch(()=>{});
    await server.close();
    await fs.writeFile(path.join(out,'smoke.json'),JSON.stringify(info,null,2));
    console.log((info.passed?'PASS':'FAIL')+' '+out);
    if (info.error) console.error(info.error);
  }
})().catch(e=>{console.error(e);process.exitCode=1;});
