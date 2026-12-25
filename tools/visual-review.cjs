// Render-only screenshot review. This is not a story or persistence acceptance
// test. A known-good game checkpoint is cloned in memory and only its room
// selector is changed for comparison views; the original save is never written.
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { start } = require('./test-server.cjs');

async function main() {
  const checkpointPath = process.env.TEST_VISUAL_STORAGE_STATE;
  assert(checkpointPath, 'Set TEST_VISUAL_STORAGE_STATE to a known game checkpoint JSON.');
  const original = JSON.parse(await fs.readFile(checkpointPath, 'utf8'));
  const wetlandKey = 'homicidal-tendencies-godot.wetland.v1';
  const caseKey = 'homicidal-tendencies-godot.case.v2';
  const origin = original.origins.find(o => o.localStorage.some(x => x.name === wetlandKey));
  assert(origin, 'The visual checkpoint must contain the game wetland record.');
  const entries = origin.localStorage.filter(x => x.name.startsWith('homicidal-tendencies-godot.'));
  const originalCase = JSON.parse(entries.find(x => x.name === caseKey).value);
  assert.equal(originalCase.stage, 5, 'Use a completed chapter-one game checkpoint.');
  const originalWetland = JSON.parse(entries.find(x => x.name === wetlandKey).value);
  assert(originalWetland.evidence.includes('field_lead'), 'Use a checkpoint with the field follow-up unlocked.');
  const out = path.resolve(process.env.TEST_OUTPUT || path.join('.playtest', 'visual-' + Date.now()));
  await fs.mkdir(out, { recursive: true });
  const { chromium } = require(process.env.PLAYWRIGHT_MODULE_PATH || 'playwright');
  const server = await start();
  const result = { purpose: 'visual-only', gameplayAcceptance: false, viewport: [1440, 900], screenshots: [], failures: [], errors: [] };
  const options = { viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 };
  let browser;
  try {
    browser = await chromium.launch({ headless: true, channel: 'chrome', timeout: 15000 });
    for (const room of ['metro', 'apartment', 'swamp']) {
      if (process.env.TEST_VISUAL_ROOMS && !process.env.TEST_VISUAL_ROOMS.split(',').includes(room)) continue;
      const seeded = room !== 'metro';
      const storageState = seeded ? {
        cookies: [],
        origins: [{
          origin: new URL(server.url).origin,
          localStorage: entries.map(e => e.name === wetlandKey ? {
            name: e.name, value: JSON.stringify({ ...originalWetland, location: room })
          } : { ...e })
        }]
      } : undefined;
      const context = await browser.newContext({ ...options, ...(seeded ? { storageState } : {}) });
      const p = await context.newPage();
      p.setDefaultTimeout(15000);
      p.on('pageerror', error => result.errors.push({room, message: error.message}));
      p.on('console', msg => {
        if (msg.type() === 'error') result.errors.push({room, message: msg.text()});
      });
      let step = 'load', mx = 0, my = 0;
      const state = () => p.locator('canvas').getAttribute('data-game-state').then(JSON.parse);
      const shot = async name => {
        // Let the selected pose and scene complete at least two painted frames.
        await p.waitForTimeout(300);
        await p.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
        const s = await state();
        assert.equal(s.location, room);
        const file = name + '.png';
        await p.screenshot({ path: path.join(out, file), timeout: 15000 });
        result.screenshots.push({
          file, room, seededRenderOnly: seeded, position: s.position,
          camera_position: s.camera_position, yaw: s.yaw, pitch: s.pitch,
          thirdPerson: s.third_person, stage: s.stage, dialog: s.dialog
        });
        console.log('VISUAL', file, s.position, s.yaw, s.pitch);
      };
      const turn = async (yaw, pitch) => {
        for (let i = 0; i < 5; i++) {
          const s = await state();
          const angle = Math.atan2(Math.sin(s.yaw-yaw), Math.cos(s.yaw-yaw));
          if (Math.abs(angle)<.025 && Math.abs(s.pitch-pitch)<.025) return;
          mx += angle/.002; my += (s.pitch-pitch)/.002;
          await p.mouse.move(mx,my); await p.waitForTimeout(250);
        }
        const s = await state();
        assert(Math.abs(Math.atan2(Math.sin(s.yaw-yaw),Math.cos(s.yaw-yaw)))<.06 && Math.abs(s.pitch-pitch)<.06, 'Camera did not reach requested view');
      };
      const go = async (axis, target) => {
        let previous = Infinity, blocked = 0;
        for (let i=0; i<80; i++) {
          const s = await state(), distance = target-s.position[axis];
          if (Math.abs(distance)<.10) return;
          blocked = Math.abs(previous-distance)<.006 ? blocked+1 : 0;
          previous = distance;
          if (blocked>=5) throw Error('Blocked visual route at '+s.position+'; '+s.last_blocker);
          const y=s.yaw, directions={w:[-Math.sin(y),-Math.cos(y)],s:[Math.sin(y),Math.cos(y)],d:[Math.cos(y),-Math.sin(y)],a:[-Math.cos(y),Math.sin(y)]};
          const component=axis===0?0:1;
          const key=Object.keys(directions).sort((a,b)=>(directions[b][component]-directions[a][component])*Math.sign(distance))[0];
          await p.keyboard.down(key);
          try {await p.waitForTimeout(Math.min(500,Math.max(20,Math.abs(distance)*220)));}
          finally {await p.keyboard.up(key);}
          await p.waitForTimeout(150);
        }
        throw Error('Visual route exceeded movement attempts');
      };
      const view = async (name,yaw,pitch) => {await turn(yaw,pitch);await shot(name);};
      try {
        await p.goto(server.url,{waitUntil:'domcontentloaded',timeout:30000});
        await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:90000});
        const menu = await state();
        assert.equal(menu.dialog,'HOMICIDAL TENDENCIES');
        assert.equal(menu.stage,seeded?5:0);
        // Start/Continue is always the first title action.
        await p.keyboard.press('Enter');
        await p.waitForFunction(room=>{
          const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));
          return s.location===room&&s.player_active&&!s.dialog;
        },room,{timeout:45000});
        if (room==='metro') {
          step='initial metro'; await shot('02-first-view');
          if (process.env.TEST_VISUAL_SKIP_INTERVIEW!=='1') {
            step='interview approach';
            await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,3.05);await go(2,5.0);await go(0,11.5);
            await view('interview-closed',Math.PI,0);
            step='interview door';await p.keyboard.press('e');await p.waitForTimeout(450);
            await view('interview-open',Math.PI,0);
            step='interview room';await turn(0,-.1);await go(2,7.1);await view('interview-inside',Math.PI/2,-.05);
          }
        } else if (room==='apartment') {
          step='apartment entry';await shot('apartment-arrival');
          step='living view';await turn(0,-.1);await go(0,-7);await go(2,0);await view('living',-.8,-.05);
          step='lounge detail';await turn(0,-.1);await go(2,-1.4);await go(0,-2);await view('lounge-detail',.85,-.15);
        } else {
          step='wetland arrival';await shot('wetland-arrival');
          step='wetland third-person';await p.keyboard.press('v');await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).third_person);
          await shot('wetland-third-person');
        }
      } catch(error) {
        result.failures.push({room,step,message:error.message});
        await shot(room+'-failure').catch(()=>{});
        console.error('VISUAL FAILED',room,step,error.message);
      } finally {await context.close();}
      await fs.writeFile(path.join(out,'visual-results.json'),JSON.stringify(result,null,2));
    }
  } finally {await browser?.close();await server.close();}
  assert(result.screenshots.length>0,'No visual screenshots captured');
  assert.deepEqual(result.failures,[]);
  assert.deepEqual(result.errors,[]);
  console.log('VISUAL REVIEW PASS (render only)', result.screenshots.length);
}
main().catch(e=>{console.error(e);process.exitCode=1;});
