# Milestone 2: Metro collision and optional stealth

This extends the v0.6.1 Godot implementation. Missing Sample evidence, documents, deductions, Batista trust recovery, controls and immediate case checkpoints remain in place. No swamp, new engine, dependencies, asset pack or generative AI was added.

## Screenshot object and collision audit

The black/green objects were four generated low workstation dividers with unsupported gray return shelves in `scripts/office.gd`. The foreground unit adjacent to Debra corresponds to the `(6.6, 0.6, 3.0)` divider family. The dividers already had thin solid boxes; the gray shelves at `(x - 0.5, 0.96, z + 0.62)` had no collision. Third-person camera protection used a single ray, so its visible volume could intersect furniture even when its center ray cleared it. Chairs and lab stools also lacked collision.

Removed all four unsupported gray returns. Retained the acoustic/privacy divider purpose with a muted green panel and dark top trim. The four panels now have stable `MiamiMetro/Office/WorkstationDivider_*` identities, including `WorkstationDivider_6_6_3`, and aligned solid shapes. No environment layout or imported art was replaced.

Audited outer walls, glass/blinds, structural columns, ceiling/beam undersides, eight desks, chairs, stools, blue lab benches, rear cabinetry, reception and the interview door/table. Imported large furniture uses bottom-centered box proxies matching its final scale/orientation. Countertop overhangs and overhead structure have solids. Primitive colliders follow their visible parent transforms. Chair/stool proxies conservatively occupy their bounding boxes; crawling through their legs is intentionally unsupported. Small desktop clutter is not individually simulated.

Layers: solid movement `1`, interactions `2`, Dexter `4`, moving observer `8`, opaque vision obstruction `16`. Most world solids use `17`; the interactive opaque interview door uses `19`. Glass with blinds occludes sight; unblinded transparent glass remains physically solid without being opaque cover. Door swings check twelve intermediate poses against people before rotating, with a readable step-clear message when occupied.

Both first-person lean and the third-person boom sweep a 0.12 m sphere with a margin, rather than a center ray. Camera sweeps include moving NPCs. The camera near plane is 0.05 m. Crouch changes Dexter's actual capsule from 1.7 m to 1.15 m and checks headroom before standing. Peek moves only a safely swept view origin; perception checks that actual head position. The crouched third-person model uses a simplified height adjustment, not a new crouch animation.

## Perception and social consequences

`perception.gd` performs range/cone checks before head/chest rays against opaque cover every 0.15 seconds. It records a last-known position only when a target is visible. Crouching helps behind actual low cover and slows awareness gain; it does not hide someone in the open.

`guard.gd` separates patrol, idle observation, suspicion, investigation, alert, pursuit, search and return. It navigates to the last sighting, not a hidden live target. A shared 0.4 m ground graph uses capsule-clear nodes and swept edges with cardinal connections. Paths are refreshed at bounded intervals, with stuck/unreachable-target recovery. The finer grid was necessary to represent the archive's narrow aisles. Capture requires both visual detection/proximity and an unobstructed body-volume approach: seeing a head above a counter is insufficient to claim contact.

The compact upper-right indicator appears only during relevant awareness/search or Doakes scrutiny. It includes a mode, numeric percentage, bar and contextual explanation; public intake is distinguished from the restricted archive.

Doakes uses the same sensor with separate professional rules, not the guard pursuit machine. Observed crouching/peeking and repeated unusual actions increase immediate suspicion and persistent scrutiny. Ordinary visible work reduces immediate concern; recording new evidence earns a one-time work credit. Reopening the same document cannot farm trust. A question unlocks a documented explanation or a dismissive reply, with different confidence/suspicion effects. Existing unsupported allegations impose ongoing professional concern and retain Batista's original report/correction requirements. Doakes never attacks or pursues Dexter around Metro.

## Optional archive exercise

Choose **Archive stealth exercise** from the main menu. Quinn acts as an observation-exercise proctor in a separate small room built from existing desks, model/materials and plain file cabinetry. The exercise does not gate or alter Missing Sample progression.

Retrieve the sealed decoy record from the north desk and return it to south intake. Tall west cabinets form one covered approach; east low counters support a crouch/timing approach. The observer follows four patrol legs and pauses to observe. Detection builds in the restricted area; at 100% he alerts and pursues the last sighting. If he physically reaches Dexter, an explanatory exercise-halted screen offers retry or return to Metro. Evidence/trust remain unchanged. The exercise records completion, unobserved completion, captures and a carried objective. Patrol poses reset on entry, as the brief explains.

Social/exercise state has a separate validated version-1 record. Existing version-2 case saves and legacy migration remain unchanged. Both records synchronously checkpoint in browser storage; native files remain available. A browser test exposed this engine bridge returning JavaScript boolean success as integer `1`; exact string success markers now prevent false failure warnings without treating arbitrary values as success. Simulated storage failure still shows a warning and permits session play.

## Verification evidence

Native import/export, rules, fresh-process persistence, cast, environment, props, lineup, collision and stealth suites passed. New regressions reproduced and then prevented missing furniture collision, camera clipping at walls/NPCs, standing under a low overhang, capture through a counter, and navigation skipping narrow patrol aisles. Perception checks cover standing versus crouched low cover, crouching in the open, range/facing, solid occlusion and hidden last-known-position preservation. Guard physics checks cover awareness, hiding, search/return and capture only after a physical barrier is removed. Social tests cover repetition, work-credit deduplication, allegation context, round-trip and atomic malformed-save rejection.

Actual keyboard/mouse browser checks read metadata for assertions/navigation only: no mission-stage setters, teleport bridge or AI mutation is exposed. Evidence is retained outside source under the workspace `work/` directory. The collision gate passed before AI work began (`collision-input-fixed`). The final optional exercise run (`m2-stealth-final`) covered low-cover crouch/stand visibility, detection, hide/search/return, capture, retry, timed unseen retrieval and physical return, carried-objective reload and persisted completion. `m2-social-final` covered visible repeated actions, pending-question reload, physically reading the case file, work credit, an evidence-based explanation, immediate checkpoint and response reload. `m2-storage-failure` simulated quota errors for the two project keys and verified truthful warnings plus continued session play. Page/console errors were absent in successful runs.

Coverage limits: one authored observer encounter and one complete unseen route are established, not an open-world stealth campaign. The east low-cover visibility interaction is physically tested; a complete alternate unseen east route is not yet established. Search is a last-location inspection and timed scan. Navigation is built for this static exercise layout, not dynamic doors throughout a future world. Facial likeness/crouch animation remain approximate. Desktop Chrome tests do not establish mobile/touch support, broad accessibility or a low-end hardware performance floor. Final hosted verification and release/storage measurements are recorded below after publication.
